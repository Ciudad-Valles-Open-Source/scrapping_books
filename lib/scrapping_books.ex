defmodule ScrappingBooks do
  @moduledoc """
  Descarga páginas SVG de un URL y las convierte en un PDF multi-página.
  """

  def output_path(output_name) do
    Path.expand("#{output_name}.pdf", File.cwd!())
  end

  def run(base_url, start_page, end_page, output_name, download_opts \\ []) do
    output_path = output_path(output_name)
    File.mkdir_p!(Path.dirname(output_path))

    {:ok, _pid} = ChromicPDF.start_link(chromic_pdf_opts())

    with {:ok, pages} <-
           ScrappingBooks.Downloader.download_pages(base_url, start_page, end_page, download_opts),
         {:ok, path} <- ScrappingBooks.Converter.to_pdf(pages, output_path) do
      {:ok, path}
    end
  end

  defp chromic_pdf_opts do
    [
      session_pool: [size: 2],
      no_sandbox: true
    ]
  end
end
