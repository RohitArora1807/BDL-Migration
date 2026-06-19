defmodule PropertyLiveWeb.PropertyComponents do
  @moduledoc """
  Reusable UI components specific to the property domain.

  These are FUNCTION COMPONENTS — pure functions that take assigns and return HTML.
  No state. No process. No lifecycle callbacks. Just: assigns in → HTML out.

  Because we import this module in property_live_web.ex html_helpers,
  every LiveView and template in this app can call these as:
    <.property_card property={@property} />
    <.status_badge status={:available} />

  When to use a Function Component (this file):
    ✓ Reusable UI piece that doesn't need its own state
    ✓ Presentational — receives data, renders HTML
    ✓ Does not handle user events independently
    Examples: cards, badges, stat boxes, table rows

  When to use a LiveComponent instead:
    ✓ Needs its own state (counter, toggle, form wizard step)
    ✓ Handles its own events without routing them to parent
    ✓ Expensive to re-render — LiveComponent can be updated independently
    Examples: CounterComponent, SearchDropdown, FileUploadWidget
  """

  use Phoenix.Component
  use Gettext, backend: PropertyLiveWeb.Gettext

  # icon/1, flash/1 etc. live in CoreComponents — import explicitly since
  # this module doesn't go through the full html_helpers chain.
  import PropertyLiveWeb.CoreComponents

  use Phoenix.VerifiedRoutes,
    endpoint: PropertyLiveWeb.Endpoint,
    router: PropertyLiveWeb.Router,
    statics: PropertyLiveWeb.static_paths()

  # ---------------------------------------------------------------------------
  # property_card/1
  #
  # attr — declares what this component accepts.
  #   :property  — required, the struct to render
  #   :class     — optional CSS class override
  #
  # slot — declares injectable content blocks.
  #   :actions   — caller can inject custom buttons in the card footer.
  #                If not provided, the default "View Details" link renders.
  #
  # Calling with no actions slot (default):
  #   <.property_card property={@prop} />
  #
  # Calling with custom actions slot:
  #   <.property_card property={@prop}>
  #     <:actions>
  #       <button phx-click="save" phx-value-id={@prop.id}>Save</button>
  #     </:actions>
  #   </.property_card>
  # ---------------------------------------------------------------------------

  attr :property, :map, required: true
  attr :class, :string, default: nil
  slot :actions

  def property_card(assigns) do
    ~H"""
    <div class={["card bg-base-100 border border-base-300 shadow-sm hover:shadow-md transition-shadow", @class]}>
      <div class="card-body p-5">
        <%!-- Title row --%>
        <div class="flex items-start justify-between gap-2">
          <h3 class="card-title text-base">{@property.title}</h3>
          <.status_badge status={@property.status} />
        </div>

        <%!-- Location --%>
        <p class="text-sm text-base-content/60 flex items-center gap-1">
          <.icon name="hero-map-pin-micro" class="size-3" />
          {@property.location}
        </p>

        <%!-- Price --%>
        <p class="text-xl font-bold text-primary">
          ${format_price(@property.price)}
        </p>

        <%!-- Stats row --%>
        <div class="flex gap-4 text-sm text-base-content/70">
          <span class="flex items-center gap-1">
            <.icon name="hero-home-micro" class="size-3" />
            {bedroom_label(@property.bedrooms)}
          </span>
          <span class="flex items-center gap-1">
            <.icon name="hero-building-office-micro" class="size-3" />
            {bathroom_label(@property.bathrooms)}
          </span>
          <span class="flex items-center gap-1">
            <.icon name="hero-square-2-stack-micro" class="size-3" />
            {format_number(@property.area_sqft)} sqft
          </span>
        </div>

        <%!-- Type badge --%>
        <div>
          <span class="badge badge-ghost badge-sm capitalize">{@property.type}</span>
        </div>

        <%!-- Actions slot --%>
        <%!--
          render_slot(@actions) renders whatever the caller passed in <:actions>.
          If caller passes nothing, we render the default "View Details" link.
          This is the slot pattern — component controls layout, caller controls content.
        --%>
        <div class="card-actions justify-end mt-2">
          <%= if @actions != [] do %>
            {render_slot(@actions)}
          <% else %>
            <.link navigate={~p"/properties/#{@property.id}"} class="btn btn-primary btn-sm">
              View Details
            </.link>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # status_badge/1 — small inline badge showing available / pending / sold
  # ---------------------------------------------------------------------------

  attr :status, :atom, required: true, values: [:available, :pending, :sold]

  def status_badge(assigns) do
    ~H"""
    <span class={["badge badge-sm font-medium", status_class(@status)]}>
      {status_label(@status)}
    </span>
    """
  end

  # ---------------------------------------------------------------------------
  # stat_card/1 — used on the dashboard to show aggregate numbers
  # ---------------------------------------------------------------------------

  attr :label, :string, required: true
  attr :value, :any, required: true
  attr :icon, :string, required: true
  attr :color, :string, default: "text-primary"

  def stat_card(assigns) do
    ~H"""
    <div class="stat bg-base-100 border border-base-300 rounded-box">
      <div class={["stat-figure", @color]}>
        <.icon name={@icon} class="size-8" />
      </div>
      <div class="stat-title">{@label}</div>
      <div class={["stat-value text-2xl", @color]}>{@value}</div>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # property_table/1 — table view for the properties list page
  #
  # slot :col — each column is declared by the caller:
  #   <.property_table properties={@properties}>
  #     <:col label="Title"><%= @row.title %></:col>
  #     <:col label="Price"><%= @row.price %></:col>
  #   </.property_table>
  # ---------------------------------------------------------------------------

  attr :properties, :list, required: true

  slot :col, required: true do
    attr :label, :string, required: true
  end

  def property_table(assigns) do
    ~H"""
    <div class="overflow-x-auto rounded-box border border-base-300">
      <table class="table table-zebra">
        <thead>
          <tr>
            <th :for={col <- @col}>{col.label}</th>
          </tr>
        </thead>
        <tbody>
          <tr :for={property <- @properties}>
            <td :for={col <- @col}>
              {render_slot(col, property)}
            </td>
          </tr>
        </tbody>
      </table>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Public formatting helpers — used in templates across LiveViews.
  # Defined as `def` (not `defp`) so co-located .html.heex templates
  # can call them directly after the module is imported via html_helpers.
  # ---------------------------------------------------------------------------

  def status_class(:available), do: "badge-success"
  def status_class(:pending), do: "badge-warning"
  def status_class(:sold), do: "badge-error"

  def status_label(:available), do: "Available"
  def status_label(:pending), do: "Pending"
  def status_label(:sold), do: "Sold"

  def bedroom_label(0), do: "Studio"
  def bedroom_label(1), do: "1 bed"
  def bedroom_label(n), do: "#{n} beds"

  def bathroom_label(1), do: "1 bath"
  def bathroom_label(n), do: "#{n} baths"

  def format_price(price) when price >= 1_000_000 do
    millions = price / 1_000_000
    formatted = :erlang.float_to_binary(millions, decimals: 1)
    "#{formatted}M"
  end

  def format_price(price) when price >= 1_000 do
    thousands = div(price, 1_000)
    "#{thousands}K"
  end

  def format_price(price), do: Integer.to_string(price)

  def format_number(n) when n >= 1_000 do
    "#{div(n, 1_000)},#{rem(n, 1_000) |> Integer.to_string() |> String.pad_leading(3, "0")}"
  end

  def format_number(n), do: Integer.to_string(n)
end
