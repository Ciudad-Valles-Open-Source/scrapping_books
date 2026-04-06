defmodule ScrappingBooks.CLI do
  @moduledoc """
  Entry point para el escript. Parsea argumentos del CLI y ejecuta la descarga.

  Modos:
    scrapping_books --scrape URL              Scraping automático desde issuu
    scrapping_books --url URL --end N         Descarga manual con URL del SVG

  Opciones:
    --scrape  URL de issuu para scraping automático
    --url     URL base del SVG (sin /page_N.svg)
    --start   Página inicial (default: 1)
    --end     Página final (requerido en modo manual)
    --output  Nombre del archivo PDF (default: título/timestamp)
    --suffix  Prefijo del nombre de página (default: "page_")
    --ext     Extensión del archivo de página (default: "svg")
  """

  def main(args) do
    args
    |> parse_args()
    |> run()
  end

  defp parse_args(args) do
    {opts, _rest, invalid} =
      OptionParser.parse(args,
        strict: [
          url: :string,
          scrape: :string,
          start: :integer,
          end: :integer,
          output: :string,
          suffix: :string,
          ext: :string,
          help: :boolean
        ],
        aliases: [
          u: :url,
          s: :start,
          e: :end,
          o: :output,
          h: :help
        ]
      )

    cond do
      opts[:help] ->
        :help

      invalid != [] ->
        {:error, "Opciones inválidas: #{inspect(invalid)}"}

      opts[:scrape] != nil && opts[:url] != nil ->
        {:error, "--scrape y --url son mutuamente excluyentes"}

      opts[:scrape] != nil ->
        parse_scrape_args(opts)

      opts[:url] != nil ->
        parse_manual_args(opts)

      true ->
        {:error, "Se requiere --scrape o --url"}
    end
  end

  defp parse_scrape_args(opts) do
    {:scrape,
     %{
       url: opts[:scrape],
       start_page: opts[:start],
       end_page: opts[:end],
       custom_output: opts[:output],
       download_opts: build_download_opts(opts)
     }}
  end

  defp parse_manual_args(opts) do
    if is_nil(opts[:end]) do
      {:error, "El parámetro --end es requerido en modo manual"}
    else
      start_page = opts[:start] || 1
      end_page = opts[:end]

      if start_page > end_page do
        {:error,
         "La página inicial (#{start_page}) no puede ser mayor que la final (#{end_page})"}
      else
        suffix_page = opts[:suffix] || "page_"
        ext_page = opts[:ext] || "svg"
        base_url = normalize_url(opts[:url], suffix_page, ext_page)

        {:manual,
         %{
           base_url: base_url,
           start_page: start_page,
           end_page: end_page,
           custom_output: opts[:output],
           download_opts: build_download_opts(opts)
         }}
      end
    end
  end

  defp build_download_opts(opts) do
    [suffix_page: opts[:suffix] || "page_", ext_page: opts[:ext] || "svg"]
  end

  defp run(:help) do
    IO.puts("""
    Descarga páginas SVG y genera un PDF.

    Modos:
      scrapping_books --scrape URL              Scraping automático desde issuu
      scrapping_books --url URL --end N         Descarga manual con URL del SVG

    Opciones:
          --scrape   URL de issuu para scraping automático (extrae título, páginas y URL del SVG)
      -u, --url      URL base del SVG (sin /page_N.svg)
      -s, --start    Página inicial (default: 1)
      -e, --end      Página final (requerido en modo manual, opcional con --scrape)
      -o, --output   Nombre del archivo PDF sin extensión (default: título o timestamp)
          --suffix   Prefijo del nombre de página en el URL (default: "page_")
          --ext      Extensión del archivo de página (default: "svg")
      -h, --help     Muestra esta ayuda

    Ejemplos:
      # Scraping automático desde issuu
      scrapping_books --scrape "https://book.site/user/docs/mi-documento"

      # Descarga manual
      scrapping_books --url "https://svg.book.site/abc123" --end 10
      scrapping_books -u "https://svg.book.site/abc123" -s 5 -e 20 -o mi_libro
      scrapping_books -u "https://svg.book.site/abc123" -e 20 --suffix "pg" --ext "svg"

    Nota: Si no se especifica --output, el PDF se guarda en tmp/pdfs/ del proyecto.
    """)
  end

  defp run({:error, message}) do
    IO.puts(:stderr, "Error: #{message}")
    IO.puts(:stderr, "Usa --help para ver las opciones disponibles.")
    System.halt(1)
  end

  defp run({:scrape, opts}) do
    IO.puts("Scraping #{opts.url}...")
    IO.puts("")

    case ScrappingBooks.Scraper.scrape(opts.url) do
      {:ok, metadata} ->
        IO.puts("  Título:   #{metadata.title}")
        IO.puts("  Páginas:  #{metadata.total_pages}")
        IO.puts("  SVG base: #{metadata.svg_base_url}")
        IO.puts("")

        start_page = opts.start_page || 1
        end_page = opts.end_page || metadata.total_pages
        output_name = opts.custom_output || sanitize_filename(metadata.title)
        output_dir = if opts.custom_output, do: nil, else: ScrappingBooks.default_output_dir()

        # Si el usuario no especificó --ext, infiere la extensión del base URL
        # (p.ej.: ".../jpg" → "jpg", cualquier otra cosa → mantiene "svg")
        inferred_ext =
          cond do
            String.ends_with?(metadata.svg_base_url, "/jpg") -> "jpg"
            String.ends_with?(metadata.svg_base_url, "/png") -> "png"
            true -> Keyword.get(opts.download_opts, :ext_page, "svg")
          end

        download_opts = Keyword.put(opts.download_opts, :ext_page, inferred_ext)

        run_download(
          metadata.svg_base_url,
          start_page,
          end_page,
          output_name,
          output_dir,
          download_opts
        )

      {:error, reason} ->
        IO.puts(:stderr, "\n✗ Error en scraping: #{reason}")
        System.halt(1)
    end
  end

  defp run({:manual, opts}) do
    output_name = opts.custom_output || generate_timestamp_name()
    output_dir = if opts.custom_output, do: nil, else: ScrappingBooks.default_output_dir()

    run_download(
      opts.base_url,
      opts.start_page,
      opts.end_page,
      output_name,
      output_dir,
      opts.download_opts
    )
  end

  defp run_download(base_url, start_page, end_page, output_name, output_dir, download_opts) do
    run_opts = download_opts ++ if(output_dir, do: [output_dir: output_dir], else: [])
    output_path = ScrappingBooks.output_path(output_name, run_opts)

    IO.puts("Iniciando descarga...")
    IO.puts("  URL base: #{base_url}")
    IO.puts("  Páginas:  #{start_page} a #{end_page} (#{end_page - start_page + 1} páginas)")
    IO.puts("  Archivo:  #{output_path}")
    IO.puts("")

    case ScrappingBooks.run(base_url, start_page, end_page, output_name, run_opts) do
      {:ok, path} ->
        IO.puts("\n✓ PDF generado exitosamente: #{path}")

      {:error, reason} ->
        IO.puts(:stderr, "\n✗ Error: #{reason}")
        System.halt(1)
    end
  end

  defp normalize_url(url, suffix_page, ext_page) do
    escaped_suffix = Regex.escape(suffix_page)
    escaped_ext = Regex.escape(ext_page)
    pattern = Regex.compile!("/#{escaped_suffix}\\d+\\.#{escaped_ext}$")

    url
    |> String.trim_trailing("/")
    |> String.replace(pattern, "")
  end

  defp generate_timestamp_name do
    {{y, mo, d}, {h, mi, s}} = :calendar.local_time()
    "book_#{y}#{pad(mo)}#{pad(d)}_#{pad(h)}#{pad(mi)}#{pad(s)}"
  end

  @doc false
  def sanitize_filename(name) do
    name
    |> String.replace(~r/[^\p{L}\p{N}\s\-]/u, "")
    |> String.replace(~r/\s+/, "_")
    |> String.trim("_")
    |> String.slice(0, 100)
    |> then(fn
      "" -> "document"
      s -> s
    end)
  end

  defp pad(n) when n < 10, do: "0#{n}"
  defp pad(n), do: "#{n}"
end
