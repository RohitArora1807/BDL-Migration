defmodule PropertyLiveWeb.PropertyDetailLive do
  @moduledoc """
  Property detail page at "/properties/:id".

  Teaches:
  - handle_params/3   — reads :id from URL, loads the property
  - Error handling     — redirect when property not found
  - Navigation types   — navigate back vs patch vs regular link

  Notice: mount/3 does almost nothing here. handle_params does the real work.
  This is the correct pattern for detail pages — the ID comes from the URL,
  so it must be read in handle_params, not mount.

  Why not read params in mount/3?
    mount/3 receives params too, but on live_patch (URL change without remount),
    mount/3 does NOT re-run — only handle_params does. If you put param-reading
    logic in mount, it breaks when the user navigates from /properties/1 to
    /properties/2 via live navigation. handle_params always fires on URL changes.
  """

  use PropertyLiveWeb, :live_view

  alias PropertyLive.Properties

  @impl true
  def mount(_params, _session, socket) do
    # Set up what we know without the URL params.
    # active_tab = :properties so the nav highlights "Properties" while on detail.
    socket =
      socket
      |> assign(:active_tab, :properties)
      |> assign(:property, nil)

    {:ok, socket}
  end

  # ---------------------------------------------------------------------------
  # handle_params/3 — this is where the real page setup happens.
  #
  # Runs after mount, and again on every URL change (push_patch, live_navigate).
  # params["id"] matches the ":id" segment in the router: live "/properties/:id"
  # ---------------------------------------------------------------------------
  @impl true
  def handle_params(%{"id" => id}, _uri, socket) do
    case load_property(id) do
      {:ok, property} ->
        socket =
          socket
          |> assign(:page_title, property.title)
          |> assign(:property, property)

        {:noreply, socket}

      {:error, :not_found} ->
        # Redirect to the list page if the property doesn't exist.
        # put_flash adds a flash message visible on the next page.
        socket =
          socket
          |> put_flash(:error, "Property not found.")
          |> push_navigate(to: ~p"/properties")

        {:noreply, socket}
    end
  end

  # ---------------------------------------------------------------------------
  # Private helpers
  # ---------------------------------------------------------------------------

  defp load_property(id) do
    # Wrap the context call in a rescue so we can return a tagged tuple
    # instead of letting an exception bubble up to the user.
    property = Properties.get_property!(id)
    {:ok, property}
  rescue
    ArgumentError -> {:error, :not_found}
  end
end
