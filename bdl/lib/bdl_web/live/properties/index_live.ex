defmodule BdlWeb.Properties.IndexLive do
  use BdlWeb, :live_view
  import BdlWeb.PropertyComponents
  require Logger

  @bidding_statuses ["All", "Live Bidding", "Upcoming", "Sold"]
  @listing_types    [{"All", ""}, {"Standard (Proxy)", "proxy"}, {"Flex Bid", "flex_bid"}]

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket), do: :timer.send_interval(1000, self(), :tick)

    {:ok,
     assign(socket,
       page_title: "Properties — Bid Lightning",
       properties: [],
       countdowns: %{},
       search: "",
       filter_status: "All",
       filter_type: "",
       bidding_statuses: @bidding_statuses,
       listing_types: @listing_types
     )}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    search        = params["search"] || ""
    filter_status = params["status"] || "All"
    filter_type   = params["type"]   || ""

    properties = load_properties(search, filter_status, filter_type)

    {:noreply,
     assign(socket,
       search: search,
       filter_status: filter_status,
       filter_type: filter_type,
       properties: properties,
       countdowns: compute_countdowns(properties)
     )}
  end

  @impl true
  def handle_info(:tick, socket) do
    {:noreply, assign(socket, countdowns: compute_countdowns(socket.assigns.properties))}
  end

  @impl true
  def handle_event("search", %{"search" => query}, socket) do
    push_filter(socket, search: query)
  end

  @impl true
  def handle_event("filter_status", %{"status" => status}, socket) do
    push_filter(socket, filter_status: status)
  end

  @impl true
  def handle_event("filter_type", %{"type" => type}, socket) do
    push_filter(socket, filter_type: type)
  end

  @impl true
  def handle_event("clear_filters", _params, socket) do
    push_filter(socket, search: "", filter_status: "All", filter_type: "")
  end

  # ── Private ──

  defp push_filter(socket, overrides) do
    search        = Keyword.get(overrides, :search,        socket.assigns.search)
    filter_status = Keyword.get(overrides, :filter_status, socket.assigns.filter_status)
    filter_type   = Keyword.get(overrides, :filter_type,   socket.assigns.filter_type)

    params =
      %{}
      |> maybe_put("search", search)
      |> maybe_put("status", if(filter_status == "All", do: nil, else: filter_status))
      |> maybe_put("type",   filter_type)

    {:noreply, push_patch(socket, to: ~p"/properties?#{params}")}
  end

  defp maybe_put(map, _key, nil),  do: map
  defp maybe_put(map, _key, ""),   do: map
  defp maybe_put(map, key, value), do: Map.put(map, key, value)

  defp load_properties(search, filter_status, filter_type) do
    bidding_status = if filter_status == "All", do: nil, else: filter_status

    Ash.Query.for_read(Bdl.Properties.Property, :search, %{
      listing_type: filter_type,
      bidding_status: bidding_status
    })
    |> Ash.read!()
    |> filter_by_search(search)
  rescue
    e ->
      Logger.error("[Properties.IndexLive] load failed: #{inspect(e)}")
      []
  end

  defp filter_by_search(properties, q) when q in [nil, ""], do: properties
  defp filter_by_search(properties, q) do
    q = String.downcase(q)
    Enum.filter(properties, fn p ->
      String.contains?(String.downcase(p.title || ""), q) or
        String.contains?(String.downcase(p.city || ""), q) or
        String.contains?(String.downcase(p.state || ""), q)
    end)
  end

  defp compute_countdowns(properties) do
    properties
    |> Enum.filter(& &1.bidding_end_at)
    |> Map.new(fn p -> {p.id, compute_diff(p.bidding_end_at)} end)
  end

  defp compute_diff(end_at) do
    diff = DateTime.diff(end_at, DateTime.utc_now(), :second)

    if diff <= 0 do
      %{days: 0, hours: 0, minutes: 0, seconds: 0, expired: true}
    else
      %{
        days:    div(diff, 86_400),
        hours:   div(rem(diff, 86_400), 3_600),
        minutes: div(rem(diff, 3_600), 60),
        seconds: rem(diff, 60),
        expired: false
      }
    end
  end

  defp active_filters?(search, filter_status, filter_type) do
    search != "" or filter_status != "All" or filter_type != ""
  end
end
