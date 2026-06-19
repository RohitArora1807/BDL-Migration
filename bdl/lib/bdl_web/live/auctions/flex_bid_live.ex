defmodule BdlWeb.Auctions.FlexBidLive do
  use BdlWeb, :live_view

  # Day 20-21: flex bid submission (buyer) + decision (seller)
  # AshPhoenix.Form for live validation

  @impl true
  def mount(_params, _session, socket) do
    {:ok, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div>Flex bid — Day 20</div>
    """
  end
end
