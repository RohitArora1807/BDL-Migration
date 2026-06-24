defmodule BdlWeb.Admin.BuyersLive do
  use BdlWeb, :live_view

  alias Bdl.Accounts.User
  alias Bdl.Accounts.BuyerApplication
  alias Bdl.Accounts.BuyerDocument

  @impl true
  def mount(_params, _session, socket) do
    {users, applications, docs_map} = load_data()

    {:ok,
     assign(socket,
       page_title: "Buyer Applications",
       users: users,
       applications: applications,
       docs_map: docs_map,
       expanded_docs: MapSet.new(),
       tab: "pending",
       approving: nil,
       rejecting: nil,
       flash_msg: nil,
       flash_type: nil
     )}
  end

  # ── Tab ───────────────────────────────────────────────────────────────────

  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, tab: tab, flash_msg: nil)}
  end

  # ── Document expand/collapse ───────────────────────────────────────────────

  @impl true
  def handle_event("toggle_docs", %{"app-id" => app_id}, socket) do
    expanded = socket.assigns.expanded_docs

    expanded =
      if MapSet.member?(expanded, app_id),
        do: MapSet.delete(expanded, app_id),
        else: MapSet.put(expanded, app_id)

    {:noreply, assign(socket, expanded_docs: expanded)}
  end

  # ── Approve ───────────────────────────────────────────────────────────────

  @impl true
  def handle_event("approve_application", %{"app-id" => app_id}, socket) do
    socket = assign(socket, approving: app_id, flash_msg: nil)

    with {:ok, app} <- Ash.get(BuyerApplication, app_id, authorize?: false),
         {:ok, _}   <- app |> Ash.Changeset.for_update(:approve, %{}) |> Ash.update(authorize?: false),
         {:ok, user} <- Ash.get(User, app.user_id, authorize?: false),
         {:ok, _}   <- user |> Ash.Changeset.for_update(:update_role, %{role: :buyer}) |> Ash.update(authorize?: false) do
      {users, applications, docs_map} = load_data()

      {:noreply,
       assign(socket,
         users: users,
         applications: applications,
         docs_map: docs_map,
         approving: nil,
         flash_msg: "#{user.first_name} #{user.last_name} approved — role upgraded to Buyer.",
         flash_type: :success
       )}
    else
      _ ->
        {:noreply, assign(socket, approving: nil, flash_msg: "Failed to approve application.", flash_type: :error)}
    end
  end

  # ── Reject ────────────────────────────────────────────────────────────────

  @impl true
  def handle_event("reject_application", %{"app-id" => app_id}, socket) do
    socket = assign(socket, rejecting: app_id, flash_msg: nil)

    case Ash.get(BuyerApplication, app_id, authorize?: false) do
      {:ok, app} ->
        case app |> Ash.Changeset.for_update(:reject, %{}) |> Ash.update(authorize?: false) do
          {:ok, _} ->
            {users, applications, docs_map} = load_data()

            {:noreply,
             assign(socket,
               users: users,
               applications: applications,
               docs_map: docs_map,
               rejecting: nil,
               flash_msg: "Application rejected.",
               flash_type: :success
             )}

          {:error, _} ->
            {:noreply, assign(socket, rejecting: nil, flash_msg: "Failed to reject application.", flash_type: :error)}
        end

      {:error, _} ->
        {:noreply, assign(socket, rejecting: nil, flash_msg: "Application not found.", flash_type: :error)}
    end
  end

  # ── Render ────────────────────────────────────────────────────────────────

  @impl true
  def render(assigns) do
    assigns =
      assigns
      |> assign(:pending_apps,
        Enum.filter(assigns.applications, &(&1.status == :pending_review))
      )
      |> assign(:all_apps, assigns.applications)

    ~H"""
    <div class="min-h-screen bg-[#FAFAFA]">

      <%!-- Dark header --%>
      <div class="bg-[#181F27] border-b border-gray-700 shadow-sm mt-16">
        <div class="max-w-6xl mx-auto px-6 py-5 flex items-center justify-between">
          <div>
            <h1 class="text-xl font-bold text-white">Buyer Applications</h1>
            <p class="text-sm text-gray-300 mt-0.5">Review documents and approve or reject purchase profiles</p>
          </div>
          <.link navigate="/admin" class="text-sm text-gray-400 hover:text-white transition-colors flex items-center gap-1">
            <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 19l-7-7 7-7" />
            </svg>
            Admin
          </.link>
        </div>
      </div>

      <div class="max-w-6xl mx-auto px-6 py-8">

        <%!-- Flash --%>
        <div :if={@flash_msg} class={[
          "mb-6 flex items-center gap-2 px-4 py-3 rounded-xl text-sm font-medium",
          if(@flash_type == :success,
            do: "bg-green-50 border border-green-200 text-green-800",
            else: "bg-red-50 border border-red-200 text-red-700")
        ]}>
          <svg :if={@flash_type == :success} class="w-4 h-4 shrink-0 text-green-600" fill="currentColor" viewBox="0 0 20 20">
            <path fill-rule="evenodd" d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z" clip-rule="evenodd" />
          </svg>
          {@flash_msg}
        </div>

        <%!-- Tabs --%>
        <div class="flex gap-1 mb-6 border-b border-gray-200">
          <button phx-click="switch_tab" phx-value-tab="pending" class={tab_class(@tab == "pending")}>
            Pending Review
            <span :if={length(@pending_apps) > 0}
              class="ml-2 px-2 py-0.5 text-xs rounded-full bg-orange-100 text-orange-700 font-semibold">
              {length(@pending_apps)}
            </span>
          </button>
          <button phx-click="switch_tab" phx-value-tab="all" class={tab_class(@tab == "all")}>
            All Applications
            <span class="ml-2 px-2 py-0.5 text-xs rounded-full bg-gray-100 text-gray-600 font-semibold">
              {length(@all_apps)}
            </span>
          </button>
        </div>

        <%!-- App list --%>
        <% shown = if @tab == "pending", do: @pending_apps, else: @all_apps %>
        <%= if shown == [] do %>
          <div class="bg-white rounded-xl border border-gray-100 p-12 text-center">
            <svg class="w-12 h-12 text-gray-300 mx-auto mb-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="1.5"
                d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z" />
            </svg>
            <p class="text-gray-500 font-medium">No applications here</p>
            <p class="text-gray-400 text-sm mt-1">Buyer applications will appear here when submitted</p>
          </div>
        <% else %>
          <div class="space-y-4">
            <%= for app <- shown do %>
              <% user = Enum.find(@users, &(&1.id == app.user_id)) %>
              <% docs = Map.get(@docs_map, app.id, []) %>
              <% docs_open = MapSet.member?(@expanded_docs, app.id) %>
              <div class="bg-white rounded-xl shadow-sm border border-gray-100 overflow-hidden">

                <%!-- Application header --%>
                <div class="p-6">
                  <div class="flex items-start justify-between">
                    <div class="flex-1 min-w-0">

                      <%!-- User identity row --%>
                      <div class="flex items-center gap-3 mb-4">
                        <div class="w-10 h-10 rounded-full bg-[#FFD20A] flex items-center justify-center font-bold text-[#181F27] text-sm shrink-0 select-none">
                          {String.first(user.first_name)}{String.first(user.last_name)}
                        </div>
                        <div class="min-w-0">
                          <p class="font-semibold text-gray-900">{user.first_name} {user.last_name}</p>
                          <p class="text-sm text-gray-500 truncate">{user.email}</p>
                        </div>
                        <span class={status_badge(app.status)}>
                          {app.status |> to_string() |> String.replace("_", " ") |> String.split() |> Enum.map_join(" ", &String.capitalize/1)}
                        </span>
                      </div>

                      <%!-- Detail grid --%>
                      <div class="grid grid-cols-2 md:grid-cols-4 gap-4 text-sm">
                        <div>
                          <p class="text-gray-400 text-xs uppercase font-semibold mb-0.5">Employment</p>
                          <p class="text-gray-800 capitalize">{app.employment_status || "—"}</p>
                        </div>
                        <div>
                          <p class="text-gray-400 text-xs uppercase font-semibold mb-0.5">Annual Income</p>
                          <p class="text-gray-800">{if app.annual_income, do: "$#{app.annual_income}", else: "—"}</p>
                        </div>
                        <div>
                          <p class="text-gray-400 text-xs uppercase font-semibold mb-0.5">Verification</p>
                          <p class="text-gray-800 capitalize">{if app.verification_level, do: String.replace(app.verification_level, "_", " "), else: "—"}</p>
                        </div>
                        <div>
                          <p class="text-gray-400 text-xs uppercase font-semibold mb-0.5">Location</p>
                          <p class="text-gray-800">
                            {[app.city, app.state, app.country]
                             |> Enum.reject(&is_nil/1)
                             |> Enum.join(", ")
                             |> then(&(if &1 == "", do: "—", else: &1))}
                          </p>
                        </div>
                        <div>
                          <p class="text-gray-400 text-xs uppercase font-semibold mb-0.5">Identity</p>
                          <span class={identity_badge(app.stripe_verification_status)}>
                            {app.stripe_verification_status |> to_string() |> String.capitalize()}
                          </span>
                        </div>
                        <div>
                          <p class="text-gray-400 text-xs uppercase font-semibold mb-0.5">Payment</p>
                          <p class="text-gray-800">
                            {if app.card_last4, do: "#{app.card_brand} ···#{app.card_last4}", else: "Not added"}
                          </p>
                        </div>
                        <div class="col-span-2">
                          <p class="text-gray-400 text-xs uppercase font-semibold mb-0.5">Submitted</p>
                          <p class="text-gray-800">
                            {if app.submitted_at, do: Calendar.strftime(app.submitted_at, "%b %d, %Y at %I:%M %p"), else: "—"}
                          </p>
                        </div>
                      </div>

                      <%!-- Document toggle --%>
                      <button
                        phx-click="toggle_docs"
                        phx-value-app-id={app.id}
                        class="mt-4 flex items-center gap-2 text-sm text-blue-600 hover:text-blue-800 font-medium transition-colors"
                      >
                        <svg class={["w-4 h-4 transition-transform", if(docs_open, do: "rotate-90", else: "")]}
                          fill="none" stroke="currentColor" viewBox="0 0 24 24">
                          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7" />
                        </svg>
                        {if docs_open, do: "Hide Documents", else: "View Documents"}
                        <span class="px-1.5 py-0.5 text-xs rounded-full bg-blue-100 text-blue-700 font-semibold">
                          {length(docs)}
                        </span>
                      </button>
                    </div>

                    <%!-- Action buttons (only for pending) --%>
                    <div :if={app.status == :pending_review} class="flex flex-col gap-2 ml-6 shrink-0">
                      <button
                        phx-click="approve_application"
                        phx-value-app-id={app.id}
                        disabled={@approving == app.id || @rejecting == app.id}
                        class="px-5 py-2 bg-green-600 text-white rounded-lg text-sm font-semibold hover:bg-green-700 transition-colors disabled:opacity-50 flex items-center gap-1.5"
                      >
                        <%= if @approving == app.id do %>
                          <svg class="animate-spin w-3.5 h-3.5" fill="none" viewBox="0 0 24 24">
                            <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"/>
                            <path class="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4z"/>
                          </svg>
                          Approving…
                        <% else %>
                          ✓ Approve
                        <% end %>
                      </button>
                      <button
                        phx-click="reject_application"
                        phx-value-app-id={app.id}
                        disabled={@approving == app.id || @rejecting == app.id}
                        class="px-5 py-2 border-2 border-red-300 text-red-600 rounded-lg text-sm font-semibold hover:bg-red-50 transition-colors disabled:opacity-50 flex items-center gap-1.5"
                      >
                        <%= if @rejecting == app.id do %>
                          <svg class="animate-spin w-3.5 h-3.5" fill="none" viewBox="0 0 24 24">
                            <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"/>
                            <path class="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4z"/>
                          </svg>
                          Rejecting…
                        <% else %>
                          ✕ Reject
                        <% end %>
                      </button>
                    </div>

                    <%!-- Status badge for non-pending --%>
                    <div :if={app.status != :pending_review} class="ml-6 shrink-0">
                      <span class={final_badge(app.status)}>
                        {app.status |> to_string() |> String.replace("_", " ") |> String.split() |> Enum.map_join(" ", &String.capitalize/1)}
                      </span>
                    </div>
                  </div>
                </div>

                <%!-- Document panel (collapsible) --%>
                <div :if={docs_open} class="border-t border-gray-100 bg-gray-50 px-6 py-4">
                  <h4 class="text-sm font-semibold text-gray-700 mb-3">Uploaded Documents</h4>
                  <%= if docs == [] do %>
                    <p class="text-sm text-gray-500 italic">No documents uploaded for this application.</p>
                  <% else %>
                    <div class="grid grid-cols-1 sm:grid-cols-2 gap-2">
                      <%= for doc <- docs do %>
                        <a
                          href={doc.file_path}
                          target="_blank"
                          rel="noopener noreferrer"
                          class="flex items-center gap-3 p-3 bg-white border border-gray-200 rounded-lg hover:border-blue-400 hover:bg-blue-50 transition-colors group"
                        >
                          <div class="shrink-0">
                            {doc_icon(doc.file_name)}
                          </div>
                          <div class="min-w-0 flex-1">
                            <p class="text-sm font-medium text-gray-800 truncate">{doc.file_name}</p>
                            <p class="text-xs text-gray-500 capitalize">{String.replace(doc.document_type, "_", " ")}</p>
                          </div>
                          <svg class="w-4 h-4 text-gray-400 group-hover:text-blue-500 shrink-0 transition-colors"
                            fill="none" stroke="currentColor" viewBox="0 0 24 24">
                            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2"
                              d="M10 6H6a2 2 0 00-2 2v10a2 2 0 002 2h10a2 2 0 002-2v-4M14 4h6m0 0v6m0-6L10 14" />
                          </svg>
                        </a>
                      <% end %>
                    </div>
                  <% end %>
                </div>

              </div>
            <% end %>
          </div>
        <% end %>

      </div>
    </div>
    """
  end

  # ── Private helpers ───────────────────────────────────────────────────────

  defp load_data do
    users = Ash.read!(User, authorize?: false)
    applications = Ash.read!(BuyerApplication, authorize?: false)

    docs_map =
      applications
      |> Enum.map(fn app ->
        docs =
          case BuyerDocument
               |> Ash.Query.for_read(:for_application, %{buyer_application_id: app.id})
               |> Ash.read(authorize?: false) do
            {:ok, d} -> d
            _ -> []
          end

        {app.id, docs}
      end)
      |> Map.new()

    {users, applications, docs_map}
  end

  defp tab_class(active) do
    base = "px-4 py-2.5 text-sm font-semibold border-b-2 transition-colors -mb-px"
    if active,
      do: "#{base} border-[#181F27] text-[#181F27]",
      else: "#{base} border-transparent text-gray-500 hover:text-gray-700"
  end

  defp status_badge(:pending_review), do: "px-2.5 py-1 text-xs rounded-full bg-orange-100 text-orange-700 font-semibold"
  defp status_badge(:approved),       do: "px-2.5 py-1 text-xs rounded-full bg-green-100 text-green-700 font-semibold"
  defp status_badge(:rejected),       do: "px-2.5 py-1 text-xs rounded-full bg-red-100 text-red-700 font-semibold"
  defp status_badge(_),               do: "px-2.5 py-1 text-xs rounded-full bg-gray-100 text-gray-600 font-semibold"

  defp final_badge(:approved), do: "inline-flex items-center px-3 py-1 rounded-lg bg-green-100 text-green-700 text-sm font-semibold"
  defp final_badge(:rejected), do: "inline-flex items-center px-3 py-1 rounded-lg bg-red-100 text-red-700 text-sm font-semibold"
  defp final_badge(_),         do: "inline-flex items-center px-3 py-1 rounded-lg bg-gray-100 text-gray-600 text-sm font-semibold"

  defp identity_badge(:verified),  do: "px-2 py-0.5 text-xs rounded-full bg-green-100 text-green-700 font-medium"
  defp identity_badge(:pending),   do: "px-2 py-0.5 text-xs rounded-full bg-yellow-100 text-yellow-700 font-medium"
  defp identity_badge(:failed),    do: "px-2 py-0.5 text-xs rounded-full bg-red-100 text-red-700 font-medium"
  defp identity_badge(_),          do: "px-2 py-0.5 text-xs rounded-full bg-gray-100 text-gray-500 font-medium"

  defp doc_icon(filename) do
    ext = filename |> Path.extname() |> String.downcase()
    svg_class = "w-8 h-8"

    case ext do
      e when e in [".jpg", ".jpeg", ".png", ".webp"] ->
        assigns = %{class: svg_class}
        ~H"""
        <svg class={@class} fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="1.5"
            d="M4 16l4.586-4.586a2 2 0 012.828 0L16 16m-2-2l1.586-1.586a2 2 0 012.828 0L20 14m-6-6h.01M6 20h12a2 2 0 002-2V6a2 2 0 00-2-2H6a2 2 0 00-2 2v12a2 2 0 002 2z" />
        </svg>
        """

      ".pdf" ->
        assigns = %{class: svg_class}
        ~H"""
        <svg class={@class} fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="1.5"
            d="M7 21h10a2 2 0 002-2V9.414a1 1 0 00-.293-.707l-5.414-5.414A1 1 0 0012.586 3H7a2 2 0 00-2 2v14a2 2 0 002 2z" />
        </svg>
        """

      _ ->
        assigns = %{class: svg_class}
        ~H"""
        <svg class={@class} fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="1.5"
            d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z" />
        </svg>
        """
    end
  end
end
