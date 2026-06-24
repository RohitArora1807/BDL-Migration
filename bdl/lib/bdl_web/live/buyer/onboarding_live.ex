defmodule BdlWeb.Buyer.OnboardingLive do
  use BdlWeb, :live_view

  alias Bdl.Accounts.BuyerApplication
  alias Bdl.Accounts.BuyerDocument

  @steps 5
  @step_names ["Personal Info", "Identity", "Financial", "Banking", "Review"]

  @employment_statuses [
    {"employed", "Employed"},
    {"self_employed", "Self-Employed"},
    {"unemployed", "Unemployed"},
    {"retired", "Retired"},
    {"student", "Student"}
  ]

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

    existing_app =
      BuyerApplication
      |> Ash.Query.for_read(:get_by_user, %{user_id: user.id})
      |> Ash.read_one(authorize?: false)
      |> case do
        {:ok, app} -> app
        _ -> nil
      end

    if existing_app && existing_app.status in [:pending_review, :approved] do
      {:ok, push_navigate(socket, to: "/dashboard")}
    else
      upload_opts = [accept: ~w(.pdf .jpg .jpeg .png), max_entries: 5, max_file_size: 25_000_000, auto_upload: true]

      socket =
        socket
        |> allow_upload(:pre_approval_letter, upload_opts)
        |> allow_upload(:proof_of_funds, upload_opts)
        |> allow_upload(:personal_financial_statement, upload_opts)
        |> allow_upload(:tax_return, upload_opts)
        |> allow_upload(:bank_statement, upload_opts)
        |> allow_upload(:mutual_funds_statement, upload_opts)
        |> allow_upload(:credit_report, upload_opts)
        |> allow_upload(:additional_proof_of_funds, upload_opts)

      {:ok,
       assign(socket,
         page_title: "Become a Buyer",
         step: 1,
         total_steps: @steps,
         step_names: @step_names,
         existing_app: existing_app,
         existing_docs: load_existing_docs(existing_app),
         step1: init_step1(user, existing_app),
         step3: init_step3(existing_app),
         step4: %{"billing_name" => ""},
         employment_statuses: @employment_statuses,
         countries: @countries,
         errors: %{},
         submitting: false,
         # Stripe state
         stripe_pk: Application.get_env(:stripity_stripe, :publishable_key, ""),
         stripe_verification_status: (existing_app && existing_app.stripe_verification_status) || :unverified,
         stripe_session_id: (existing_app && existing_app.stripe_verification_session_id),
         stripe_payment_method_id: (existing_app && existing_app.stripe_payment_method_id),
         card_brand: (existing_app && existing_app.card_brand),
         card_last4: (existing_app && existing_app.card_last4),
         card_error: nil,
         card_submitting: false,
         needs_stripe: true
       )}
    end
  end

  # ── Step navigation ───────────────────────────────────────────────────────

  @impl true
  def handle_params(%{"step" => "4"}, _uri, socket) do
    # Always create a fresh SetupIntent when landing on step 4 so the Stripe
    # card element gets mounted regardless of how the user arrived here
    # (back-navigation, direct URL, page refresh, or normal flow from step 3).
    if socket.assigns[:step] != 4 do
      {:noreply, move_to_step4(socket)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_params(%{"step" => step}, _uri, socket) do
    step = String.to_integer(step)
    if step >= 1 and step <= @steps and socket.assigns[:step] != step do
      {:noreply, assign(socket, step: step)}
    else
      {:noreply, socket}
    end
  end

  def handle_params(_params, _uri, socket), do: {:noreply, socket}

  @impl true
  def handle_event("change_step1", %{"_target" => target, "step1" => params}, socket) do
    field = List.last(target)
    errors = Map.delete(socket.assigns.errors, field)
    {:noreply, assign(socket, errors: errors, step1: params)}
  end

  @impl true
  def handle_event("next_step", %{"step1" => params}, socket) do
    errors = validate_step1(params)

    if map_size(errors) > 0 do
      {:noreply, assign(socket, errors: errors, step1: params)}
    else
      case persist_step1(socket, params) do
        {:ok, socket} ->
          {:noreply, push_patch(socket, to: "/become-a-buyer/2", replace: false) |> assign(errors: %{})}

        {:error, _} ->
          {:noreply, assign(socket, errors: %{"base" => "Failed to save. Please try again."}, step1: params)}
      end
    end
  end

  @impl true
  def handle_event("go_to_step3", _params, socket) do
    {:noreply, push_patch(socket, to: "/become-a-buyer/3", replace: false)}
  end

  @impl true
  def handle_event("change_step3", %{"step3" => params}, socket) do
    {:noreply, assign(socket, step3: params, errors: %{})}
  end

  @impl true
  def handle_event("next_step3", %{"step3" => params}, socket) do
    employment_errors = validate_step3(params)
    doc_errors = validate_step3_docs(params["verification_level"], socket)
    all_errors = Map.merge(employment_errors, doc_errors)

    if map_size(all_errors) > 0 do
      {:noreply, assign(socket, errors: all_errors, step3: params)}
    else
      case persist_step3(socket, params) do
        {:ok, saved_socket} ->
          app = saved_socket.assigns.existing_app
          consume_and_save_docs(saved_socket, app)
          existing_docs = load_existing_docs(app)
          nav = move_to_step4(push_patch(saved_socket, to: "/become-a-buyer/4", replace: false) |> assign(errors: %{}, existing_docs: existing_docs))
          {:noreply, nav}

        {:error, _} ->
          {:noreply, assign(socket, errors: %{"base" => "Please complete Step 1 first."}, step3: params)}
      end
    end
  end

  @impl true
  def handle_event("delete_doc", %{"id" => id}, socket) do
    case Ash.get(BuyerDocument, id, authorize?: false) do
      {:ok, doc} ->
        full_path = Path.join(Application.app_dir(:bdl, "priv/static"), doc.file_path)
        File.rm(full_path)
        Ash.destroy(doc, authorize?: false)
        existing_docs = load_existing_docs(socket.assigns.existing_app)
        {:noreply, assign(socket, existing_docs: existing_docs)}

      _ ->
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("go_to_step5", _params, socket) do
    {:noreply, push_patch(socket, to: "/become-a-buyer/5", replace: false)}
  end

  @impl true
  def handle_event("prev_step", _params, socket) do
    prev = max(1, socket.assigns.step - 1)
    {:noreply, push_patch(socket, to: "/become-a-buyer/#{prev}", replace: false)}
  end

  @impl true
  def handle_event("skip_to_dashboard", _params, socket) do
    {:noreply, push_navigate(socket, to: "/dashboard")}
  end

  # ── Step 2: Stripe Identity ───────────────────────────────────────────────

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
          |> assign(stripe_session_id: session.id, stripe_verification_status: :pending)
          |> push_event("start_stripe_identity", %{client_secret: session.client_secret})

        {:noreply, socket}

      {:error, %Stripe.Error{} = err} ->
        require Logger
        Logger.error("[StripeIdentity] session create failed: #{inspect(err)}")
        {:noreply, assign(socket, errors: %{"base" => err.message || "Failed to start verification"})}

      {:error, err} ->
        require Logger
        Logger.error("[StripeIdentity] session create failed: #{inspect(err)}")
        {:noreply, assign(socket, errors: %{"base" => "Failed to start verification"})}
    end
  end

  @impl true
  def handle_event("identity_result", %{"status" => status}, socket) do
    verified_status =
      case status do
        "submitted" -> :pending
        "cancelled" -> socket.assigns.stripe_verification_status
        _ -> :failed
      end

    socket = assign(socket, stripe_verification_status: verified_status, errors: %{})

    # Save the session to the DB
    if socket.assigns.stripe_session_id do
      save_stripe_identity(socket)
    end

    {:noreply, socket}
  end

  @impl true
  def handle_event("refresh_identity_status", _params, socket) do
    session_id = socket.assigns.stripe_session_id

    if session_id do
      case Stripe.Identity.VerificationSession.retrieve(session_id) do
        {:ok, session} ->
          status = stripe_identity_status(session.status)
          socket = assign(socket, stripe_verification_status: status)
          save_stripe_identity(socket)
          {:noreply, socket}

        _ ->
          {:noreply, socket}
      end
    else
      {:noreply, socket}
    end
  end

  # ── Step 4: Stripe Card ────────────────────────────────────────────────────

  @impl true
  def handle_event("submit_card", %{"billing_name" => name}, socket) do
    if String.trim(name) == "" do
      {:noreply, assign(socket, card_error: "Cardholder name is required", card_submitting: false)}
    else
      socket =
        socket
        |> assign(card_submitting: true, card_error: nil)
        |> push_event("confirm_card_setup", %{billing_name: name})

      {:noreply, socket}
    end
  end

  @impl true
  def handle_event("card_result", %{"status" => "success", "payment_method_id" => pm_id}, socket) do
    # Retrieve card details from Stripe
    {brand, last4} =
      case Stripe.PaymentMethod.retrieve(pm_id) do
        {:ok, pm} -> {pm.card && pm.card.brand, pm.card && pm.card.last4}
        _ -> {nil, nil}
      end

    socket = assign(socket,
      stripe_payment_method_id: pm_id,
      card_brand: brand,
      card_last4: last4,
      card_submitting: false,
      card_error: nil
    )

    save_payment_method(socket)
    {:noreply, push_patch(socket, to: "/become-a-buyer/5", replace: false)}
  end

  @impl true
  def handle_event("card_result", %{"status" => "error", "message" => msg}, socket) do
    {:noreply, assign(socket, card_error: msg, card_submitting: false)}
  end

  @impl true
  def handle_event("skip_card", _params, socket) do
    {:noreply, assign(socket, step: 5)}
  end

  # ── Step 5: Final submit ──────────────────────────────────────────────────

  @impl true
  def handle_event("submit_application", _params, socket) do
    socket = assign(socket, submitting: true)
    {:noreply, do_submit(socket)}
  end

  # ── Submission ────────────────────────────────────────────────────────────

  # persist_step1 always runs before step 5, so existing_app is always set here.
  defp do_submit(%{assigns: %{existing_app: nil}} = socket) do
    assign(socket, submitting: false, errors: %{"base" => "Please complete Step 1 before submitting."})
  end

  defp do_submit(socket) do
    app = socket.assigns.existing_app

    case app |> Ash.Changeset.for_update(:submit, %{}) |> Ash.update(authorize?: false) do
      {:ok, _} ->
        push_navigate(socket, to: "/dashboard")

      {:error, _} ->
        assign(socket, submitting: false, errors: %{"base" => "Submission failed. Please try again."})
    end
  end

  # ── Render ────────────────────────────────────────────────────────────────

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen flex flex-col bg-[#FAFAFA]">

      <%!-- Header --%>
      <div class="bg-[#181F27] border-b border-gray-700 shadow-sm mt-16">
        <div class="max-w-3xl mx-auto px-4 py-4 xl:py-6">
          <h1 class="text-2xl xl:text-3xl font-bold text-[#FAFAFA] mb-3">
            Complete Your Buyer Profile
          </h1>
          <p class="text-sm text-[#FAFAFA] opacity-80">
            Professional verification and setup for seamless property transactions
          </p>
        </div>
      </div>

      <%!-- Progress bar --%>
      <div class="max-w-3xl mx-auto w-full px-4 py-6">
        <div class="flex items-center justify-between mb-2">
          <span class="text-sm font-medium text-gray-700">
            Step {@step} of {@total_steps}
          </span>
        </div>
        <div class="flex flex-col">
          <div class="flex items-center">
            <%= for {_name, idx} <- Enum.with_index(@step_names, 1) do %>
              <div class={[
                "w-8 h-8 rounded-full flex items-center justify-center text-sm font-medium transition-all duration-300",
                cond do
                  idx < @step -> "bg-[#303E4E] text-white"
                  idx == @step -> "bg-[#303E4E] text-white ring-4 ring-blue-100"
                  true -> "bg-gray-200 text-gray-500"
                end
              ]}>
                <%= if idx < @step do %>✓<% else %>{idx}<% end %>
              </div>
              <%= if idx < @total_steps do %>
                <div class={[
                  "flex-1 h-1 mx-2 transition-all duration-300",
                  if(idx < @step, do: "bg-[#303E4E]", else: "bg-gray-200")
                ]}></div>
              <% end %>
            <% end %>
          </div>
          <div class="flex items-center mt-2">
            <%= for {name, idx} <- Enum.with_index(@step_names, 1) do %>
              <div class="w-8 text-center">
                <span class={[
                  "text-xs whitespace-nowrap",
                  if(idx <= @step, do: "text-gray-700 font-medium", else: "text-gray-500")
                ]}>
                  {name}
                </span>
              </div>
              <%= if idx < @total_steps do %>
                <div class="flex-1 mx-2"></div>
              <% end %>
            <% end %>
          </div>
        </div>
      </div>

      <%!-- Step content --%>
      <div class="max-w-3xl mx-auto w-full px-4 pb-12">

        <%!-- Base error --%>
        <div :if={@errors["base"]} class="mb-6 bg-red-50 border border-red-200 text-red-700 rounded-lg px-4 py-3 text-sm">
          {@errors["base"]}
        </div>

        <%!-- ── STEP 1: Personal Info ── --%>
        <div :if={@step == 1}>
          <div class="mb-8">
            <h2 class="text-3xl font-bold text-gray-900 mb-4">Personal Information</h2>
            <p class="text-lg text-gray-600">Let's get your basic information set up for your buyer profile</p>
          </div>
          <form phx-submit="next_step" phx-change="change_step1" class="space-y-8">

            <%!-- Basic Information --%>
            <div class="bg-gray-50 rounded-lg p-6">
              <h3 class="text-lg font-semibold text-gray-900 mb-6">Basic Information</h3>
              <div class="grid grid-cols-1 md:grid-cols-2 gap-6">
                <div>
                  <label class="block text-sm font-medium text-gray-700 mb-2">First Name</label>
                  <input type="text" value={@current_user.first_name} disabled
                    class="w-full px-4 py-2 border border-gray-300 rounded-lg bg-gray-100 cursor-not-allowed text-gray-600" />
                </div>
                <div>
                  <label class="block text-sm font-medium text-gray-700 mb-2">Last Name</label>
                  <input type="text" value={@current_user.last_name} disabled
                    class="w-full px-4 py-2 border border-gray-300 rounded-lg bg-gray-100 cursor-not-allowed text-gray-600" />
                </div>
                <div>
                  <label class="block text-sm font-medium text-gray-700 mb-2">Email Address</label>
                  <input type="email" value={@current_user.email} disabled
                    class="w-full px-4 py-2 border border-gray-300 rounded-lg bg-gray-100 cursor-not-allowed text-gray-600" />
                </div>
                <div>
                  <label class="block text-sm font-medium text-gray-700 mb-2">Date of Birth *</label>
                  <input type="date" name="step1[date_of_birth]" value={@step1["date_of_birth"]}
                    class={input_class(@errors["date_of_birth"])} />
                  <.ferr error={@errors["date_of_birth"]} />
                </div>
                <div>
                  <label class="block text-sm font-medium text-gray-700 mb-2">SSN Last 4 Digits *</label>
                  <input type="password" name="step1[ssn_last4]" value={@step1["ssn_last4"]}
                    maxlength="4" placeholder="••••"
                    class={input_class(@errors["ssn_last4"])} />
                  <p class="text-xs text-gray-500 mt-1">Used for identity verification only. Never stored in full.</p>
                  <.ferr error={@errors["ssn_last4"]} />
                </div>
              </div>
            </div>

            <%!-- Address Information --%>
            <div class="bg-gray-50 rounded-lg p-6">
              <h3 class="text-lg font-semibold text-gray-900 mb-6">Address Information</h3>
              <div class="space-y-6">
                <div>
                  <label class="block text-sm font-medium text-gray-700 mb-2">Street Address *</label>
                  <input type="text" name="step1[address_line1]" value={@step1["address_line1"]}
                    placeholder="123 Main Street"
                    class={input_class(@errors["address_line1"])} />
                  <.ferr error={@errors["address_line1"]} />
                </div>
                <div>
                  <label class="block text-sm font-medium text-gray-700 mb-2">
                    Apartment, Suite, Unit <span class="text-gray-400 font-normal">(Optional)</span>
                  </label>
                  <input type="text" name="step1[address_line2]" value={@step1["address_line2"]}
                    placeholder="Apt 4B, Suite 200, etc."
                    class="w-full px-4 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-blue-500 focus:border-blue-500" />
                </div>
                <div>
                  <label class="block text-sm font-medium text-gray-700 mb-2">Country *</label>
                  <select name="step1[country]" class={input_class(@errors["country"])}>
                    <option value="">Select country</option>
                    <%= for {code, label} <- @countries do %>
                      <option value={code} selected={@step1["country"] == code}>{label}</option>
                    <% end %>
                  </select>
                  <.ferr error={@errors["country"]} />
                </div>
                <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
                  <div>
                    <label class="block text-sm font-medium text-gray-700 mb-2">City *</label>
                    <input type="text" name="step1[city]" value={@step1["city"]}
                      placeholder="New York"
                      class={input_class(@errors["city"])} />
                    <.ferr error={@errors["city"]} />
                  </div>
                  <div>
                    <label class="block text-sm font-medium text-gray-700 mb-2">State / Province</label>
                    <input type="text" name="step1[state]" value={@step1["state"]}
                      placeholder="e.g. TX"
                      class="w-full px-4 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-blue-500 focus:border-blue-500" />
                  </div>
                  <div>
                    <label class="block text-sm font-medium text-gray-700 mb-2">ZIP Code *</label>
                    <input type="text" name="step1[zip_code]" value={@step1["zip_code"]}
                      placeholder="10001"
                      class={input_class(@errors["zip_code"])} />
                    <.ferr error={@errors["zip_code"]} />
                  </div>
                </div>
              </div>
            </div>

            <div class="flex justify-between pt-4">
              <button type="button" phx-click="skip_to_dashboard"
                class="px-6 py-3 rounded-lg font-semibold border-2 border-gray-300 text-gray-700 hover:bg-gray-50">
                Skip for Now
              </button>
              <button type="submit"
                class="px-6 py-3 rounded-lg font-semibold bg-[#FFD20A] text-[#181F27] hover:bg-[#E6BD09] transition-colors">
                Continue
              </button>
            </div>
          </form>
        </div>

        <%!-- ── STEP 2: Identity Verification ── --%>
        <div :if={@step == 2}>
          <%!-- Attach StripeIdentity hook to this persistent div --%>
          <div id="stripe-identity-hook" phx-hook="StripeIdentity" data-pk={@stripe_pk}></div>

          <div class="mb-8">
            <h2 class="text-3xl font-bold text-gray-900 mb-4">Identity Verification</h2>
            <p class="text-lg text-gray-600">Secure your account with professional identity verification</p>
          </div>

          <div class="space-y-8">
            <div class="bg-blue-50 border border-blue-200 rounded-lg p-6">
              <h3 class="text-lg font-semibold text-blue-900 mb-3">Identity Verification</h3>

              <%= case @stripe_verification_status do %>
                <% :verified -> %>
                  <div class="flex items-center text-green-700 bg-green-50 border border-green-200 rounded-lg p-4">
                    <svg class="w-5 h-5 mr-2 shrink-0" fill="currentColor" viewBox="0 0 20 20">
                      <path fill-rule="evenodd" d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z" clip-rule="evenodd" />
                    </svg>
                    Identity successfully verified. You can proceed.
                  </div>
                <% :pending -> %>
                  <div class="text-yellow-800 bg-yellow-50 border border-yellow-200 rounded-lg p-4 text-sm">
                    <p class="font-semibold mb-1">Verification In Progress</p>
                    <p>Your verification is under review. You can continue and we'll update your status when complete.</p>
                    <button phx-click="refresh_identity_status"
                      class="mt-3 text-xs underline text-yellow-700 hover:text-yellow-900">
                      Refresh status
                    </button>
                  </div>
                <% :failed -> %>
                  <div class="space-y-3">
                    <div class="text-red-700 bg-red-50 border border-red-200 rounded-lg p-4 text-sm">
                      Previous verification attempt failed. Please try again.
                    </div>
                    <button phx-click="start_identity_verify"
                      class="w-full bg-blue-600 text-white px-6 py-3 rounded-lg hover:bg-blue-700 transition-colors font-medium flex items-center justify-center gap-2">
                      Retry Verification
                    </button>
                  </div>
                <% _ -> %>
                  <div class="space-y-3">
                    <p class="text-sm text-blue-800">
                      Click below to complete ID verification. You'll need your government-issued ID and camera access.
                    </p>
                    <button phx-click="start_identity_verify"
                      class="w-full bg-blue-600 text-white px-6 py-3 rounded-lg hover:bg-blue-700 transition-colors font-medium flex items-center justify-center gap-2">
                      <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 12l2 2 4-4m5.618-4.016A11.955 11.955 0 0112 2.944a11.955 11.955 0 01-8.618 3.04A12.02 12.02 0 003 9c0 5.591 3.824 10.29 9 11.622 5.176-1.332 9-6.03 9-11.622 0-1.042-.133-2.052-.382-3.016z" />
                      </svg>
                      Verify with Stripe Identity
                    </button>
                  </div>
              <% end %>
            </div>

            <div class="flex justify-between pt-4">
              <button type="button" phx-click="skip_to_dashboard"
                class="px-6 py-3 rounded-lg font-semibold border-2 border-gray-300 text-gray-700 hover:bg-gray-50">
                Skip for Now
              </button>
              <div class="flex gap-3">
                <button type="button" phx-click="prev_step"
                  class="px-6 py-3 rounded-lg font-semibold border-2 border-gray-300 text-gray-700 hover:bg-gray-50">
                  Previous
                </button>
                <button type="button" phx-click="go_to_step3"
                  class="px-6 py-3 rounded-lg font-semibold bg-[#FFD20A] text-[#181F27] hover:bg-[#E6BD09] transition-colors">
                  Continue
                </button>
              </div>
            </div>
          </div>
        </div>

        <%!-- ── STEP 3: Financial Info ── --%>
        <div :if={@step == 3}>
          <div class="mb-8">
            <h2 class="text-3xl font-bold text-gray-900 mb-4">Financial Information</h2>
            <p class="text-lg text-gray-600">Tell us about your employment and verification preferences</p>
          </div>

          <form phx-submit="next_step3" phx-change="change_step3" class="space-y-8">
            <div class="bg-gray-50 rounded-lg p-6">
              <h3 class="text-lg font-semibold text-gray-900 mb-6">Employment Information</h3>
              <div class="grid grid-cols-1 md:grid-cols-2 gap-6">
                <div>
                  <label class="block text-sm font-medium text-gray-700 mb-2">Employment Status *</label>
                  <select name="step3[employment_status]" class={input_class(@errors["employment_status"])}>
                    <option value="">Select status</option>
                    <%= for {val, label} <- @employment_statuses do %>
                      <option value={val} selected={@step3["employment_status"] == val}>{label}</option>
                    <% end %>
                  </select>
                  <.ferr error={@errors["employment_status"]} />
                </div>
                <div>
                  <label class="block text-sm font-medium text-gray-700 mb-2">
                    Employer Name <span class="text-gray-400 font-normal">(if applicable)</span>
                  </label>
                  <input type="text" name="step3[employer_name]" value={@step3["employer_name"]}
                    placeholder="Company or organization name"
                    class="w-full px-4 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-blue-500 focus:border-blue-500" />
                </div>
                <div>
                  <label class="block text-sm font-medium text-gray-700 mb-2">Annual Income *</label>
                  <select name="step3[annual_income]" class={input_class(@errors["annual_income"])}>
                    <option value="">Select range</option>
                    <option value="50k-100k" selected={@step3["annual_income"] == "50k-100k"}>$50,000 - $100,000</option>
                    <option value="100k-200k" selected={@step3["annual_income"] == "100k-200k"}>$100,000 - $200,000</option>
                    <option value="200k-500k" selected={@step3["annual_income"] == "200k-500k"}>$200,000 - $500,000</option>
                    <option value="500k+" selected={@step3["annual_income"] == "500k+"}>Over $500,000</option>
                  </select>
                  <.ferr error={@errors["annual_income"]} />
                </div>
                <div>
                  <label class="block text-sm font-medium text-gray-700 mb-2">Employment Duration</label>
                  <select name="step3[employment_duration]"
                    class="w-full px-4 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-blue-500 focus:border-blue-500">
                    <option value="">Select duration</option>
                    <option value="0-1" selected={@step3["employment_duration"] == "0-1"}>Less than 1 year</option>
                    <option value="1-3" selected={@step3["employment_duration"] == "1-3"}>1-3 years</option>
                    <option value="3-5" selected={@step3["employment_duration"] == "3-5"}>3-5 years</option>
                    <option value="5+" selected={@step3["employment_duration"] == "5+"}>5+ years</option>
                  </select>
                </div>
              </div>
            </div>

            <%!-- Verification Level --%>
            <div class={[
              "border rounded-lg p-6",
              if(@errors["verification_level"], do: "bg-blue-50 border-red-500 border-2", else: "bg-blue-50 border-blue-200")
            ]}>
              <h3 class="text-lg font-semibold text-blue-900 mb-4">Select Verification Type *</h3>
              <p class="text-sm text-blue-800 mb-6">
                Choose your verification type based on the types of properties you're interested in.
                Higher types provide access to more property categories after admin approval.
              </p>
              <.ferr error={@errors["verification_level"]} />
              <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
                <%= for {val, label, desc, docs_count} <- [
                  {"traditional", "Traditional", "Standard verification for traditional bidding", "2 required"},
                  {"flex_bid", "Flex Bid", "Verification for creative financing", "4 required"},
                  {"both", "Both", "Complete verification to purchase properties up for both traditional and flex bidding", "6 required"}
                ] do %>
                  <label class={[
                    "border-2 rounded-lg p-4 cursor-pointer transition-colors block",
                    if(@step3["verification_level"] == val,
                       do: "border-blue-500 bg-blue-50",
                       else: "border-gray-200 hover:border-gray-300 bg-white")
                  ]}>
                    <div class="flex items-center mb-3">
                      <input type="radio" name="step3[verification_level]" value={val}
                        checked={@step3["verification_level"] == val}
                        class="mr-2 accent-blue-600" />
                      <span class="font-semibold text-gray-900">{label}</span>
                    </div>
                    <p class="text-sm text-gray-600 mb-3">{desc}</p>
                    <p class="text-xs text-gray-500">{docs_count}</p>
                  </label>
                <% end %>
              </div>
              <div class="mt-4 p-4 bg-blue-100 border border-blue-300 rounded-lg">
                <p class="text-sm text-blue-800">
                  <strong>Note:</strong> Your bidding limits will be determined by our admin team after reviewing your documents and financial profile.
                </p>
              </div>
            </div>

            <%!-- ── Document Upload (shown after verification level is selected) ── --%>
            <div :if={@step3["verification_level"] != ""} class="bg-gray-50 rounded-lg p-6">
              <h3 class="text-lg font-semibold text-gray-900 mb-6">Document Upload</h3>

              <%!-- Global doc errors --%>
              <.ferr error={@errors["docs_financing"]} />
              <.ferr error={@errors["docs_pfs"]} />
              <.ferr error={@errors["docs_tax"]} />
              <.ferr error={@errors["docs_bank"]} />

              <%!-- TRADITIONAL --%>
              <div :if={@step3["verification_level"] == "traditional"} class="space-y-4">
                <div class="p-4 bg-yellow-50 border border-yellow-200 rounded-lg">
                  <p class="text-sm text-yellow-800">
                    <strong>Important:</strong> Please upload at least one of the following documents:
                  </p>
                </div>
                <.doc_upload upload={@uploads.pre_approval_letter} label="Bank Mortgage Pre-Approval Letter"
                  existing={docs_for_type(@existing_docs, "pre_approval_letter")}
                  has_error={Map.has_key?(@errors, "docs_financing")} />
                <div class="flex items-center justify-center my-2">
                  <span class="px-4 py-2 bg-gray-100 rounded-full text-gray-600 font-medium text-sm">OR</span>
                </div>
                <.doc_upload upload={@uploads.proof_of_funds} label="Proof of Funds (POF) Letter"
                  existing={docs_for_type(@existing_docs, "proof_of_funds")}
                  has_error={Map.has_key?(@errors, "docs_financing")} />
                <div class="mt-6">
                  <h4 class="text-sm font-semibold text-gray-800 mb-3 flex items-center gap-2">
                    <span class="bg-blue-100 text-blue-800 px-2 py-1 rounded-full text-xs">Optional</span>
                    Optional Documents
                  </h4>
                  <.doc_upload upload={@uploads.additional_proof_of_funds} label="Additional Proof of Funds"
                    existing={docs_for_type(@existing_docs, "additional_proof_of_funds")} />
                </div>
              </div>

              <%!-- FLEX BID --%>
              <div :if={@step3["verification_level"] == "flex_bid"} class="space-y-4">
                <.doc_upload upload={@uploads.personal_financial_statement} label="Personal Financial Statement" required={true}
                  existing={docs_for_type(@existing_docs, "personal_financial_statement")}
                  has_error={Map.has_key?(@errors, "docs_pfs")} />
                <.doc_upload upload={@uploads.tax_return} label="Tax Returns (Last 2 years)" required={true}
                  existing={docs_for_type(@existing_docs, "tax_return")}
                  has_error={Map.has_key?(@errors, "docs_tax")} />
                <div class="p-4 bg-yellow-50 border border-yellow-200 rounded-lg">
                  <p class="text-sm text-yellow-800">
                    <strong>Important:</strong> Upload Bank Statements OR Mutual Funds Statement (at least one required):
                  </p>
                </div>
                <.doc_upload upload={@uploads.bank_statement} label="Bank Statements (Last 3 months)"
                  existing={docs_for_type(@existing_docs, "bank_statement")}
                  has_error={Map.has_key?(@errors, "docs_bank")} />
                <div class="flex items-center justify-center my-2">
                  <span class="px-4 py-2 bg-gray-100 rounded-full text-gray-600 font-medium text-sm">OR</span>
                </div>
                <.doc_upload upload={@uploads.mutual_funds_statement} label="Mutual Funds Statement"
                  existing={docs_for_type(@existing_docs, "mutual_funds_statement")}
                  has_error={Map.has_key?(@errors, "docs_bank")} />
                <div class="mt-6">
                  <h4 class="text-sm font-semibold text-gray-800 mb-3 flex items-center gap-2">
                    <span class="bg-blue-100 text-blue-800 px-2 py-1 rounded-full text-xs">Optional</span>
                    Optional Documents
                  </h4>
                  <.doc_upload upload={@uploads.credit_report} label="Credit Report (Last 30 days)"
                    existing={docs_for_type(@existing_docs, "credit_report")} />
                </div>
              </div>

              <%!-- BOTH --%>
              <div :if={@step3["verification_level"] == "both"} class="space-y-4">
                <div class="p-4 bg-yellow-50 border border-yellow-200 rounded-lg">
                  <p class="text-sm text-yellow-800">
                    <strong>Important:</strong> Upload at least one financing document:
                  </p>
                </div>
                <.doc_upload upload={@uploads.pre_approval_letter} label="Bank Mortgage Pre-Approval Letter"
                  existing={docs_for_type(@existing_docs, "pre_approval_letter")}
                  has_error={Map.has_key?(@errors, "docs_financing")} />
                <div class="flex items-center justify-center my-2">
                  <span class="px-4 py-2 bg-gray-100 rounded-full text-gray-600 font-medium text-sm">OR</span>
                </div>
                <.doc_upload upload={@uploads.proof_of_funds} label="Proof of Funds (POF) Letter"
                  existing={docs_for_type(@existing_docs, "proof_of_funds")}
                  has_error={Map.has_key?(@errors, "docs_financing")} />
                <div class="p-4 bg-blue-50 border border-blue-200 rounded-lg">
                  <p class="text-sm text-blue-800">
                    <strong>Required:</strong> Please also upload:
                  </p>
                </div>
                <.doc_upload upload={@uploads.personal_financial_statement} label="Personal Financial Statement" required={true}
                  existing={docs_for_type(@existing_docs, "personal_financial_statement")}
                  has_error={Map.has_key?(@errors, "docs_pfs")} />
                <.doc_upload upload={@uploads.tax_return} label="Tax Returns (Last 2 years)" required={true}
                  existing={docs_for_type(@existing_docs, "tax_return")}
                  has_error={Map.has_key?(@errors, "docs_tax")} />
                <div class="p-4 bg-yellow-50 border border-yellow-200 rounded-lg">
                  <p class="text-sm text-yellow-800">
                    <strong>Important:</strong> Upload Bank Statements OR Mutual Funds Statement:
                  </p>
                </div>
                <.doc_upload upload={@uploads.bank_statement} label="Bank Statements (Last 3 months)"
                  existing={docs_for_type(@existing_docs, "bank_statement")}
                  has_error={Map.has_key?(@errors, "docs_bank")} />
                <div class="flex items-center justify-center my-2">
                  <span class="px-4 py-2 bg-gray-100 rounded-full text-gray-600 font-medium text-sm">OR</span>
                </div>
                <.doc_upload upload={@uploads.mutual_funds_statement} label="Mutual Funds Statement"
                  existing={docs_for_type(@existing_docs, "mutual_funds_statement")}
                  has_error={Map.has_key?(@errors, "docs_bank")} />
                <div class="mt-6">
                  <h4 class="text-sm font-semibold text-gray-800 mb-3 flex items-center gap-2">
                    <span class="bg-blue-100 text-blue-800 px-2 py-1 rounded-full text-xs">Optional</span>
                    Optional Documents
                  </h4>
                  <div class="space-y-4">
                    <.doc_upload upload={@uploads.additional_proof_of_funds} label="Additional Proof of Funds"
                      existing={docs_for_type(@existing_docs, "additional_proof_of_funds")} />
                    <.doc_upload upload={@uploads.credit_report} label="Credit Report (Last 30 days)"
                      existing={docs_for_type(@existing_docs, "credit_report")} />
                  </div>
                </div>
              </div>

              <div class="mt-4 p-4 bg-yellow-50 border border-yellow-200 rounded-lg">
                <p class="text-sm text-yellow-800">
                  <strong>Note:</strong> All documents are securely reviewed by our verification team.
                </p>
              </div>
            </div>

            <div class="flex justify-between pt-4">
              <button type="button" phx-click="skip_to_dashboard"
                class="px-6 py-3 rounded-lg font-semibold border-2 border-gray-300 text-gray-700 hover:bg-gray-50">
                Skip for Now
              </button>
              <div class="flex gap-3">
                <button type="button" phx-click="prev_step"
                  class="px-6 py-3 rounded-lg font-semibold border-2 border-gray-300 text-gray-700 hover:bg-gray-50">
                  Previous
                </button>
                <button type="submit" disabled={any_uploading?(@uploads)}
                  class="px-6 py-3 rounded-lg font-semibold bg-[#FFD20A] text-[#181F27] hover:bg-[#E6BD09] transition-colors disabled:opacity-50 disabled:cursor-not-allowed flex items-center gap-2">
                  <%= if any_uploading?(@uploads) do %>
                    <svg class="animate-spin w-4 h-4" fill="none" viewBox="0 0 24 24">
                      <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"/>
                      <path class="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4z"/>
                    </svg>
                    Uploading…
                  <% else %>
                    Continue
                  <% end %>
                </button>
              </div>
            </div>
          </form>
        </div>

        <%!-- ── STEP 4: Banking & Payment ── --%>
        <div :if={@step == 4}>
          <%!-- StripeCard hook container --%>
          <div id="stripe-card-hook" phx-hook="StripeCard" data-pk={@stripe_pk} phx-update="ignore"></div>

          <div class="mb-8">
            <h2 class="text-3xl font-bold text-gray-900 mb-4">Banking & Payment Setup</h2>
            <p class="text-lg text-gray-600">Add a payment method for seamless transactions</p>
            <div class="mt-3 p-3 bg-blue-50 border border-blue-200 rounded-lg">
              <p class="text-sm text-blue-800">
                <strong>Optional:</strong> You can skip this step and set up a payment method later from your dashboard.
              </p>
            </div>
          </div>

          <%= if @card_last4 do %>
            <%!-- Already have a card --%>
            <div class="bg-green-50 border border-green-200 rounded-lg p-6 mb-8">
              <div class="flex items-center text-green-700 mb-2">
                <svg class="w-5 h-5 mr-2" fill="currentColor" viewBox="0 0 20 20">
                  <path fill-rule="evenodd" d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z" clip-rule="evenodd" />
                </svg>
                <span class="font-semibold">Payment method on file</span>
              </div>
              <p class="text-sm text-green-700 capitalize">{@card_brand} ending in {@card_last4}</p>
            </div>
            <div class="flex justify-between pt-4">
              <button type="button" phx-click="skip_to_dashboard"
                class="px-6 py-3 rounded-lg font-semibold border-2 border-gray-300 text-gray-700 hover:bg-gray-50">
                Skip for Now
              </button>
              <div class="flex gap-3">
                <button type="button" phx-click="prev_step"
                  class="px-6 py-3 rounded-lg font-semibold border-2 border-gray-300 text-gray-700 hover:bg-gray-50">
                  Previous
                </button>
                <button type="button" phx-click="go_to_step5"
                  class="px-6 py-3 rounded-lg font-semibold bg-[#FFD20A] text-[#181F27] hover:bg-[#E6BD09] transition-colors">
                  Continue
                </button>
              </div>
            </div>
          <% else %>
            <%!-- Card form — billing name is submitted via phx-submit; card details via JS hook --%>
            <form phx-submit="submit_card" class="space-y-6">
              <div class="bg-white border border-gray-200 rounded-lg p-6">
                <h3 class="text-lg font-semibold text-gray-900 mb-4">Card Details</h3>
                <div class="space-y-4">
                  <div>
                    <label class="block text-sm font-medium text-gray-700 mb-1">Cardholder Name</label>
                    <input type="text" name="billing_name" placeholder="Name as it appears on card"
                      class="w-full px-4 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-blue-500 focus:border-transparent" />
                  </div>
                  <div>
                    <label class="block text-sm font-medium text-gray-700 mb-1">Card Number</label>
                    <%!-- phx-update="ignore" prevents LiveView re-renders from destroying the mounted CardElement --%>
                    <div id="stripe-card-element" phx-update="ignore"
                      class="p-4 border border-gray-300 rounded-lg bg-gray-50 min-h-[48px]"></div>
                  </div>
                </div>
                <div :if={@card_error} class="mt-3 text-sm text-red-600">{@card_error}</div>
                <p class="mt-3 text-xs text-gray-500 flex items-center gap-1">
                  <svg class="w-4 h-4 text-gray-400" fill="currentColor" viewBox="0 0 20 20">
                    <path fill-rule="evenodd" d="M5 9V7a5 5 0 0110 0v2a2 2 0 012 2v5a2 2 0 01-2 2H5a2 2 0 01-2-2v-5a2 2 0 012-2zm8-2v2H7V7a3 3 0 016 0z" clip-rule="evenodd" />
                  </svg>
                  Your card details are encrypted. Powered by Stripe.
                </p>
              </div>
              <div class="flex justify-between">
                <button type="button" phx-click="skip_card"
                  class="px-6 py-3 rounded-lg font-semibold border-2 border-gray-300 text-gray-700 hover:bg-gray-50">
                  Skip for Now
                </button>
                <div class="flex gap-3">
                  <button type="button" phx-click="prev_step"
                    class="px-6 py-3 rounded-lg font-semibold border-2 border-gray-300 text-gray-700 hover:bg-gray-50">
                    Previous
                  </button>
                  <button type="submit" disabled={@card_submitting}
                    class="px-6 py-3 rounded-lg font-semibold bg-[#FFD20A] text-[#181F27] hover:bg-[#E6BD09] transition-colors disabled:opacity-50 disabled:cursor-not-allowed flex items-center gap-2">
                    <%= if @card_submitting do %>
                      <svg class="animate-spin w-4 h-4" fill="none" viewBox="0 0 24 24">
                        <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"/>
                        <path class="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4z"/>
                      </svg>
                      Saving...
                    <% else %>
                      Complete Setup
                    <% end %>
                  </button>
                </div>
              </div>
            </form>
          <% end %>
        </div>

        <%!-- ── STEP 5: Review & Submit ── --%>
        <div :if={@step == 5}>
          <div class="mb-8">
            <h2 class="text-3xl font-bold text-gray-900 mb-4">Review & Submit</h2>
            <p class="text-lg text-gray-600">Review your information before final submission</p>
          </div>

          <div class="space-y-6">
            <%!-- Personal Info review --%>
            <div class="bg-white border border-gray-200 rounded-lg p-6">
              <div class="flex items-center justify-between mb-4">
                <h3 class="text-lg font-semibold text-gray-900">Personal Information</h3>
                <button type="button" phx-click="prev_step" phx-value-target="1"
                  class="text-blue-600 text-sm hover:underline">Edit</button>
              </div>
              <div class="grid grid-cols-2 gap-3 text-sm">
                <div><span class="text-gray-500">Name:</span> <span class="text-gray-900 font-medium">{@current_user.first_name} {@current_user.last_name}</span></div>
                <div><span class="text-gray-500">DOB:</span> <span class="text-gray-900 font-medium">{@step1["date_of_birth"] || "—"}</span></div>
                <div><span class="text-gray-500">City:</span> <span class="text-gray-900 font-medium">{@step1["city"] || "—"}</span></div>
                <div><span class="text-gray-500">Country:</span> <span class="text-gray-900 font-medium">{@step1["country"] || "—"}</span></div>
                <div class="col-span-2"><span class="text-gray-500">Address:</span> <span class="text-gray-900 font-medium">{@step1["address_line1"] || "—"}</span></div>
              </div>
            </div>

            <%!-- Identity review --%>
            <div class="bg-white border border-gray-200 rounded-lg p-6">
              <div class="flex items-center justify-between mb-4">
                <h3 class="text-lg font-semibold text-gray-900">Identity Verification</h3>
              </div>
              <div class="flex items-center gap-2">
                <%= case @stripe_verification_status do %>
                  <% :verified -> %>
                    <span class="px-2 py-0.5 bg-green-100 text-green-800 text-xs rounded font-medium">✓ Verified</span>
                  <% :pending -> %>
                    <span class="px-2 py-0.5 bg-yellow-100 text-yellow-800 text-xs rounded font-medium">Pending Review</span>
                  <% :failed -> %>
                    <span class="px-2 py-0.5 bg-red-100 text-red-800 text-xs rounded font-medium">Failed</span>
                  <% _ -> %>
                    <span class="px-2 py-0.5 bg-gray-100 text-gray-600 text-xs rounded font-medium">Not Started</span>
                <% end %>
              </div>
            </div>

            <%!-- Financial review --%>
            <div class="bg-white border border-gray-200 rounded-lg p-6">
              <div class="flex items-center justify-between mb-4">
                <h3 class="text-lg font-semibold text-gray-900">Financial Information</h3>
              </div>
              <div class="grid grid-cols-2 gap-3 text-sm">
                <div><span class="text-gray-500">Employment:</span> <span class="text-gray-900 font-medium capitalize">{@step3["employment_status"] || "—"}</span></div>
                <div><span class="text-gray-500">Annual Income:</span> <span class="text-gray-900 font-medium">{@step3["annual_income"] && "$#{@step3["annual_income"]}" || "—"}</span></div>
                <div><span class="text-gray-500">Verification:</span> <span class="text-gray-900 font-medium capitalize">{@step3["verification_level"] && String.replace(@step3["verification_level"], "_", " ") || "—"}</span></div>
              </div>
            </div>

            <%!-- Payment review --%>
            <div class="bg-white border border-gray-200 rounded-lg p-6">
              <div class="flex items-center justify-between mb-4">
                <h3 class="text-lg font-semibold text-gray-900">Payment Method</h3>
              </div>
              <%= if @card_last4 do %>
                <p class="text-sm text-gray-900 capitalize">{@card_brand} ending in {@card_last4}</p>
              <% else %>
                <p class="text-sm text-gray-500">No payment method added (you can add one later)</p>
              <% end %>
            </div>

            <%!-- Privacy notice --%>
            <div class="bg-blue-50 border border-blue-200 rounded-lg p-4 text-sm text-blue-800">
              <strong>Privacy Notice:</strong> Your information is used solely for verification purposes and is kept strictly confidential.
              It will not be shared with sellers or third parties.
            </div>

            <div class="flex justify-between pt-4">
              <button type="button" phx-click="prev_step"
                class="px-6 py-3 rounded-lg font-semibold border-2 border-gray-300 text-gray-700 hover:bg-gray-50">
                ← Back
              </button>
              <button type="button" phx-click="submit_application" disabled={@submitting}
                class="px-8 py-3 bg-[#181F27] text-white rounded-lg font-semibold hover:bg-[#303E4E] transition-colors disabled:opacity-60 disabled:cursor-not-allowed flex items-center gap-2">
                <%= if @submitting do %>
                  <svg class="animate-spin w-4 h-4" fill="none" viewBox="0 0 24 24">
                    <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"/>
                    <path class="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4z"/>
                  </svg>
                  Submitting…
                <% else %>
                  Submit Application
                <% end %>
              </button>
            </div>
          </div>
        </div>

      </div>
    </div>
    """
  end

  # ── Function components ────────────────────────────────────────────────────

  attr :error, :string, default: nil
  defp ferr(%{error: nil} = assigns), do: ~H""
  defp ferr(assigns) do
    ~H"""
    <p class="text-red-500 text-sm mt-1">{@error}</p>
    """
  end

  attr :upload, :map, required: true
  attr :label, :string, required: true
  attr :required, :boolean, default: false
  attr :existing, :list, default: []
  attr :has_error, :boolean, default: false
  defp doc_upload(assigns) do
    ~H"""
    <div class={["border rounded-lg p-4", if(@has_error, do: "border-red-500 border-2 bg-red-50", else: "border-gray-200")]}>
      <div class="flex items-center justify-between mb-2">
        <label class="text-sm font-medium text-gray-700">
          {@label}
          <span :if={@required} class="text-red-500 ml-1">*</span>
        </label>
        <span :if={length(@existing) > 0 or Enum.any?(@upload.entries, &(&1.progress == 100))} class="text-green-600 text-sm">
          ✓ {length(@existing) + Enum.count(@upload.entries, &(&1.progress == 100))} file(s)
        </span>
      </div>

      <%!-- Existing uploaded files --%>
      <div :if={length(@existing) > 0} class="mb-3 space-y-2">
        <p class="text-xs text-gray-600 font-medium">Previously Uploaded:</p>
        <div :for={doc <- @existing}
          class="flex items-center justify-between bg-green-50 border border-green-200 rounded p-2">
          <div class="flex items-center text-sm text-gray-700 min-w-0 flex-1">
            <svg class="w-4 h-4 mr-2 flex-shrink-0 text-gray-400" fill="currentColor" viewBox="0 0 20 20">
              <path fill-rule="evenodd" d="M4 4a2 2 0 012-2h4.586A2 2 0 0112 2.586L15.414 6A2 2 0 0116 7.414V16a2 2 0 01-2 2H6a2 2 0 01-2-2V4z" clip-rule="evenodd"/>
            </svg>
            <span class="truncate">{doc.file_name}</span>
          </div>
          <button type="button" phx-click="delete_doc" phx-value-id={doc.id}
            class="text-red-500 hover:text-red-700 text-xs font-medium ml-2 flex-shrink-0">✕</button>
        </div>
      </div>

      <%!-- New file input --%>
      <.live_file_input upload={@upload}
        class="w-full text-sm text-gray-500 file:mr-4 file:py-2 file:px-4 file:rounded-lg file:border-0 file:text-sm file:font-semibold file:bg-blue-50 file:text-blue-700 hover:file:bg-blue-100" />
      <p class="text-xs text-gray-500 mt-1">PDF, JPG, PNG files accepted. Max 25MB.</p>

      <%!-- Newly selected files --%>
      <div :for={entry <- @upload.entries} class="mt-2">
        <%= cond do %>
          <% entry.progress == 100 -> %>
            <div class="flex items-center gap-2 bg-green-50 border border-green-200 rounded p-2 text-sm text-green-700">
              <svg class="w-4 h-4 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path fill-rule="evenodd" d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z" clip-rule="evenodd"/>
              </svg>
              <span class="truncate">{entry.client_name}</span>
              <span class="ml-auto text-xs flex-shrink-0">Ready</span>
            </div>
          <% entry.progress > 0 -> %>
            <div class="text-xs text-gray-600 mb-1">
              <div class="flex justify-between mb-1">
                <span class="truncate">{entry.client_name}</span>
                <span class="flex-shrink-0 ml-2">{entry.progress}%</span>
              </div>
              <div class="w-full bg-gray-200 rounded-full h-1.5">
                <div class="bg-blue-600 h-1.5 rounded-full transition-all" style={"width: #{entry.progress}%"}></div>
              </div>
            </div>
          <% true -> %>
            <div class="flex items-center gap-2 bg-blue-50 border border-blue-200 rounded p-2 text-sm text-blue-700">
              <svg class="animate-spin w-4 h-4 flex-shrink-0" fill="none" viewBox="0 0 24 24">
                <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"/>
                <path class="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4z"/>
              </svg>
              <span class="truncate">{entry.client_name}</span>
              <span class="ml-auto text-xs flex-shrink-0">Uploading…</span>
            </div>
        <% end %>
        <p :for={err <- upload_errors(@upload, entry)} class="text-red-500 text-xs mt-1">
          {upload_error_to_string(err)}
        </p>
      </div>
    </div>
    """
  end

  # ── Incremental persistence ────────────────────────────────────────────────

  defp persist_step1(socket, params) do
    user = socket.assigns.current_user
    existing = socket.assigns.existing_app

    step1_fields = %{
      date_of_birth: nilify(params["date_of_birth"]),
      ssn_last4: nilify(params["ssn_last4"]),
      address_line1: nilify(params["address_line1"]),
      address_line2: nilify(params["address_line2"]),
      city: nilify(params["city"]),
      state: nilify(params["state"]),
      zip_code: nilify(params["zip_code"]),
      country: nilify(params["country"]) || "US"
    }

    result =
      case existing do
        nil ->
          BuyerApplication
          |> Ash.Changeset.for_create(:create, Map.put(step1_fields, :user_id, user.id))
          |> Ash.create(authorize?: false)

        app ->
          app
          |> Ash.Changeset.for_update(:update_step1, step1_fields)
          |> Ash.update(authorize?: false)
      end

    case result do
      {:ok, saved} -> {:ok, assign(socket, existing_app: saved, step1: params)}
      {:error, _} = err -> err
    end
  end

  defp persist_step3(socket, params) do
    existing = socket.assigns.existing_app

    step3_fields = %{
      employment_status: nilify(params["employment_status"]),
      employer_name: nilify(params["employer_name"]),
      annual_income: nilify(params["annual_income"]),
      verification_level: nilify(params["verification_level"])
    }

    case existing do
      nil ->
        {:error, :no_application}

      app ->
        case app |> Ash.Changeset.for_update(:update_step3, step3_fields) |> Ash.update(authorize?: false) do
          {:ok, saved} -> {:ok, assign(socket, existing_app: saved, step3: params)}
          {:error, _} = err -> err
        end
    end
  end

  # ── Private helpers ────────────────────────────────────────────────────────

  defp move_to_step4(socket) do
    case Stripe.SetupIntent.create(%{usage: "off_session"}) do
      {:ok, intent} ->
        socket
        |> assign(step: 4)
        |> push_event("mount_card_element", %{client_secret: intent.client_secret})

      {:error, _} ->
        # If Stripe fails, go to step 4 anyway — user can skip
        assign(socket, step: 4)
    end
  end

  defp save_stripe_identity(socket) do
    existing = socket.assigns.existing_app

    if existing do
      attrs = %{
        stripe_verification_session_id: socket.assigns.stripe_session_id,
        stripe_verification_status: socket.assigns.stripe_verification_status
      }

      existing
      |> Ash.Changeset.for_update(:update_step2, attrs)
      |> Ash.update(authorize?: false)
    end

    :ok
  end

  defp save_payment_method(socket) do
    existing = socket.assigns.existing_app

    attrs = %{
      stripe_payment_method_id: socket.assigns.stripe_payment_method_id,
      card_brand: socket.assigns.card_brand,
      card_last4: socket.assigns.card_last4
    }

    if existing do
      existing
      |> Ash.Changeset.for_update(:update_step4, attrs)
      |> Ash.update(authorize?: false)
    end

    :ok
  end

  defp stripe_identity_status("verified"), do: :verified
  defp stripe_identity_status("processing"), do: :pending
  defp stripe_identity_status("requires_input"), do: :failed
  defp stripe_identity_status(_), do: :pending

  defp input_class(nil),
    do: "w-full px-4 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-blue-500 focus:border-blue-500"
  defp input_class(_),
    do: "w-full px-4 py-2 border border-red-500 rounded-lg focus:ring-2 focus:ring-red-400 focus:border-red-400"

  defp validate_step1(params) do
    []
    |> chk("date_of_birth", blank?(params["date_of_birth"]), "Date of birth is required")
    |> chk("ssn_last4", blank?(params["ssn_last4"]), "SSN last 4 digits are required")
    |> chk("ssn_last4", !blank?(params["ssn_last4"]) && !Regex.match?(~r/^\d{4}$/, params["ssn_last4"]), "Must be exactly 4 digits")
    |> chk("address_line1", blank?(params["address_line1"]), "Street address is required")
    |> chk("city", blank?(params["city"]), "City is required")
    |> chk("zip_code", blank?(params["zip_code"]), "ZIP code is required")
    |> chk("country", blank?(params["country"]), "Country is required")
    |> Map.new()
  end

  defp validate_step3(params) do
    []
    |> chk("employment_status", blank?(params["employment_status"]), "Employment status is required")
    |> chk("annual_income", blank?(params["annual_income"]), "Annual income is required")
    |> chk("verification_level", blank?(params["verification_level"]), "Please select a verification level")
    |> Map.new()
  end

  defp validate_step3_docs(verification_level, socket) do
    existing_docs = socket.assigns.existing_docs

    has_doc = fn doc_type ->
      has_existing = Enum.any?(existing_docs, &(&1.document_type == doc_type))
      upload_key = String.to_existing_atom(doc_type)
      entries = case Map.get(socket.assigns.uploads, upload_key) do
        nil -> []
        upload -> upload.entries
      end
      has_existing or length(entries) > 0
    end

    case verification_level do
      "traditional" ->
        if has_doc.("pre_approval_letter") or has_doc.("proof_of_funds") do
          %{}
        else
          %{"docs_financing" => "Please upload at least one: Pre-Approval Letter or Proof of Funds"}
        end

      "flex_bid" ->
        %{}
        |> then(fn e -> if has_doc.("personal_financial_statement"), do: e, else: Map.put(e, "docs_pfs", "Personal Financial Statement is required") end)
        |> then(fn e -> if has_doc.("tax_return"), do: e, else: Map.put(e, "docs_tax", "Tax Return is required") end)
        |> then(fn e ->
          if has_doc.("bank_statement") or has_doc.("mutual_funds_statement"), do: e,
          else: Map.put(e, "docs_bank", "Please upload Bank Statement or Mutual Funds Statement")
        end)

      "both" ->
        %{}
        |> then(fn e ->
          if has_doc.("pre_approval_letter") or has_doc.("proof_of_funds"), do: e,
          else: Map.put(e, "docs_financing", "Please upload at least one financing document")
        end)
        |> then(fn e -> if has_doc.("personal_financial_statement"), do: e, else: Map.put(e, "docs_pfs", "Personal Financial Statement is required") end)
        |> then(fn e -> if has_doc.("tax_return"), do: e, else: Map.put(e, "docs_tax", "Tax Return is required") end)
        |> then(fn e ->
          if has_doc.("bank_statement") or has_doc.("mutual_funds_statement"), do: e,
          else: Map.put(e, "docs_bank", "Please upload Bank Statement or Mutual Funds Statement")
        end)

      _ -> %{}
    end
  end

  defp consume_and_save_docs(_socket, nil), do: :ok
  defp consume_and_save_docs(socket, app) do
    uploads_dir = Path.join(Application.app_dir(:bdl, "priv/static"), "uploads/buyer_documents")
    File.mkdir_p!(uploads_dir)

    doc_types = ~w(pre_approval_letter proof_of_funds personal_financial_statement tax_return
                   bank_statement mutual_funds_statement credit_report additional_proof_of_funds)a

    Enum.each(doc_types, fn doc_type_atom ->
      doc_type_str = Atom.to_string(doc_type_atom)
      consume_uploaded_entries(socket, doc_type_atom, fn %{path: tmp_path}, entry ->
        ext = Path.extname(entry.client_name)
        unique_name = "#{Ecto.UUID.generate()}#{ext}"
        dest = Path.join(uploads_dir, unique_name)
        File.cp!(tmp_path, dest)

        BuyerDocument
        |> Ash.Changeset.for_create(:upload, %{
          document_type: doc_type_str,
          file_name: entry.client_name,
          file_path: "/uploads/buyer_documents/#{unique_name}",
          buyer_application_id: app.id
        })
        |> Ash.create(authorize?: false)

        {:ok, unique_name}
      end)
    end)
  end

  defp load_existing_docs(nil), do: []
  defp load_existing_docs(app) do
    case BuyerDocument
         |> Ash.Query.for_read(:for_application, %{buyer_application_id: app.id})
         |> Ash.read(authorize?: false) do
      {:ok, docs} -> docs
      _ -> []
    end
  end

  defp docs_for_type(existing_docs, doc_type) do
    Enum.filter(existing_docs, &(&1.document_type == doc_type))
  end

  defp any_uploading?(uploads) do
    Enum.any?(uploads, fn
      {_name, %Phoenix.LiveView.UploadConfig{} = upload} ->
        Enum.any?(upload.entries, &(&1.progress < 100))
      _ ->
        false
    end)
  end

  defp upload_error_to_string(:too_large), do: "File too large (max 25MB)"
  defp upload_error_to_string(:not_accepted), do: "Invalid file type. PDF, JPG, PNG only."
  defp upload_error_to_string(:too_many_files), do: "Too many files selected"
  defp upload_error_to_string(err), do: inspect(err)

  defp chk(acc, _field, false, _msg), do: acc
  defp chk(acc, field, true, msg), do: [{field, msg} | acc]

  defp blank?(nil), do: true
  defp blank?(""), do: true
  defp blank?(_), do: false

  defp nilify(""), do: nil
  defp nilify(v), do: v

  defp init_step1(user, nil) do
    %{
      "date_of_birth" => "",
      "ssn_last4" => "",
      "address_line1" => "",
      "address_line2" => "",
      "city" => "",
      "state" => "",
      "zip_code" => "",
      "country" => "US"
    }
    |> Map.put("_phone", user.phone || "")
  end

  defp init_step1(_user, app) do
    %{
      "date_of_birth" => app.date_of_birth || "",
      "ssn_last4" => "",
      "address_line1" => app.address_line1 || "",
      "address_line2" => app.address_line2 || "",
      "city" => app.city || "",
      "state" => app.state || "",
      "zip_code" => app.zip_code || "",
      "country" => app.country || "US"
    }
  end

  defp init_step3(nil) do
    %{"employment_status" => "", "employer_name" => "", "annual_income" => "", "verification_level" => "", "employment_duration" => ""}
  end

  defp init_step3(app) do
    %{
      "employment_status" => app.employment_status || "",
      "employer_name" => app.employer_name || "",
      "annual_income" => app.annual_income || "",
      "verification_level" => app.verification_level || "",
      "employment_duration" => ""
    }
  end
end
