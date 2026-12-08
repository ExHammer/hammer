defmodule Hammer.MixProject do
  use Mix.Project

  @source_url "https://github.com/ExHammer/hammer"
  @version "7.6.0"

  def project do
    [
      app: :hammer,
      description: "A rate-limiter with plugable backends.",
      version: @version,
      elixir: "~> 1.14",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: aliases(),
      docs: docs(),
      package: package(),
      test_coverage: [summary: [threshold: 90]],
      dialyzer: [plt_add_apps: [:mix]],
      hex: hex()
    ]
  end

  # Supply-chain hardening: ignore Hex releases younger than 7 days when resolving deps.
  # Needs Hex >= 2.6.0. Override for urgent fixes with `HEX_COOLDOWN=0d mix deps.update <pkg>`.
  defp hex do
    [cooldown: "7d"]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  def application do
    [extra_applications: [:logger]]
  end

  def cli do
    [preferred_envs: [precommit: :test]]
  end

  # `mix precommit` runs the same checks as CI.
  defp aliases do
    [
      # Same dependency checks as the CI `audit` job.
      audit: ["deps.audit", "hex.audit"],
      precommit: [
        "deps.unlock --check-unused",
        "compile --warnings-as-errors",
        "format --check-formatted",
        "credo --strict",
        "test --warnings-as-errors --cover"
      ]
    ]
  end

  defp deps do
    [
      {:benchee, "~> 1.2", only: :bench},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:mix_audit, "~> 2.1", only: [:dev, :test], runtime: false},
      {:ex_doc, "~> 0.34", only: :dev},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:igniter, "~> 0.8", optional: true}

      # Keeping to perform benchmark test as needed at times
      # {:ex_rated, "~> 2.1", only: :bench},
      # {:plug_attack, "~> 0.4.3", only: :bench},
      # {:rate_limiter, "~> 0.4.0", only: :bench}
    ]
  end

  defp docs do
    [
      main: "readme",
      extra_section: "GUIDES",
      extras: ["CHANGELOG.md", "README.md"] ++ Path.wildcard("guides/*.md"),
      skip_undefined_reference_warnings_on: ["CHANGELOG.md"],
      source_url: @source_url,
      source_ref: "v#{@version}",
      homepage_url: @source_url,
      assets: %{"assets" => "assets"}
    ]
  end

  defp package do
    [
      name: :hammer,
      maintainers: ["Emmanuel Pinault", "June Kelly (june@junek.xyz)"],
      licenses: ["MIT"],
      links: %{
        "GitHub" => @source_url,
        "Changelog" => "#{@source_url}/blob/master/CHANGELOG.md"
      }
    ]
  end
end
