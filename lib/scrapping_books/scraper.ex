defmodule ScrappingBooks.Scraper do
  @moduledoc """
  Hace scraping de una página de issuu para extraer metadatos del documento:
  título, cantidad de páginas y URL base del SVG.

  Estrategia de extracción:
  1. Descarga el HTML estático con Req (rápido).
  2. Si algún campo falta (el contenido es dinámico/JS), lanza Chrome headless
     y espera hasta `chrome_timeout_ms` a que la página renderice completamente.
  """

  @user_agent "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
  @chrome_timeout_ms 120_000

  # Rutas de Chrome conocidas, en orden de preferencia.
  # Las rutas absolutas específicas de cada OS se filtran en tiempo de ejecución.
  @chrome_candidates_common [
    {"CHROME_EXECUTABLE", nil},
    {"CHROMIUM_EXECUTABLE", nil},
    {nil, "chromium"},
    {nil, "chromium-browser"},
    {nil, "google-chrome"},
    {nil, "google-chrome-stable"}
  ]

  @chrome_candidates_macos [
    {nil, "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"},
    {nil, "/Applications/Chromium.app/Contents/MacOS/Chromium"}
  ]

  @chrome_candidates_linux [
    {nil, "/usr/bin/google-chrome"},
    {nil, "/usr/bin/google-chrome-stable"},
    {nil, "/usr/bin/chromium"},
    {nil, "/usr/bin/chromium-browser"},
    {nil, "/snap/bin/chromium"}
  ]

  @chrome_candidates_windows [
    {nil, "C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe"},
    {nil, "C:\\Program Files (x86)\\Google\\Chrome\\Application\\chrome.exe"},
    {nil, "C:\\Program Files\\Chromium\\Application\\chrome.exe"}
  ]

  # ---------------------------------------------------------------------------
  # API pública
  # ---------------------------------------------------------------------------

  def scrape(url) do
    IO.puts("  Descargando HTML estático...")

    with {:ok, html} <- fetch_page(url) do
      case extract_metadata(html) do
        {:ok, metadata} ->
          {:ok, metadata}

        {:error, reason} ->
          IO.puts("  Extracción estática incompleta (#{reason})")
          IO.puts("  Iniciando Chrome headless para contenido dinámico...")

          case find_chrome() do
            nil ->
              {:error, chrome_not_found_message()}

            chrome ->
              with {:ok, rendered_html} <- fetch_page_rendered(url, chrome),
                   {:ok, metadata} <- extract_metadata(rendered_html) do
                {:ok, metadata}
              end
          end
      end
    end
  end

  @doc """
  Extrae título, cantidad de páginas y URL base del SVG desde HTML crudo.
  Usa múltiples estrategias de extracción con fallbacks.
  """
  def extract_metadata(html) do
    with {:ok, doc} <- Floki.parse_document(html),
         {:ok, title} <- extract_title(doc),
         {:ok, total_pages} <- extract_page_count(doc, html),
         {:ok, svg_base_url} <- extract_svg_base_url(doc, html) do
      {:ok, %{title: title, total_pages: total_pages, svg_base_url: svg_base_url}}
    end
  end

  # ---------------------------------------------------------------------------
  # Descarga estática (Req)
  # ---------------------------------------------------------------------------

  defp fetch_page(url) do
    headers = [
      {"user-agent", @user_agent},
      {"accept", "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8"},
      {"accept-language", "en-US,en;q=0.9,es;q=0.8"}
    ]

    case Req.get(url, headers: headers, receive_timeout: 30_000) do
      {:ok, %Req.Response{status: 200, body: body}} when is_binary(body) ->
        {:ok, body}

      {:ok, %Req.Response{status: status}} ->
        {:error, "HTTP #{status} al acceder a #{url}"}

      {:error, exception} ->
        {:error, "Error de conexión: #{Exception.message(exception)}"}
    end
  end

  # ---------------------------------------------------------------------------
  # Descarga con Chrome headless (para contenido dinámico/JS)
  # ---------------------------------------------------------------------------

  defp fetch_page_rendered(url, chrome, timeout_ms \\ @chrome_timeout_ms) do
    secs = div(timeout_ms, 1_000)
    IO.puts("  Esperando hasta #{secs} segundos a que la página renderice...")

    tmp_dir =
      Path.join(System.tmp_dir!(), "sb_chrome_#{:erlang.unique_integer([:positive])}")

    deadline = System.monotonic_time(:millisecond) + timeout_ms

    port =
      Port.open(
        {:spawn_executable, chrome},
        [:binary, :stream, :exit_status, args: chrome_args(url, tmp_dir)]
      )

    result = collect_port_output(port, [], deadline)
    File.rm_rf(tmp_dir)
    result
  end

  # Acumula stdout del port y aplica timeout absoluto.
  # Si Chrome cierra antes del timeout lo usamos aunque no saliera limpiamente;
  # si expira el timeout cerramos el proceso y usamos lo que se haya recibido.
  defp collect_port_output(port, acc, deadline) do
    remaining = max(0, deadline - System.monotonic_time(:millisecond))

    receive do
      {^port, {:data, chunk}} ->
        collect_port_output(port, [acc | [chunk]], deadline)

      {^port, {:exit_status, _code}} ->
        html = IO.iodata_to_binary(acc)
        if byte_size(html) > 500, do: {:ok, html}, else: {:error, "Chrome no produjo HTML"}
    after
      remaining ->
        Port.close(port)
        html = IO.iodata_to_binary(acc)

        if byte_size(html) > 500 do
          {:ok, html}
        else
          {:error,
           "Timeout: la página no produjo contenido suficiente tras #{div(@chrome_timeout_ms, 1_000)} segundos"}
        end
    end
  end

  defp chrome_args(url, user_data_dir) do
    [
      # Modo headless moderno (Chrome >= 112)
      "--headless=new",
      "--disable-gpu",
      "--no-sandbox",
      "--disable-dev-shm-usage",
      "--no-first-run",
      "--disable-extensions",
      # Hace que los timers JS corran en tiempo virtual; cuando se agota el budget
      # (30 s virtuales) Chrome vuelca el DOM y sale, aunque haya conexiones abiertas.
      "--virtual-time-budget=30000",
      "--dump-dom",
      "--user-data-dir=#{user_data_dir}",
      url
    ]
  end

  defp find_chrome do
    candidates = @chrome_candidates_common ++ os_specific_chrome_candidates()

    Enum.find_value(candidates, fn
      {env_var, nil} when not is_nil(env_var) ->
        case System.get_env(env_var) do
          nil -> nil
          path -> if File.exists?(path), do: path, else: nil
        end

      {nil, path} when not is_nil(path) ->
        if Path.type(path) == :absolute do
          if File.exists?(path), do: path, else: nil
        else
          System.find_executable(path)
        end
    end)
  end

  defp os_specific_chrome_candidates do
    case :os.type() do
      {:unix, :darwin} -> @chrome_candidates_macos
      {:win32, _} -> @chrome_candidates_windows
      {:unix, _} -> @chrome_candidates_linux
    end
  end

  defp chrome_not_found_message do
    hint =
      case :os.type() do
        {:unix, :darwin} -> "Instálalo con: brew install --cask chromium"
        {:win32, _} -> "Descárgalo desde: https://www.google.com/chrome/"
        {:unix, _} -> "Instálalo con: apt install chromium-browser  (o tu gestor de paquetes)"
      end

    "No se encontró Chrome/Chromium. #{hint}"
  end

  # ---------------------------------------------------------------------------
  # Extracción de título
  # ---------------------------------------------------------------------------

  defp extract_title(doc) do
    with :error <- extract_title_h1(doc),
         :error <- extract_title_og(doc) do
      {:error, "No se pudo extraer el título del documento"}
    end
  end

  defp extract_title_h1(doc) do
    case Floki.find(doc, ~s|h1[data-testid="document-title"]|) do
      [node | _] ->
        title = node |> Floki.text() |> String.trim()
        if title != "", do: {:ok, title}, else: :error

      _ ->
        :error
    end
  end

  defp extract_title_og(doc) do
    case Floki.find(doc, ~s|meta[property="og:title"]|) do
      [{_, attrs, _} | _] ->
        case find_attr(attrs, "content") do
          nil -> :error
          "" -> :error
          val -> {:ok, String.trim(val)}
        end

      _ ->
        :error
    end
  end

  # ---------------------------------------------------------------------------
  # Extracción de cantidad de páginas
  # ---------------------------------------------------------------------------

  defp extract_page_count(doc, html) do
    with :error <- extract_page_count_testid(doc),
         :error <- extract_page_count_next_data(html),
         :error <- extract_page_count_raw(html) do
      {:error, "No se pudo extraer la cantidad de páginas"}
    end
  end

  defp extract_page_count_next_data(html) do
    with [_, json] <-
           Regex.run(
             ~r/<script id="__NEXT_DATA__" type="application\/json">(.*?)<\/script>/s,
             html
           ),
         {:ok, data} <- Jason.decode(json),
         {:ok, count} <- search_in_json(data, ~w(pageCount pages totalPages numberOfPages)) do
      {:ok, count}
    else
      _ -> :error
    end
  end

  defp extract_page_count_testid(doc) do
    case Floki.find(doc, ~s|div[data-testid="page-numbers"]|) do
      [node | _] ->
        node |> Floki.text() |> parse_page_count()

      _ ->
        :error
    end
  end

  defp extract_page_count_raw(html) do
    cond do
      # Texto renderizado: "Page 1 of 202"
      match = Regex.run(~r/Page\s+\d+\s+of\s+(\d+)/, html) ->
        {:ok, String.to_integer(Enum.at(match, 1))}

      # RSC payload de Next.js App Router (backslash-escaped): \"pageCount\":202
      match = Regex.run(~r/\\"pageCount\\":\s*(\d+)/, html) ->
        {:ok, String.to_integer(Enum.at(match, 1))}

      # JSON estándar: "pageCount":202
      match = Regex.run(~r/"pageCount"\s*:\s*(\d+)/, html) ->
        {:ok, String.to_integer(Enum.at(match, 1))}

      true ->
        :error
    end
  end

  defp parse_page_count(text) do
    case Regex.run(~r/(\d+)\s*(?:\/|of)\s*(\d+)/, text) do
      [_, _, total] -> {:ok, String.to_integer(total)}
      _ -> :error
    end
  end

  # ---------------------------------------------------------------------------
  # Extracción de URL base del SVG
  # ---------------------------------------------------------------------------

  defp extract_svg_base_url(doc, html) do
    with :error <- extract_svg_from_section(doc),
         :error <- extract_svg_from_next_data(html),
         :error <- extract_svg_from_raw(html),
         :error <- extract_svg_from_thumbnail(doc, html) do
      {:error, "No se pudo extraer el URL base del SVG"}
    end
  end

  # Deriva la URL base JPG a partir del thumbnail del documento (image.isu.pub).
  # Devuelve {:ok, "https://image.isu.pub/{key}/jpg"} para que el descargador
  # use ext="jpg" y descargue imágenes de página completa.
  defp extract_svg_from_thumbnail(doc, html) do
    candidates =
      [
        # og:image meta tag (issuu lo incluye en el SSR)
        fn ->
          case Floki.find(doc, ~s|meta[property="og:image"]|) do
            [{_, attrs, _} | _] -> find_attr(attrs, "content")
            _ -> nil
          end
        end,
        # link preload de imagen (issuu también lo incluye)
        fn ->
          case Floki.find(doc, ~s|link[as="image"]|) do
            [{_, attrs, _} | _] -> find_attr(attrs, "href")
            _ -> nil
          end
        end,
        # Regex sobre el HTML crudo para cualquier URL de image.isu.pub
        fn ->
          case Regex.run(~r{(https?://image\.isu\.pub/[^/'"\\]+)/}, html) do
            [_, _base] ->
              Enum.at(Regex.run(~r{https?://image\.isu\.pub/[^/'"\\]+/jpg/}, html) || [], 0)

            _ ->
              nil
          end
        end
      ]

    Enum.find_value(candidates, :error, fn candidate_fn ->
      case candidate_fn.() do
        nil ->
          nil

        url ->
          case Regex.run(~r{^(https?://image\.isu\.pub/[^/]+)/}, url) do
            [_, key_base] -> {:ok, "#{key_base}/jpg"}
            _ -> nil
          end
      end
    end)
  end

  defp extract_svg_from_next_data(html) do
    with [_, json] <-
           Regex.run(
             ~r/<script id="__NEXT_DATA__" type="application\/json">(.*?)<\/script>/s,
             html
           ),
         {:ok, data} <- Jason.decode(json),
         {:ok, svg_url} <-
           search_in_json_by_pattern(data, ~r{https?://[^"'\s]+/page_\d+\.svg}) do
      case Regex.run(~r{^(.+)/page_\d+\.svg$}, svg_url) do
        [_, base] -> {:ok, base}
        _ -> :error
      end
    else
      _ -> :error
    end
  end

  defp extract_svg_from_section(doc) do
    case Floki.find(doc, "section.page") do
      [{_, attrs, _} | _] ->
        case find_attr(attrs, "style") do
          nil -> :error
          style -> parse_svg_url_from_style(style)
        end

      _ ->
        :error
    end
  end

  defp extract_svg_from_raw(html) do
    case Regex.run(~r{(https?://[^"'\s]+?)/page_\d+\.svg}, html) do
      [_, base] -> {:ok, base}
      _ -> :error
    end
  end

  defp parse_svg_url_from_style(style) do
    case Regex.run(~r{url\(["']?(https?://[^"')\s]+?/page_\d+\.svg)["']?\)}, style) do
      [_, url] ->
        case Regex.run(~r{^(.+)/page_\d+\.svg$}, url) do
          [_, base] -> {:ok, base}
          _ -> :error
        end

      _ ->
        :error
    end
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  # Búsqueda recursiva de claves en JSON anidado (devuelve el primer entero positivo encontrado)
  defp search_in_json(data, keys) when is_map(data) do
    found =
      Enum.find_value(keys, fn key ->
        val = data[key]
        if is_integer(val) and val > 0, do: val, else: nil
      end)

    if found do
      {:ok, found}
    else
      data
      |> Map.values()
      |> Enum.find_value(:error, fn v ->
        case search_in_json(v, keys) do
          {:ok, n} -> {:ok, n}
          _ -> nil
        end
      end)
    end
  end

  defp search_in_json(data, keys) when is_list(data) do
    Enum.find_value(data, :error, fn item ->
      case search_in_json(item, keys) do
        {:ok, n} -> {:ok, n}
        _ -> nil
      end
    end)
  end

  defp search_in_json(_, _), do: :error

  # Búsqueda recursiva de un valor string que coincida con un patrón regex
  defp search_in_json_by_pattern(data, pattern) when is_map(data) do
    data
    |> Map.values()
    |> Enum.find_value(:error, fn v ->
      case search_in_json_by_pattern(v, pattern) do
        {:ok, s} -> {:ok, s}
        _ -> nil
      end
    end)
  end

  defp search_in_json_by_pattern(data, pattern) when is_list(data) do
    Enum.find_value(data, :error, fn item ->
      case search_in_json_by_pattern(item, pattern) do
        {:ok, s} -> {:ok, s}
        _ -> nil
      end
    end)
  end

  defp search_in_json_by_pattern(data, pattern) when is_binary(data) do
    if Regex.match?(pattern, data), do: {:ok, data}, else: :error
  end

  defp search_in_json_by_pattern(_, _), do: :error

  defp find_attr(attrs, name) do
    case List.keyfind(attrs, name, 0) do
      {_, value} -> value
      _ -> nil
    end
  end
end
