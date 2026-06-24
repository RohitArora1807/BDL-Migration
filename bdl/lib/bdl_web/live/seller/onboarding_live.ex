defmodule BdlWeb.Seller.OnboardingLive do
  use BdlWeb, :live_view

  require Logger

  alias Bdl.Accounts.SellerProfile
  alias Bdl.Accounts.BuyerApplication

  @countries [
    {"US", "United States"},
    {"CA", "Canada"},
    {"GB", "United Kingdom"},
    {"AU", "Australia"},
    {"IN", "India"},
    {"DE", "Germany"},
    {"FR", "France"},
    {"MX", "Mexico"},
    {"other", "Other"}
  ]

  # ── Mount ─────────────────────────────────────────────────────────────────

  @impl true
  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    seller_profile = load_seller_profile(user.id)
    buyer_app = load_buyer_application(user.id)

    initial_step = if seller_profile && seller_profile.step1_completed, do: 2, else: 1
    stripe_status = derive_stripe_status(seller_profile, buyer_app)

    {:ok,
     assign(socket,
       page_title: "Become a Seller",
       step: initial_step,
       seller_profile: seller_profile,
       buyer_app: buyer_app,
       form: init_address_form(user, buyer_app),
       countries: @countries,
       errors: %{},
       submitting: false,
       stripe_pk: Application.get_env(:stripity_stripe, :publishable_key, ""),
       stripe_verification_status: stripe_status,
       stripe_session_id:
         seller_profile && seller_profile.stripe_verification_session_id
     )}
  end

  # ── Event handlers: Step 1 ────────────────────────────────────────────────

  @impl true
  def handle_event("change_address", %{"address" => params}, socket) do
    {:noreply, assign(socket, form: params, errors: %{})}
  end

  @impl true
  def handle_event("save_step1", %{"address" => params}, socket) do
    errors = validate_address(params)

    if map_size(errors) > 0 do
      {:noreply, assign(socket, errors: errors, form: params)}
    else
      case persist_step1(socket, params) do
        {:ok, socket} ->
          {:noreply, assign(socket, errors: %{}, step: 2)}

        {:error, msg} ->
          {:noreply, assign(socket, errors: %{"base" => msg}, form: params)}
      end
    end
  end

  # ── Event handlers: Step 2 ────────────────────────────────────────────────

  @impl true
  def handle_event("start_identity_verify", _params, socket) do
    result =
      try do
        Stripe.Identity.VerificationSession.create(%{type: "document"})
      rescue
        e -> {:error, %{message: Exception.message(e)}}
      end

    case result do
      {:ok, session} ->
        socket =
          socket
          |> assign(
            stripe_session_id: session.id,
            stripe_verification_status: :pending
          )
          |> push_event("start_stripe_identity", %{client_secret: session.client_secret})

        {:noreply, socket}

      {:error, %Stripe.Error{} = err} ->
        Logger.error("[SellerStripeIdentity] #{inspect(err)}")
        {:noreply,
         assign(socket, errors: %{"base" => err.message || "Failed to start verification"})}

      {:error, _err} ->
        {:noreply,
         assign(socket, errors: %{"base" => "Failed to start verification. Please try again."})}
    end
  end

  @impl true
  def handle_event("identity_result", %{"status" => status}, socket) do
    new_status =
      case status do
        "submitted" -> :pending
        "cancelled" -> socket.assigns.stripe_verification_status
        _ -> :failed
      end

    socket =
      socket
      |> assign(stripe_verification_status: new_status, errors: %{})
      |> persist_stripe_identity()

    {:noreply, socket}
  end

  @impl true
  def handle_event("refresh_identity_status", _params, socket) do
    session_id = socket.assigns.stripe_session_id

    socket =
      if session_id do
        case Stripe.Identity.VerificationSession.retrieve(session_id) do
          {:ok, session} ->
            new_status =
              case session.status do
                "verified" -> :verified
                "requires_input" -> :failed
                "processing" -> :pending
                _ -> socket.assigns.stripe_verification_status
              end

            socket
            |> assign(stripe_verification_status: new_status)
            |> persist_stripe_identity()

          _ ->
            socket
        end
      else
        socket
      end

    {:noreply, socket}
  end

  @impl true
  def handle_event("submit_seller_profile", _params, socket) do
    if socket.assigns.stripe_verification_status == :verified do
      case socket.assigns.seller_profile do
        nil ->
          {:noreply, assign(socket, errors: %{"base" => "Please complete step 1 first."})}

        sp ->
          sp
          |> Ash.Changeset.for_update(:submit, %{})
          |> Ash.update(authorize?: false)
          |> case do
            {:ok, _} ->
              {:noreply, push_navigate(socket, to: "/dashboard")}

            {:error, _} ->
              {:noreply,
               assign(socket, errors: %{"base" => "Submission failed. Please try again."})}
          end
      end
    else
      {:noreply,
       assign(socket, errors: %{"base" => "Please complete identity verification first."})}
    end
  end

  @impl true
  def handle_event("prev_step", _params, socket) do
    {:noreply, assign(socket, step: 1, errors: %{})}
  end

  # ── Template ──────────────────────────────────────────────────────────────

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-[#FAFAFA]">

      <%!-- Dark header --%>
      <div class="bg-[#181F27] border-b border-gray-700 shadow-sm mt-16">
        <div class="max-w-2xl mx-auto px-6 py-5">
          <h1 class="text-xl font-bold text-white">Become a Seller</h1>
          <p class="text-sm text-gray-400 mt-0.5">List properties and connect with buyers on BDL</p>
        </div>
      </div>

      <div class="max-w-2xl mx-auto px-6 py-8">

        <%!-- ── Submitted / pending review ── --%>
        <div :if={@seller_profile && @seller_profile.profile_status == "pending_review"}>
          <div class="bg-white rounded-2xl shadow-sm border border-gray-100 overflow-hidden">
            <div class="bg-gradient-to-r from-blue-600 to-blue-500 px-6 py-5 flex items-center gap-4">
              <div class="w-12 h-12 rounded-full bg-white/20 flex items-center justify-center shrink-0">
                <svg class="w-7 h-7 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z" />
                </svg>
              </div>
              <div>
                <h2 class="text-lg font-bold text-white">Seller Profile Under Review</h2>
                <p class="text-blue-100 text-sm mt-0.5">Our team is verifying your information</p>
              </div>
            </div>
            <div class="px-6 py-6">
              <p class="text-gray-600 text-sm mb-6">
                We typically review seller applications within 1–2 business days.
                You'll receive a notification once a decision is made.
              </p>
              <div class="space-y-3">
                <div class="flex items-center gap-3">
                  <div class="w-7 h-7 rounded-full bg-green-500 flex items-center justify-center shrink-0">
                    <svg class="w-4 h-4 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2.5" d="M5 13l4 4L19 7" />
                    </svg>
                  </div>
                  <span class="text-sm font-medium text-gray-800">Application Submitted</span>
                </div>
                <div class="flex items-center gap-3">
                  <div class="w-7 h-7 rounded-full bg-blue-500 flex items-center justify-center shrink-0 animate-pulse">
                    <div class="w-2.5 h-2.5 rounded-full bg-white"></div>
                  </div>
                  <span class="text-sm font-medium text-blue-700">Identity Verification</span>
                </div>
                <div class="flex items-center gap-3">
                  <div class="w-7 h-7 rounded-full bg-gray-200 flex items-center justify-center shrink-0">
                    <div class="w-2.5 h-2.5 rounded-full bg-gray-400"></div>
                  </div>
                  <span class="text-sm text-gray-500">Admin Approval</span>
                </div>
              </div>
              <div class="mt-6">
                <.link navigate="/dashboard"
                  class="inline-flex items-center gap-2 px-5 py-2.5 bg-[#181F27] text-white rounded-xl text-sm font-semibold hover:bg-[#303E4E] transition-colors">
                  ← Back to Dashboard
                </.link>
              </div>
            </div>
          </div>
        </div>

        <%!-- ── Approved ── --%>
        <div :if={@seller_profile && @seller_profile.profile_status == "approved"}>
          <div class="bg-white rounded-2xl shadow-sm border border-gray-100 overflow-hidden">
            <div class="bg-gradient-to-r from-green-600 to-green-500 px-6 py-5 flex items-center gap-4">
              <div class="w-12 h-12 rounded-full bg-white/20 flex items-center justify-center shrink-0">
                <svg class="w-7 h-7 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2.5" d="M5 13l4 4L19 7" />
                </svg>
              </div>
              <div>
                <h2 class="text-lg font-bold text-white">Seller Profile Approved</h2>
                <p class="text-green-100 text-sm mt-0.5">You're ready to list properties</p>
              </div>
            </div>
            <div class="px-6 py-6">
              <p class="text-gray-600 text-sm mb-6">
                Your seller profile has been approved. Head to your dashboard to start listing properties.
              </p>
              <.link navigate="/dashboard"
                class="inline-flex items-center gap-2 px-5 py-2.5 bg-[#FFD20A] text-[#181F27] rounded-xl text-sm font-bold hover:bg-[#E6BD09] transition-colors">
                Go to Seller Dashboard →
              </.link>
            </div>
          </div>
        </div>

        <%!-- ── Rejected — allow resubmission ── --%>
        <div :if={@seller_profile && @seller_profile.profile_status == "rejected"}>
          <div class="mb-6 bg-red-50 border border-red-200 rounded-xl px-5 py-4">
            <p class="text-sm font-semibold text-red-800 mb-1">Seller Profile Rejected</p>
            <p class="text-sm text-red-700">
              Your previous application was not approved.
              You may update your details and resubmit below.
            </p>
          </div>
        </div>

        <%!-- ── Onboarding steps (not_started or rejected = allow form) ── --%>
        <div :if={is_nil(@seller_profile) || @seller_profile.profile_status in ["not_started", "rejected"]}>

        <%!-- Step indicator --%>
        <div class="flex items-center gap-3 mb-8">
          <.step_dot number={1} active={@step == 1} done={@step > 1} label="Address" />
          <div class="flex-1 h-px bg-gray-200"></div>
          <.step_dot number={2} active={@step == 2} done={false} label="Verify Identity" />
        </div>

        <%!-- Base error --%>
        <div
          :if={@errors["base"]}
          class="mb-5 bg-red-50 border border-red-200 text-red-700 rounded-xl px-4 py-3 text-sm"
        >
          {@errors["base"]}
        </div>

        <%!-- ─────────── Step 1: Address ─────────────────────────────────────── --%>
        <div :if={@step == 1}>
          <div class="bg-white rounded-2xl shadow-sm border border-gray-100 overflow-hidden">

            <div class="px-6 py-5 border-b border-gray-100">
              <h2 class="text-base font-semibold text-gray-900">Your Address</h2>
              <p class="text-sm text-gray-500 mt-0.5">
                This address will be shown on your seller profile.
              </p>
              <div
                :if={@buyer_app && @buyer_app.address_line1 && @buyer_app.address_line1 != ""}
                class="mt-2 inline-flex items-center gap-1.5 text-xs text-blue-600 bg-blue-50 border border-blue-100 rounded-full px-2.5 py-0.5"
              >
                <svg class="w-3 h-3" fill="currentColor" viewBox="0 0 20 20">
                  <path fill-rule="evenodd" d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7-4a1 1 0 11-2 0 1 1 0 012 0zM9 9a1 1 0 000 2v3a1 1 0 001 1h1a1 1 0 100-2v-3a1 1 0 00-1-1H9z" clip-rule="evenodd" />
                </svg>
                Pre-filled from your buyer profile
              </div>
            </div>

            <form
              phx-submit="save_step1"
              phx-change="change_address"
              class="px-6 py-6 space-y-5"
            >
              <%!-- Address line 1 --%>
              <div>
                <label class="block text-sm font-medium text-gray-700 mb-2">
                  Street Address <span class="text-red-400">*</span>
                </label>
                <input
                  type="text"
                  name="address[address_line1]"
                  value={@form["address_line1"]}
                  placeholder="123 Main St"
                  class={input_class(@errors["address_line1"])}
                />
                <.field_error error={@errors["address_line1"]} />
              </div>

              <%!-- Address line 2 --%>
              <div>
                <label class="block text-sm font-medium text-gray-700 mb-2">
                  Apt / Suite / Unit
                  <span class="ml-1 text-xs font-normal text-gray-600">optional</span>
                </label>
                <input
                  type="text"
                  name="address[address_line2]"
                  value={@form["address_line2"]}
                  placeholder="Apt 4B"
                  class={input_class(nil)}
                />
              </div>

              <%!-- City + State --%>
              <div class="grid grid-cols-2 gap-4">
                <div>
                  <label class="block text-sm font-medium text-gray-700 mb-2">
                    City <span class="text-red-400">*</span>
                  </label>
                  <input
                    type="text"
                    name="address[city]"
                    value={@form["city"]}
                    placeholder="Austin"
                    class={input_class(@errors["city"])}
                  />
                  <.field_error error={@errors["city"]} />
                </div>
                <div>
                  <label class="block text-sm font-medium text-gray-700 mb-2">
                    State / Province <span class="text-red-400">*</span>
                  </label>
                  <input
                    type="text"
                    name="address[state]"
                    value={@form["state"]}
                    placeholder="TX"
                    class={input_class(@errors["state"])}
                  />
                  <.field_error error={@errors["state"]} />
                </div>
              </div>

              <%!-- ZIP + Country --%>
              <div class="grid grid-cols-2 gap-4">
                <div>
                  <label class="block text-sm font-medium text-gray-700 mb-2">
                    ZIP / Postal Code <span class="text-red-400">*</span>
                  </label>
                  <input
                    type="text"
                    name="address[zip_code]"
                    value={@form["zip_code"]}
                    placeholder="78701"
                    class={input_class(@errors["zip_code"])}
                  />
                  <.field_error error={@errors["zip_code"]} />
                </div>
                <div>
                  <label for="seller-country" class="block text-sm font-medium text-gray-700 mb-2">Country</label>
                  <select
                    id="seller-country"
                    name="address[country]"
                    class={input_class(nil)}
                  >
                    <option :for={{code, label} <- @countries} value={code} selected={@form["country"] == code}>
                      {label}
                    </option>
                  </select>
                </div>
              </div>

              <%!-- Footer --%>
              <div class="pt-2 flex justify-end">
                <button
                  type="submit"
                  class="px-8 py-2.5 bg-[#FFD20A] text-[#181F27] rounded-xl font-bold text-sm
                         hover:bg-[#E6BD09] active:scale-95 transition-all shadow-sm"
                >
                  Save & Continue →
                </button>
              </div>
            </form>
          </div>
        </div>

        <%!-- ─────────── Step 2: Identity Verification ─────────────────────────── --%>
        <div :if={@step == 2}>
          <div class="bg-white rounded-2xl shadow-sm border border-gray-100 overflow-hidden">

            <div class="px-6 py-5 border-b border-gray-100">
              <h2 class="text-base font-semibold text-gray-900">Identity Verification</h2>
              <p class="text-sm text-gray-500 mt-0.5">
                We use Stripe Identity to securely verify your government-issued ID.
              </p>
            </div>

            <div class="px-6 py-8">

              <%!-- Already verified (via buyer app or existing seller stripe) --%>
              <div :if={@stripe_verification_status == :verified}>
                <div class="flex items-center gap-4 mb-6">
                  <div class="w-14 h-14 rounded-full bg-green-100 flex items-center justify-center shrink-0">
                    <svg class="w-7 h-7 text-green-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2.5" d="M5 13l4 4L19 7" />
                    </svg>
                  </div>
                  <div>
                    <p class="text-base font-semibold text-gray-900">Identity Verified</p>
                    <p class="text-sm text-gray-500 mt-0.5">
                      Your identity has been confirmed.
                      <span :if={@buyer_app && @buyer_app.stripe_verification_status == :verified} class="text-green-600 font-medium">
                        Carried over from your buyer profile.
                      </span>
                    </p>
                  </div>
                </div>

                <div class="bg-[#FFFCE8] border border-[#FFD20A]/40 rounded-xl p-4 mb-6 text-sm text-gray-700">
                  <strong>Almost there!</strong> Click Submit below to send your seller profile for review.
                  Our team typically responds within 1–2 business days.
                </div>

                <div class="flex items-center gap-3">
                  <button
                    phx-click="prev_step"
                    class="px-5 py-2.5 border border-gray-200 text-gray-600 rounded-xl text-sm font-medium hover:bg-gray-50 transition-colors"
                  >
                    ← Back
                  </button>
                  <button
                    phx-click="submit_seller_profile"
                    phx-disable-with="Submitting..."
                    class="px-8 py-2.5 bg-[#181F27] text-white rounded-xl font-bold text-sm
                           hover:bg-[#303E4E] active:scale-95 transition-all shadow-sm"
                  >
                    Submit for Review
                  </button>
                </div>
              </div>

              <%!-- Pending verification --%>
              <div :if={@stripe_verification_status == :pending}>
                <div class="flex items-center gap-4 mb-6">
                  <div class="w-14 h-14 rounded-full bg-blue-100 flex items-center justify-center shrink-0 animate-pulse">
                    <svg class="w-7 h-7 text-blue-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z" />
                    </svg>
                  </div>
                  <div>
                    <p class="text-base font-semibold text-gray-900">Verification In Progress</p>
                    <p class="text-sm text-gray-500 mt-0.5">
                      Stripe is processing your submission. This usually takes a few minutes.
                    </p>
                  </div>
                </div>

                <div class="flex items-center gap-3">
                  <button
                    phx-click="refresh_identity_status"
                    class="px-5 py-2.5 border border-gray-200 text-gray-700 rounded-xl text-sm font-medium hover:bg-gray-50 transition-colors"
                  >
                    Refresh Status
                  </button>
                </div>
              </div>

              <%!-- Failed / needs retry --%>
              <div :if={@stripe_verification_status == :failed}>
                <div class="flex items-center gap-4 mb-6">
                  <div class="w-14 h-14 rounded-full bg-red-100 flex items-center justify-center shrink-0">
                    <svg class="w-7 h-7 text-red-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 9v2m0 4h.01M10.29 3.86L1.82 18a2 2 0 001.71 3h16.94a2 2 0 001.71-3L13.71 3.86a2 2 0 00-3.42 0z" />
                    </svg>
                  </div>
                  <div>
                    <p class="text-base font-semibold text-gray-900">Verification Not Completed</p>
                    <p class="text-sm text-gray-500 mt-0.5">
                      The verification attempt was unsuccessful. Please try again with a valid government ID.
                    </p>
                  </div>
                </div>

                <button
                  phx-click="start_identity_verify"
                  id="stripe-identity-btn"
                  phx-hook="StripeIdentity"
                  data-stripe-pk={@stripe_pk}
                  class="px-6 py-2.5 bg-[#FFD20A] text-[#181F27] rounded-xl font-bold text-sm
                         hover:bg-[#E6BD09] active:scale-95 transition-all shadow-sm"
                >
                  Try Again
                </button>
              </div>

              <%!-- Unverified — default state --%>
              <div :if={@stripe_verification_status == :unverified}>
                <div class="bg-gray-50 rounded-xl p-5 mb-6">
                  <div class="flex items-start gap-3">
                    <svg class="w-5 h-5 text-gray-400 mt-0.5 shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 12l2 2 4-4m5.618-4.016A11.955 11.955 0 0112 2.944a11.955 11.955 0 01-8.618 3.04A12.02 12.02 0 003 9c0 5.591 3.824 10.29 9 11.622 5.176-1.332 9-6.03 9-11.622 0-1.042-.133-2.052-.382-3.016z" />
                    </svg>
                    <div>
                      <p class="text-sm font-semibold text-gray-800 mb-1">What you'll need</p>
                      <ul class="text-sm text-gray-600 space-y-1">
                        <li>• A government-issued photo ID (passport, driver's license)</li>
                        <li>• A camera (phone or webcam)</li>
                        <li>• 2–3 minutes of your time</li>
                      </ul>
                    </div>
                  </div>
                </div>

                <div class="flex items-center gap-3">
                  <button
                    phx-click="prev_step"
                    class="px-5 py-2.5 border border-gray-200 text-gray-600 rounded-xl text-sm font-medium hover:bg-gray-50 transition-colors"
                  >
                    ← Back
                  </button>
                  <button
                    phx-click="start_identity_verify"
                    id="stripe-identity-btn"
                    phx-hook="StripeIdentity"
                    data-stripe-pk={@stripe_pk}
                    class="px-6 py-2.5 bg-[#FFD20A] text-[#181F27] rounded-xl font-bold text-sm
                           hover:bg-[#E6BD09] active:scale-95 transition-all shadow-sm"
                  >
                    Start Identity Verification
                  </button>
                </div>
              </div>

            </div>
          </div>
        </div>

        </div><%!-- end onboarding steps wrapper --%>

      </div>
    </div>
    """
  end

  # ── Function components ────────────────────────────────────────────────────

  attr :number, :integer, required: true
  attr :active, :boolean, default: false
  attr :done, :boolean, default: false
  attr :label, :string, required: true

  defp step_dot(assigns) do
    ~H"""
    <div class="flex flex-col items-center gap-1">
      <div class={[
        "w-8 h-8 rounded-full flex items-center justify-center text-sm font-bold transition-all",
        cond do
          @done   -> "bg-green-500 text-white"
          @active -> "bg-[#FFD20A] text-[#181F27]"
          true    -> "bg-gray-200 text-gray-500"
        end
      ]}>
        <%= if @done do %>
          <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="3" d="M5 13l4 4L19 7" />
          </svg>
        <% else %>
          {@number}
        <% end %>
      </div>
      <span class={[
        "text-xs font-medium",
        if(@active, do: "text-gray-900", else: "text-gray-500")
      ]}>
        {@label}
      </span>
    </div>
    """
  end

  attr :error, :string, default: nil

  defp field_error(%{error: nil} = assigns), do: ~H""
  defp field_error(assigns) do
    ~H"""
    <p class="text-red-500 text-xs mt-1">{@error}</p>
    """
  end

  # ── Helpers ───────────────────────────────────────────────────────────────

  defp input_class(nil),
    do:
      "w-full px-4 py-3 border border-gray-200 rounded-xl bg-gray-50 text-sm focus:outline-none focus:border-gray-400 focus:ring-2 focus:ring-gray-200 transition-colors"

  defp input_class(_error),
    do:
      "w-full px-4 py-3 border border-red-400 rounded-xl bg-gray-50 text-sm focus:outline-none focus:ring-2 focus:ring-red-100"

  defp load_seller_profile(user_id) do
    SellerProfile
    |> Ash.Query.for_read(:get_by_user, %{user_id: user_id})
    |> Ash.read_one(authorize?: false)
    |> case do
      {:ok, p} -> p
      _ -> nil
    end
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

  defp init_address_form(user, buyer_app) do
    cond do
      is_binary(user.address_line1) && user.address_line1 != "" ->
        %{
          "address_line1" => user.address_line1,
          "address_line2" => user.address_line2 || "",
          "city" => user.city || "",
          "state" => user.state || "",
          "zip_code" => user.zip_code || "",
          "country" => user.country || "US"
        }

      buyer_app && is_binary(buyer_app.address_line1) && buyer_app.address_line1 != "" ->
        %{
          "address_line1" => buyer_app.address_line1,
          "address_line2" => buyer_app.address_line2 || "",
          "city" => buyer_app.city || "",
          "state" => buyer_app.state || "",
          "zip_code" => buyer_app.zip_code || "",
          "country" => buyer_app.country || "US"
        }

      true ->
        %{
          "address_line1" => "",
          "address_line2" => "",
          "city" => "",
          "state" => "",
          "zip_code" => "",
          "country" => "US"
        }
    end
  end

  defp derive_stripe_status(seller_profile, buyer_app) do
    cond do
      buyer_app && buyer_app.stripe_verification_status == :verified -> :verified
      seller_profile && seller_profile.identity_verification_status == "verified" -> :verified
      seller_profile && seller_profile.identity_verification_status == "pending" -> :pending
      seller_profile && seller_profile.stripe_verification_session_id -> :pending
      true -> :unverified
    end
  end

  defp validate_address(params) do
    %{}
    |> check_required("address_line1", params, "Street address is required")
    |> check_required("city", params, "City is required")
    |> check_required("state", params, "State / Province is required")
    |> check_required("zip_code", params, "ZIP / Postal code is required")
  end

  defp check_required(errors, field, params, msg) do
    if nilify(params[field]) == nil,
      do: Map.put(errors, field, msg),
      else: errors
  end

  defp persist_step1(socket, params) do
    user = socket.assigns.current_user

    address_attrs = %{
      address_line1: nilify(params["address_line1"]),
      address_line2: nilify(params["address_line2"]),
      city: nilify(params["city"]),
      state: nilify(params["state"]),
      zip_code: nilify(params["zip_code"]),
      country: params["country"] || "US"
    }

    with {:ok, _user} <-
           user
           |> Ash.Changeset.for_update(:update_address, address_attrs)
           |> Ash.update(authorize?: false),
         {:ok, sp} <- upsert_seller_profile(socket.assigns.seller_profile, user.id),
         {:ok, sp} <-
           sp
           |> Ash.Changeset.for_update(:update_step1, %{})
           |> Ash.update(authorize?: false) do
      {:ok, assign(socket, seller_profile: sp, form: params)}
    else
      {:error, reason} ->
        Logger.error("[SellerStep1] persist failed: #{inspect(reason)}")
        {:error, "Failed to save address. Please try again."}
    end
  end

  defp upsert_seller_profile(nil, user_id) do
    SellerProfile
    |> Ash.Changeset.for_create(:create, %{user_id: user_id})
    |> Ash.create(authorize?: false)
  end

  defp upsert_seller_profile(sp, _user_id), do: {:ok, sp}

  defp persist_stripe_identity(socket) do
    sp = socket.assigns.seller_profile
    session_id = socket.assigns.stripe_session_id

    status_str =
      case socket.assigns.stripe_verification_status do
        :verified -> "verified"
        :pending -> "pending"
        :failed -> "requires_input"
        _ -> "unverified"
      end

    if sp && session_id do
      case sp
           |> Ash.Changeset.for_update(:update_step2, %{
             stripe_verification_session_id: session_id,
             identity_verification_status: status_str
           })
           |> Ash.update(authorize?: false) do
        {:ok, updated} -> assign(socket, seller_profile: updated)
        _ -> socket
      end
    else
      socket
    end
  end

  defp nilify(""), do: nil
  defp nilify(v), do: v
end
