defmodule BdlWeb.Admin.DashboardLive do
  use BdlWeb, :live_view

  alias Bdl.Properties.Property
  alias Bdl.Accounts.{User, BuyerApplication, SellerProfile}

  @impl true
  def mount(_params, _session, socket) do
    {:ok, assign(socket, page_title: "Admin Dashboard", stats: load_stats())}
  end

  # ── Data ────────────────────────────────────────────────────────────────────

  defp load_stats do
    props = read_all(Property)
    users = read_all(User)
    buyer_apps = read_all(BuyerApplication)
    seller_profiles = read_all(SellerProfile)

    by_status = Enum.group_by(props, & &1.status)
    by_role   = Enum.group_by(users, & &1.role)

    %{
      pending_review:           count(by_status, "pending_review"),
      inspection_scheduled:     count(by_status, "inspection_scheduled"),
      inspection_completed:     count(by_status, "inspection_completed"),
      active:                   count(by_status, "active"),
      rejected:                 count(by_status, "rejected"),
      total_properties:         length(props),
      buyers:                   count(by_role, :buyer) + count(by_role, :buyer_seller),
      sellers:                  count(by_role, :seller) + count(by_role, :buyer_seller),
      inspectors:               count(by_role, :inspector),
      total_users:              length(users),
      pending_buyer_apps:       Enum.count(buyer_apps, &(&1.status == :pending_review)),
      pending_seller_profiles:  Enum.count(seller_profiles, &(&1.profile_status == "pending_review"))
    }
  end

  defp read_all(resource) do
    case Ash.read(resource, authorize?: false) do
      {:ok, list} -> list
      _ -> []
    end
  end

  defp count(grouped, key), do: length(Map.get(grouped, key, []))

  # ── Render ──────────────────────────────────────────────────────────────────

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-[#FAFAFA]">

      <%!-- Header --%>
      <div class="bg-[#181F27] border-b border-gray-700 shadow-sm mt-16">
        <div class="max-w-6xl mx-auto px-6 py-5 flex items-center justify-between">
          <div>
            <h1 class="text-xl font-bold text-white">Admin Dashboard</h1>
            <p class="text-sm text-gray-400 mt-0.5">Platform overview</p>
          </div>
          <span class="text-xs text-gray-500 font-mono">
            {@stats.total_properties} properties · {@stats.total_users} users
          </span>
        </div>
      </div>

      <div class="max-w-6xl mx-auto px-6 py-8 space-y-8">

        <%!-- ── Needs Action ──────────────────────────────────────────────── --%>
        <% needs_action = [
          {@stats.pending_review,          "Pending Review",          "/admin/properties", "Properties waiting for admin review"},
          {@stats.inspection_completed,    "Reports Ready",           "/admin/properties", "Inspection reports submitted, ready to publish"},
          {@stats.pending_buyer_apps,      "Buyer Applications",      "/admin/buyers",     "Buyer applications awaiting approval"},
          {@stats.pending_seller_profiles, "Seller Applications",     "/admin/sellers",    "Seller profiles awaiting approval"}
        ] |> Enum.filter(fn {count, _, _, _} -> count > 0 end) %>

        <%= if needs_action != [] do %>
          <div>
            <h2 class="text-xs font-bold text-gray-400 uppercase tracking-widest mb-3">Needs Action</h2>
            <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-3">
              <%= for {count, label, href, description} <- needs_action do %>
                <a href={href} class="group flex items-start gap-4 bg-orange-50 border border-orange-200 rounded-xl p-4 hover:bg-orange-100 transition-colors">
                  <div class="shrink-0 w-10 h-10 rounded-lg bg-orange-500 text-white flex items-center justify-center font-bold text-lg">
                    {count}
                  </div>
                  <div class="min-w-0">
                    <p class="text-sm font-semibold text-orange-900">{label}</p>
                    <p class="text-xs text-orange-600 mt-0.5 leading-snug">{description}</p>
                  </div>
                </a>
              <% end %>
            </div>
          </div>
        <% end %>

        <%!-- ── Property Pipeline ──────────────────────────────────────────── --%>
        <div>
          <h2 class="text-xs font-bold text-gray-400 uppercase tracking-widest mb-3">Property Pipeline</h2>
          <div class="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-5 gap-3">
            <.stat_tile
              label="Pending Review"
              value={@stats.pending_review}
              href="/admin/properties"
              color="yellow"
            />
            <.stat_tile
              label="Inspection Scheduled"
              value={@stats.inspection_scheduled}
              href="/admin/properties"
              color="blue"
            />
            <.stat_tile
              label="Report Ready"
              value={@stats.inspection_completed}
              href="/admin/properties"
              color="purple"
            />
            <.stat_tile
              label="Active Listings"
              value={@stats.active}
              href="/admin/properties"
              color="green"
            />
            <.stat_tile
              label="Rejected"
              value={@stats.rejected}
              href="/admin/properties"
              color="red"
            />
          </div>
        </div>

        <%!-- ── Platform Users ───────────────────────────────────────────────── --%>
        <div>
          <h2 class="text-xs font-bold text-gray-400 uppercase tracking-widest mb-3">Platform Users</h2>
          <div class="grid grid-cols-2 sm:grid-cols-4 gap-3">
            <.stat_tile
              label="Buyers"
              value={@stats.buyers}
              href="/admin/buyers"
              color="blue"
            />
            <.stat_tile
              label="Sellers"
              value={@stats.sellers}
              href="/admin/sellers"
              color="green"
            />
            <.stat_tile
              label="Inspectors"
              value={@stats.inspectors}
              href="/admin/users"
              color="orange"
            />
            <.stat_tile
              label="Total Users"
              value={@stats.total_users}
              href="/admin/users"
              color="gray"
            />
          </div>
        </div>

        <%!-- ── Navigation ────────────────────────────────────────────────────── --%>
        <div>
          <h2 class="text-xs font-bold text-gray-400 uppercase tracking-widest mb-3">Manage</h2>
          <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-5">
            <.admin_card
              href="/admin/buyers"
              title="Buyers"
              description="Review and manage buyer applications and approvals"
              icon="M16 7a4 4 0 11-8 0 4 4 0 018 0zM12 14a7 7 0 00-7 7h14a7 7 0 00-7-7z"
              color="blue"
              badge={if @stats.pending_buyer_apps > 0, do: @stats.pending_buyer_apps}
            />
            <.admin_card
              href="/admin/sellers"
              title="Sellers"
              description="Manage seller accounts and listing permissions"
              icon="M3 12l2-2m0 0l7-7 7 7M5 10v10a1 1 0 001 1h3m10-11l2 2m-2-2v10a1 1 0 01-1 1h-3m-6 0a1 1 0 001-1v-4a1 1 0 011-1h2a1 1 0 011 1v4a1 1 0 001 1m-6 0h6"
              color="green"
              badge={if @stats.pending_seller_profiles > 0, do: @stats.pending_seller_profiles}
            />
            <.admin_card
              href="/admin/properties"
              title="Properties"
              description="Review and approve property listings on the platform"
              icon="M19 21V5a2 2 0 00-2-2H7a2 2 0 00-2 2v16m14 0h2m-2 0h-5m-9 0H3m2 0h5M9 7h1m-1 4h1m4-4h1m-1 4h1m-5 10v-5a1 1 0 011-1h2a1 1 0 011 1v5m-4 0h4"
              color="orange"
              badge={if @stats.pending_review > 0, do: @stats.pending_review}
            />
            <.admin_card
              :if={@current_user.role == :super_admin}
              href="/admin/users"
              title="User Management"
              description="Manage all user accounts, roles, and permissions"
              icon="M17 20h5v-2a3 3 0 00-5.356-1.857M17 20H7m10 0v-2c0-.656-.126-1.283-.356-1.857M7 20H2v-2a3 3 0 015.356-1.857M7 20v-2c0-.656.126-1.283.356-1.857m0 0a5.002 5.002 0 019.288 0M15 7a3 3 0 11-6 0 3 3 0 016 0z"
              color="purple"
            />
          </div>
        </div>

      </div>
    </div>
    """
  end

  # ── Components ──────────────────────────────────────────────────────────────

  attr :label, :string, required: true
  attr :value, :integer, required: true
  attr :href, :string, required: true
  attr :color, :string, default: "gray"
  defp stat_tile(assigns) do
    colors = %{
      "yellow" => {"bg-yellow-50 border-yellow-200 hover:bg-yellow-100", "text-yellow-700"},
      "blue"   => {"bg-blue-50 border-blue-200 hover:bg-blue-100",       "text-blue-700"},
      "purple" => {"bg-purple-50 border-purple-200 hover:bg-purple-100", "text-purple-700"},
      "green"  => {"bg-green-50 border-green-200 hover:bg-green-100",    "text-green-700"},
      "red"    => {"bg-red-50 border-red-200 hover:bg-red-100",          "text-red-700"},
      "orange" => {"bg-orange-50 border-orange-200 hover:bg-orange-100", "text-orange-700"},
      "gray"   => {"bg-gray-50 border-gray-200 hover:bg-gray-100",       "text-gray-700"}
    }
    {card_class, value_class} = Map.get(colors, assigns.color, colors["gray"])
    assigns = assign(assigns, card_class: card_class, value_class: value_class)

    ~H"""
    <a href={@href} class={["group border rounded-xl p-4 transition-colors flex flex-col gap-1", @card_class]}>
      <p class={["text-3xl font-bold leading-none tabular-nums", @value_class]}>{@value}</p>
      <p class="text-xs text-gray-500 mt-1 leading-snug">{@label}</p>
    </a>
    """
  end

  attr :href, :string, required: true
  attr :title, :string, required: true
  attr :description, :string, required: true
  attr :icon, :string, required: true
  attr :color, :string, default: "blue"
  attr :badge, :integer, default: nil
  defp admin_card(assigns) do
    color_classes = %{
      "blue"   => "bg-blue-100 text-blue-600",
      "green"  => "bg-green-100 text-green-600",
      "orange" => "bg-orange-100 text-orange-600",
      "purple" => "bg-purple-100 text-purple-600"
    }
    assigns = assign(assigns, :icon_class, Map.get(color_classes, assigns.color, "bg-gray-100 text-gray-600"))

    ~H"""
    <a href={@href} class="group relative bg-white rounded-2xl border border-gray-100 shadow-sm p-6 hover:shadow-md hover:border-gray-200 transition-all flex flex-col gap-4">
      <%= if @badge do %>
        <span class="absolute top-4 right-4 min-w-[22px] h-[22px] px-1.5 rounded-full bg-orange-500 text-white text-xs font-bold flex items-center justify-center">
          {@badge}
        </span>
      <% end %>
      <div class={["w-11 h-11 rounded-xl flex items-center justify-center", @icon_class]}>
        <svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d={@icon} />
        </svg>
      </div>
      <div>
        <h2 class="text-base font-semibold text-gray-900 group-hover:text-gray-700">{@title}</h2>
        <p class="text-sm text-gray-500 mt-1">{@description}</p>
      </div>
      <div class="mt-auto text-sm font-medium text-gray-400 group-hover:text-gray-600 flex items-center gap-1">
        Open <span>→</span>
      </div>
    </a>
    """
  end
end
