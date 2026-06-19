defmodule BdlWeb.Inspector.PortalLive do
  use BdlWeb, :live_view

  # Day 12: inspector portal — assigned properties, submit inspection reports

  @impl true
  def mount(_params, _session, socket) do
    {:ok, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div>Inspector portal — Day 12</div>
    """
  end
end
