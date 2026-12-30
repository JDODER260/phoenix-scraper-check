defmodule PhoenixScraperCheck.MixProject do
  use Mix.Project

  @version "0.1.0"
  @source "https://github.com/JDODER260/phoenix-scraper-check"

  def project do
    [
      app: :phoenix_scraper_check,
      version: @version,
      elixir: "~> 1.18",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      name: "phoenix_scraper_check",
      description: "An \"Are you human?\" page for the visitors of your Phoenix site who look like scrapers and AI crawlers, and only for them.",
      package: [
        licenses: ["MIT"],
        links: %{"GitHub" => @source, "The rules" => "https://jdoder260.github.io/django-scraper-check/"},
        files: ~w(lib mix.exs README.md CHANGELOG.md LICENSE DISCLAIMER.md)
      ],
      source_url: @source,
      docs: [main: "readme", extras: ["README.md", "CHANGELOG.md", "DISCLAIMER.md"], source_ref: "v#{@version}"]
    ]
  end

  def application, do: [extra_applications: [:logger]]

  defp deps do
    [
      core(System.get_env("SCRAPER_CHECK_PATH")),
      {:phoenix, System.get_env("PHOENIX", "~> 1.7")},
      {:phoenix_html, "~> 4.0"},
      {:jason, "~> 1.4", only: :test},
      {:phoenix_live_view, "~> 1.0", only: :test},
      {:ex_doc, "~> 0.38", only: :dev, runtime: false}
    ]
  end

  # For working on both at once: the folder of the core.
  defp core(nil), do: {:scraper_check, "~> 0.1.0"}
  defp core(path), do: {:scraper_check, "~> 0.1.0", path: path}
end
