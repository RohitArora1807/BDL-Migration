defmodule PropertyLiveWeb.Layouts do
  @moduledoc """
  This module holds layouts and related functionality
  used by your application.
  """
  use PropertyLiveWeb, :html

  # Embed all files in layouts/* within this module.
  # The default root.html.heex file contains the HTML
  # skeleton of your application, namely HTML headers
  # and other static content.
  embed_templates "layouts/*"

  @doc """
  Renders your app layout.

  This function is typically invoked from every template,
  and it often contains your application menu, sidebar,
  or similar.

  ## Examples

      <Layouts.app flash={@flash}>
        <h1>Content</h1>
      </Layouts.app>

  """
  attr :flash, :map, required: true, doc: "the map of flash messages"

  attr :current_scope, :map,
    default: nil,
    doc: "the current [scope](https://hexdocs.pm/phoenix/scopes.html)"

  # active_tab is set by each LiveView in mount/3:
  #   assign(socket, :active_tab, :dashboard)
  # The layout reads it to highlight the current nav link.
  # This is how LiveView assigns flow up into the layout — the layout
  # receives ALL socket assigns, not just its own declared attrs.
  attr :active_tab, :atom, default: nil

  slot :inner_block, required: true

  def app(assigns) do
    ~H"""
    <header class="navbar bg-base-100 border-b border-base-300 px-4 sm:px-6 lg:px-8">
      <%!-- Brand --%>
      <div class="flex-1">
        <.link navigate={~p"/"} class="flex items-center gap-2 text-primary font-bold text-lg">
          <.icon name="hero-home-modern" class="size-6" />
          Properties Manager
        </.link>
      </div>

      <%!-- Nav links --%>
      <%!--
        We use <.link navigate={...}> instead of <a href="...">.

        navigate={~p"/"}  — LiveView navigation. Stays on same WebSocket,
                             swaps the LiveView, no full page reload.
                             Works only within the same live_session.

        href={~p"/"}      — Regular HTTP navigation. Full page reload.
                             Use when leaving a live_session or going
                             to a non-LiveView route.

        patch={~p"/"}     — Updates URL + calls handle_params WITHOUT
                             unmounting the current LiveView. Used for
                             filter changes, pagination, modal open/close.
      --%>
      <nav class="flex-none">
        <ul class="flex items-center gap-1">
          <li>
            <.link
              navigate={~p"/"}
              class={[
                "btn btn-ghost btn-sm",
                @active_tab == :dashboard && "btn-active"
              ]}
            >
              <.icon name="hero-squares-2x2-micro" class="size-4" />
              Dashboard
            </.link>
          </li>
          <li>
            <.link
              navigate={~p"/properties"}
              class={[
                "btn btn-ghost btn-sm",
                @active_tab == :properties && "btn-active"
              ]}
            >
              <.icon name="hero-building-office-2-micro" class="size-4" />
              Properties
            </.link>
          </li>
          <li class="ml-2">
            <.theme_toggle />
          </li>
        </ul>
      </nav>
    </header>

    <main class="px-4 py-8 sm:px-6 lg:px-8">
      <div class="mx-auto max-w-6xl">
        {render_slot(@inner_block)}
      </div>
    </main>

    <.flash_group flash={@flash} />
    """
  end

  @doc """
  Shows the flash group with standard titles and content.

  ## Examples

      <.flash_group flash={@flash} />
  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :id, :string, default: "flash-group", doc: "the optional id of flash container"

  def flash_group(assigns) do
    ~H"""
    <div id={@id} aria-live="polite">
      <.flash kind={:info} flash={@flash} />
      <.flash kind={:error} flash={@flash} />

      <.flash
        id="client-error"
        kind={:error}
        title={gettext("We can't find the internet")}
        phx-disconnected={show(".phx-client-error #client-error") |> JS.remove_attribute("hidden")}
        phx-connected={hide("#client-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>

      <.flash
        id="server-error"
        kind={:error}
        title={gettext("Something went wrong!")}
        phx-disconnected={show(".phx-server-error #server-error") |> JS.remove_attribute("hidden")}
        phx-connected={hide("#server-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>
    </div>
    """
  end

  @doc """
  Provides dark vs light theme toggle based on themes defined in app.css.

  See <head> in root.html.heex which applies the theme before page load.
  """
  def theme_toggle(assigns) do
    ~H"""
    <div class="card relative flex flex-row items-center border-2 border-base-300 bg-base-300 rounded-full">
      <div class="absolute w-1/3 h-full rounded-full border-1 border-base-200 bg-base-100 brightness-200 left-0 [[data-theme=light]_&]:left-1/3 [[data-theme=dark]_&]:left-2/3 transition-[left]" />

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="system"
      >
        <.icon name="hero-computer-desktop-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="light"
      >
        <.icon name="hero-sun-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="dark"
      >
        <.icon name="hero-moon-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>
    </div>
    """
  end
end
