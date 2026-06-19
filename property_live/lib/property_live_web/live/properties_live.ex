defmodule PropertyLiveWeb.PropertiesLive do
  @moduledoc """
  Properties listing page at "/properties".

  Teaches:
  - handle_params/3   — reacts to URL param changes (filters live in the URL)
  - push_patch/2      — updates the URL without unmounting this LiveView
  - phx-change        — form field changes fire events in real time
  - phx-submit        — form submit fires an event
  - @live_action      — :index (from router)

  Industrial pattern: filters are stored IN THE URL, not just in assigns.
  Why? The URL is shareable, bookmarkable, and works with the browser back button.
  When user changes a filter:
    1. phx-change fires → handle_event → push_patch with new URL
    2. URL updates → handle_params fires → apply filters → re-render
  """

  use PropertyLiveWeb, :live_view

  alias PropertyLive.Properties

  # ---------------------------------------------------------------------------
  # mount/3 — minimal setup; real work happens in handle_params
  #
  # For pages with URL-driven state (filters, pagination), mount/3 should be
  # lightweight. handle_params always runs after mount, so we set up only
  # things that never change (page_title, active_tab).
  # ---------------------------------------------------------------------------
  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Properties")
      |> assign(:active_tab, :properties)
      |> assign(:view_mode, :cards)

    {:ok, socket}
  end

  # ---------------------------------------------------------------------------
  # handle_params/3
  #
  # Called:
  #   1. After mount/3 on initial page load (with URL params)
  #   2. After push_patch/2 (URL changes but LiveView stays mounted)
  #   3. After live_navigate to this same LiveView
  #
  # This is the right place to read URL params and update assigns.
  # It fires every time the URL changes — so filters in the URL
  # automatically trigger a re-render.
  #
  # params — the URL query params as a string-key map:
  #   %{"search" => "brooklyn", "type" => "apartment", "status" => ""}
  # uri    — the full current URL string
  # ---------------------------------------------------------------------------
  @impl true
  def handle_params(params, _uri, socket) do
    filters = %{
      "search" => Map.get(params, "search", ""),
      "type" => Map.get(params, "type", ""),
      "status" => Map.get(params, "status", "")
    }

    properties = Properties.list_properties(filters)

    socket =
      socket
      |> assign(:filters, filters)
      |> assign(:properties, properties)
      |> assign(:result_count, length(properties))

    {:noreply, socket}
  end

  # ---------------------------------------------------------------------------
  # handle_event — filter changes
  #
  # "filter" fires on every phx-change (keystroke in search, select change).
  # Instead of updating assigns directly, we push_patch — this puts the
  # new filters into the URL, which triggers handle_params, which updates assigns.
  #
  # Why route through the URL? So that:
  # - Browser back button restores the previous filter state
  # - User can copy the URL and share a filtered view
  # - Page refresh keeps the same filters
  #
  # push_patch — updates URL without unmounting this LiveView.
  #              Triggers handle_params. WebSocket stays alive.
  #              Use for: filters, pagination, modal open/close.
  #
  # push_navigate — unmounts current LiveView, mounts a new one.
  #                 Use for: going to a completely different page.
  # ---------------------------------------------------------------------------
  @impl true
  def handle_event("filter", %{"filters" => filter_params}, socket) do
    # Build query params from the form values, drop empty strings to keep URL clean
    query_params =
      filter_params
      |> Enum.reject(fn {_k, v} -> v == "" end)
      |> Map.new()

    {:noreply, push_patch(socket, to: ~p"/properties?#{query_params}")}
  end

  def handle_event("toggle_view", %{"mode" => mode}, socket) do
    {:noreply, assign(socket, :view_mode, String.to_existing_atom(mode))}
  end
end
