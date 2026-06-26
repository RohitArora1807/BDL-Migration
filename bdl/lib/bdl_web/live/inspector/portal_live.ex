defmodule BdlWeb.Inspector.PortalLive do
  use BdlWeb, :live_view

  alias Bdl.Properties.Property

  @impl true
  def mount(_params, _session, socket) do
    user = socket.assigns.current_user
    assigned  = load_by_inspector(user.id, :by_inspector)
    completed = load_by_inspector(user.id, :by_inspector_completed)

    {:ok,
     assign(socket,
       page_title: "Inspector Portal",
       properties: assigned,
       completed: completed
     )}
  end

  defp load_by_inspector(inspector_id, action) do
    Property
    |> Ash.Query.for_read(action, %{inspector_id: inspector_id})
    |> Ash.read(authorize?: false)
    |> case do
      {:ok, props} -> Enum.sort_by(props, & &1.preferred_inspection_date)
      _ -> []
    end
  end
end
