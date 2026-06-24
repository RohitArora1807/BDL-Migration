defmodule BdlWeb.PropertyComponents do
  use Phoenix.Component

  attr :property, :map, required: true
  attr :countdown, :map, default: nil
  attr :priority, :boolean, default: false

  def property_card(assigns) do
    ~H"""
    <div class="bg-[#FAFAFA] border border-gray-200 rounded-lg shadow-sm hover:shadow-md transition-shadow duration-300 flex flex-col overflow-hidden">
      <div class="relative w-full h-56 sm:h-64 bg-gray-200 overflow-hidden group">
        <img
          src={@property.image_url}
          alt={@property.title}
          width="800"
          height="600"
          class="w-full h-full object-cover group-hover:scale-105 transition-transform duration-300"
          loading={if @priority, do: "eager", else: "lazy"}
          fetchpriority={if @priority, do: "high", else: "auto"}
        />
        <div class="absolute inset-0 bg-black/0 group-hover:bg-black/20 transition-colors duration-300"></div>
        <span class={["absolute top-4 right-4 px-3 py-1.5 rounded-lg text-xs font-semibold", status_badge_class(@property.bidding_status)]}>
          {@property.bidding_status}
        </span>
      </div>

      <div class="p-6 flex-1 flex flex-col">
        <div class="mb-2">
          <p class="text-sm text-[#303E4E] font-medium mb-1">Listing Price</p>
          <p class="text-xl sm:text-2xl font-bold text-[#303E4E]">${format_price(@property.price)}</p>
        </div>

        <h4 class="text-base sm:text-lg font-bold text-[#181F27] mb-1">{@property.title}</h4>

        <p class="text-base text-[#303E4E] font-medium mb-4 flex items-center gap-1.5">
          <svg class="w-4 h-4 text-gray-500 shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M17.657 16.657L13.414 20.9a1.998 1.998 0 01-2.827 0l-4.244-4.243a8 8 0 1111.314 0z" />
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 11a3 3 0 11-6 0 3 3 0 016 0z" />
          </svg>
          <span class="text-sm">{@property.city}, {@property.state}</span>
        </p>

        <div class="grid grid-cols-3 gap-4 py-4 mb-4 border-t border-gray-200">
          <div>
            <p class="text-xs text-[#303E4E] font-medium mb-1">Bedrooms</p>
            <p class="text-lg font-bold text-[#303E4E]">{@property.beds}</p>
          </div>
          <div>
            <p class="text-xs text-[#303E4E] font-medium mb-1">Bathrooms</p>
            <p class="text-lg font-bold text-[#303E4E]">{@property.baths}</p>
          </div>
          <div>
            <p class="text-xs text-[#303E4E] font-medium mb-1">Sq Ft</p>
            <p class="text-lg font-bold text-[#303E4E]">{format_sqft(@property.sqft)}</p>
          </div>
        </div>

        <%= if @countdown && !@countdown.expired do %>
          <div class="mt-3 grid grid-cols-4 gap-2 mb-3">
            <div class="text-center p-2 bg-white rounded border border-gray-200">
              <p class="text-lg font-bold text-gray-900">{@countdown.days}</p>
              <p class="text-[10px] text-gray-600">Days</p>
            </div>
            <div class="text-center p-2 bg-white rounded border border-gray-200">
              <p class="text-lg font-bold text-gray-900">{@countdown.hours}</p>
              <p class="text-[10px] text-gray-600">Hours</p>
            </div>
            <div class="text-center p-2 bg-white rounded border border-gray-200">
              <p class="text-lg font-bold text-gray-900">{@countdown.minutes}</p>
              <p class="text-[10px] text-gray-600">Mins</p>
            </div>
            <div class="text-center p-2 bg-white rounded border border-gray-200">
              <p class="text-lg font-bold text-gray-900">{@countdown.seconds}</p>
              <p class="text-[10px] text-gray-600">Secs</p>
            </div>
          </div>
        <% end %>

        <a
          href={"/properties/#{@property.id}"}
          aria-label={"View details for #{@property.title}"}
          class="w-full bg-[#FFD20A] text-black hover:bg-[#E6BD09] transition-colors py-3 rounded-lg font-semibold mt-auto text-center block text-sm"
        >
          View Details
        </a>
      </div>
    </div>
    """
  end

  def status_badge_class("Live Bidding"), do: "bg-[#F2F1ED] text-[#303E4E]"
  def status_badge_class("Sold"), do: "bg-gray-200 text-gray-600"
  def status_badge_class(_), do: "bg-[#FFD20A] text-[#181F27]"

  def format_price(price) when is_integer(price) do
    price
    |> Integer.to_string()
    |> String.graphemes()
    |> Enum.reverse()
    |> Enum.chunk_every(3)
    |> Enum.join(",")
    |> String.reverse()
  end
  def format_price(price), do: to_string(price)

  def format_sqft(sqft), do: format_price(sqft)
end
