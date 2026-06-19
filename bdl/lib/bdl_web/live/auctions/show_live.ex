defmodule BdlWeb.Auctions.ShowLive do
  use BdlWeb, :live_view

  # Day 18: live bid feed — PubSub + Ash.get for real-time price updates

  @impl true
  def mount(_params, _session, socket) do
    {:ok, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div>Auction live — Day 18</div>
    """
  end
end
