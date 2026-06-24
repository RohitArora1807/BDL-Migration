defmodule BdlWeb.Admin.SellersLive do
  use BdlWeb, :live_view

  alias Bdl.Accounts.User
  alias Bdl.Accounts.SellerProfile

  @impl true
  def mount(_params, _session, socket) do
    {users, profiles} = load_data()

    {:ok,
     assign(socket,
       page_title: "Seller Applications",
       users: users,
       profiles: profiles,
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

  # ── Approve ───────────────────────────────────────────────────────────────

  @impl true
  def handle_event("approve_profile", %{"profile-id" => profile_id}, socket) do
    socket = assign(socket, approving: profile_id, flash_msg: nil)
    admin_id = socket.assigns.current_user.id

    with {:ok, sp}   <- Ash.get(SellerProfile, profile_id, authorize?: false),
         {:ok, _}    <- sp |> Ash.Changeset.for_update(:approve, %{reviewed_by: admin_id}) |> Ash.update(authorize?: false),
         {:ok, user} <- Ash.get(User, sp.user_id, authorize?: false) do

      new_role = if user.role == :buyer, do: :buyer_seller, else: :seller

      case user |> Ash.Changeset.for_update(:update_role, %{role: new_role}) |> Ash.update(authorize?: false) do
        {:ok, _} ->
          {users, profiles} = load_data()
          role_label = new_role |> to_string() |> String.replace("_", " ") |> String.split() |> Enum.map_join(" ", &String.capitalize/1)

          {:noreply,
           assign(socket,
             users: users,
             profiles: profiles,
             approving: nil,
             flash_msg: "#{user.first_name} #{user.last_name} approved — role upgraded to #{role_label}.",
             flash_type: :success
           )}

        {:error, _} ->
          {:noreply, assign(socket, approving: nil, flash_msg: "Profile approved but failed to update role.", flash_type: :error)}
      end
    else
      _ ->
        {:noreply, assign(socket, approving: nil, flash_msg: "Failed to approve profile.", flash_type: :error)}
    end
  end

  # ── Reject ────────────────────────────────────────────────────────────────

  @impl true
  def handle_event("reject_profile", %{"profile-id" => profile_id}, socket) do
    socket = assign(socket, rejecting: profile_id, flash_msg: nil)
    admin_id = socket.assigns.current_user.id

    case Ash.get(SellerProfile, profile_id, authorize?: false) do
      {:ok, sp} ->
        case sp |> Ash.Changeset.for_update(:reject, %{reviewed_by: admin_id}) |> Ash.update(authorize?: false) do
          {:ok, _} ->
            {users, profiles} = load_data()
            {:noreply,
             assign(socket,
               users: users,
               profiles: profiles,
               rejecting: nil,
               flash_msg: "Seller profile rejected.",
               flash_type: :success
             )}

          {:error, _} ->
            {:noreply, assign(socket, rejecting: nil, flash_msg: "Failed to reject profile.", flash_type: :error)}
        end

      {:error, _} ->
        {:noreply, assign(socket, rejecting: nil, flash_msg: "Profile not found.", flash_type: :error)}
    end
  end

  # ── Render ────────────────────────────────────────────────────────────────

  @impl true
  def render(assigns) do
    assigns =
      assigns
      |> assign(:pending, Enum.filter(assigns.profiles, &(&1.profile_status == "pending_review")))
      |> assign(:all, assigns.profiles)

    ~H"""
    <div class="min-h-screen bg-[#FAFAFA]">

      <%!-- Dark header --%>
      <div class="bg-[#181F27] border-b border-gray-700 shadow-sm mt-16">
        <div class="max-w-6xl mx-auto px-6 py-5 flex items-center justify-between">
          <div>
            <h1 class="text-xl font-bold text-white">Seller Applications</h1>
            <p class="text-sm text-gray-300 mt-0.5">Review seller profiles and approve or reject listing access</p>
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
            <span :if={length(@pending) > 0}
              class="ml-2 px-2 py-0.5 text-xs rounded-full bg-orange-100 text-orange-700 font-semibold">
              {length(@pending)}
            </span>
          </button>
          <button phx-click="switch_tab" phx-value-tab="all" class={tab_class(@tab == "all")}>
            All Applications
            <span class="ml-2 px-2 py-0.5 text-xs rounded-full bg-gray-100 text-gray-600 font-semibold">
              {length(@all)}
            </span>
          </button>
        </div>

        <%!-- Profile list --%>
        <% shown = if @tab == "pending", do: @pending, else: @all %>
        <%= if shown == [] do %>
          <div class="bg-white rounded-xl border border-gray-100 p-12 text-center">
            <svg class="w-12 h-12 text-gray-300 mx-auto mb-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="1.5"
                d="M3 12l2-2m0 0l7-7 7 7M5 10v10a1 1 0 001 1h3m10-11l2 2m-2-2v10a1 1 0 01-1 1h-3m-6 0a1 1 0 001-1v-4a1 1 0 011-1h2a1 1 0 011 1v4a1 1 0 001 1m-6 0h6" />
            </svg>
            <p class="text-gray-500 font-medium">No seller applications here</p>
            <p class="text-gray-400 text-sm mt-1">Seller profiles will appear here when submitted</p>
          </div>
        <% else %>
          <div class="space-y-4">
            <%= for sp <- shown do %>
              <% user = Enum.find(@users, &(&1.id == sp.user_id)) %>
              <div class="bg-white rounded-xl shadow-sm border border-gray-100 p-6">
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
                      <span class={status_badge(sp.profile_status)}>
                        {sp.profile_status |> String.replace("_", " ") |> String.split() |> Enum.map_join(" ", &String.capitalize/1)}
                      </span>
                    </div>

                    <%!-- Detail grid --%>
                    <div class="grid grid-cols-2 md:grid-cols-4 gap-4 text-sm">
                      <div>
                        <p class="text-gray-400 text-xs uppercase font-semibold mb-0.5">Current Role</p>
                        <span class={role_badge(user.role)}>
                          {user.role |> to_string() |> String.replace("_", " ") |> String.split() |> Enum.map_join(" ", &String.capitalize/1)}
                        </span>
                      </div>
                      <div>
                        <p class="text-gray-400 text-xs uppercase font-semibold mb-0.5">Identity</p>
                        <span class={identity_badge(sp.identity_verification_status)}>
                          {sp.identity_verification_status |> String.replace("_", " ") |> String.capitalize()}
                        </span>
                      </div>
                      <div>
                        <p class="text-gray-400 text-xs uppercase font-semibold mb-0.5">Steps Done</p>
                        <p class="text-gray-800">
                          {[sp.step1_completed && "Address", sp.step2_completed && "Identity"]
                           |> Enum.filter(& &1)
                           |> Enum.join(", ")
                           |> then(&(if &1 == "", do: "None", else: &1))}
                        </p>
                      </div>
                      <div>
                        <p class="text-gray-400 text-xs uppercase font-semibold mb-0.5">Submitted</p>
                        <p class="text-gray-800">
                          {if sp.submitted_at, do: Calendar.strftime(sp.submitted_at, "%b %d, %Y"), else: "—"}
                        </p>
                      </div>
                    </div>

                    <%!-- Role upgrade hint --%>
                    <div :if={sp.profile_status == "pending_review"}
                      class="mt-4 inline-flex items-center gap-1.5 text-xs text-blue-700 bg-blue-50 border border-blue-100 rounded-full px-3 py-1">
                      <svg class="w-3 h-3 shrink-0" fill="currentColor" viewBox="0 0 20 20">
                        <path fill-rule="evenodd" d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7-4a1 1 0 11-2 0 1 1 0 012 0zM9 9a1 1 0 000 2v3a1 1 0 001 1h1a1 1 0 100-2v-3a1 1 0 00-1-1H9z" clip-rule="evenodd" />
                      </svg>
                      Approving will upgrade role to
                      <strong class="ml-0.5">{if user.role == :buyer, do: "Buyer + Seller", else: "Seller"}</strong>
                    </div>

                    <%!-- Reviewed on --%>
                    <p :if={sp.reviewed_at && sp.profile_status in ["approved", "rejected"]}
                      class="text-xs text-gray-400 mt-3">
                      {String.capitalize(sp.profile_status)} on {Calendar.strftime(sp.reviewed_at, "%b %d, %Y")}
                    </p>
                  </div>

                  <%!-- Action buttons (pending only) --%>
                  <div :if={sp.profile_status == "pending_review"} class="flex flex-col gap-2 ml-6 shrink-0">
                    <button
                      phx-click="approve_profile"
                      phx-value-profile-id={sp.id}
                      disabled={@approving == sp.id || @rejecting == sp.id}
                      class="px-5 py-2 bg-green-600 text-white rounded-lg text-sm font-semibold hover:bg-green-700 transition-colors disabled:opacity-50 flex items-center gap-1.5"
                    >
                      <%= if @approving == sp.id do %>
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
                      phx-click="reject_profile"
                      phx-value-profile-id={sp.id}
                      disabled={@approving == sp.id || @rejecting == sp.id}
                      class="px-5 py-2 border-2 border-red-300 text-red-600 rounded-lg text-sm font-semibold hover:bg-red-50 transition-colors disabled:opacity-50 flex items-center gap-1.5"
                    >
                      <%= if @rejecting == sp.id do %>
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

                  <%!-- Final badge for non-pending --%>
                  <div :if={sp.profile_status != "pending_review"} class="ml-6 shrink-0">
                    <span class={final_badge(sp.profile_status)}>
                      {sp.profile_status |> String.replace("_", " ") |> String.split() |> Enum.map_join(" ", &String.capitalize/1)}
                    </span>
                  </div>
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
    users    = Ash.read!(User, authorize?: false)
    profiles = Ash.read!(SellerProfile, authorize?: false)
    {users, profiles}
  end

  defp tab_class(active) do
    base = "px-4 py-2.5 text-sm font-semibold border-b-2 transition-colors -mb-px"
    if active,
      do: "#{base} border-[#181F27] text-[#181F27]",
      else: "#{base} border-transparent text-gray-500 hover:text-gray-700"
  end

  defp status_badge("pending_review"), do: "px-2.5 py-1 text-xs rounded-full bg-orange-100 text-orange-700 font-semibold"
  defp status_badge("approved"),       do: "px-2.5 py-1 text-xs rounded-full bg-green-100 text-green-700 font-semibold"
  defp status_badge("rejected"),       do: "px-2.5 py-1 text-xs rounded-full bg-red-100 text-red-700 font-semibold"
  defp status_badge(_),                do: "px-2.5 py-1 text-xs rounded-full bg-gray-100 text-gray-500 font-semibold"

  defp final_badge("approved"), do: "inline-flex items-center px-3 py-1 rounded-lg bg-green-100 text-green-700 text-sm font-semibold"
  defp final_badge("rejected"), do: "inline-flex items-center px-3 py-1 rounded-lg bg-red-100 text-red-700 text-sm font-semibold"
  defp final_badge(_),          do: "inline-flex items-center px-3 py-1 rounded-lg bg-gray-100 text-gray-600 text-sm font-semibold"

  defp identity_badge("verified"),       do: "px-2 py-0.5 text-xs rounded-full bg-green-100 text-green-700 font-medium"
  defp identity_badge("pending"),        do: "px-2 py-0.5 text-xs rounded-full bg-yellow-100 text-yellow-700 font-medium"
  defp identity_badge("requires_input"), do: "px-2 py-0.5 text-xs rounded-full bg-red-100 text-red-700 font-medium"
  defp identity_badge(_),                do: "px-2 py-0.5 text-xs rounded-full bg-gray-100 text-gray-500 font-medium"

  defp role_badge(role) do
    base = "px-2 py-0.5 text-xs rounded-full font-medium"
    case role do
      :buyer        -> "#{base} bg-orange-100 text-orange-800"
      :seller       -> "#{base} bg-yellow-100 text-yellow-800"
      :buyer_seller -> "#{base} bg-teal-100 text-teal-800"
      :admin        -> "#{base} bg-blue-100 text-blue-800"
      :super_admin  -> "#{base} bg-purple-100 text-purple-800"
      _             -> "#{base} bg-gray-100 text-gray-700"
    end
  end
end
