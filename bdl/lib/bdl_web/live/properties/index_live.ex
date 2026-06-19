defmodule BdlWeb.Properties.IndexLive do
  use BdlWeb, :live_view

  # Day 7: property search + filter
  # Ash.Query.filter → Ash.read! with search/status params

  @impl true
  def mount(_params, _session, socket) do
    {:ok, assign(socket, :properties, [])}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div>Properties — Day 7</div>
    """
  end
end
