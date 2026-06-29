defmodule BdlWeb.DashboardLive do
  use BdlWeb, :live_view

  alias Bdl.Accounts.BuyerApplication
  alias Bdl.Accounts.SellerProfile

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
          buyer_app = load_buyer_application(user.id)
          seller_profile = load_seller_profile(user.id)
          seller_draft = load_seller_draft(user.id)
          seller_properties = load_seller_properties(user.id)

          assign(socket,
            page_title: "Dashboard",
            buyer_application: buyer_app,
            seller_profile: seller_profile,
            seller_draft: seller_draft,
            seller_properties: seller_properties,
            portal_tab: :buyer
          )
      end

    {:ok, socket}
  end

  @impl true
  def handle_event("switch_portal", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, portal_tab: String.to_existing_atom(tab))}
  end

  @impl true
  def handle_event("discard_and_start_new", _params, socket) do
    case socket.assigns[:seller_draft] do
      nil -> :ok
      draft -> Ash.destroy(draft, authorize?: false)
    end
    {:noreply,
     socket
     |> assign(seller_draft: nil)
     |> push_navigate(to: ~p"/list-property")}
  end

  defp load_buyer_application(user_id) do
    BuyerApplication
    |> Ash.Query.for_read(:get_by_user, %{user_id: user_id})
    |> Ash.read_one(authorize?: false)
    |> case do
      {:ok, app} -> app
      _ -> nil
    end
  end

  defp load_seller_profile(user_id) do
    SellerProfile
    |> Ash.Query.for_read(:get_by_user, %{user_id: user_id})
    |> Ash.read_one(authorize?: false)
    |> case do
      {:ok, sp} -> sp
      _ -> nil
    end
  end

  defp load_seller_properties(user_id) do
    Bdl.Properties.Property
    |> Ash.Query.for_read(:by_seller, %{seller_id: user_id})
    |> Ash.read(authorize?: false)
    |> case do
      {:ok, props} -> props
      _ -> []
    end
  end

  defp load_seller_draft(user_id) do
    Bdl.Properties.PropertyDraft
    |> Ash.Query.for_read(:by_seller, %{seller_id: user_id})
    |> Ash.read_one(authorize?: false)
    |> case do
      {:ok, draft} -> draft
      _ -> nil
    end
  end

  # ── Render ────────────────────────────────────────────────────────────────

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-[#F2F1ED]">

      <%!-- Header strip --%>
      <div class="bg-[#181F27] text-white mt-16 border-b border-gray-700">
        <div class="max-w-5xl mx-auto px-4 py-5 flex items-center justify-between">
          <div>
            <h1 class="text-xl font-bold">Welcome back, {@current_user.first_name}!</h1>
            <p class="text-sm text-gray-400 mt-0.5 capitalize">
              {@current_user.role |> to_string() |> String.replace("_", " ")}
            </p>
          </div>
          <%!-- Single-role badges --%>
          <div :if={@current_user.role not in [:buyer_seller]} class="flex items-center gap-2">
            <span :if={@current_user.role == :buyer} class="px-3 py-1 bg-blue-500/20 text-blue-300 rounded-full text-xs font-semibold border border-blue-500/30">
              Buyer
            </span>
            <span :if={@current_user.role == :seller} class="px-3 py-1 bg-green-500/20 text-green-300 rounded-full text-xs font-semibold border border-green-500/30">
              Seller
            </span>
          </div>
          <%!-- buyer_seller: tab switcher --%>
          <div :if={@current_user.role == :buyer_seller} class="flex items-center gap-1 bg-white/10 rounded-xl p-1">
            <button
              phx-click="switch_portal"
              phx-value-tab="buyer"
              class={[
                "px-4 py-1.5 rounded-lg text-sm font-semibold transition-all",
                if(@portal_tab == :buyer,
                  do: "bg-blue-500 text-white shadow-sm",
                  else: "text-blue-200 hover:text-white hover:bg-white/10")
              ]}
            >
              Buyer Portal
            </button>
            <button
              phx-click="switch_portal"
              phx-value-tab="seller"
              class={[
                "px-4 py-1.5 rounded-lg text-sm font-semibold transition-all",
                if(@portal_tab == :seller,
                  do: "bg-green-500 text-white shadow-sm",
                  else: "text-green-200 hover:text-white hover:bg-white/10")
              ]}
            >
              Seller Portal
            </button>
          </div>
        </div>
      </div>

      <div class="max-w-5xl mx-auto px-4 py-8 space-y-8">

        <%!-- ════════════════════════════════════════════════════════════════
             USER (no role yet) — Onboarding CTAs
        ═══════════════════════════════════════════════════════════════════ --%>
        <div :if={@current_user.role == :user}>
          <.user_dashboard buyer_application={@buyer_application} />
        </div>

        <%!-- ════════════════════════════════════════════════════════════════
             BUYER DASHBOARD
             :buyer  → always shown
             :buyer_seller → only when portal_tab == :buyer
        ═══════════════════════════════════════════════════════════════════ --%>
        <div :if={@current_user.role == :buyer or (@current_user.role == :buyer_seller and @portal_tab == :buyer)}>
          <.buyer_dashboard buyer_application={@buyer_application} role={@current_user.role} />
        </div>

        <%!-- ════════════════════════════════════════════════════════════════
             SELLER DASHBOARD
             :seller → always shown
             :buyer_seller → only when portal_tab == :seller
        ═══════════════════════════════════════════════════════════════════ --%>
        <div :if={@current_user.role == :seller or (@current_user.role == :buyer_seller and @portal_tab == :seller)}>
          <.seller_dashboard seller_profile={@seller_profile} seller_draft={@seller_draft} seller_properties={@seller_properties} />
        </div>

      </div>
    </div>
    """
  end

  # ══════════════════════════════════════════════════════════════════════════
  # USER DASHBOARD
  # ══════════════════════════════════════════════════════════════════════════

  attr :buyer_application, :any, default: nil

  defp user_dashboard(assigns) do
    ~H"""
    <div class="space-y-5">
      <%!-- Become a Buyer card --%>
      <div :if={is_nil(@buyer_application)}>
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
                Start Buyer Application →
              </.link>
            </div>
          </div>
        </div>
      </div>

      <%!-- Draft --%>
      <div :if={@buyer_application && @buyer_application.status == :draft}>
        <div class="bg-white rounded-2xl border border-gray-100 p-8">
          <div class="flex items-center gap-3 mb-4">
            <div class="w-10 h-10 rounded-full bg-yellow-100 flex items-center justify-center text-xl">📝</div>
            <div>
              <h2 class="text-lg font-bold text-gray-900">Application In Progress</h2>
              <p class="text-sm text-gray-500">Pick up where you left off.</p>
            </div>
          </div>
          <.link navigate="/become-a-buyer"
            class="inline-block px-6 py-2.5 bg-[#FFD20A] text-[#181F27] rounded-xl font-bold text-sm hover:bg-[#E6BD09] transition-colors">
            Continue Application →
          </.link>
        </div>
      </div>

      <%!-- Pending review --%>
      <div :if={@buyer_application && @buyer_application.status == :pending_review}>
        <div class="bg-white rounded-2xl border border-gray-100 overflow-hidden">
          <div class="bg-gradient-to-r from-blue-600 to-blue-500 px-8 py-6 text-white">
            <div class="flex items-center gap-3">
              <div class="w-10 h-10 rounded-full bg-white/20 flex items-center justify-center text-xl">⏳</div>
              <div>
                <h2 class="text-lg font-bold">Purchase Profile Under Review</h2>
                <p class="text-sm text-blue-100">Our team is verifying your information</p>
              </div>
            </div>
          </div>
          <div class="px-8 py-6">
            <p class="text-sm text-gray-600 mb-6">We typically review applications within 1–2 business days.</p>
            <div class="space-y-4">
              <.timeline_step icon="✓" label="Application Submitted" done={true} />
              <.timeline_step icon="●" label="Identity Verification" done={false} active={true} />
              <.timeline_step icon="○" label="Financial Review" done={false} active={false} />
              <.timeline_step icon="○" label="Approval" done={false} active={false} />
            </div>
          </div>
        </div>
      </div>

      <%!-- Rejected --%>
      <div :if={@buyer_application && @buyer_application.status == :rejected}>
        <div class="bg-white rounded-2xl border border-red-200 p-8">
          <div class="flex items-start gap-4">
            <div class="w-12 h-12 rounded-full bg-red-100 flex items-center justify-center text-2xl shrink-0">✕</div>
            <div>
              <h2 class="text-lg font-bold text-gray-900 mb-1">Application Not Approved</h2>
              <p class="text-sm text-gray-600 mb-4">Contact support for more information or re-apply.</p>
              <.link navigate="/become-a-buyer"
                class="inline-block px-5 py-2 bg-[#181F27] text-white rounded-xl font-semibold text-sm hover:bg-[#303E4E] transition-colors">
                Re-apply
              </.link>
            </div>
          </div>
        </div>
      </div>

      <%!-- Become a Seller CTA --%>
      <div class="bg-white rounded-2xl border border-gray-100 p-6 flex items-center justify-between gap-4">
        <div class="flex items-center gap-4">
          <div class="w-11 h-11 rounded-xl bg-[#FFFCE8] border border-[#FFD20A]/30 flex items-center justify-center text-xl shrink-0">🏠</div>
          <div>
            <p class="text-sm font-semibold text-gray-900">Want to list properties?</p>
            <p class="text-sm text-gray-500">Become a seller and reach thousands of buyers.</p>
          </div>
        </div>
        <.link navigate="/become-a-seller" class="shrink-0 px-5 py-2 bg-[#181F27] text-white rounded-xl font-bold text-sm hover:bg-[#303E4E] transition-colors">
          Become a Seller
        </.link>
      </div>
    </div>
    """
  end

  # ══════════════════════════════════════════════════════════════════════════
  # BUYER DASHBOARD
  # ══════════════════════════════════════════════════════════════════════════

  attr :buyer_application, :any, default: nil
  attr :role, :atom, required: true

  defp buyer_dashboard(assigns) do
    ~H"""
    <div>
      <%!-- Section header --%>
      <div class="flex items-center gap-3 mb-5">
        <div class="w-8 h-8 rounded-lg bg-blue-100 flex items-center justify-center">
          <svg class="w-4 h-4 text-blue-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M16 11V7a4 4 0 00-8 0v4M5 9h14l1 12H4L5 9z" />
          </svg>
        </div>
        <h2 class="text-lg font-bold text-gray-900">Buyer Portal</h2>
      </div>

      <%!-- Stats grid --%>
      <div class="grid grid-cols-2 md:grid-cols-4 gap-4 mb-6">
        <.stat_card label="Active Bids" value="0" icon="⚡" color="blue" />
        <.stat_card label="Saved Properties" value="0" icon="❤️" color="red" />
        <.stat_card label="Won Auctions" value="0" icon="🏆" color="yellow" />
        <.stat_card label="Bids History" value="0" icon="📋" color="gray" />
      </div>

      <%!-- Active Bids placeholder --%>
      <div class="bg-white rounded-2xl border border-gray-100 p-6 mb-5">
        <div class="flex items-center gap-3 mb-4">
          <svg class="w-5 h-5 text-blue-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 10V3L4 14h7v7l9-11h-7z" />
          </svg>
          <h3 class="text-base font-semibold text-gray-900">Active Bids</h3>
        </div>
        <div class="text-center py-8 text-gray-400">
          <div class="text-3xl mb-2">⚡</div>
          <p class="text-sm font-medium text-gray-500">No active bids</p>
          <p class="text-xs text-gray-400 mt-1">Browse properties to start bidding</p>
          <.link navigate="/" class="inline-block mt-4 px-5 py-2 bg-[#FFD20A] text-[#181F27] rounded-xl font-bold text-sm hover:bg-[#E6BD09] transition-colors">
            Browse Properties
          </.link>
        </div>
      </div>

      <%!-- Saved Properties placeholder --%>
      <div class="bg-white rounded-2xl border border-gray-100 p-6 mb-5">
        <div class="flex items-center gap-3 mb-4">
          <svg class="w-5 h-5 text-red-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M4.318 6.318a4.5 4.5 0 000 6.364L12 20.364l7.682-7.682a4.5 4.5 0 00-6.364-6.364L12 7.636l-1.318-1.318a4.5 4.5 0 00-6.364 0z" />
          </svg>
          <h3 class="text-base font-semibold text-gray-900">Saved Properties</h3>
        </div>
        <div class="text-center py-6 text-gray-400">
          <p class="text-sm">No saved properties yet.</p>
        </div>
      </div>

      <%!-- Purchase Profile card --%>
      <div class="bg-white rounded-2xl border border-gray-100 p-6">
        <div class="flex items-center justify-between mb-4">
          <div class="flex items-center gap-3">
            <svg class="w-5 h-5 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M16 7a4 4 0 11-8 0 4 4 0 018 0zM12 14a7 7 0 00-7 7h14a7 7 0 00-7-7z" />
            </svg>
            <h3 class="text-base font-semibold text-gray-900">Purchase Profile</h3>
          </div>
          <span class="px-2.5 py-0.5 text-xs rounded-full bg-green-100 text-green-700 font-semibold">Approved</span>
        </div>
        <div class="grid grid-cols-2 gap-3">
          <.link navigate="/become-a-buyer" class="flex items-center gap-2 px-4 py-3 border border-gray-200 rounded-xl text-sm font-medium text-gray-700 hover:bg-gray-50 transition-colors">
            <svg class="w-4 h-4 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M16 7a4 4 0 11-8 0 4 4 0 018 0zM12 14a7 7 0 00-7 7h14a7 7 0 00-7-7z" />
            </svg>
            Personal Info
          </.link>
          <.link navigate="/profile" class="flex items-center gap-2 px-4 py-3 border border-gray-200 rounded-xl text-sm font-medium text-gray-700 hover:bg-gray-50 transition-colors">
            <svg class="w-4 h-4 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z" />
            </svg>
            Buyer Profile
          </.link>
        </div>
      </div>

      <%!-- Become a Seller CTA (only for :buyer, not :buyer_seller) --%>
      <div :if={@role == :buyer} class="mt-5 bg-white rounded-2xl border border-gray-100 p-6 flex items-center justify-between gap-4">
        <div class="flex items-center gap-4">
          <div class="w-11 h-11 rounded-xl bg-[#FFFCE8] border border-[#FFD20A]/30 flex items-center justify-center text-xl shrink-0">🏠</div>
          <div>
            <p class="text-sm font-semibold text-gray-900">Want to list properties?</p>
            <p class="text-sm text-gray-500">Become a seller and reach thousands of buyers.</p>
          </div>
        </div>
        <.link navigate="/become-a-seller" class="shrink-0 px-5 py-2 bg-[#181F27] text-white rounded-xl font-bold text-sm hover:bg-[#303E4E] transition-colors">
          Become a Seller
        </.link>
      </div>
    </div>
    """
  end

  # ══════════════════════════════════════════════════════════════════════════
  # SELLER DASHBOARD
  # ══════════════════════════════════════════════════════════════════════════

  attr :seller_profile, :any, default: nil
  attr :seller_draft, :any, default: nil
  attr :seller_properties, :list, default: []

  defp seller_dashboard(assigns) do
    status = if assigns.seller_profile, do: assigns.seller_profile.profile_status, else: "not_started"
    assigns = assign(assigns, :seller_status, status)

    ~H"""
    <div>
      <%!-- Section header --%>
      <div class="flex items-center gap-3 mb-5">
        <div class="w-8 h-8 rounded-lg bg-green-100 flex items-center justify-center">
          <svg class="w-4 h-4 text-green-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M3 12l2-2m0 0l7-7 7 7M5 10v10a1 1 0 001 1h3m10-11l2 2m-2-2v10a1 1 0 01-1 1h-3m-6 0a1 1 0 001-1v-4a1 1 0 011-1h2a1 1 0 011 1v4a1 1 0 001 1m-6 0h6" />
          </svg>
        </div>
        <h2 class="text-lg font-bold text-gray-900">Seller Portal</h2>
      </div>

      <%!-- NOT STARTED: onboarding CTA --%>
      <div :if={@seller_status == "not_started"}>
        <div class="bg-white rounded-2xl border border-gray-100 p-10 text-center">
          <div class="w-16 h-16 rounded-2xl bg-[#FFFCE8] border border-[#FFD20A]/30 flex items-center justify-center text-3xl mx-auto mb-5">🏠</div>
          <h3 class="text-xl font-bold text-gray-900 mb-2">Become a Seller on BDL</h3>
          <p class="text-sm text-gray-500 mb-6 max-w-sm mx-auto">
            List your properties and connect with verified buyers through our structured auction platform.
          </p>
          <div class="flex items-center justify-center gap-6 text-sm text-gray-600 mb-8">
            <div class="flex items-center gap-2">
              <div class="w-5 h-5 rounded-full bg-green-100 flex items-center justify-center">
                <svg class="w-3 h-3 text-green-600" fill="currentColor" viewBox="0 0 20 20">
                  <path fill-rule="evenodd" d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z" clip-rule="evenodd" />
                </svg>
              </div>
              Personal Address
            </div>
            <div class="flex items-center gap-2">
              <div class="w-5 h-5 rounded-full bg-green-100 flex items-center justify-center">
                <svg class="w-3 h-3 text-green-600" fill="currentColor" viewBox="0 0 20 20">
                  <path fill-rule="evenodd" d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z" clip-rule="evenodd" />
                </svg>
              </div>
              Identity Verification
            </div>
          </div>
          <.link navigate="/become-a-seller"
            class="inline-block px-8 py-3 bg-[#FFD20A] text-[#181F27] rounded-xl font-bold text-sm hover:bg-[#E6BD09] active:scale-95 transition-all shadow-sm">
            Start Seller Onboarding →
          </.link>
        </div>
      </div>

      <%!-- PARTIALLY STARTED: step1 done but not submitted --%>
      <div :if={@seller_profile && @seller_profile.step1_completed && !@seller_profile.step2_completed && @seller_status == "not_started"}>
        <div class="bg-white rounded-2xl border border-blue-200 p-8">
          <div class="flex items-center gap-4 mb-5">
            <div class="w-12 h-12 rounded-full bg-blue-100 flex items-center justify-center text-2xl shrink-0">📋</div>
            <div>
              <h3 class="text-lg font-bold text-gray-900">Finish Your Seller Application</h3>
              <p class="text-sm text-gray-500">You've completed step 1 — finish identity verification.</p>
            </div>
          </div>
          <div class="flex items-center gap-6 text-sm mb-6">
            <div class="flex items-center gap-2 text-green-600 font-medium">
              <div class="w-5 h-5 rounded-full bg-green-500 flex items-center justify-center">
                <svg class="w-3 h-3 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="3" d="M5 13l4 4L19 7" />
                </svg>
              </div>
              Personal Info
            </div>
            <div class="flex items-center gap-2 text-gray-400">
              <div class="w-5 h-5 rounded-full border-2 border-gray-300 flex items-center justify-center text-xs">○</div>
              Identity Verification
            </div>
          </div>
          <.link navigate="/become-a-seller"
            class="inline-block px-6 py-2.5 bg-[#FFD20A] text-[#181F27] rounded-xl font-bold text-sm hover:bg-[#E6BD09] transition-colors">
            Continue Seller Onboarding →
          </.link>
        </div>
      </div>

      <%!-- PENDING REVIEW --%>
      <div :if={@seller_status == "pending_review"}>
        <div class="bg-white rounded-2xl border border-gray-100 overflow-hidden">
          <div class="bg-gradient-to-r from-blue-600 to-blue-500 px-8 py-6 text-white">
            <div class="flex items-center gap-3">
              <div class="w-10 h-10 rounded-full bg-white/20 flex items-center justify-center">
                <svg class="w-5 h-5 animate-spin" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z" />
                </svg>
              </div>
              <div>
                <h3 class="text-lg font-bold">Application Under Review</h3>
                <div class="flex items-center gap-2 mt-1">
                  <span class="w-2 h-2 rounded-full bg-blue-300 animate-pulse"></span>
                  <span class="text-sm text-blue-100">Pending Review</span>
                </div>
              </div>
            </div>
          </div>
          <div class="px-8 py-5">
            <p class="text-sm text-gray-600">Reviews typically take 1–2 business days. We'll notify you by email when your profile is approved.</p>
          </div>
        </div>
      </div>

      <%!-- REJECTED --%>
      <div :if={@seller_status == "rejected"}>
        <div class="bg-white rounded-2xl border border-red-200 p-8">
          <div class="flex items-start gap-4">
            <div class="w-12 h-12 rounded-full bg-red-100 flex items-center justify-center text-2xl shrink-0">✕</div>
            <div>
              <h3 class="text-lg font-bold text-gray-900 mb-1">Application Not Approved</h3>
              <p class="text-sm text-gray-600 mb-4">
                Your seller application was not approved at this time. Please contact support or update and resubmit.
              </p>
              <.link navigate="/become-a-seller"
                class="inline-block px-5 py-2 bg-[#181F27] text-white rounded-xl font-semibold text-sm hover:bg-[#303E4E] transition-colors">
                Update & Resubmit →
              </.link>
            </div>
          </div>
        </div>
      </div>

      <%!-- APPROVED: full seller dashboard --%>
      <div :if={@seller_status == "approved"}>
        <%!-- Stats grid --%>
        <div class="grid grid-cols-2 md:grid-cols-4 gap-4 mb-6">
          <.stat_card label="Active Listings" value={to_string(Enum.count(@seller_properties, &(&1.status == "active")))} icon="🏠" color="green" />
          <.stat_card label="Pending Review" value={to_string(Enum.count(@seller_properties, &(&1.status == "pending_review")))} icon="⏳" color="yellow" />
          <.stat_card label="Bids Received" value="0" icon="⚡" color="blue" />
          <.stat_card label="Properties Sold" value={to_string(Enum.count(@seller_properties, &(&1.status == "sold")))} icon="✓" color="gray" />
        </div>

        <%!-- My Properties --%>
        <div class="bg-white rounded-2xl border border-gray-100 p-6 mb-5">
          <div class="flex items-center justify-between mb-5">
            <div class="flex items-center gap-3">
              <svg class="w-5 h-5 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 21V5a2 2 0 00-2-2H7a2 2 0 00-2 2v16m14 0h2m-2 0h-5m-9 0H3m2 0h5M9 7h1m-1 4h1m4-4h1m-1 4h1m-5 10v-5a1 1 0 011-1h2a1 1 0 011 1v5m-4 0h4" />
              </svg>
              <h3 class="text-base font-semibold text-gray-900">My Properties</h3>
            </div>
            <%!-- No draft: navigate directly. Has draft: open choice modal. --%>
            <.link :if={is_nil(@seller_draft)} navigate={~p"/list-property"}
              class="px-4 py-2 bg-[#FFD20A] text-[#181F27] rounded-xl font-bold text-sm hover:bg-[#E6BD09] transition-colors">
              + Register New Property
            </.link>
            <button :if={@seller_draft}
              phx-click={JS.show(to: "#confirm-new-modal")}
              class="px-4 py-2 bg-[#FFD20A] text-[#181F27] rounded-xl font-bold text-sm hover:bg-[#E6BD09] transition-colors">
              + Register New Property
            </button>
          </div>

          <%!-- Resume draft banner --%>
          <div :if={@seller_draft} class="mb-4 bg-[#FFFCE8] border border-[#FFD20A]/50 rounded-xl p-4 flex items-center justify-between gap-4">
            <div class="flex items-center gap-3">
              <span class="text-2xl">📝</span>
              <div>
                <p class="text-sm font-semibold text-[#181F27]">You have an unfinished listing</p>
                <p class="text-xs text-gray-500 mt-0.5">
                  Saved through step {@seller_draft.current_step} of 8 — pick up where you left off
                </p>
              </div>
            </div>
            <.link navigate={~p"/list-property"} class="px-4 py-2 bg-[#FFD20A] text-[#181F27] rounded-xl font-bold text-sm hover:bg-[#E6BD09] transition-colors whitespace-nowrap">
              Resume →
            </.link>
          </div>

          <%!-- Property rows --%>
          <div :if={Enum.any?(@seller_properties)} class="space-y-3">
            <div :for={prop <- @seller_properties}
              class="flex items-center justify-between gap-4 p-4 border border-gray-100 rounded-xl hover:bg-gray-50 transition-colors">
              <div class="flex items-center gap-3 min-w-0">
                <div class="w-10 h-10 rounded-lg bg-gray-100 flex items-center justify-center text-lg shrink-0">🏠</div>
                <div class="min-w-0">
                  <p class="text-sm font-semibold text-gray-900 truncate">{prop.title}</p>
                  <p class="text-xs text-gray-500 truncate">{prop.address}, {prop.city}, {prop.state} {prop.zip}</p>
                </div>
              </div>
              <div class="flex items-center gap-3 shrink-0">
                <span class={[
                  "px-2.5 py-0.5 text-xs rounded-full font-semibold",
                  case prop.status do
                    "active"         -> "bg-green-100 text-green-700"
                    "pending_review" -> "bg-yellow-100 text-yellow-700"
                    "sold"           -> "bg-gray-100 text-gray-600"
                    _                -> "bg-gray-100 text-gray-600"
                  end
                ]}>
                  {prop.status |> String.replace("_", " ") |> String.capitalize()}
                </span>
                <.link navigate={~p"/properties/#{prop.id}"}
                  class="text-xs font-semibold text-[#181F27] hover:underline">
                  View →
                </.link>
              </div>
            </div>
          </div>

          <%!-- Empty state --%>
          <div :if={Enum.empty?(@seller_properties)} class="text-center py-8 text-gray-400">
            <div class="text-3xl mb-2">🏠</div>
            <p class="text-sm font-medium text-gray-500">No properties registered yet</p>
            <p class="text-xs text-gray-400 mt-1">Register your first property to start receiving bids</p>
          </div>
        </div>

        <%!-- Flex Offers --%>
        <div class="bg-white rounded-2xl border border-gray-100 p-6">
          <div class="flex items-center gap-3 mb-5">
            <svg class="w-5 h-5 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z" />
            </svg>
            <h3 class="text-base font-semibold text-gray-900">Flex Offers Received</h3>
          </div>
          <div class="text-center py-6 text-gray-400">
            <p class="text-sm">No flex offers yet.</p>
          </div>
        </div>
      </div>

      <%!-- ── New Property Choice Modal (only rendered when a draft exists) ── --%>
      <div :if={@seller_draft} id="confirm-new-modal"
        class="hidden fixed inset-0 z-50 flex items-center justify-center p-4"
        role="dialog" aria-modal="true">

        <%!-- Backdrop --%>
        <div class="absolute inset-0 bg-black/50"
          phx-click={JS.hide(to: "#confirm-new-modal")}></div>

        <%!-- Card --%>
        <div class="relative w-full max-w-md bg-white rounded-2xl shadow-2xl p-6 z-10">

          <%!-- Close button --%>
          <button class="absolute top-4 right-4 text-gray-400 hover:text-gray-700 transition-colors"
            phx-click={JS.hide(to: "#confirm-new-modal")}>
            <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12"/>
            </svg>
          </button>

          <div class="flex items-center gap-3 mb-6">
            <div class="w-10 h-10 rounded-full bg-yellow-100 flex items-center justify-center text-xl shrink-0">📝</div>
            <div>
              <h3 class="text-base font-bold text-gray-900">You have an unfinished listing</h3>
              <p class="text-sm text-gray-500">What would you like to do?</p>
            </div>
          </div>

          <div class="space-y-3">
            <%!-- Resume --%>
            <.link navigate={~p"/list-property"}
              class="flex items-center gap-4 w-full p-4 border-2 border-[#FFD20A] rounded-xl hover:bg-[#FFFCE8] transition-colors group">
              <div class="w-9 h-9 rounded-lg bg-[#FFD20A] flex items-center justify-center shrink-0">
                <svg class="w-4 h-4 text-[#181F27]" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M14.752 11.168l-3.197-2.132A1 1 0 0010 9.87v4.263a1 1 0 001.555.832l3.197-2.132a1 1 0 000-1.664z"/>
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M21 12a9 9 0 11-18 0 9 9 0 0118 0z"/>
                </svg>
              </div>
              <div class="text-left">
                <p class="text-sm font-bold text-gray-900">Resume my draft</p>
                <p class="text-xs text-gray-500 mt-0.5">Continue from step {@seller_draft.current_step} of 8</p>
              </div>
            </.link>

            <%!-- Start fresh --%>
            <button phx-click="discard_and_start_new"
              class="flex items-center gap-4 w-full p-4 border border-gray-200 rounded-xl hover:bg-gray-50 transition-colors">
              <div class="w-9 h-9 rounded-lg bg-gray-100 flex items-center justify-center shrink-0">
                <svg class="w-4 h-4 text-gray-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 4v16m8-8H4"/>
                </svg>
              </div>
              <div class="text-left">
                <p class="text-sm font-bold text-gray-900">Start a new listing</p>
                <p class="text-xs text-gray-500 mt-0.5">Your current draft will be discarded</p>
              </div>
            </button>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # ══════════════════════════════════════════════════════════════════════════
  # Shared components
  # ══════════════════════════════════════════════════════════════════════════

  attr :label, :string, required: true
  attr :value, :string, required: true
  attr :icon, :string, required: true
  attr :color, :string, default: "gray"

  defp stat_card(assigns) do
    color_map = %{
      "blue"   => "text-blue-600",
      "green"  => "text-green-600",
      "yellow" => "text-yellow-600",
      "red"    => "text-red-500",
      "gray"   => "text-gray-700"
    }
    assigns = assign(assigns, :value_class, Map.get(color_map, assigns.color, "text-gray-700"))

    ~H"""
    <div class="bg-white rounded-2xl border border-gray-100 p-5 flex flex-col gap-2">
      <span class="text-2xl">{@icon}</span>
      <span class={["text-3xl font-bold", @value_class]}>{@value}</span>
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
