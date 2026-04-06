defmodule ScrappingBooks.Converter do
  @moduledoc """
  Convierte una lista de contenidos SVG a un PDF multi-página usando ChromicPDF.
  Embebe todos los SVGs en un solo HTML con saltos de página CSS para evitar
  la dependencia de Ghostscript.
  """

  def to_pdf(svg_contents, output_path) do
    total = length(svg_contents)
    IO.puts("  Convirtiendo #{total} página(s) a PDF...")

    html = build_html(svg_contents)

    pdf_options = [
      output: output_path,
      print_to_pdf: %{
        preferCSSPageSize: true,
        marginTop: 0,
        marginBottom: 0,
        marginLeft: 0,
        marginRight: 0
      }
    ]

    case ChromicPDF.print_to_pdf({:html, html}, pdf_options) do
      :ok ->
        {:ok, output_path}

      {:ok, _blob} ->
        {:ok, output_path}

      {:error, reason} ->
        {:error, "Error al generar PDF: #{inspect(reason)}"}
    end
  end

  defp build_html(svg_contents) do
    pages_html =
      svg_contents
      |> Enum.with_index()
      |> Enum.map_join("\n", fn {{_page_num, content}, index} ->
        last? = index == length(svg_contents) - 1
        break = if last?, do: "", else: "page-break-after: always;"

        """
        <div class="page" style="#{break}">
        #{embed_page_content(content)}
        </div>
        """
      end)

    """
    <!DOCTYPE html>
    <html>
    <head>
      <meta charset="utf-8">
      <style>
        @page { margin: 0; size: auto; }
        * { margin: 0; padding: 0; box-sizing: border-box; }
        html, body {
          width: 100%;
          height: 100%;
        }
        .page {
          width: 100vw;
          height: 100vh;
          overflow: hidden;
          display: flex;
          justify-content: center;
          align-items: center;
        }
        .page svg {
          width: 100%;
          height: 100%;
          display: block;
        }
        .page img {
          width: 100%;
          height: 100%;
          object-fit: contain;
          display: block;
        }
      </style>
    </head>
    <body>
    #{pages_html}
    </body>
    </html>
    """
  end

  # Decide cómo embeber el contenido de la página:
  # - SVG (empieza con "<"): se inserta inline como texto XML.
  # - Binario (JPG, PNG, etc.): se convierte a data URI base64.
  defp embed_page_content(<<"<", _::binary>> = svg), do: svg

  defp embed_page_content(binary) do
    b64 = Base.encode64(binary)
    ~s|<img src="data:image/jpeg;base64,#{b64}">|
  end
end
