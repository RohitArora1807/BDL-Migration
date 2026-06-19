defmodule BdlWeb.Admin.SellersLive do
  use BdlWeb, :live_view

  # Day 11: seller list — verify accounts, view their listings

  @impl true
  def mount(_params, _session, socket) do
    {:ok, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div>Admin sellers — Day 11</div>
    """
  end
end
