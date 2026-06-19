defmodule BdlWeb.HomeLive do
  use BdlWeb, :live_view
  require Logger

  @typewriter_words ["Property", "Financial", "Value", "Opportunity", "Investment"]

  @mobile_tabs [
    %{id: "active", label: "Active"},
    %{id: "flex", label: "Flex Bid"},
    %{id: "traditional", label: "Traditional"},
    %{id: "sold", label: "Sold"}
  ]

  @about_items [
    %{
      id: "verify",
      title: "First 30 Days - Verified Before You Bid",
      description:
        "Each listing includes upfront property data, inspections, and disclosures so buyers know exactly what they're bidding on before they act."
    },
    %{
      id: "bidding",
      title: "Next 30 Days - Structured, Time-Bound Bidding",
      description:
        "Properties move through a defined bidding window, where all offers are visible and competitive creating real market-driven outcomes."
    },
    %{
      id: "closing",
      title: "Last 30 Days - Clear Path to Closing",
      description:
        "Once bidding concludes, terms are already defined allowing both parties to move forward quickly, with fewer surprises and stronger certainty."
    }
  ]

  @impl true
  def mount(_params, _session, socket) do
    start = System.monotonic_time(:millisecond)

    socket =
      assign(socket,
       page_title: "Bid Lightning — The Evolution of Real Estate",
       preload_hero: true,
       # Hero
       hero_tag: "Premium Real Estate Bidding Platform",
       hero_prefix: "The Evolution of",
       hero_suffix: "Exchange",
       typewriter_words: Jason.encode!(@typewriter_words),
       # Properties tabs
       mobile_tabs: @mobile_tabs,
       active_tab: "active",
       # About / Framework
       about_items: @about_items,
       framework_open: true,
       # List property form
       sheet_open: false,
       form_submitted: false,
       form: empty_form(),
       form_errors: %{}
     )

    elapsed = System.monotonic_time(:millisecond) - start
    Logger.info("[HomeLive] mounted in #{elapsed}ms")

    {:ok, socket}
  end

  @impl true
  def handle_event("set_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, active_tab: tab)}
  end

  @impl true
  def handle_event("toggle_framework", _params, socket) do
    {:noreply, assign(socket, framework_open: !socket.assigns.framework_open)}
  end

  @impl true
  def handle_event("open_sheet", _params, socket) do
    {:noreply, assign(socket, sheet_open: true)}
  end

  @impl true
  def handle_event("close_sheet", _params, socket) do
    {:noreply, assign(socket, sheet_open: false)}
  end

  @impl true
  def handle_event("submit_listing", %{"form" => params}, socket) do
    errors = validate_form(params)

    if map_size(errors) == 0 do
      # Day 5: Ash.create(Bdl.Properties.PropertyMessage, attrs)
      {:noreply,
       assign(socket,
         form_submitted: true,
         sheet_open: false,
         form: empty_form(),
         form_errors: %{}
       )}
    else
      {:noreply, assign(socket, form: params, form_errors: errors)}
    end
  end

  # ── Function Components ──

  attr :form, :map, required: true
  attr :errors, :map, required: true
  attr :form_id, :string, required: true

  def listing_form(assigns) do
    ~H"""
    <form phx-submit="submit_listing" class="space-y-5">
      <div>
        <label for={"#{@form_id}-full-name"} class="block text-gray-900 font-semibold text-sm mb-1.5">
          Full Name <span class="text-red-500">*</span>
        </label>
        <input
          type="text"
          id={"#{@form_id}-full-name"}
          name="form[full_name]"
          value={@form["full_name"]}
          placeholder="John Doe"
          class={["w-full px-4 py-3 border rounded-xl bg-gray-50 text-sm transition-colors focus:outline-none",
                  if(Map.has_key?(@errors, "full_name"), do: "border-red-400", else: "border-gray-200")]}
        />
        <%= if error = @errors["full_name"] do %>
          <p class="text-red-500 text-xs mt-1">{error}</p>
        <% end %>
      </div>

      <div>
        <label for={"#{@form_id}-email"} class="block text-gray-900 font-semibold text-sm mb-1.5">
          Email <span class="text-red-500">*</span>
        </label>
        <input
          type="text"
          id={"#{@form_id}-email"}
          name="form[email]"
          value={@form["email"]}
          placeholder="john@example.com"
          class={["w-full px-4 py-3 border rounded-xl bg-gray-50 text-sm transition-colors focus:outline-none",
                  if(Map.has_key?(@errors, "email"), do: "border-red-400", else: "border-gray-200")]}
        />
        <%= if error = @errors["email"] do %>
          <p class="text-red-500 text-xs mt-1">{error}</p>
        <% end %>
      </div>

      <div>
        <label for={"#{@form_id}-phone"} class="block text-gray-900 font-semibold text-sm mb-1.5">
          Phone Number <span class="text-red-500">*</span>
        </label>
        <input
          type="tel"
          id={"#{@form_id}-phone"}
          name="form[phone]"
          value={@form["phone"]}
          placeholder="+1 (555) 000-0000"
          class={["w-full px-4 py-3 border rounded-xl bg-gray-50 text-sm transition-colors focus:outline-none",
                  if(Map.has_key?(@errors, "phone"), do: "border-red-400", else: "border-gray-200")]}
        />
        <%= if error = @errors["phone"] do %>
          <p class="text-red-500 text-xs mt-1">{error}</p>
        <% end %>
      </div>

      <div>
        <label for={"#{@form_id}-property-type"} class="block text-gray-900 font-semibold text-sm mb-1.5">
          Property Type <span class="text-red-500">*</span>
        </label>
        <select
          id={"#{@form_id}-property-type"}
          name="form[property_type]"
          class={["w-full px-4 py-3 border rounded-xl bg-gray-50 text-sm transition-colors focus:outline-none",
                  if(Map.has_key?(@errors, "property_type"), do: "border-red-400", else: "border-gray-200")]}
        >
          <option value="">Select Type</option>
          <option value="residential" selected={@form["property_type"] == "residential"}>Residential</option>
          <option value="commercial" selected={@form["property_type"] == "commercial"}>Commercial</option>
          <option value="industrial" selected={@form["property_type"] == "industrial"}>Industrial</option>
          <option value="land" selected={@form["property_type"] == "land"}>Land</option>
          <option value="other" selected={@form["property_type"] == "other"}>Other</option>
        </select>
        <%= if error = @errors["property_type"] do %>
          <p class="text-red-500 text-xs mt-1">{error}</p>
        <% end %>
      </div>

      <div>
        <label for={"#{@form_id}-additional-info"} class="block text-gray-900 font-semibold text-sm mb-1.5">
          Additional Information
        </label>
        <textarea
          id={"#{@form_id}-additional-info"}
          name="form[additional_info]"
          placeholder="Tell us about your property..."
          rows="4"
          class="w-full px-4 py-3 border border-gray-200 rounded-xl bg-gray-50 text-sm resize-none focus:outline-none"
        >{@form["additional_info"]}</textarea>
      </div>

      <button
        type="submit"
        class="w-full bg-[#FFD20A] text-[#191c1e] py-3.5 rounded-xl font-bold text-sm
               flex items-center justify-center gap-2 hover:bg-[#E6BD09] active:scale-95 transition-all"
      >
        Submit Request →
      </button>

      <p class="text-center text-gray-400 text-xs">
        By submitting, you agree to be contacted by Bid Lightning
      </p>
    </form>
    """
  end

  # ── Helpers ──

  defp validate_form(params) do
    []
    |> check("full_name", params["full_name"] == "", "Full name is required")
    |> check("email", params["email"] == "" || !valid_email?(params["email"]), "Valid email is required")
    |> check("phone", params["phone"] == "", "Phone number is required")
    |> check("property_type", params["property_type"] == "", "Property type is required")
    |> Map.new()
  end

  defp check(acc, _field, false, _msg), do: acc
  defp check(acc, field, true, msg), do: [{field, msg} | acc]

  defp valid_email?(email), do: String.match?(email, ~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/)

  defp empty_form do
    %{"full_name" => "", "email" => "", "phone" => "", "property_type" => "", "additional_info" => ""}
  end
end
