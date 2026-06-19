defmodule BcryptElixir.MixProject do
  use Mix.Project

  def project do
    [
      app: :bcrypt_elixir,
      version: "3.3.2",
      elixir: "~> 1.7"
    ]
  end

  def application, do: [extra_applications: []]
end
