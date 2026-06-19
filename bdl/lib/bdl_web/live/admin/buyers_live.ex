defmodule BdlWeb.Admin.BuyersLive do
  use BdlWeb, :live_view

  # Day 14: buyer activity log — full history per buyer

  @impl true
  def mount(_params, _session, socket) do
    {:ok, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div>Admin buyers — Day 14</div>
    """
  end
end
