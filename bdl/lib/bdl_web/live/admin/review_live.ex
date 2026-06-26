defmodule BdlWeb.Admin.ReviewLive do
  use BdlWeb, :live_view
  require Logger

  alias Bdl.Properties.Property
  alias Bdl.Accounts.User

  @impl true
  def mount(%{"id" => id}, _session, socket) do
    case load_property(id) do
      {:ok, property} ->
        inspectors = load_inspectors()

        {:ok,
         assign(socket,
           page_title: "Review Property",
           property: property,
           inspectors: inspectors,
           # first-review form
           inspector_id: to_string(property.inspector_id || ""),
           inspection_date: to_string(property.preferred_inspection_date || ""),
           admin_notes: property.admin_notes || "",
           # publish form
           bidding_start_at: "",
           bidding_duration_days: to_string(property.bidding_duration_days || 14),
           starting_bid: to_string(property.starting_bid || ""),
           reserve_price: to_string(property.reserve_price || ""),
           bid_increment: to_string(property.bid_increment || 500),
           buyer_premium_pct: to_string(property.buyer_premium_pct || 2.5),
           lightning_overall: "",
           lightning_notes: "",
           errors: %{},
           saving: false,
           flash_msg: nil,
           flash_type: nil
         )}

      {:error, _} ->
        {:ok, redirect(socket, to: "/admin/properties")}
    end
  end

  # ── First review: schedule inspection ────────────────────────────────────────

  @impl true
  def handle_event("schedule", params, socket) do
    inspector_id = parse_int(params["inspector_id"])
    inspection_date = parse_date(params["inspection_date"])
    admin_notes = params["admin_notes"] || ""

    errors =
      %{}
      |> maybe_err(:inspector_id, is_nil(inspector_id), "Select an inspector")
      |> maybe_err(:inspection_date, is_nil(inspection_date), "Set an inspection date")

    if errors == %{} do
      attrs = %{
        inspector_id: inspector_id,
        preferred_inspection_date: inspection_date,
        admin_notes: admin_notes
      }

      case Ash.update(socket.assigns.property, attrs,
             action: :schedule_inspection,
             authorize?: false
           ) do
        {:ok, updated} ->
          {:noreply,
           socket
           |> assign(property: updated, errors: %{}, saving: false)
           |> flash(:ok, "Inspection scheduled — inspector notified.")}

        {:error, err} ->
          Logger.error("schedule_inspection failed: #{inspect(err)}")
          {:noreply, flash(socket, :error, "Failed to schedule inspection.")}
      end
    else
      {:noreply, assign(socket, errors: errors)}
    end
  end

  # ── First review: reject ──────────────────────────────────────────────────────

  @impl true
  def handle_event("reject", params, socket) do
    admin_notes = params["admin_notes"] || ""

    case Ash.update(socket.assigns.property, %{admin_notes: admin_notes},
           action: :reject,
           authorize?: false
         ) do
      {:ok, updated} ->
        {:noreply,
         socket
         |> assign(property: updated, errors: %{})
         |> flash(:ok, "Property rejected.")}

      {:error, err} ->
        Logger.error("reject failed: #{inspect(err)}")
        {:noreply, flash(socket, :error, "Failed to reject property.")}
    end
  end

  # ── Publish ───────────────────────────────────────────────────────────────────

  @impl true
  def handle_event("publish", params, socket) do
    starting_bid      = parse_int(params["starting_bid"])
    reserve_price     = parse_int(params["reserve_price"])
    bid_increment     = parse_int(params["bid_increment"])
    buyer_premium_pct = parse_float(params["buyer_premium_pct"])
    bidding_start_at  = parse_datetime(params["bidding_start_at"])
    bidding_days      = parse_int(params["bidding_duration_days"])
    lightning_overall = parse_int(params["lightning_overall"])
    lightning_notes   = params["lightning_notes"] || ""

    errors =
      %{}
      |> maybe_err(:starting_bid, is_nil(starting_bid), "Starting bid required")
      |> maybe_err(:bidding_start_at, is_nil(bidding_start_at), "Bidding start date required")
      |> maybe_err(:bidding_duration_days, is_nil(bidding_days), "Duration required")
      |> maybe_err(:lightning_overall, is_nil(lightning_overall) or lightning_overall not in 1..10, "Score must be 1–10")

    if errors == %{} do
      lightning_score = %{
        "overall" => lightning_overall,
        "notes"   => lightning_notes
      }

      attrs = %{
        starting_bid:          starting_bid,
        reserve_price:         reserve_price,
        bid_increment:         bid_increment || 500,
        buyer_premium_pct:     buyer_premium_pct || 2.5,
        bidding_start_at:      bidding_start_at,
        bidding_duration_days: bidding_days,
        lightning_score:       lightning_score,
        price:                 starting_bid
      }

      case Ash.update(socket.assigns.property, attrs,
             action: :publish,
             authorize?: false
           ) do
        {:ok, updated} ->
          {:noreply,
           socket
           |> assign(property: updated, errors: %{})
           |> flash(:ok, "Property published and now live!")}

        {:error, err} ->
          Logger.error("publish failed: #{inspect(err)}")
          {:noreply, flash(socket, :error, "Failed to publish property.")}
      end
    else
      {:noreply, assign(socket, errors: errors)}
    end
  end

  # ── Helpers ───────────────────────────────────────────────────────────────────

  defp load_property(id) do
    Ash.get(Property, id, authorize?: false)
  end

  defp load_inspectors do
    case Ash.read(User, action: :inspectors, authorize?: false) do
      {:ok, users} -> users
      _ -> []
    end
  end

  defp flash(socket, :ok, msg),    do: assign(socket, flash_msg: msg, flash_type: :ok)
  defp flash(socket, :error, msg), do: assign(socket, flash_msg: msg, flash_type: :error)

  defp maybe_err(map, _k, false, _msg), do: map
  defp maybe_err(map, k, true, msg),    do: Map.put(map, k, msg)

  defp parse_int(nil), do: nil
  defp parse_int(""),  do: nil
  defp parse_int(v) when is_integer(v), do: v
  defp parse_int(v) do
    case Integer.parse(to_string(v)) do
      {n, _} -> n
      :error  -> nil
    end
  end

  defp parse_float(nil), do: nil
  defp parse_float(""),  do: nil
  defp parse_float(v) do
    case Float.parse(to_string(v)) do
      {f, _} -> f
      :error  -> nil
    end
  end

  defp parse_date(nil), do: nil
  defp parse_date(""),  do: nil
  defp parse_date(v) do
    case Date.from_iso8601(v) do
      {:ok, d} -> d
      _        -> nil
    end
  end

  defp parse_datetime(nil), do: nil
  defp parse_datetime(""),  do: nil
  defp parse_datetime(v) do
    case NaiveDateTime.from_iso8601(v <> ":00") do
      {:ok, ndt} -> DateTime.from_naive!(ndt, "Etc/UTC")
      _ ->
        case Date.from_iso8601(v) do
          {:ok, d} -> DateTime.new!(d, ~T[09:00:00], "Etc/UTC")
          _        -> nil
        end
    end
  end

  def inspector_name(%{first_name: f, last_name: l}), do: "#{f} #{l}"

  defp doc_url(property, key) do
    get_in(property.documents || %{}, [key])
  end

  def deed_url(p),     do: doc_url(p, "deed_document_url")
  def tax_url(p),      do: doc_url(p, "tax_bill_document_url")
  def mortgage_url(p), do: doc_url(p, "mortgage_statement_url")
end
