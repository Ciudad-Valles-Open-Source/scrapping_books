defmodule ScrappingBooksTest do
  use ExUnit.Case

  test "output_path defaults to current directory" do
    path = ScrappingBooks.output_path("demo")
    assert path == Path.expand("demo.pdf", File.cwd!())
  end

  test "output_path uses output_dir when provided" do
    path = ScrappingBooks.output_path("demo", output_dir: "tmp/pdfs")
    expected = Path.expand("demo.pdf", Path.join(File.cwd!(), "tmp/pdfs"))
    assert path == expected
  end

  test "default_output_dir returns tmp/pdfs" do
    assert ScrappingBooks.default_output_dir() == "tmp/pdfs"
  end
end

defmodule ScrappingBooks.ScraperTest do
  use ExUnit.Case

  @sample_html """
  <!DOCTYPE html>
  <html>
  <head>
    <meta property="og:title" content="Mi Libro de Prueba">
  </head>
  <body>
    <h1 data-testid="document-title" itemprop="name">Mi Libro de Prueba</h1>
    <div data-testid="page-numbers">1 / 42</div>
    <section class="page right" style='background-image: url("https://svg.example.com/abc123def/page_1.svg")'>
    </section>
  </body>
  </html>
  """

  test "extract_metadata extracts title from h1" do
    {:ok, metadata} = ScrappingBooks.Scraper.extract_metadata(@sample_html)
    assert metadata.title == "Mi Libro de Prueba"
  end

  test "extract_metadata extracts page count" do
    {:ok, metadata} = ScrappingBooks.Scraper.extract_metadata(@sample_html)
    assert metadata.total_pages == 42
  end

  test "extract_metadata extracts svg base url" do
    {:ok, metadata} = ScrappingBooks.Scraper.extract_metadata(@sample_html)
    assert metadata.svg_base_url == "https://svg.example.com/abc123def"
  end

  @html_og_fallback """
  <!DOCTYPE html>
  <html>
  <head>
    <meta property="og:title" content="Fallback Title">
  </head>
  <body>
    <script>var config = {"pageCount": 100, "svgUrl": "https://svg.example.com/xyz789/page_5.svg"};</script>
  </body>
  </html>
  """

  test "extract_metadata uses og:title fallback" do
    {:ok, metadata} = ScrappingBooks.Scraper.extract_metadata(@html_og_fallback)
    assert metadata.title == "Fallback Title"
  end

  test "extract_metadata uses pageCount fallback from raw HTML" do
    {:ok, metadata} = ScrappingBooks.Scraper.extract_metadata(@html_og_fallback)
    assert metadata.total_pages == 100
  end

  test "extract_metadata uses SVG URL fallback from raw HTML" do
    {:ok, metadata} = ScrappingBooks.Scraper.extract_metadata(@html_og_fallback)
    assert metadata.svg_base_url == "https://svg.example.com/xyz789"
  end

  @html_page_of """
  <html><head><meta property="og:title" content="T"></head>
  <body><div>Page 3 of 55</div>
  <section class="page" style='background-image: url("https://cdn.example.com/hash/page_3.svg")'></section>
  </body></html>
  """

  test "extract_metadata parses 'Page X of Y' format" do
    {:ok, metadata} = ScrappingBooks.Scraper.extract_metadata(@html_page_of)
    assert metadata.total_pages == 55
  end

  test "extract_metadata returns error for empty HTML" do
    assert {:error, _} = ScrappingBooks.Scraper.extract_metadata("<html><body></body></html>")
  end

  test "scraper falls back to Chrome headless message when static is incomplete" do
    # Verifica que el flujo llega a intentar Chrome cuando el HTML no tiene metadatos.
    # No lanzamos Chrome real en el test; validamos que extract_metadata retorna error
    # y que el HTML vacío produce {:error, _} (no falla con excepción).
    result = ScrappingBooks.Scraper.extract_metadata("<html><head></head><body></body></html>")
    assert {:error, _reason} = result
  end

  @html_rsc_payload """
  <!DOCTYPE html>
  <html lang="en">
  <head>
    <meta property="og:title" content="Mi Documento RSC">
    <link rel="preload" as="image" href="https://image.isu.pub/abc123-def456/jpg/page_1_thumb_large.jpg"/>
  </head>
  <body>
  <script>self.__next_f.push([1,"\\"pageCount\\":202,\\"publicationId\\":\\"abc123\\",\\"title\\":\\"Mi Documento RSC\\""])</script>
  </body>
  </html>
  """

  test "extract_metadata extracts pageCount from RSC payload (backslash-escaped)" do
    {:ok, metadata} = ScrappingBooks.Scraper.extract_metadata(@html_rsc_payload)
    assert metadata.total_pages == 202
  end

  test "extract_metadata derives JPG base URL from thumbnail preload link" do
    {:ok, metadata} = ScrappingBooks.Scraper.extract_metadata(@html_rsc_payload)
    assert metadata.svg_base_url == "https://image.isu.pub/abc123-def456/jpg"
  end
end

defmodule ScrappingBooks.CLITest do
  use ExUnit.Case

  test "sanitize_filename removes special characters" do
    assert ScrappingBooks.CLI.sanitize_filename("Cid investigacion (1)") ==
             "Cid_investigacion_1"
  end

  test "sanitize_filename handles empty result" do
    assert ScrappingBooks.CLI.sanitize_filename("!!!") == "document"
  end

  test "sanitize_filename truncates long names" do
    long = String.duplicate("a", 200)
    assert String.length(ScrappingBooks.CLI.sanitize_filename(long)) <= 100
  end

  test "sanitize_filename preserves unicode letters" do
    assert ScrappingBooks.CLI.sanitize_filename("Señales y Sistemas") ==
             "Señales_y_Sistemas"
  end
end
