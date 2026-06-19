defmodule Bdl.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    :ets.new(:password_reset_tokens, [:named_table, :public, :set])
    :ets.new(:pending_registrations, [:named_table, :public, :set])

    children = [
      BdlWeb.Telemetry,
      Bdl.Repo,
      {DNSCluster, query: Application.get_env(:bdl, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: Bdl.PubSub},
      {Finch, name: Swoosh.Finch},
      {Oban, Application.fetch_env!(:bdl, Oban)},
      BdlWeb.Endpoint
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: Bdl.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    BdlWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
