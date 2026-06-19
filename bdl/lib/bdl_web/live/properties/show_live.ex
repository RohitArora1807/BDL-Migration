defmodule BdlWeb.Properties.ShowLive do
  use BdlWeb, :live_view

  # Day 8: full property detail — photos, specs, seller info, flex bid CTA

  @impl true
  def mount(_params, _session, socket) do
    {:ok, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div>Property detail — Day 8</div>
    """
  end
end
