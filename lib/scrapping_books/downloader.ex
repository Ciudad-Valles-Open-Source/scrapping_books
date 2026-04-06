defmodule ScrappingBooks.Downloader do
  @moduledoc """
  Descarga páginas SVG en paralelo desde un URL base.
  """

  @max_concurrency 5
  @timeout 30_000

  def download_pages(base_url, start_page, end_page, opts \\ []) do
    suffix_page = Keyword.get(opts, :suffix_page, "page_")
    ext_page = Keyword.get(opts, :ext_page, "svg")

    pages = start_page..end_page

    total = end_page - start_page + 1

    results =
      pages
      |> Task.async_stream(
        fn page_num ->
          url = "#{base_url}/#{suffix_page}#{page_num}.#{ext_page}"
          IO.write("\r  Descargando página #{page_num}/#{end_page}...")
          download_page(url, page_num)
        end,
        max_concurrency: @max_concurrency,
        timeout: @timeout,
        ordered: true
      )
      |> Enum.reduce({[], []}, fn
        {:ok, {:ok, page_num, svg}}, {ok_acc, err_acc} ->
          {[{page_num, svg} | ok_acc], err_acc}

        {:ok, {:error, page_num, reason}}, {ok_acc, err_acc} ->
          {ok_acc, [{page_num, reason} | err_acc]}

        {:exit, reason}, {ok_acc, err_acc} ->
          {ok_acc, [{:unknown, reason} | err_acc]}
      end)

    {successes, errors} = results
    successes = Enum.sort_by(successes, &elem(&1, 0))

    IO.write("\r  Descarga completada: #{length(successes)}/#{total} páginas")
    IO.puts("")

    if errors != [] do
      IO.puts(:stderr, "  Advertencia: #{length(errors)} página(s) fallaron:")

      Enum.each(errors, fn {page, reason} ->
        IO.puts(:stderr, "    - Página #{page}: #{reason}")
      end)
    end

    if successes == [] do
      {:error, "No se pudo descargar ninguna página"}
    else
      {:ok, successes}
    end
  end

  defp download_page(url, page_num) do
    case Req.get(url, receive_timeout: @timeout) do
      {:ok, %Req.Response{status: 200, body: body}} ->
        {:ok, page_num, body}

      {:ok, %Req.Response{status: status}} ->
        {:error, page_num, "HTTP #{status}"}

      {:error, exception} ->
        {:error, page_num, Exception.message(exception)}
    end
  end
end
