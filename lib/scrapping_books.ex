defmodule ScrappingBooks do
  @moduledoc """
  Descarga páginas SVG de un URL y las convierte en un PDF multi-página.
  """

  @default_output_dir "tmp/pdfs"

  def output_path(output_name, opts \\ []) do
    case Keyword.get(opts, :output_dir) do
      nil -> Path.expand("#{output_name}.pdf", File.cwd!())
      dir -> Path.expand("#{output_name}.pdf", Path.join(File.cwd!(), dir))
    end
  end

  def default_output_dir, do: @default_output_dir

  def run(base_url, start_page, end_page, output_name, opts \\ []) do
    download_opts = Keyword.take(opts, [:suffix_page, :ext_page])
    output_path = output_path(output_name, opts)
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
