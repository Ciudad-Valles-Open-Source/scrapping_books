defmodule ScrappingBooks.CLI do
  @moduledoc """
  Entry point para el escript. Parsea argumentos del CLI y ejecuta la descarga.

  Uso:
    scrapping_books --url URL --end N [--start N] [--output NOMBRE] [--suffix PREFIJO] [--ext EXTENSIÓN]

  Opciones:
    --url     URL base del documento (sin /page_N.svg)
    --start   Página inicial (default: 1)
    --end     Página final (requerido)
    --output  Nombre del archivo PDF (default: timestamp)
    --suffix  Prefijo del nombre de página en el URL (default: "page_")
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

      is_nil(opts[:url]) ->
        {:error, "El parámetro --url es requerido"}

      is_nil(opts[:end]) ->
        {:error, "El parámetro --end es requerido"}

      true ->
        start_page = opts[:start] || 1
        end_page = opts[:end]

        if start_page > end_page do
          {:error,
           "La página inicial (#{start_page}) no puede ser mayor que la final (#{end_page})"}
        else
          suffix_page = opts[:suffix] || "page_"
          ext_page = opts[:ext] || "svg"
          base_url = normalize_url(opts[:url], suffix_page, ext_page)
          output_name = opts[:output] || generate_timestamp_name()
          download_opts = [suffix_page: suffix_page, ext_page: ext_page]

          {:ok, base_url, start_page, end_page, output_name, download_opts}
        end
    end
  end

  defp run(:help) do
    IO.puts("""
    Descarga páginas SVG y genera un PDF.

    Uso:
      scrapping_books --url URL --end N [--start N] [--output NOMBRE] [--suffix PREFIJO] [--ext EXTENSIÓN]

    Opciones:
      -u, --url      URL base del documento (sin /page_N.svg)
      -s, --start    Página inicial (default: 1)
      -e, --end      Página final (requerido)
      -o, --output   Nombre del archivo PDF sin extensión (default: timestamp)
          --suffix   Prefijo del nombre de página en el URL (default: "page_")
          --ext      Extensión del archivo de página (default: "svg")
      -h, --help     Muestra esta ayuda

    Ejemplo:
      scrapping_books --url "https://site.svg.online/160523161738-832cbe547e9a47f5da2397a84a0970d1" --end 10
      scrapping_books -u "https://site.svg.online/abc123" -s 5 -e 20 -o mi_libro
      scrapping_books -u "https://site.svg.online/abc123" -e 20 --suffix "pg" --ext "svg"
    """)
  end

  defp run({:error, message}) do
    IO.puts(:stderr, "Error: #{message}")
    IO.puts(:stderr, "Usa --help para ver las opciones disponibles.")
    System.halt(1)
  end

  defp run({:ok, base_url, start_page, end_page, output_name, download_opts}) do
    IO.puts("Iniciando descarga...")
    IO.puts("  URL base: #{base_url}")
    IO.puts("  Páginas: #{start_page} a #{end_page} (#{end_page - start_page + 1} páginas)")
    IO.puts("  Archivo: #{ScrappingBooks.output_path(output_name)}")
    IO.puts("")

    case ScrappingBooks.run(base_url, start_page, end_page, output_name, download_opts) do
      {:ok, output_path} ->
        IO.puts("\n✓ PDF generado exitosamente: #{output_path}")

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

  defp pad(n) when n < 10, do: "0#{n}"
  defp pad(n), do: "#{n}"
end
