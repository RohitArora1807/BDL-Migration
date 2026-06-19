defmodule BdlWeb.Admin.DashboardLive do
  use BdlWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    {:ok, assign(socket, page_title: "Admin Panel")}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-[#FAFAFA]">

      <%!-- Dark header bar --%>
      <div class="bg-[#181F27] border-b border-gray-700 shadow-sm mt-16">
        <div class="max-w-5xl mx-auto px-6 py-5">
          <h1 class="text-xl font-bold text-white">Admin Panel</h1>
          <p class="text-sm text-gray-300 mt-0.5">Manage the platform</p>
        </div>
      </div>

      <div class="max-w-5xl mx-auto px-6 py-8">

        <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-5 mb-8">
          <.admin_card
            href="/admin/buyers"
            title="Buyers"
            description="Review and manage buyer applications and approvals"
            icon="M16 7a4 4 0 11-8 0 4 4 0 018 0zM12 14a7 7 0 00-7 7h14a7 7 0 00-7-7z"
            color="blue"
          />
          <.admin_card
            href="/admin/sellers"
            title="Sellers"
            description="Manage seller accounts and listing permissions"
            icon="M3 12l2-2m0 0l7-7 7 7M5 10v10a1 1 0 001 1h3m10-11l2 2m-2-2v10a1 1 0 01-1 1h-3m-6 0a1 1 0 001-1v-4a1 1 0 011-1h2a1 1 0 011 1v4a1 1 0 001 1m-6 0h6"
            color="green"
          />
          <.admin_card
            href="/admin/properties"
            title="Properties"
            description="Review and approve property listings on the platform"
            icon="M19 21V5a2 2 0 00-2-2H7a2 2 0 00-2 2v16m14 0h2m-2 0h-5m-9 0H3m2 0h5M9 7h1m-1 4h1m4-4h1m-1 4h1m-5 10v-5a1 1 0 011-1h2a1 1 0 011 1v5m-4 0h4"
            color="orange"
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
    """
  end


  attr :href, :string, required: true
  attr :title, :string, required: true
  attr :description, :string, required: true
  attr :icon, :string, required: true
  attr :color, :string, default: "blue"
  defp admin_card(assigns) do
    color_classes = %{
      "blue"   => "bg-blue-100 text-blue-600",
      "green"  => "bg-green-100 text-green-600",
      "orange" => "bg-orange-100 text-orange-600",
      "purple" => "bg-purple-100 text-purple-600"
    }
    assigns = assign(assigns, :icon_class, Map.get(color_classes, assigns.color, "bg-gray-100 text-gray-600"))

    ~H"""
    <a href={@href} class="group bg-white rounded-2xl border border-gray-100 shadow-sm p-6 hover:shadow-md hover:border-gray-200 transition-all flex flex-col gap-4">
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
