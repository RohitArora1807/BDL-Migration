defmodule PropertyLiveWeb.CounterComponent do
  @moduledoc """
  A stateful LiveComponent — the counter with its own state and event handling.

  FUNCTION COMPONENT vs LIVE COMPONENT — the key distinction:

  Function Component (property_card.ex):
    - Just a function: takes assigns, returns HTML
    - NO state of its own
    - NO process of its own
    - Events from it are handled by the PARENT LiveView's handle_event
    - Re-renders when the parent re-renders (or when parent changes its assigns)
    - Use for: reusable UI pieces (cards, badges, tables)

  LiveComponent (this file):
    - Has its own state in socket.assigns
    - Has its OWN handle_event/3 — events go directly here, not to parent
    - Runs in the parent's process (NOT a separate process like a full LiveView)
    - Can be updated independently with send_update/2
    - Re-renders only when ITS assigns change (more efficient for complex UIs)
    - Use for: self-contained interactive widgets (counter, file upload, form step)

  LiveComponent is NOT a separate OS process — it shares the parent LiveView's
  process. The "own state" means it has its own section of the socket assigns.

  Usage in a template:
    <.live_component module={PropertyLiveWeb.CounterComponent} id="counter-1" initial={0} />

  The `id` is REQUIRED for LiveComponents — it's how LiveView tracks which
  component instance to update when state changes.
  """

  use PropertyLiveWeb, :live_component

  # ---------------------------------------------------------------------------
  # update/2
  #
  # Called when the parent mounts the component (instead of mount/3).
  # Also called when the parent calls send_update/2 to push new assigns.
  #
  # assign(socket, assigns) — merges all passed assigns into the socket.
  # We also set :count only if it hasn't been set yet (first render).
  # ---------------------------------------------------------------------------
  @impl true
  def update(assigns, socket) do
    socket =
      socket
      |> assign(assigns)
      |> assign_new(:count, fn -> Map.get(assigns, :initial, 0) end)

    # assign_new/3 — only sets the key if it's NOT already in assigns.
    # This is critical: without it, send_update from the parent would
    # reset :count every time (because :initial might differ from :count).
    # assign_new prevents clobbering state that the component already owns.

    {:ok, socket}
  end

  # ---------------------------------------------------------------------------
  # handle_event/3
  #
  # Events from THIS component's phx-click/phx-change go HERE directly.
  # The parent LiveView's handle_event is NOT called.
  # This is the key benefit of LiveComponent: self-contained event handling.
  # ---------------------------------------------------------------------------
  @impl true
  def handle_event("increment", _params, socket) do
    {:noreply, update(socket, :count, &(&1 + 1))}
  end

  def handle_event("decrement", _params, socket) do
    {:noreply, update(socket, :count, &max(&1 - 1, 0))}
  end

  def handle_event("reset", _params, socket) do
    {:noreply, assign(socket, :count, 0)}
  end

  # ---------------------------------------------------------------------------
  # render/1
  #
  # LiveComponents must define render/1 inline (no co-located .html.heex file).
  # @myself — a special assign that holds this component's unique DOM id.
  # phx-target={@myself} — routes events to THIS component's handle_event,
  #                         not the parent LiveView's handle_event.
  #
  # Without phx-target={@myself}, phx-click would bubble up to the parent.
  # ---------------------------------------------------------------------------
  @impl true
  def render(assigns) do
    ~H"""
    <div class="card bg-base-100 border border-base-300 shadow-sm">
      <div class="card-body">
        <h3 class="card-title text-base">
          <.icon name="hero-cursor-arrow-rays" class="size-5" />
          {@label}
          <span class="badge badge-ghost badge-sm font-normal">LiveComponent</span>
        </h3>

        <p class="text-xs text-base-content/50 mb-3">
          This counter has its OWN handle_event. Events go directly to the component,
          not to DashboardLive. The parent doesn't know the count changed.
        </p>

        <div class="flex items-center gap-4">
          <%!--
            phx-target={@myself} — THIS is what makes events go to the LiveComponent.
            Without it, phx-click="decrement" would call DashboardLive.handle_event,
            which has no "decrement" clause and would raise an error.
          --%>
          <button
            phx-click="decrement"
            phx-target={@myself}
            class="btn btn-outline btn-square btn-sm"
            disabled={@count == 0}
          >
            <.icon name="hero-minus" class="size-3" />
          </button>

          <span class="text-3xl font-bold w-12 text-center tabular-nums">{@count}</span>

          <button
            phx-click="increment"
            phx-target={@myself}
            class="btn btn-outline btn-square btn-sm"
          >
            <.icon name="hero-plus" class="size-3" />
          </button>

          <button
            phx-click="reset"
            phx-target={@myself}
            class="btn btn-ghost btn-xs ml-2"
          >
            Reset
          </button>
        </div>
      </div>
    </div>
    """
  end
end
