defmodule BdlWeb.Admin.PropertiesLive do
  use BdlWeb, :live_view

  alias Bdl.Properties.Property

  @tabs [
    {"pending_review",       "Pending Review"},
    {"inspection_scheduled", "Scheduled"},
    {"inspection_completed", "Report Ready"},
    {"active",               "Active"},
    {"rejected",             "Rejected"}
  ]

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     assign(socket,
       page_title: "Properties — Admin",
       tab: "pending_review",
       properties: load_tab("pending_review")
     )}
  end

  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, tab: tab, properties: load_tab(tab))}
  end

  # ── Helpers ──────────────────────────────────────────────────────────────────

  @named_actions ~w(pending_review inspection_scheduled inspection_completed)

  defp load_tab(status) do
    if status in @named_actions do
      action = String.to_existing_atom(status)
      Property
      |> Ash.Query.for_read(action)
      |> Ash.read(authorize?: false)
      |> case do
        {:ok, props} -> Enum.sort_by(props, & &1.inserted_at, {:desc, DateTime})
        _ -> []
      end
    else
      # active / rejected — no named action, filter manually
      case Ash.read(Property, authorize?: false) do
        {:ok, props} -> props |> Enum.filter(&(&1.status == status)) |> Enum.sort_by(& &1.inserted_at, {:desc, DateTime})
        _ -> []
      end
    end
  end

  def tabs, do: @tabs

  def format_bid(nil), do: "—"
  def format_bid(n) do
    n
    |> Integer.to_string()
    |> String.graphemes()
    |> Enum.reverse()
    |> Enum.chunk_every(3)
    |> Enum.join(",")
    |> String.reverse()
    |> then(&"$#{&1}")
  end

  defp status_badge("pending_review"),       do: {"Pending Review", "bg-yellow-100 text-yellow-800"}
  defp status_badge("inspection_scheduled"), do: {"Scheduled", "bg-blue-100 text-blue-800"}
  defp status_badge("inspection_completed"), do: {"Report Ready", "bg-purple-100 text-purple-800"}
  defp status_badge("active"),               do: {"Active", "bg-green-100 text-green-800"}
  defp status_badge("rejected"),             do: {"Rejected", "bg-red-100 text-red-800"}
  defp status_badge(_),                      do: {"Unknown", "bg-gray-100 text-gray-600"}
end
