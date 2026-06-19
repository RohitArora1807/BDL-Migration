defmodule BdlWeb.Admin.PropertiesLive do
  use BdlWeb, :live_view

  # Day 11: admin property list — status controls, assign inspector

  @impl true
  def mount(_params, _session, socket) do
    {:ok, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div>Admin properties — Day 11</div>
    """
  end
end
