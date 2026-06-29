defmodule BdlWeb.Properties.SubmitLive do
  use BdlWeb, :live_view
  require Logger

  # ── Constants ──────────────────────────────────────────────────────────────

  @total_steps 8

  @property_types ["Single Family Home", "Condo", "Townhouse", "Multi-Family", "Land", "Other"]
  @stories_opts   ["Single Story", "Two-Story", "Split-Level", "Tri-Level", "Multi-Level"]
  @ceiling_opts   ["8 ft", "9 ft", "10 ft+", "Vaulted", "Cathedral"]
  @foundation_opts ["Slab", "Crawl Space", "Full Basement", "Pier & Beam", "Other"]
  @roof_mat_opts  ["Asphalt Shingle", "Metal", "Tile", "Flat / TPO", "Wood Shake", "Slate"]
  @countertop_opts ["Granite", "Quartz", "Marble", "Laminate", "Butcher Block", "Concrete", "Other"]
  @kitchen_floor_opts ["Hardwood", "Tile", "Vinyl", "Laminate", "Other"]
  @kitchen_apps_opts  ["Dishwasher", "Disposal", "Microwave", "Oven/Range", "Refrigerator", "Wine Fridge", "Warming Drawer"]
  @flooring_opts  ["Hardwood", "Tile", "Carpet", "Laminate", "Marble", "Vinyl", "Concrete", "Bamboo"]
  @levels         ["Main", "Second", "Third", "Basement", "Loft"]
  @basement_opts  ["No Basement", "Fully Finished", "Partially Finished", "Unfinished"]
  @laundry_locs   ["Main Floor", "Upper Floor", "Basement", "Garage"]
  @laundry_setup  ["In-Unit", "Shared", "Hookups Only", "None"]
  @interior_feature_opts [
    "Walk-in Closet", "Master Suite", "Home Office", "Bonus Room",
    "Central Air", "Central Heat", "Crown Molding", "Recessed Lighting",
    "Smart Home Features", "Pantry", "Kitchen Island", "Window Coverings"
  ]
  @exterior_feature_opts [
    "Deck", "Patio", "Balcony", "Fenced Yard", "Landscaped Yard",
    "Sprinkler System", "Pool", "Hot Tub", "Outdoor Kitchen", "Fire Pit",
    "Shed/Storage", "New Roof", "New Windows", "New HVAC", "Solar Panels", "Driveway"
  ]
  @garage_opts    ["None", "Attached", "Detached", "Carport", "Tandem"]
  @driveway_opts  ["Concrete", "Asphalt", "Gravel", "Paver", "Dirt", "None"]
  @parking_extras ["EV Charging", "RV Parking", "Boat Parking", "Covered Parking", "Gated"]
  @electricity_opts ["220V / Grid", "Solar", "Grid + Solar", "Off-Grid"]
  @water_opts     ["City / Municipal", "Private Well", "Shared Well"]
  @sewer_opts     ["City Sewer", "Septic Tank"]
  @gas_opts       ["Natural Gas", "Propane", "Electric Only", "None"]
  @internet_opts  ["Fiber", "Cable", "DSL", "Satellite", "Fixed Wireless"]
  @heating_opts   ["Forced Air", "Radiant / In-Floor", "Heat Pump", "Baseboard Electric", "Boiler", "Wood Stove", "None"]
  @cooling_opts   ["Central AC", "Mini-Split", "Window Units", "Evaporative / Swamp", "None"]
  @water_heater_opts ["Gas Tank", "Electric Tank", "Tankless Gas", "Tankless Electric", "Solar", "Heat Pump"]
  @other_equip_opts  ["Dishwasher", "Disposal", "Intercom", "Security System", "Central Vacuum", "Water Softener", "Generator"]
  @bid_presets    [250, 500, 1_000, 2_500, 5_000]
  @hoa_options    ["Landscaping", "Roof Maintenance", "Exterior Insurance", "Water/Sewer", "Trash", "Snow Removal",
                   "Pool Maintenance", "Gym Access", "Security", "Common Area Maintenance"]
  @title_status_opts ["Clear Title Found, Ready for Transfer", "Title Issues Present", "Pending Clearance", "Under Review"]
  @us_states [
    {"Alabama", "AL"}, {"Alaska", "AK"}, {"Arizona", "AZ"}, {"Arkansas", "AR"},
    {"California", "CA"}, {"Colorado", "CO"}, {"Connecticut", "CT"}, {"Delaware", "DE"},
    {"Florida", "FL"}, {"Georgia", "GA"}, {"Hawaii", "HI"}, {"Idaho", "ID"},
    {"Illinois", "IL"}, {"Indiana", "IN"}, {"Iowa", "IA"}, {"Kansas", "KS"},
    {"Kentucky", "KY"}, {"Louisiana", "LA"}, {"Maine", "ME"}, {"Maryland", "MD"},
    {"Massachusetts", "MA"}, {"Michigan", "MI"}, {"Minnesota", "MN"}, {"Mississippi", "MS"},
    {"Missouri", "MO"}, {"Montana", "MT"}, {"Nebraska", "NE"}, {"Nevada", "NV"},
    {"New Hampshire", "NH"}, {"New Jersey", "NJ"}, {"New Mexico", "NM"}, {"New York", "NY"},
    {"North Carolina", "NC"}, {"North Dakota", "ND"}, {"Ohio", "OH"}, {"Oklahoma", "OK"},
    {"Oregon", "OR"}, {"Pennsylvania", "PA"}, {"Rhode Island", "RI"}, {"South Carolina", "SC"},
    {"South Dakota", "SD"}, {"Tennessee", "TN"}, {"Texas", "TX"}, {"Utah", "UT"},
    {"Vermont", "VT"}, {"Virginia", "VA"}, {"Washington", "WA"}, {"West Virginia", "WV"},
    {"Wisconsin", "WI"}, {"Wyoming", "WY"}, {"Washington D.C.", "DC"}
  ]

  # ── Mount ──────────────────────────────────────────────────────────────────

  @impl true
  def mount(_params, _session, socket) do
    user  = socket.assigns.current_user
    draft = load_draft(user.id)

    base =
      socket
      |> assign(page_title: "List Your Property — Bid Lightning")
      |> assign(step: 1, errors: %{}, saving: false, draft_id: nil)
      # Step 1 — Location
      |> assign(address: "", city: "", state: "WV", zip: "", country: "US", subdivision: "")
      # Step 2 — Basic Info
      |> assign(title: "", property_type: "", year_built: "", beds: "", baths: "", sqft: "", lot_size: "", description: "")
      # Step 3 — Property Details
      |> assign(
        building_stories: "", building_ceiling: "", building_foundation: "",
        interior_features: [], exterior_features: [],
        kitchen_level: "", kitchen_countertop: "", kitchen_flooring: "", kitchen_appliances: [],
        flooring: [],
        basement_condition: "", basement_sqft: "", basement_walkout: false,
        laundry_location: "", laundry_setup: "", washer_dryer_included: false,
        roof_year: "", roof_material: "", hvac_year: "", kitchen_update_year: "",
        garage_type: "", parking_spaces: "", driveway_surface: "", parking_extras: [],
        electricity: "", water_source: "", sewer: "", gas: "", internet: [],
        heating: [], cooling: [], water_heater: "", other_equipment: []
      )
      # Step 4 — Virtual Tour & Inspection
      |> assign(matterport_id: "", inspection_date: "", inspection_notes: "")
      # Step 5 — Pricing & Bidding
      |> assign(starting_bid: "", reserve_price: "", bid_increment: 500, bidding_mode: "STANDARD")
      # Step 6 — Monthly Breakdown
      |> assign(hoa_items: [], utilities_monthly: "")
      # Step 7 — Legal & Title
      |> assign(title_status: "", liens_judgments: "", covenants: "", easements: "")
      |> assign(deed_url: nil, tax_bill_url: nil, mortgage_url: nil)
      # Step 8 — Terms
      |> assign(term_accuracy: false, term_authority: false, term_agreed: false)
      # Uploads — auto_upload: true starts the WebSocket transfer immediately on file selection
      |> allow_upload(:deed_doc,     accept: ~w(.pdf .doc .docx), max_entries: 1, max_file_size: 10_000_000, auto_upload: true)
      |> allow_upload(:tax_bill_doc, accept: ~w(.pdf .doc .docx), max_entries: 1, max_file_size: 10_000_000, auto_upload: true)
      |> allow_upload(:mortgage_doc, accept: ~w(.pdf .doc .docx), max_entries: 1, max_file_size: 10_000_000, auto_upload: true)

    {:ok, if(draft, do: restore_from_draft(base, draft), else: base)}
  end

  # ── Navigation ─────────────────────────────────────────────────────────────

  @impl true
  def handle_event("next", params, socket) do
    socket = update_form(socket, params)
    socket = if socket.assigns.step == 7, do: consume_documents(socket), else: socket
    case validate_step(socket) do
      :ok ->
        next_step = min(socket.assigns.step + 1, @total_steps)
        socket = assign(socket, step: next_step, errors: %{})
        send(self(), {:persist_draft, socket.assigns.current_user.id, next_step, build_form_data(socket.assigns)})
        {:noreply, socket}
      {:error, errors} ->
        {:noreply, assign(socket, errors: errors)}
    end
  end

  @impl true
  def handle_event("back", _params, socket) do
    {:noreply, assign(socket, step: max(socket.assigns.step - 1, 1), errors: %{})}
  end

  @impl true
  def handle_event("validate", params, socket) do
    {:noreply, socket |> update_form(params) |> assign(errors: %{})}
  end

  # ── Toggle events (multi-select chips) ─────────────────────────────────────

  @impl true
  def handle_event("toggle_interior_feature", %{"feature" => feature}, socket) do
    {:noreply, assign(socket, interior_features: toggle_list(socket.assigns.interior_features, feature))}
  end

  @impl true
  def handle_event("toggle_exterior_feature", %{"feature" => feature}, socket) do
    {:noreply, assign(socket, exterior_features: toggle_list(socket.assigns.exterior_features, feature))}
  end

  @impl true
  def handle_event("toggle_kitchen_app", %{"app" => app}, socket) do
    {:noreply, assign(socket, kitchen_appliances: toggle_list(socket.assigns.kitchen_appliances, app))}
  end

  @impl true
  def handle_event("toggle_flooring", %{"item" => item}, socket) do
    {:noreply, assign(socket, flooring: toggle_list(socket.assigns.flooring, item))}
  end

  @impl true
  def handle_event("toggle_parking_extra", %{"item" => item}, socket) do
    {:noreply, assign(socket, parking_extras: toggle_list(socket.assigns.parking_extras, item))}
  end

  @impl true
  def handle_event("toggle_internet", %{"item" => item}, socket) do
    {:noreply, assign(socket, internet: toggle_list(socket.assigns.internet, item))}
  end

  @impl true
  def handle_event("toggle_heating", %{"item" => item}, socket) do
    {:noreply, assign(socket, heating: toggle_list(socket.assigns.heating, item))}
  end

  @impl true
  def handle_event("toggle_cooling", %{"item" => item}, socket) do
    {:noreply, assign(socket, cooling: toggle_list(socket.assigns.cooling, item))}
  end

  @impl true
  def handle_event("toggle_other_equip", %{"item" => item}, socket) do
    {:noreply, assign(socket, other_equipment: toggle_list(socket.assigns.other_equipment, item))}
  end

  @impl true
  def handle_event("toggle_basement_walkout", _params, socket) do
    {:noreply, assign(socket, basement_walkout: !socket.assigns.basement_walkout)}
  end

  @impl true
  def handle_event("toggle_washer_dryer", _params, socket) do
    {:noreply, assign(socket, washer_dryer_included: !socket.assigns.washer_dryer_included)}
  end

  # ── Bid increment presets ──────────────────────────────────────────────────

  @impl true
  def handle_event("set_bid_increment", %{"amount" => amount}, socket) do
    {:noreply, assign(socket, bid_increment: String.to_integer(amount))}
  end

  # ── Bidding mode ───────────────────────────────────────────────────────────

  @impl true
  def handle_event("set_bidding_mode", %{"mode" => mode}, socket) when mode in ["STANDARD", "FLEX"] do
    {:noreply, assign(socket, bidding_mode: mode)}
  end
  def handle_event("set_bidding_mode", _params, socket), do: {:noreply, socket}

  # ── HOA items ──────────────────────────────────────────────────────────────

  @impl true
  def handle_event("toggle_hoa_item", %{"name" => name}, socket) do
    items = socket.assigns.hoa_items
    updated =
      if Enum.any?(items, &(&1.name == name)) do
        Enum.reject(items, &(&1.name == name))
      else
        items ++ [%{name: name, amount: ""}]
      end
    {:noreply, assign(socket, hoa_items: updated)}
  end

  @impl true
  def handle_event("set_hoa_amount", %{"name" => name, "value" => value}, socket) do
    items = Enum.map(socket.assigns.hoa_items, fn i ->
      if i.name == name, do: %{i | amount: value}, else: i
    end)
    {:noreply, assign(socket, hoa_items: items)}
  end

  @impl true
  def handle_event("add_custom_hoa", %{"custom" => name}, socket) do
    name = String.trim(name)
    if name == "" or Enum.any?(socket.assigns.hoa_items, &(&1.name == name)) do
      {:noreply, socket}
    else
      {:noreply, assign(socket, hoa_items: socket.assigns.hoa_items ++ [%{name: name, amount: ""}])}
    end
  end

  # ── Document clear / cancel ────────────────────────────────────────────────

  @impl true
  def handle_event("clear_upload", %{"field" => field}, socket) do
    key = String.to_existing_atom(field)
    {:noreply, assign(socket, [{key, nil}])}
  end

  @impl true
  def handle_event("cancel_upload", %{"upload" => upload, "entry" => entry_ref}, socket) do
    {:noreply, cancel_upload(socket, String.to_existing_atom(upload), entry_ref)}
  end

  # ── Terms toggles ──────────────────────────────────────────────────────────

  @impl true
  def handle_event("toggle_term", %{"term" => term}, socket) do
    case term do
      "accuracy"   -> {:noreply, assign(socket, term_accuracy: !socket.assigns.term_accuracy)}
      "authority"  -> {:noreply, assign(socket, term_authority: !socket.assigns.term_authority)}
      "agreed"     -> {:noreply, assign(socket, term_agreed: !socket.assigns.term_agreed)}
      _ -> {:noreply, socket}
    end
  end

  # ── Final submit ───────────────────────────────────────────────────────────

  @impl true
  def handle_event("submit", _params, socket) do
    socket = assign(socket, saving: true, errors: %{})

    result =
      try do
        with :ok <- validate_terms(socket),
             attrs <- build_property_attrs(socket),
             {:ok, property} <- Ash.create(Bdl.Properties.Property, attrs,
               action: :seller_submit, authorize?: false) do
          {:ok, property.id}
        else
          {:error, :terms} -> {:error, :terms}
          {:error, reason} ->
            Logger.error("[SubmitLive] submit failed: #{inspect(reason)}")
            {:error, :ash}
        end
      rescue
        e ->
          Logger.error("[SubmitLive] submit exception: #{inspect(e)}")
          {:error, :exception}
      end

    case result do
      {:ok, property_id} ->
        delete_draft(socket)
        {:noreply,
         socket
         |> assign(saving: false)
         |> put_flash(:info, "Property submitted! Our team will review it shortly.")
         |> push_navigate(to: "/properties/#{property_id}")}
      {:error, :terms} ->
        {:noreply, assign(socket, saving: false, errors: %{terms: "Please accept all terms before submitting"})}
      {:error, _} ->
        {:noreply, assign(socket, saving: false, errors: %{submit: "Submission failed. Please check your inputs and try again."})}
    end
  end

  @impl true
  def handle_info({:persist_draft, seller_id, step, form_data}, socket) do
    case Ash.create(
           Bdl.Properties.PropertyDraft,
           %{seller_id: seller_id, current_step: step, form_data: form_data},
           action: :save,
           authorize?: false
         ) do
      {:ok, draft} -> {:noreply, assign(socket, draft_id: draft.id)}
      _ -> {:noreply, socket}
    end
  end

  # ── Assign-from-form-params ────────────────────────────────────────────────

  defp update_form(socket, params) do
    case socket.assigns.step do
      1 ->
        assign(socket,
          address: Map.get(params, "address", socket.assigns.address),
          city: Map.get(params, "city", socket.assigns.city),
          state: Map.get(params, "state", socket.assigns.state),
          zip: Map.get(params, "zip", socket.assigns.zip),
          country: Map.get(params, "country", socket.assigns.country),
          subdivision: Map.get(params, "subdivision", socket.assigns.subdivision)
        )
      2 ->
        assign(socket,
          title: Map.get(params, "title", socket.assigns.title),
          property_type: Map.get(params, "property_type", socket.assigns.property_type),
          year_built: Map.get(params, "year_built", socket.assigns.year_built),
          beds: Map.get(params, "beds", socket.assigns.beds),
          baths: Map.get(params, "baths", socket.assigns.baths),
          sqft: Map.get(params, "sqft", socket.assigns.sqft),
          lot_size: Map.get(params, "lot_size", socket.assigns.lot_size),
          description: Map.get(params, "description", socket.assigns.description)
        )
      3 ->
        assign(socket,
          building_stories: Map.get(params, "building_stories", socket.assigns.building_stories),
          building_ceiling: Map.get(params, "building_ceiling", socket.assigns.building_ceiling),
          building_foundation: Map.get(params, "building_foundation", socket.assigns.building_foundation),
          kitchen_level: Map.get(params, "kitchen_level", socket.assigns.kitchen_level),
          kitchen_countertop: Map.get(params, "kitchen_countertop", socket.assigns.kitchen_countertop),
          kitchen_flooring: Map.get(params, "kitchen_flooring", socket.assigns.kitchen_flooring),
          basement_condition: Map.get(params, "basement_condition", socket.assigns.basement_condition),
          basement_sqft: Map.get(params, "basement_sqft", socket.assigns.basement_sqft),
          laundry_location: Map.get(params, "laundry_location", socket.assigns.laundry_location),
          laundry_setup: Map.get(params, "laundry_setup", socket.assigns.laundry_setup),
          roof_year: Map.get(params, "roof_year", socket.assigns.roof_year),
          roof_material: Map.get(params, "roof_material", socket.assigns.roof_material),
          hvac_year: Map.get(params, "hvac_year", socket.assigns.hvac_year),
          kitchen_update_year: Map.get(params, "kitchen_update_year", socket.assigns.kitchen_update_year),
          garage_type: Map.get(params, "garage_type", socket.assigns.garage_type),
          parking_spaces: Map.get(params, "parking_spaces", socket.assigns.parking_spaces),
          driveway_surface: Map.get(params, "driveway_surface", socket.assigns.driveway_surface),
          electricity: Map.get(params, "electricity", socket.assigns.electricity),
          water_source: Map.get(params, "water_source", socket.assigns.water_source),
          sewer: Map.get(params, "sewer", socket.assigns.sewer),
          gas: Map.get(params, "gas", socket.assigns.gas),
          water_heater: Map.get(params, "water_heater", socket.assigns.water_heater)
        )
      4 ->
        assign(socket,
          matterport_id: Map.get(params, "matterport_id", socket.assigns.matterport_id),
          inspection_date: Map.get(params, "inspection_date", socket.assigns.inspection_date),
          inspection_notes: Map.get(params, "inspection_notes", socket.assigns.inspection_notes)
        )
      5 ->
        assign(socket,
          starting_bid: Map.get(params, "starting_bid", socket.assigns.starting_bid),
          reserve_price: Map.get(params, "reserve_price", socket.assigns.reserve_price),
          bid_increment: params |> Map.get("bid_increment", to_string(socket.assigns.bid_increment)) |> parse_int_or(socket.assigns.bid_increment)
        )
      6 ->
        assign(socket,
          utilities_monthly: Map.get(params, "utilities_monthly", socket.assigns.utilities_monthly)
        )
      7 ->
        assign(socket,
          title_status: Map.get(params, "title_status", socket.assigns.title_status),
          liens_judgments: Map.get(params, "liens_judgments", socket.assigns.liens_judgments),
          covenants: Map.get(params, "covenants", socket.assigns.covenants),
          easements: Map.get(params, "easements", socket.assigns.easements)
        )
      _ -> socket
    end
  end

  # ── Validation ─────────────────────────────────────────────────────────────

  defp validate_step(socket) do
    errors =
      case socket.assigns.step do
        1 -> validate_step1(socket.assigns)
        2 -> validate_step2(socket.assigns)
        3 -> %{}
        4 -> validate_step4(socket.assigns)
        5 -> validate_step5(socket.assigns)
        6 -> validate_step6(socket.assigns)
        7 -> validate_step7(socket.assigns)
        _ -> %{}
      end

    if map_size(errors) == 0, do: :ok, else: {:error, errors}
  end

  defp validate_step1(a) do
    %{}
    |> maybe_error(:address, blank?(a.address), "Street address is required")
    |> maybe_error(:city, blank?(a.city), "City is required")
    |> maybe_error(:state, blank?(a.state), "State is required")
    |> maybe_error(:zip, blank?(a.zip), "ZIP code is required")
  end

  defp validate_step2(a) do
    year = parse_int(a.year_built)
    current_year = Date.utc_today().year
    %{}
    |> maybe_error(:title, blank?(a.title), "Property title is required")
    |> maybe_error(:property_type, blank?(a.property_type), "Property type is required")
    |> maybe_error(:year_built, is_nil(year), "Year built is required")
    |> maybe_error(:year_built, not is_nil(year) and (year < 1800 or year > current_year), "Enter a valid year (1800–#{current_year})")
    |> maybe_error(:beds, is_nil(parse_int(a.beds)), "Bedrooms is required")
    |> maybe_error(:baths, is_nil(parse_int(a.baths)), "Bathrooms is required")
    |> maybe_error(:sqft, is_nil(parse_int(a.sqft)), "Square footage is required")
    |> maybe_error(:description, blank?(a.description), "Description is required")
    |> maybe_error(:description, not blank?(a.description) and String.length(a.description) < 50, "Description must be at least 50 characters")
  end

  defp validate_step4(a) do
    %{}
    |> maybe_error(:inspection_date, blank?(a.inspection_date), "Preferred inspection date is required")
  end

  defp validate_step5(a) do
    sb = parse_int(a.starting_bid)
    rp = parse_int(a.reserve_price)
    flex? = a.bidding_mode == "FLEX"
    %{}
    |> maybe_error(:starting_bid, is_nil(sb) or sb <= 0, "Starting bid must be greater than 0")
    |> maybe_error(:reserve_price, not flex? and not is_nil(rp) and not is_nil(sb) and rp < sb, "Reserve price cannot be less than starting bid")
    |> maybe_error(:bid_increment, not flex? and a.bid_increment <= 0, "Bid increment must be greater than 0")
  end

  defp validate_step6(a) do
    %{}
    |> maybe_error(:hoa_items, Enum.empty?(a.hoa_items), "Select at least one HOA item")
    |> then(fn errors ->
      Enum.reduce(a.hoa_items, errors, fn item, acc ->
        if blank?(item.amount) or is_nil(parse_int(item.amount)) do
          Map.put(acc, :"hoa_#{item.name}", "Amount required")
        else
          acc
        end
      end)
    end)
    |> maybe_error(:utilities_monthly, blank?(a.utilities_monthly), "Utilities estimate is required")
  end

  defp validate_step7(a) do
    %{}
    |> maybe_error(:title_status, blank?(a.title_status), "Title status is required")
    |> maybe_error(:deed_url, is_nil(a.deed_url), "Deed document is required")
    |> maybe_error(:tax_bill_url, is_nil(a.tax_bill_url), "Tax bill document is required")
  end

  defp validate_terms(socket) do
    a = socket.assigns
    if a.term_accuracy and a.term_authority and a.term_agreed, do: :ok, else: {:error, :terms}
  end

  # ── Submit builder ─────────────────────────────────────────────────────────

  defp build_property_attrs(socket) do
    a = socket.assigns
    hoa_total = a.hoa_items |> Enum.map(&(parse_int(&1.amount) || 0)) |> Enum.sum()
    utilities = parse_int(a.utilities_monthly) || 0
    sb = parse_int(a.starting_bid) || 0

    %{
      # Step 1
      address: a.address, city: a.city, state: a.state, zip: a.zip,
      country: a.country, subdivision: a.subdivision,

      # Step 2
      title: a.title, property_type: a.property_type,
      year_built: parse_int(a.year_built),
      beds: parse_int(a.beds), baths: parse_int(a.baths),
      sqft: parse_int(a.sqft), lot_size: a.lot_size,
      description: a.description,

      # Step 3 — JSONB maps matching property detail page schema
      building: %{
        "stories" => a.building_stories, "ceiling_height" => a.building_ceiling,
        "foundation_type" => a.building_foundation, "home_type" => a.property_type
      },
      kitchen: %{
        "level" => a.kitchen_level, "countertop" => a.kitchen_countertop,
        "flooring" => a.kitchen_flooring, "appliances" => a.kitchen_appliances
      },
      basement: %{
        "condition" => a.basement_condition, "sqft" => a.basement_sqft,
        "walkout" => a.basement_walkout
      },
      laundry: %{
        "location" => a.laundry_location, "setup" => a.laundry_setup,
        "washer_dryer_included" => a.washer_dryer_included
      },
      major_updates: %{
        "roof_year" => parse_int(a.roof_year), "roof_material" => a.roof_material,
        "hvac_year" => parse_int(a.hvac_year), "kitchen_year" => parse_int(a.kitchen_update_year),
        "custom_updates" => []
      },
      interior_features: %{
        "flooring" => Enum.join(a.flooring, ", "),
        "total_livable_area" => "#{a.sqft} sqft",
        "bedrooms_and_bathrooms" => %{
          "bedrooms" => to_string(a.beds), "bathrooms" => to_string(a.baths),
          "full_baths" => to_string(a.baths), "half_baths" => "0"
        }
      },
      interior_features_list: a.interior_features,
      exterior_features: %{
        "exterior" => "", "lot_size" => a.lot_size,
        "parking" => %{"total_spaces" => to_string(a.parking_spaces), "features" => a.driveway_surface}
      },
      exterior_features_list: a.exterior_features,
      parking_details: %{
        "garage_type" => a.garage_type, "spaces" => parse_int(a.parking_spaces) || 0,
        "driveway_surface" => a.driveway_surface, "other_features" => a.parking_extras
      },
      utilities_details: %{
        "electricity" => a.electricity, "water_source" => a.water_source,
        "sewer" => a.sewer, "gas" => a.gas, "internet" => a.internet
      },
      equipment_details: %{
        "heating" => a.heating, "cooling" => a.cooling,
        "water_heater" => a.water_heater, "other_equipment" => a.other_equipment
      },
      community_features: %{"region" => a.city},
      other_amenities: a.interior_features ++ a.exterior_features,

      # Step 4
      matterport_id: nilify(a.matterport_id),
      preferred_inspection_date: parse_date(a.inspection_date),
      inspection_notes: nilify(a.inspection_notes),

      # Step 5
      starting_bid: sb, reserve_price: parse_int(a.reserve_price),
      bid_increment: a.bid_increment, bidding_duration_days: 30,
      allowed_bidding_types: if(a.bidding_mode == "FLEX",
        do: ["PROXY", "SELLER_HELD_NOTE", "LEASE_OPTION", "LEASE_ONLY"],
        else: ["PROXY"]),
      price: sb, current_bid: sb,

      # Step 6
      hoa: %{"fee" => hoa_total, "includes" => Enum.map(a.hoa_items, & &1.name)},
      monthly_breakdown: %{
        "mortgage" => 0, "property_tax" => 0, "insurance" => 0,
        "hoa" => hoa_total, "utilities" => utilities,
        "total" => hoa_total + utilities
      },

      # Step 7
      title_summary: %{
        "status" => a.title_status, "risk_level" => "Under Review",
        "liens_judgments" => %{"description" => a.liens_judgments},
        "covenant" => %{"description" => a.covenants, "severity" => "Pending"},
        "easement" => %{"description" => a.easements, "severity" => "Pending"}
      },
      documents: %{
        "deed_document_url" => a.deed_url,
        "tax_bill_document_url" => a.tax_bill_url,
        "mortgage_statement_url" => a.mortgage_url
      },

      # Seller tracking
      seller_id: socket.assigns.current_user.id
    }
  end

  # ── Helpers ────────────────────────────────────────────────────────────────

  defp toggle_list(list, item) do
    if item in list, do: List.delete(list, item), else: [item | list]
  end

  defp blank?(nil), do: true
  defp blank?(""), do: true
  defp blank?(s) when is_binary(s), do: String.trim(s) == ""
  defp blank?(_), do: false

  defp parse_int(nil), do: nil
  defp parse_int(""), do: nil
  defp parse_int(s) when is_binary(s) do
    case Integer.parse(String.trim(s)) do
      {n, ""} -> n
      {n, _}  -> n
      :error  -> nil
    end
  end
  defp parse_int(n) when is_integer(n), do: n
  defp parse_int(_), do: nil

  defp parse_int_or(s, default) do
    case parse_int(s) do
      nil -> default
      n   -> n
    end
  end

  defp parse_date(""), do: nil
  defp parse_date(nil), do: nil
  defp parse_date(s) do
    case Date.from_iso8601(s) do
      {:ok, d} -> d
      _ -> nil
    end
  end

  defp nilify(""), do: nil
  defp nilify(v), do: v

  defp maybe_error(errors, _key, false, _msg), do: errors
  defp maybe_error(errors, key, true, msg), do: Map.put(errors, key, msg)

  # Expose constants to template
  def property_types, do: @property_types
  def stories_opts, do: @stories_opts
  def ceiling_opts, do: @ceiling_opts
  def foundation_opts, do: @foundation_opts
  def roof_mat_opts, do: @roof_mat_opts
  def countertop_opts, do: @countertop_opts
  def kitchen_floor_opts, do: @kitchen_floor_opts
  def kitchen_apps_opts, do: @kitchen_apps_opts
  def flooring_opts, do: @flooring_opts
  def levels, do: @levels
  def basement_opts, do: @basement_opts
  def laundry_locs, do: @laundry_locs
  def laundry_setup_opts, do: @laundry_setup
  def interior_feature_opts, do: @interior_feature_opts
  def exterior_feature_opts, do: @exterior_feature_opts
  def garage_opts, do: @garage_opts
  def driveway_opts, do: @driveway_opts
  def parking_extras_opts, do: @parking_extras
  def electricity_opts, do: @electricity_opts
  def water_opts, do: @water_opts
  def sewer_opts, do: @sewer_opts
  def gas_opts, do: @gas_opts
  def internet_opts, do: @internet_opts
  def heating_opts, do: @heating_opts
  def cooling_opts, do: @cooling_opts
  def water_heater_opts, do: @water_heater_opts
  def other_equip_opts, do: @other_equip_opts
  def bid_presets, do: @bid_presets
  def hoa_options, do: @hoa_options
  def title_status_opts, do: @title_status_opts
  def us_states, do: @us_states
  def total_steps, do: @total_steps

  # ── Document upload helpers ───────────────────────────────────────────────────

  defp consume_documents(socket) do
    deed_url = do_consume_upload(socket, :deed_doc)
    tax_url  = do_consume_upload(socket, :tax_bill_doc)
    mort_url = do_consume_upload(socket, :mortgage_doc)

    socket
    |> assign(deed_url:     deed_url     || socket.assigns.deed_url)
    |> assign(tax_bill_url: tax_url      || socket.assigns.tax_bill_url)
    |> assign(mortgage_url: mort_url     || socket.assigns.mortgage_url)
  end

  defp do_consume_upload(socket, ref) do
    dest_dir = Path.join([:code.priv_dir(:bdl), "static", "uploads", "documents"])
    File.mkdir_p!(dest_dir)

    try do
      results =
        consume_uploaded_entries(socket, ref, fn %{path: tmp_path}, entry ->
          filename = "#{System.unique_integer([:positive])}_#{entry.client_name}"
          dest = Path.join(dest_dir, filename)
          File.cp!(tmp_path, dest)
          {:ok, "/uploads/documents/#{filename}"}
        end)

      List.first(results)
    rescue
      e ->
        Logger.error("Upload consume failed for #{ref}: #{inspect(e)}")
        nil
    end
  end

  defp error_to_string(:too_large), do: "File too large (max 10 MB)"
  defp error_to_string(:not_accepted), do: "Invalid file type (PDF, DOC, DOCX only)"
  defp error_to_string(:too_many_files), do: "Only one file allowed"
  defp error_to_string(_), do: "Upload error"

  # ── Draft persistence ────────────────────────────────────────────────────────

  defp load_draft(seller_id) do
    Bdl.Properties.PropertyDraft
    |> Ash.Query.for_read(:by_seller, %{seller_id: seller_id})
    |> Ash.read_one(authorize?: false)
    |> case do
      {:ok, draft} -> draft
      _ -> nil
    end
  end

  defp delete_draft(socket) do
    load_draft(socket.assigns.current_user.id)
    |> case do
      nil -> :ok
      draft -> Ash.destroy(draft, authorize?: false)
    end
  end

  defp restore_from_draft(socket, draft) do
    fd = draft.form_data

    socket
    |> assign(draft_id: draft.id, step: draft.current_step)
    |> assign(
      address: get_fd(fd, "address"),
      city: get_fd(fd, "city"),
      state: get_fd(fd, "state", "WV"),
      zip: get_fd(fd, "zip"),
      country: get_fd(fd, "country", "US"),
      subdivision: get_fd(fd, "subdivision")
    )
    |> assign(
      title: get_fd(fd, "title"),
      property_type: get_fd(fd, "property_type"),
      year_built: get_fd(fd, "year_built"),
      beds: get_fd(fd, "beds"),
      baths: get_fd(fd, "baths"),
      sqft: get_fd(fd, "sqft"),
      lot_size: get_fd(fd, "lot_size"),
      description: get_fd(fd, "description")
    )
    |> assign(
      building_stories: get_fd(fd, "building_stories"),
      building_ceiling: get_fd(fd, "building_ceiling"),
      building_foundation: get_fd(fd, "building_foundation"),
      interior_features: get_fd_list(fd, "interior_features"),
      exterior_features: get_fd_list(fd, "exterior_features"),
      kitchen_level: get_fd(fd, "kitchen_level"),
      kitchen_countertop: get_fd(fd, "kitchen_countertop"),
      kitchen_flooring: get_fd(fd, "kitchen_flooring"),
      kitchen_appliances: get_fd_list(fd, "kitchen_appliances"),
      flooring: get_fd_list(fd, "flooring"),
      basement_condition: get_fd(fd, "basement_condition"),
      basement_sqft: get_fd(fd, "basement_sqft"),
      basement_walkout: Map.get(fd, "basement_walkout", false),
      laundry_location: get_fd(fd, "laundry_location"),
      laundry_setup: get_fd(fd, "laundry_setup"),
      washer_dryer_included: Map.get(fd, "washer_dryer_included", false),
      roof_year: get_fd(fd, "roof_year"),
      roof_material: get_fd(fd, "roof_material"),
      hvac_year: get_fd(fd, "hvac_year"),
      kitchen_update_year: get_fd(fd, "kitchen_update_year"),
      garage_type: get_fd(fd, "garage_type"),
      parking_spaces: get_fd(fd, "parking_spaces"),
      driveway_surface: get_fd(fd, "driveway_surface"),
      parking_extras: get_fd_list(fd, "parking_extras"),
      electricity: get_fd(fd, "electricity"),
      water_source: get_fd(fd, "water_source"),
      sewer: get_fd(fd, "sewer"),
      gas: get_fd(fd, "gas"),
      internet: get_fd_list(fd, "internet"),
      heating: get_fd_list(fd, "heating"),
      cooling: get_fd_list(fd, "cooling"),
      water_heater: get_fd(fd, "water_heater"),
      other_equipment: get_fd_list(fd, "other_equipment")
    )
    |> assign(
      matterport_id: get_fd(fd, "matterport_id"),
      inspection_date: get_fd(fd, "inspection_date"),
      inspection_notes: get_fd(fd, "inspection_notes")
    )
    |> assign(
      starting_bid: get_fd(fd, "starting_bid"),
      reserve_price: get_fd(fd, "reserve_price"),
      bid_increment: Map.get(fd, "bid_increment", 500),
      bidding_mode: get_fd(fd, "bidding_mode", "STANDARD")
    )
    |> assign(
      hoa_items: fd |> Map.get("hoa_items", []) |> Enum.map(&atomize_map_keys/1),
      utilities_monthly: get_fd(fd, "utilities_monthly")
    )
    |> assign(
      title_status: get_fd(fd, "title_status"),
      liens_judgments: get_fd(fd, "liens_judgments"),
      covenants: get_fd(fd, "covenants"),
      easements: get_fd(fd, "easements"),
      deed_url: Map.get(fd, "deed_url"),
      tax_bill_url: Map.get(fd, "tax_bill_url"),
      mortgage_url: Map.get(fd, "mortgage_url")
    )
  end

  defp build_form_data(a) do
    %{
      "address" => a.address, "city" => a.city, "state" => a.state,
      "zip" => a.zip, "country" => a.country, "subdivision" => a.subdivision,
      "title" => a.title, "property_type" => a.property_type,
      "year_built" => a.year_built, "beds" => a.beds, "baths" => a.baths,
      "sqft" => a.sqft, "lot_size" => a.lot_size, "description" => a.description,
      "building_stories" => a.building_stories, "building_ceiling" => a.building_ceiling,
      "building_foundation" => a.building_foundation,
      "interior_features" => a.interior_features, "exterior_features" => a.exterior_features,
      "kitchen_level" => a.kitchen_level, "kitchen_countertop" => a.kitchen_countertop,
      "kitchen_flooring" => a.kitchen_flooring, "kitchen_appliances" => a.kitchen_appliances,
      "flooring" => a.flooring,
      "basement_condition" => a.basement_condition, "basement_sqft" => a.basement_sqft,
      "basement_walkout" => a.basement_walkout,
      "laundry_location" => a.laundry_location, "laundry_setup" => a.laundry_setup,
      "washer_dryer_included" => a.washer_dryer_included,
      "roof_year" => a.roof_year, "roof_material" => a.roof_material,
      "hvac_year" => a.hvac_year, "kitchen_update_year" => a.kitchen_update_year,
      "garage_type" => a.garage_type, "parking_spaces" => a.parking_spaces,
      "driveway_surface" => a.driveway_surface, "parking_extras" => a.parking_extras,
      "electricity" => a.electricity, "water_source" => a.water_source,
      "sewer" => a.sewer, "gas" => a.gas, "internet" => a.internet,
      "heating" => a.heating, "cooling" => a.cooling,
      "water_heater" => a.water_heater, "other_equipment" => a.other_equipment,
      "matterport_id" => a.matterport_id, "inspection_date" => a.inspection_date,
      "inspection_notes" => a.inspection_notes,
      "starting_bid" => a.starting_bid, "reserve_price" => a.reserve_price,
      "bid_increment" => a.bid_increment, "bidding_mode" => a.bidding_mode,
      "hoa_items" => a.hoa_items,
      "utilities_monthly" => a.utilities_monthly,
      "title_status" => a.title_status, "liens_judgments" => a.liens_judgments,
      "covenants" => a.covenants, "easements" => a.easements,
      "deed_url" => a.deed_url, "tax_bill_url" => a.tax_bill_url,
      "mortgage_url" => a.mortgage_url
    }
  end

  defp get_fd(map, key, default \\ ""), do: Map.get(map, key, default) || default
  defp get_fd_list(map, key), do: Map.get(map, key, []) || []

  defp atomize_map_keys(map) when is_map(map) do
    Map.new(map, fn {k, v} -> {String.to_atom(k), v} end)
  end
  defp atomize_map_keys(other), do: other
end
