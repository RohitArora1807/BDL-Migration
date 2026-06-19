defmodule PropertyLiveWeb.DashboardLive do
  @moduledoc """
  Dashboard page — the first LiveView a user sees at "/".

  Teaches:
  - mount/3          — sets up initial assigns (runs twice: HTTP then WebSocket)
  - handle_event/3   — reacts to phx-click and phx-change from the browser
  - assign/2         — stores state in the socket
  - update/3         — updates a single assign with a function
  - @live_action     — the action atom from the router (:index here)
  - active_tab       — set here so the layout can highlight the nav link
  """

  use PropertyLiveWeb, :live_view

  alias PropertyLive.Properties

  # ---------------------------------------------------------------------------
  # mount/3
  #
  # Called when the page first loads. Runs TWICE per navigation:
  #   1. During the initial HTTP request — renders the full HTML (fast first paint)
  #   2. When the WebSocket connects — re-runs to set up live state
  #
  # params   — URL query params (empty map here since "/" has none)
  # session  — cookie session data (used for auth; ignored here)
  # socket   — the LiveView socket (holds assigns, transport info, etc.)
  #
  # Returns {:ok, socket} or {:ok, socket, options}
  # Options: layout: false, temporary_assigns: [...], etc.
  # ---------------------------------------------------------------------------
  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Dashboard")
      |> assign(:active_tab, :dashboard)
      |> assign(:counter, 0)
      |> assign(:stats, Properties.stats())
      |> assign(:featured_properties, Properties.featured_properties())

    {:ok, socket}
  end

  # ---------------------------------------------------------------------------
  # handle_event/3
  #
  # Called when the browser fires a phx-click, phx-change, or phx-submit.
  # Three arguments:
  #   event_name — string matching the phx-click="..." value
  #   params     — map of data sent with the event (form values, phx-value-* etc.)
  #   socket     — current socket with current assigns
  #
  # Returns {:noreply, socket} — the updated socket triggers a diff + patch.
  #
  # Pattern-match on event_name to handle multiple events cleanly.
  # Each clause is its own function head — Elixir picks the right one at runtime.
  # ---------------------------------------------------------------------------

  @impl true
  def handle_event("increment", _params, socket) do
    # update/3: takes socket, key, and a function applied to the current value.
    # Equivalent to: assign(socket, :counter, socket.assigns.counter + 1)
    # But cleaner — reads the current value and transforms it atomically.
    {:noreply, update(socket, :counter, &(&1 + 1))}
  end

  def handle_event("decrement", _params, socket) do
    # max/2 prevents going below 0
    {:noreply, update(socket, :counter, &max(&1 - 1, 0))}
  end

  def handle_event("reset_counter", _params, socket) do
    {:noreply, assign(socket, :counter, 0)}
  end
end
