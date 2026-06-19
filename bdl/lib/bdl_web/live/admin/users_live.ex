defmodule BdlWeb.Admin.UsersLive do
  use BdlWeb, :live_view

  alias Bdl.Accounts.User
  alias Bdl.Accounts.BuyerApplication

  @roles [
    {"user", "User"},
    {"buyer", "Buyer"},
    {"seller", "Seller"},
    {"buyer_seller", "Seller + Buyer"},
    {"admin", "Admin"},
    {"inspector", "Inspector"},
    {"super_admin", "Super Admin"}
  ]

  @impl true
  def mount(_params, _session, socket) do
    {users, applications} = load_data()
    pending_map = Map.new(applications, fn app -> {app.user_id, app} end)

    {:ok,
     assign(socket,
       page_title: "User Management",
       users: users,
       pending_map: pending_map,
       saving: nil,
       approving: nil,
       rejecting: nil,
       roles: @roles,
       tab: "users",
       flash_msg: nil,
       flash_type: nil
     )}
  end

  # ── Tab ───────────────────────────────────────────────────────────────────

  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, tab: tab, flash_msg: nil)}
  end

  # ── Role management ───────────────────────────────────────────────────────

  @impl true
  def handle_event("save_role", %{"user-id" => uid_str, "role" => new_role}, socket) do
    uid = String.to_integer(uid_str)
    socket = assign(socket, saving: uid, flash_msg: nil)

    case Ash.get(User, uid, authorize?: false) do
      {:ok, user} ->
        case user
             |> Ash.Changeset.for_update(:update_role, %{role: String.to_existing_atom(new_role)})
             |> Ash.update(authorize?: false) do
          {:ok, _} ->
            {users, applications} = load_data()
            pending_map = Map.new(applications, fn a -> {a.user_id, a} end)

            {:noreply,
             assign(socket,
               users: users,
               pending_map: pending_map,
               saving: nil,
               flash_msg: "Role updated successfully.",
               flash_type: :success
             )}

          {:error, err} ->
            msg = inspect(err) |> String.slice(0, 120)
            {:noreply, assign(socket, saving: nil, flash_msg: "Failed to update role: #{msg}", flash_type: :error)}
        end

      {:error, _} ->
        {:noreply, assign(socket, saving: nil, flash_msg: "User not found.", flash_type: :error)}
    end
  end

  # ── Application approve / reject ──────────────────────────────────────────

  @impl true
  def handle_event("approve_application", %{"app-id" => app_id}, socket) do
    socket = assign(socket, approving: app_id, flash_msg: nil)

    with {:ok, app} <- Ash.get(BuyerApplication, app_id, authorize?: false),
         {:ok, _} <- app |> Ash.Changeset.for_update(:approve, %{}) |> Ash.update(authorize?: false),
         {:ok, user} <- Ash.get(User, app.user_id, authorize?: false),
         {:ok, _} <- user |> Ash.Changeset.for_update(:update_role, %{role: :buyer}) |> Ash.update(authorize?: false) do
      {users, applications} = load_data()
      pending_map = Map.new(applications, fn a -> {a.user_id, a} end)
      pending_roles = Map.new(users, fn u -> {u.id, to_string(u.role)} end)

      {:noreply,
       assign(socket,
         users: users,
         pending_map: pending_map,
         pending_roles: pending_roles,
         approving: nil,
         flash_msg: "Application approved — user is now a Buyer.",
         flash_type: :success
       )}
    else
      _ ->
        {:noreply, assign(socket, approving: nil, flash_msg: "Failed to approve application.", flash_type: :error)}
    end
  end

  @impl true
  def handle_event("reject_application", %{"app-id" => app_id}, socket) do
    socket = assign(socket, rejecting: app_id, flash_msg: nil)

    case Ash.get(BuyerApplication, app_id, authorize?: false) do
      {:ok, app} ->
        case app |> Ash.Changeset.for_update(:reject, %{}) |> Ash.update(authorize?: false) do
          {:ok, _} ->
            {users, applications} = load_data()
            pending_map = Map.new(applications, fn a -> {a.user_id, a} end)
            pending_roles = Map.new(users, fn u -> {u.id, to_string(u.role)} end)

            {:noreply,
             assign(socket,
               users: users,
               pending_map: pending_map,
               pending_roles: pending_roles,
               rejecting: nil,
               flash_msg: "Application rejected.",
               flash_type: :success
             )}

          {:error, _} ->
            {:noreply, assign(socket, rejecting: nil, flash_msg: "Failed to reject.", flash_type: :error)}
        end

      {:error, _} ->
        {:noreply, assign(socket, rejecting: nil, flash_msg: "Application not found.", flash_type: :error)}
    end
  end

  # ── Render ────────────────────────────────────────────────────────────────

  @impl true
  def render(assigns) do
    assigns =
      assign(assigns, :pending_apps,
        assigns.users
        |> Enum.map(fn u -> assigns.pending_map[u.id] end)
        |> Enum.reject(&is_nil/1)
        |> Enum.filter(&(&1.status == :pending_review))
      )

    ~H"""
    <div class="min-h-screen bg-[#FAFAFA]">

      <%!-- Dark header bar --%>
      <div class="bg-[#181F27] border-b border-gray-700 shadow-sm mt-16">
        <div class="max-w-6xl mx-auto px-6 py-5 flex items-center justify-between">
          <div>
            <h1 class="text-xl font-bold text-white">User Management</h1>
            <p class="text-sm text-gray-300 mt-0.5">Manage roles and buyer applications</p>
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
          <button phx-click="switch_tab" phx-value-tab="users" class={tab_class(@tab == "users")}>
            All Users
            <span class="ml-2 px-2 py-0.5 text-xs rounded-full bg-gray-100 text-gray-600 font-semibold">
              {length(@users)}
            </span>
          </button>
          <button phx-click="switch_tab" phx-value-tab="applications" class={tab_class(@tab == "applications")}>
            Pending Applications
            <span :if={length(@pending_apps) > 0} class="ml-2 px-2 py-0.5 text-xs rounded-full bg-orange-100 text-orange-700 font-semibold">
              {length(@pending_apps)}
            </span>
          </button>
        </div>

        <%!-- ── TAB: ALL USERS ── --%>
        <div :if={@tab == "users"}>
          <div class="bg-white rounded-2xl shadow-sm border border-gray-100 overflow-hidden">
            <div class="overflow-x-auto">
              <table class="min-w-full">
                <thead>
                  <tr class="border-b border-gray-100 bg-gray-50">
                    <th class="px-6 py-3.5 text-left text-xs font-semibold text-gray-400 uppercase tracking-wider">User</th>
                    <th class="px-6 py-3.5 text-left text-xs font-semibold text-gray-400 uppercase tracking-wider">Current Role</th>
                    <th class="px-6 py-3.5 text-left text-xs font-semibold text-gray-400 uppercase tracking-wider">Status</th>
                    <th class="px-6 py-3.5 text-left text-xs font-semibold text-gray-400 uppercase tracking-wider">Change Role</th>
                  </tr>
                </thead>
                <tbody class="divide-y divide-gray-50">
                  <tr :for={user <- @users} class="hover:bg-gray-50/60 transition-colors">
                    <%!-- User column: avatar + name + email --%>
                    <td class="px-6 py-4">
                      <div class="flex items-center gap-3">
                        <div class="w-9 h-9 rounded-full bg-[#FFD20A] flex items-center justify-center font-bold text-[#181F27] text-sm shrink-0 select-none">
                          {String.first(user.first_name)}{String.first(user.last_name)}
                        </div>
                        <div class="min-w-0">
                          <p class="text-sm font-semibold text-gray-900 truncate">{user.first_name} {user.last_name}</p>
                          <p class="text-xs text-gray-500 truncate">{user.email}</p>
                        </div>
                      </div>
                    </td>
                    <%!-- Current role badge --%>
                    <td class="px-6 py-4">
                      <span class={role_badge(user.role)}>
                        {user.role |> to_string() |> String.replace("_", " ") |> String.split() |> Enum.map_join(" ", &String.capitalize/1)}
                      </span>
                    </td>
                    <%!-- Status --%>
                    <td class="px-6 py-4">
                      <span class={status_class(user.status)}>
                        {String.capitalize(to_string(user.status))}
                      </span>
                    </td>
                    <%!-- Actions --%>
                    <td class="px-6 py-4">
                      <div class="flex items-center gap-2">
                        <form phx-submit="save_role" class="flex items-center gap-2">
                          <input type="hidden" name="user-id" value={user.id} />
                          <select
                            name="role"
                            aria-label={"Change role for #{user.first_name} #{user.last_name}"}
                            disabled={@saving == user.id}
                            class="border border-gray-200 rounded-lg px-3 py-1.5 text-sm bg-white focus:outline-none focus:border-gray-400 focus:ring-2 focus:ring-gray-100 disabled:opacity-50 transition-colors"
                          >
                            <%= for {val, label} <- @roles do %>
                              <option value={val} selected={val == to_string(user.role)}>{label}</option>
                            <% end %>
                          </select>

                          <button
                            type="submit"
                            disabled={@saving == user.id}
                            class="px-4 py-1.5 text-xs font-bold rounded-lg bg-[#FFD20A] text-[#181F27] hover:bg-[#E6BD09] active:scale-95 transition-all disabled:opacity-40 disabled:cursor-not-allowed flex items-center gap-1 shrink-0"
                          >
                            <%= if @saving == user.id do %>
                              <svg class="animate-spin w-3 h-3" viewBox="0 0 24 24" fill="none">
                                <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"/>
                                <path class="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4z"/>
                              </svg>
                            <% else %>
                              Save
                            <% end %>
                          </button>
                        </form>

                        <%= case Map.get(@pending_map, user.id) do %>
                          <% %{status: status} when status in [:pending_review, :approved, :rejected] -> %>
                            <span class={app_badge(status)}>
                              {status |> to_string() |> String.replace("_", " ")}
                            </span>
                          <% _ -> %>
                            <span></span>
                        <% end %>
                      </div>
                    </td>
                  </tr>
                </tbody>
              </table>
            </div>
          </div>
        </div>

        <%!-- ── TAB: PENDING APPLICATIONS ── --%>
        <div :if={@tab == "applications"}>
          <%= if @pending_apps == [] do %>
            <div class="bg-white rounded-xl border border-gray-100 p-12 text-center">
              <svg class="w-12 h-12 text-gray-300 mx-auto mb-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="1.5"
                  d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z" />
              </svg>
              <p class="text-gray-500 font-medium">No pending applications</p>
              <p class="text-gray-400 text-sm mt-1">Buyer applications awaiting review will appear here</p>
            </div>
          <% else %>
            <div class="space-y-4">
              <%= for app <- @pending_apps do %>
                <% user = Enum.find(@users, &(&1.id == app.user_id)) %>
                <div class="bg-white rounded-xl shadow-sm border border-gray-100 p-6">
                  <div class="flex items-start justify-between">
                    <div class="flex-1">
                      <div class="flex items-center gap-3 mb-4">
                        <div class="w-10 h-10 rounded-full bg-[#FFD20A] flex items-center justify-center font-bold text-[#181F27] text-sm shrink-0">
                          {String.first(user.first_name)}{String.first(user.last_name)}
                        </div>
                        <div>
                          <p class="font-semibold text-gray-900">{user.first_name} {user.last_name}</p>
                          <p class="text-sm text-gray-500">{user.email}</p>
                        </div>
                        <span class="ml-1 px-2.5 py-1 text-xs rounded-full bg-orange-100 text-orange-700 font-semibold">
                          Pending Review
                        </span>
                      </div>

                      <div class="grid grid-cols-2 md:grid-cols-4 gap-4 text-sm">
                        <div>
                          <p class="text-gray-400 text-xs uppercase font-semibold mb-0.5">Employment</p>
                          <p class="text-gray-800">{app.employment_status || "—"}</p>
                        </div>
                        <div>
                          <p class="text-gray-400 text-xs uppercase font-semibold mb-0.5">Annual Income</p>
                          <p class="text-gray-800">
                            {if app.annual_income, do: "$#{app.annual_income}", else: "—"}
                          </p>
                        </div>
                        <div>
                          <p class="text-gray-400 text-xs uppercase font-semibold mb-0.5">Verification</p>
                          <p class="text-gray-800">{app.verification_level || "—"}</p>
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
                      </div>

                      <p :if={app.submitted_at} class="text-xs text-gray-400 mt-3">
                        Submitted: {Calendar.strftime(app.submitted_at, "%b %d, %Y")}
                      </p>
                    </div>

                    <div class="flex flex-col gap-2 ml-6 shrink-0">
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
                  </div>
                </div>
              <% end %>
            </div>
          <% end %>
        </div>

      </div>
    </div>
    """
  end

  # ── Private helpers ───────────────────────────────────────────────────────

  defp load_data do
    users = Ash.read!(User, authorize?: false)
    applications = Ash.read!(BuyerApplication, authorize?: false)
    {users, applications}
  end

  defp tab_class(active) do
    base = "px-4 py-2.5 text-sm font-semibold border-b-2 transition-colors -mb-px"
    if active,
      do: "#{base} border-[#181F27] text-[#181F27]",
      else: "#{base} border-transparent text-gray-500 hover:text-gray-700"
  end

  defp role_badge(role) do
    base = "px-2.5 py-1 text-xs rounded-full font-semibold capitalize"
    case role do
      :buyer        -> "#{base} bg-orange-100 text-orange-800"
      :super_admin  -> "#{base} bg-purple-100 text-purple-800"
      :admin        -> "#{base} bg-blue-100 text-blue-800"
      :inspector    -> "#{base} bg-green-100 text-green-800"
      :seller       -> "#{base} bg-yellow-100 text-yellow-800"
      :buyer_seller -> "#{base} bg-teal-100 text-teal-800"
      _             -> "#{base} bg-gray-100 text-gray-700"
    end
  end

  defp status_class(:active),    do: "text-green-600 font-medium text-sm"
  defp status_class(:suspended), do: "text-red-600 font-medium text-sm"
  defp status_class(_),          do: "text-gray-500 text-sm"

  defp app_badge(:pending_review), do: "px-2 py-0.5 text-xs rounded-full bg-orange-100 text-orange-700 font-medium"
  defp app_badge(:approved),       do: "px-2 py-0.5 text-xs rounded-full bg-green-100 text-green-700 font-medium"
  defp app_badge(:rejected),       do: "px-2 py-0.5 text-xs rounded-full bg-red-100 text-red-700 font-medium"
  defp app_badge(_),               do: "px-2 py-0.5 text-xs rounded-full bg-gray-100 text-gray-600 font-medium"
end
