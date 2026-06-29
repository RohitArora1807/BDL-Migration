defmodule BdlWeb.Inspector.PortalLive do
  use BdlWeb, :live_view

  alias Bdl.Properties.Property

  @impl true
  def mount(_params, _session, socket) do
    user      = socket.assigns.current_user
    assigned  = load_by_inspector(user.id, :by_inspector)
    completed = load_by_inspector(user.id, :by_inspector_completed)
    today     = Date.utc_today()

    stats = %{
      overdue:       Enum.count(assigned, &overdue?(&1, today)),
      due_today:     Enum.count(assigned, &due_today?(&1, today)),
      due_this_week: Enum.count(assigned, &due_this_week?(&1, today)),
      assigned:      length(assigned),
      completed:     length(completed)
    }

    {:ok,
     assign(socket,
       page_title: "Inspector Portal",
       properties: assigned,
       completed:  completed,
       stats:      stats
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

  defp overdue?(p, today),
    do: p.preferred_inspection_date != nil and
        Date.diff(p.preferred_inspection_date, today) < 0

  defp due_today?(p, today),
    do: p.preferred_inspection_date != nil and
        Date.diff(p.preferred_inspection_date, today) == 0

  defp due_this_week?(p, today),
    do: p.preferred_inspection_date != nil and
        Date.diff(p.preferred_inspection_date, today) in 1..7
end
