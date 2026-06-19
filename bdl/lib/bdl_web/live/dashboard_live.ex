defmodule BdlWeb.DashboardLive do
  use BdlWeb, :live_view

  alias Bdl.Accounts.BuyerApplication

  @impl true
  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    socket =
      case user.role do
        role when role in [:admin, :super_admin] ->
          push_navigate(socket, to: "/admin")

        :inspector ->
          push_navigate(socket, to: "/inspector")

        _ ->
          app = load_application(user.id)
          assign(socket, page_title: "Dashboard", buyer_application: app)
      end

    {:ok, socket}
  end

  defp load_application(user_id) do
    BuyerApplication
    |> Ash.Query.for_read(:get_by_user, %{user_id: user_id})
    |> Ash.read_one(authorize?: false)
    |> case do
      {:ok, app} -> app
      _ -> nil
    end
  end

  # ── Render ────────────────────────────────────────────────────────────────

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-[#F2F1ED]">

      <%!-- Top strip --%>
      <div class="bg-[#181F27] text-white mt-16 border-b border-gray-700">
        <div class="max-w-5xl mx-auto px-4 py-5">
          <h1 class="text-xl font-bold">
            Welcome back, {@current_user.first_name}!
          </h1>
          <p class="text-sm text-gray-400 mt-0.5 capitalize">
            Account type: {@current_user.role}
          </p>
        </div>
      </div>

      <div class="max-w-5xl mx-auto px-4 py-8">

        <%!-- ── BUYER / BUYER_SELLER: show quick stats --%>
        <div :if={@current_user.role in [:buyer, :buyer_seller]}>
          <div class="grid grid-cols-2 md:grid-cols-4 gap-4 mb-8">
            <.stat_card label="Saved Searches" value="0" icon="🔍" />
            <.stat_card label="Favorites" value="0" icon="❤️" />
            <.stat_card label="Active Bids" value="0" icon="⚡" />
            <.stat_card label="Won Auctions" value="0" icon="🏆" />
          </div>

          <div class="bg-white rounded-2xl border border-gray-100 p-8 text-center text-gray-400">
            <p class="font-semibold text-gray-600 mb-1">Your buyer portal is ready</p>
            <p class="text-sm">Browse properties and start bidding.</p>
            <.link navigate="/" class="inline-block mt-4 px-6 py-2.5 bg-[#FFD20A] text-[#181F27] rounded-xl font-bold text-sm hover:bg-[#E6BD09] transition-colors">
              Browse Properties
            </.link>
          </div>
        </div>

        <%!-- ── SELLER --%>
        <div :if={@current_user.role == :seller}>
          <div class="bg-white rounded-2xl border border-gray-100 p-8 text-center text-gray-400">
            <p class="font-semibold text-gray-600 mb-1">Seller portal coming soon</p>
            <p class="text-sm">You'll be able to list and manage your properties here.</p>
          </div>
        </div>

        <%!-- ── USER: no application yet --%>
        <div :if={@current_user.role == :user && is_nil(@buyer_application)}>
          <.no_application_card />
        </div>

        <%!-- ── USER: application draft (not yet submitted) --%>
        <div :if={@current_user.role == :user && @buyer_application && @buyer_application.status == :draft}>
          <div class="bg-white rounded-2xl border border-gray-100 p-8">
            <div class="flex items-center gap-3 mb-4">
              <div class="w-10 h-10 rounded-full bg-yellow-100 flex items-center justify-center text-xl">📝</div>
              <div>
                <h2 class="text-lg font-bold text-gray-900">Application In Progress</h2>
                <p class="text-sm text-gray-500">You started a buyer application. Pick up where you left off.</p>
              </div>
            </div>
            <.link navigate="/become-a-buyer"
              class="inline-block px-6 py-2.5 bg-[#FFD20A] text-[#181F27] rounded-xl font-bold text-sm hover:bg-[#E6BD09] transition-colors">
              Continue Application →
            </.link>
          </div>
        </div>

        <%!-- ── USER: application pending review --%>
        <div :if={@current_user.role == :user && @buyer_application && @buyer_application.status == :pending_review}>
          <div class="bg-white rounded-2xl border border-gray-100 overflow-hidden">
            <div class="bg-gradient-to-r from-blue-600 to-blue-500 px-8 py-6 text-white">
              <div class="flex items-center gap-3">
                <div class="w-10 h-10 rounded-full bg-white/20 flex items-center justify-center text-xl">⏳</div>
                <div>
                  <h2 class="text-lg font-bold">Profile Under Review</h2>
                  <p class="text-sm text-blue-100">Our team is verifying your information</p>
                </div>
              </div>
            </div>
            <div class="px-8 py-6">
              <p class="text-sm text-gray-600 mb-6">
                Your application was submitted successfully. We typically review applications within 1–2 business days.
              </p>

              <div class="space-y-4">
                <.timeline_step icon="✓" label="Application Submitted" done={true} />
                <.timeline_step icon="●" label="Identity Verification" done={false} active={true} />
                <.timeline_step icon="○" label="Financial Review" done={false} active={false} />
                <.timeline_step icon="○" label="Approval" done={false} active={false} />
              </div>
            </div>
          </div>
        </div>

        <%!-- ── USER: application rejected --%>
        <div :if={@current_user.role == :user && @buyer_application && @buyer_application.status == :rejected}>
          <div class="bg-white rounded-2xl border border-red-200 p-8">
            <div class="flex items-start gap-4">
              <div class="w-12 h-12 rounded-full bg-red-100 flex items-center justify-center text-2xl shrink-0">✕</div>
              <div>
                <h2 class="text-lg font-bold text-gray-900 mb-1">Application Not Approved</h2>
                <p class="text-sm text-gray-600 mb-4">
                  Unfortunately your buyer application was not approved at this time. You may contact support for more information or re-apply.
                </p>
                <.link navigate="/become-a-buyer"
                  class="inline-block px-5 py-2 bg-[#181F27] text-white rounded-xl font-semibold text-sm hover:bg-[#303E4E] transition-colors">
                  Re-apply
                </.link>
              </div>
            </div>
          </div>
        </div>

      </div>
    </div>
    """
  end

  # ── Function components ────────────────────────────────────────────────────

  defp no_application_card(assigns) do
    ~H"""
    <div class="bg-white rounded-2xl border border-gray-100 p-8">
      <div class="flex items-start gap-5">
        <div class="w-14 h-14 rounded-2xl bg-[#FFFCE8] border border-[#FFD20A]/30 flex items-center justify-center text-2xl shrink-0">
          🏡
        </div>
        <div class="flex-1">
          <h2 class="text-xl font-bold text-gray-900 mb-1">Complete Your Purchase Profile</h2>
          <p class="text-sm text-gray-500 mb-5">
            To participate in property auctions, verify your buyer profile. It only takes a few minutes.
          </p>

          <div class="space-y-3 mb-6">
            <.checklist_item label="Personal Information" note="Name, address, ID" />
            <.checklist_item label="Financial Verification" note="Income and employment details" />
            <.checklist_item label="Admin Review" note="Typically 1–2 business days" />
          </div>

          <.link navigate="/become-a-buyer"
            class="inline-block px-7 py-3 bg-[#FFD20A] text-[#181F27] rounded-xl font-bold text-sm hover:bg-[#E6BD09] active:scale-95 transition-all">
            Start Application →
          </.link>
        </div>
      </div>
    </div>
    """
  end

  attr :label, :string, required: true
  attr :value, :string, required: true
  attr :icon, :string, required: true

  defp stat_card(assigns) do
    ~H"""
    <div class="bg-white rounded-2xl border border-gray-100 p-5 flex flex-col gap-1">
      <span class="text-2xl">{@icon}</span>
      <span class="text-2xl font-bold text-gray-900">{@value}</span>
      <span class="text-xs text-gray-500 font-medium">{@label}</span>
    </div>
    """
  end

  attr :label, :string, required: true
  attr :note, :string, required: true

  defp checklist_item(assigns) do
    ~H"""
    <div class="flex items-center gap-3">
      <div class="w-5 h-5 rounded-full border-2 border-gray-200 flex items-center justify-center shrink-0">
        <div class="w-2.5 h-2.5 rounded-full bg-gray-300"></div>
      </div>
      <div>
        <span class="text-sm font-semibold text-gray-800">{@label}</span>
        <span class="text-sm text-gray-400"> — {@note}</span>
      </div>
    </div>
    """
  end

  attr :icon, :string, required: true
  attr :label, :string, required: true
  attr :done, :boolean, required: true
  attr :active, :boolean, default: false

  defp timeline_step(assigns) do
    ~H"""
    <div class="flex items-center gap-3">
      <div class={[
        "w-7 h-7 rounded-full flex items-center justify-center text-xs font-bold shrink-0",
        cond do
          @done   -> "bg-green-500 text-white"
          @active -> "bg-blue-500 text-white"
          true    -> "bg-gray-100 text-gray-400"
        end
      ]}>
        {@icon}
      </div>
      <span class={[
        "text-sm",
        cond do
          @done   -> "text-gray-700 font-semibold"
          @active -> "text-blue-700 font-semibold"
          true    -> "text-gray-400"
        end
      ]}>
        {@label}
      </span>
    </div>
    """
  end
end
