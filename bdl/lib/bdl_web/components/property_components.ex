defmodule BdlWeb.PropertyComponents do
  use Phoenix.Component

  attr :property, :map, required: true
  attr :countdown, :map, default: nil
  attr :priority, :boolean, default: false

  def property_card(assigns) do
    ~H"""
    <article class="bg-[#FAFAFA] border border-gray-200 rounded-lg shadow-sm hover:shadow-md transition-shadow duration-300 flex flex-col overflow-hidden">
      <div class="relative w-full h-56 sm:h-64 bg-gray-200 overflow-hidden group">
        <img
          src={
            optimized_url(@property.image_url) ||
            cdn_url_thumb(List.first(@property.image_urls || [])) ||
            get_in(@property.inspection_summary || %{}, ["main_image"])
          }
          alt={@property.title}
          width="500"
          height="375"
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

        <h2 class="text-base sm:text-lg font-bold text-[#181F27] mb-1">{@property.title}</h2>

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
    </article>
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

  def score_label(n) when n >= 90, do: "Excellent"
  def score_label(n) when n >= 70, do: "Good"
  def score_label(n) when n >= 50, do: "Decent"
  def score_label(n) when n >= 25, do: "Below Average"
  def score_label(_), do: "Poor"

  def score_color(n) when n >= 70, do: "text-green-600"
  def score_color(n) when n >= 50, do: "text-amber-500"
  def score_color(_), do: "text-red-500"

  # Full-size image (1200px wide WebP). Uses CloudFront when BDL_CDN_URL is set,
  # otherwise routes through images.weserv.nl (free proxy, converts PNG→WebP on the fly).
  # Set BDL_CDN_URL=https://your-distribution.cloudfront.net to bypass the proxy.
  def cdn_url(nil), do: nil
  def cdn_url(url) when is_binary(url) do
    case Application.get_env(:bdl, :cdn_url) do
      nil -> s3_weserv(url, 1200, 82)
      cdn -> String.replace(url, "https://bidlightning-property-images.s3.us-east-1.amazonaws.com", cdn)
    end
  end

  # Thumbnail-size image (400px wide WebP) — for grids, gallery strips.
  def cdn_url_thumb(nil), do: nil
  def cdn_url_thumb(url) when is_binary(url) do
    case Application.get_env(:bdl, :cdn_url) do
      nil -> s3_weserv(url, 400, 75)
      cdn -> String.replace(url, "https://bidlightning-property-images.s3.us-east-1.amazonaws.com", cdn)
    end
  end

  # Proxies S3 images through images.weserv.nl which converts to WebP and resizes.
  # Encodes `+` as %2B so the S3 path survives query-string parsing on weserv's side.
  defp s3_weserv(url, width, quality) do
    if String.contains?(url, "bidlightning-property-images.s3") do
      bare = url
             |> String.replace_prefix("https://", "")
             |> String.replace("+", "%2B")
      "https://images.weserv.nl/?url=#{bare}&w=#{width}&output=webp&q=#{quality}&fit=cover"
    else
      url
    end
  end

  # Rewrites Unsplash URLs to serve WebP at card-appropriate size (500px wide).
  # Non-Unsplash URLs pass through unchanged.
  defp optimized_url(nil), do: nil
  defp optimized_url(url) do
    if String.contains?(url, "images.unsplash.com") do
      uri = URI.parse(url)
      query = URI.decode_query(uri.query || "")
      optimized = Map.merge(query, %{"w" => "500", "q" => "75", "fm" => "webp"})
      %{uri | query: URI.encode_query(optimized)} |> URI.to_string()
    else
      url
    end
  end
end
