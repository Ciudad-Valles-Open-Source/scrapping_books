defmodule ScrappingBooksTest do
  use ExUnit.Case

  test "output_path points to the project directory" do
    path = ScrappingBooks.output_path("demo")

    assert path == Path.expand("demo.pdf", File.cwd!())
    assert String.ends_with?(path, "/demo.pdf")
  end
end
