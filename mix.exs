defmodule Matrex.MixProject do
  use Mix.Project

  def project do
    [
      app: :matrex,
      version: "0.1.0",
      elixir: "~> 1.20",
      start_permanent: Mix.env() == :prod,
      deps: deps()
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger],
      mod: {Matrex.Application, []}
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      {:jcs, "~> 0.2.0"},
      {:req, "~> 0.6.1"},
      {:rustler, "~> 0.38.0"},
      {:x509, "~> 0.9.2"},
      {:ed25519, "~> 1.5"},
      {:ecto_sqlite3, "~> 0.17"}
    ]
  end
end
