defmodule ScrappingBooks.MixProject do
  use Mix.Project

  def project do
    [
      app: :scrapping_books,
      version: "0.1.1",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      escript: [main_module: ScrappingBooks.CLI]
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger, :inets, :ssl]
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      {:req, "~> 0.5"},
      {:chromic_pdf, "~> 1.17"},
      {:floki, "~> 0.37"},
      {:jason, "~> 1.4"}
    ]
  end
end
