defmodule BdlWeb.Properties.ShowLive do
  use BdlWeb, :live_view
  import BdlWeb.PropertyComponents
  require Logger

  @impl true
  def mount(_params, _session, socket) do
    timer_ref =
      if connected?(socket) do
        {:ok, ref} = :timer.send_interval(1000, self(), :tick)
        ref
      end

    {:ok,
     assign(socket,
       timer_ref: timer_ref,
       property: nil,
       images: [],
       thumb_images: [],
       map_address: "",
       mapbox_token: Application.get_env(:bdl, :mapbox_token, ""),
       active_image_index: 0,
       lightbox_open: false,
       lightbox_index: 0,
       show_all_modal: false,
       end_at: nil,
       countdown: %{days: 0, hours: 0, minutes: 0, seconds: 0, expired: true},
       description_expanded: false,
       features_expanded: false,
       neighborhood_tab: "Places",
       neighborhood_pill: "grocery",
       other_sub_tab: "General Details",
       neighborhood_amenities: []
     )}
  end

  @impl true
  def terminate(_reason, socket) do
    if ref = socket.assigns[:timer_ref], do: :timer.cancel(ref)
    :ok
  end

  @impl true
  def handle_params(%{"id" => id}, _uri, socket) do
    case load_property(id) do
      {:ok, property} ->
        end_at      = parse_end_at(get_in(property, [:bidding_config, :bidding_end_at]))
        raw_images  = get_in(property, [:images, :image_urls]) || []
        images      = Enum.map(raw_images, &cdn_url/1)
        thumb_images = Enum.map(raw_images, &cdn_url_thumb/1)
        map_address = "#{property[:address]}, #{property[:city]}, #{property[:state]} #{property[:zip]}"

        {:noreply,
         assign(socket,
           property: property,
           page_title: "#{property[:title]} — Bid Lightning",
           images: images,
           thumb_images: thumb_images,
           preload_image: List.first(images),
           map_address: map_address,
           end_at: end_at,
           countdown: compute_diff(end_at)
         )}

      {:error, :not_found} ->
        {:noreply,
         socket
         |> assign(property: nil, page_title: "Property Not Found — Bid Lightning")
         |> put_flash(:error, "Property not found.")}
    end
  end

  @impl true
  def handle_info(:tick, socket) do
    {:noreply, assign(socket, countdown: compute_diff(socket.assigns.end_at))}
  end

  @impl true
  def handle_event("set_image", %{"index" => idx}, socket) do
    {:noreply, assign(socket, active_image_index: String.to_integer(idx))}
  end

  @impl true
  def handle_event("open_lightbox", %{"index" => idx}, socket) do
    {:noreply, assign(socket, lightbox_open: true, lightbox_index: String.to_integer(idx))}
  end

  @impl true
  def handle_event("close_lightbox", _params, socket) do
    {:noreply, assign(socket, lightbox_open: false)}
  end

  @impl true
  def handle_event("lightbox_prev", _params, socket) do
    count = length(socket.assigns.images)
    if count > 0 do
      new_i = rem(socket.assigns.lightbox_index - 1 + count, count)
      {:noreply, assign(socket, lightbox_index: new_i)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_event("lightbox_next", _params, socket) do
    count = length(socket.assigns.images)
    if count > 0 do
      new_i = rem(socket.assigns.lightbox_index + 1, count)
      {:noreply, assign(socket, lightbox_index: new_i)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_event("open_all_modal", _params, socket) do
    {:noreply, assign(socket, show_all_modal: true)}
  end

  @impl true
  def handle_event("close_all_modal", _params, socket) do
    {:noreply, assign(socket, show_all_modal: false)}
  end

  @impl true
  def handle_event("toggle_description", _params, socket) do
    {:noreply, assign(socket, description_expanded: !socket.assigns.description_expanded)}
  end

  @impl true
  def handle_event("toggle_features", _params, socket) do
    {:noreply, assign(socket, features_expanded: !socket.assigns.features_expanded)}
  end

  @impl true
  def handle_event("set_neighborhood_tab", %{"tab" => tab}, socket) do
    socket = assign(socket, neighborhood_tab: tab)
    category = neighborhood_category(tab, socket.assigns.neighborhood_pill)
    {:noreply, push_event(socket, "update_neighborhood_markers", %{
      amenities: socket.assigns.neighborhood_amenities,
      category: category
    })}
  end

  @impl true
  def handle_event("set_neighborhood_pill", %{"pill" => pill}, socket) do
    socket = assign(socket, neighborhood_pill: pill)
    category = if socket.assigns.neighborhood_tab == "Places", do: pill, else: "none"
    {:noreply, push_event(socket, "update_neighborhood_markers", %{
      amenities: socket.assigns.neighborhood_amenities,
      category: category
    })}
  end

  @impl true
  def handle_event("set_other_sub_tab", %{"sub" => sub}, socket) do
    {:noreply, assign(socket, other_sub_tab: sub)}
  end

  @impl true
  def handle_event("neighborhood_loaded", %{"amenities" => amenities}, socket) do
    safe = amenities |> Enum.take(100) |> Enum.filter(&is_map/1)
    {:noreply, assign(socket, neighborhood_amenities: safe)}
  end

  @impl true
  def handle_event("keydown", %{"key" => key}, socket) do
    case key do
      "Escape" ->
        {:noreply, assign(socket, lightbox_open: false, show_all_modal: false)}

      "ArrowLeft" when socket.assigns.lightbox_open ->
        count = length(socket.assigns.images)
        if count > 0 do
          new_i = rem(socket.assigns.lightbox_index - 1 + count, count)
          {:noreply, assign(socket, lightbox_index: new_i)}
        else
          {:noreply, socket}
        end

      "ArrowRight" when socket.assigns.lightbox_open ->
        count = length(socket.assigns.images)
        if count > 0 do
          new_i = rem(socket.assigns.lightbox_index + 1, count)
          {:noreply, assign(socket, lightbox_index: new_i)}
        else
          {:noreply, socket}
        end

      _ ->
        {:noreply, socket}
    end
  end

  # ── Private ──

  defp neighborhood_category("Places", pill), do: pill
  defp neighborhood_category("Schools", _), do: "school"
  defp neighborhood_category(_, _), do: "none"

  defp load_property(id) do
    case Ash.get(Bdl.Properties.Property, id) do
      {:ok, record} -> {:ok, build_property_map(record)}
      _ -> {:error, :not_found}
    end
  rescue
    e ->
      Logger.error("[ShowLive] property load failed: #{inspect(e)}")
      {:error, :not_found}
  end

  defp build_property_map(p) do
    %{
      id: to_string(p.id),
      title: p.title,
      address: p.address || "",
      city: p.city,
      state: p.state,
      zip: p.zip || "",
      year_built: p.year_built,
      lot_size: p.lot_size,
      property_type: p.property_type || "residential",
      listing_type: p.listing_type,
      status: p.status,
      is_featured: p.is_featured,
      pricing: %{
        price: p.price,
        starting_bid: p.starting_bid || p.price,
        reserve_price: p.reserve_price || p.price,
        current_bid: p.current_bid || p.price,
        bid_count: p.bid_count || 0,
        bid_increment: p.bid_increment || 500,
        buyer_premium_pct: p.buyer_premium_pct || 2.5
      },
      basics: %{
        bedrooms: p.beds,
        bathrooms: p.baths,
        sqft: p.sqft,
        description: p.description || ""
      },
      bidding_config: %{
        days_remaining: p.bidding_duration_days || 9,
        bidding_start_at: p.bidding_start_at,
        bidding_end_at: p.bidding_end_at,
        bidding_duration_days: p.bidding_duration_days,
        allowed_bidding_types: p.allowed_bidding_types || ["active_auction"],
        terms: atomize_map(p.bidding_terms)
      },
      images: %{
        main_image_url: p.image_url,
        image_urls: case p.image_urls || [] do
          [] ->
            fallbacks = [p.image_url, get_in(p.inspection_summary || %{}, ["main_image"])]
            Enum.reject(fallbacks, &is_nil/1)
          urls -> urls
        end,
        matterport_id: p.matterport_id
      },
      interior_features: atomize_map(p.interior_features),
      building: atomize_map(p.building),
      kitchen: atomize_map(p.kitchen),
      basement: atomize_map(p.basement),
      laundry: atomize_map(p.laundry),
      major_updates: atomize_map(p.major_updates),
      interior_features_list: p.interior_features_list || [],
      exterior_features_list: p.exterior_features_list || [],
      parking_details: atomize_map(p.parking_details),
      utilities_details: atomize_map(p.utilities_details),
      equipment_details: atomize_map(p.equipment_details),
      exterior_features: atomize_map(p.exterior_features),
      construction: atomize_map(p.construction),
      community_features: atomize_map(p.community_features),
      other_amenities: p.other_amenities || [],
      hoa: atomize_map(p.hoa),
      monthly_breakdown: atomize_map(p.monthly_breakdown),
      lightning_score: p.lightning_score || %{},
      inspection_summary: p.inspection_summary || %{},
      title_summary: atomize_map(p.title_summary),
      neighborhood: atomize_map(p.neighborhood),
      documents: atomize_map(p.documents)
    }
  end

  defp atomize_map(nil), do: %{}
  defp atomize_map(m) when is_map(m) do
    Map.new(m, fn {k, v} ->
      key =
        if is_binary(k) do
          try do
            String.to_existing_atom(k)
          rescue
            ArgumentError -> k
          end
        else
          k
        end
      {key, atomize_val(v)}
    end)
  end

  defp atomize_val(v) when is_map(v), do: atomize_map(v)
  defp atomize_val(v) when is_list(v), do: Enum.map(v, &atomize_val/1)
  defp atomize_val(v), do: v

  defp parse_end_at(nil), do: nil
  defp parse_end_at(%DateTime{} = dt), do: dt

  defp parse_end_at(str) when is_binary(str) do
    case DateTime.from_iso8601(str) do
      {:ok, dt, _} -> dt
      _ -> nil
    end
  end

  defp compute_diff(nil), do: %{days: 0, hours: 0, minutes: 0, seconds: 0, expired: true}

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
end
