defmodule BdlWeb.Properties.FormLive do
  use BdlWeb, :live_view

  # Day 9: create + edit property — AshPhoenix.Form.for_create / for_update

  @impl true
  def mount(_params, _session, socket) do
    {:ok, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div>Property form — Day 9</div>
    """
  end
end
