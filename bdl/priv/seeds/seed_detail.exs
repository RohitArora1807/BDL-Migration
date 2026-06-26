# Seed the full 441 Kensington Ave detail property into the database.
# Run with: mix run priv/seeds/seed_detail.exs

alias Bdl.Properties.Property
require Ash.Query

# Remove any existing 441 Kensington records so this is idempotent
existing =
  Property
  |> Ash.Query.filter(title == "441 Kensington Ave")
  |> Ash.read!()

Enum.each(existing, fn p ->
  Ash.destroy!(p)
  IO.puts("  Removed existing: #{p.id}")
end)

attrs = %{
  # ── Card / listing basics ──────────────────────────────────────────────────
  title: "441 Kensington Ave",
  city: "Morgantown",
  state: "WV",
  price: 62_200,
  beds: 2,
  baths: 1,
  sqft: 672,
  image_url: "https://bidlightning-property-images.s3.us-east-1.amazonaws.com/properties/441+Kensington+Ave/Main.png",
  listing_type: "active_auction",
  bidding_status: "Live Bidding",
  bidding_end_at: ~U[2026-07-04 23:59:00Z],
  status: "active",
  is_featured: true,

  # ── Address / property info ────────────────────────────────────────────────
  address: "441 Kensington Ave",
  zip: "26505",
  year_built: 1950,
  lot_size: "0.92 acres",
  property_type: "residential",
  description: "Two bedroom one full bath located in Star City, West Virginia. Close to University Avenue with access to entertainment, shopping, dining and public transportation. This charming home sits on nearly an acre of land with off-street parking for two vehicles. The property features forced air heating and central cooling, making it comfortable year-round. Recent updates include fresh paint and updated fixtures throughout. Ideal for investors or first-time buyers looking for an affordable entry into the Morgantown market, with strong rental demand from WVU students and staff in the area.",

  # ── Pricing ───────────────────────────────────────────────────────────────
  starting_bid: 45_000,
  reserve_price: 58_000,
  current_bid: 54_500,
  bid_count: 11,
  bid_increment: 500,
  buyer_premium_pct: 2.5,

  # ── Bidding config ────────────────────────────────────────────────────────
  bidding_start_at: ~U[2026-06-20 09:00:00Z],
  bidding_duration_days: 14,
  allowed_bidding_types: ["active_auction"],
  bidding_terms: %{
    "important_rules" => [
      "Bids placed in the last 5 minutes extend the sale by 5 minutes",
      "All bids are binding and cannot be retracted",
      "Proxy bidding system automatically bids up to your maximum"
    ],
    "financing_info" => "Cash offers preferred. Financing available with pre-approval required."
  },

  # ── Images ────────────────────────────────────────────────────────────────
  image_urls: [
    "https://bidlightning-property-images.s3.us-east-1.amazonaws.com/properties/441+Kensington+Ave/Main.png",
    "https://bidlightning-property-images.s3.us-east-1.amazonaws.com/properties/441+Kensington+Ave/Screen+Shot+2025-10-13+at+4.44.30+PM~2.png",
    "https://bidlightning-property-images.s3.us-east-1.amazonaws.com/properties/441+Kensington+Ave/Screen+Shot+2025-10-13+at+4.44.47+PM~2.png",
    "https://bidlightning-property-images.s3.us-east-1.amazonaws.com/properties/441+Kensington+Ave/Screen+Shot+2025-10-13+at+4.44.56+PM~2.png",
    "https://bidlightning-property-images.s3.us-east-1.amazonaws.com/properties/441+Kensington+Ave/Screen+Shot+2025-10-13+at+4.45.03+PM~2.png"
  ],
  matterport_id: "yawbmgJA7Ab",

  # ── Interior features ─────────────────────────────────────────────────────
  interior_features: %{
    "bedrooms_and_bathrooms" => %{
      "bedrooms" => "2",
      "bathrooms" => "1",
      "full_baths" => "1",
      "half_baths" => "0"
    },
    "heating" => %{"type" => "Forced air"},
    "cooling" => %{"type" => "Central"},
    "appliances" => %{"included" => "Range / Oven, Refrigerator"},
    "flooring" => "Carpet",
    "total_livable_area" => "672 sqft"
  },

  # ── Building structure ────────────────────────────────────────────────────
  building: %{
    "stories" => "Two-Story",
    "ceiling_height" => "8 ft",
    "foundation_type" => "Pier & Beam",
    "home_type" => "Single Family"
  },

  # ── Kitchen ───────────────────────────────────────────────────────────────
  kitchen: %{
    "level" => "Main",
    "countertop" => "Laminate",
    "flooring" => "Vinyl",
    "appliances" => ["Oven/Range", "Refrigerator"]
  },

  # ── Basement ──────────────────────────────────────────────────────────────
  basement: %{
    "condition" => "No Basement",
    "sqft" => nil,
    "walkout" => false
  },

  # ── Laundry ───────────────────────────────────────────────────────────────
  laundry: %{
    "location" => "Main Floor",
    "setup" => "Hookups Only",
    "washer_dryer_included" => false
  },

  # ── Major updates ─────────────────────────────────────────────────────────
  major_updates: %{
    "roof_year" => 2018,
    "roof_material" => "Asphalt Shingle",
    "hvac_year" => 2015,
    "kitchen_year" => 2010,
    "custom_updates" => [
      "Fresh interior paint (2024)",
      "Updated light fixtures (2024)"
    ]
  },

  # ── Feature lists ─────────────────────────────────────────────────────────
  interior_features_list: ["Central Air", "Central Heat", "Window Coverings"],
  exterior_features_list: ["Driveway", "Fenced Yard", "Shed/Storage"],

  # ── Parking ───────────────────────────────────────────────────────────────
  parking_details: %{
    "garage_type" => "None",
    "spaces" => 2,
    "driveway_surface" => "Gravel",
    "other_features" => []
  },

  # ── Utilities ─────────────────────────────────────────────────────────────
  utilities_details: %{
    "electricity" => "220V / Grid",
    "water_source" => "City / Municipal",
    "sewer" => "City Sewer",
    "gas" => "Natural Gas",
    "internet" => ["Cable", "DSL"]
  },

  # ── Equipment ─────────────────────────────────────────────────────────────
  equipment_details: %{
    "heating" => ["Forced Air"],
    "cooling" => ["Central AC"],
    "water_heater" => "Gas Tank",
    "other_equipment" => ["Disposal"]
  },

  # ── Exterior features ─────────────────────────────────────────────────────
  exterior_features: %{
    "parking" => %{"total_spaces" => "2", "features" => "Off-street"},
    "exterior" => "Metal Siding",
    "lot_size" => "0.92 Acres",
    "parcel_number" => "3117000202820000"
  },

  # ── Construction ──────────────────────────────────────────────────────────
  construction: %{
    "home_type" => "SingleFamily",
    "materials" => "Metal",
    "year_built" => 1950
  },

  # ── Community ─────────────────────────────────────────────────────────────
  community_features: %{"region" => "Morgantown"},

  # ── Other amenities ───────────────────────────────────────────────────────
  other_amenities: ["Cable TV Ready", "Oven/range", "Window Coverings"],

  # ── HOA ───────────────────────────────────────────────────────────────────
  hoa: %{
    "fee" => 450.0,
    "includes" => ["Roof maintenance", "Landscaping security", "Gym access"]
  },

  # ── Monthly breakdown ─────────────────────────────────────────────────────
  monthly_breakdown: %{
    "mortgage" => 14_000,
    "property_tax" => 2_500,
    "insurance" => 450,
    "hoa" => 150,
    "utilities" => 400,
    "total" => 17_500
  },

  # ── Lightning score ───────────────────────────────────────────────────────
  lightning_score: %{
    "total" => 1000,
    "breakdown" => %{
      "market_value" => 250,
      "location" => 250,
      "condition" => 250,
      "investment_potential" => 250
    },
    "sheet_url" => "https://example.com/docs/lightning-score-sheet.pdf"
  },

  # ── Inspection summary ────────────────────────────────────────────────────
  inspection_summary: %{
    "description" => "Professional inspection completed. Property shows excellent maintenance with minor cosmetic updates recommended.",
    "hvac" => %{"severity" => "Low", "issues" => 1, "cost" => "$500"},
    "plumbing" => %{"severity" => "Low", "issues" => 0, "cost" => "$0"},
    "structural" => %{"severity" => "Low", "issues" => 0, "cost" => "$0"},
    "cosmetic" => %{"severity" => "Medium", "issues" => 3, "cost" => "$2,500"},
    "total_repair_estimate" => "$3,000"
  },

  # ── Title summary ─────────────────────────────────────────────────────────
  title_summary: %{
    "status" => "Clear Title Found, Ready for Transfer",
    "risk_level" => "Low Risk",
    "covenant" => %{
      "description" => "HOA CC&Rs: Architectural review required for exterior modifications.",
      "severity" => "Low"
    },
    "easement" => %{
      "description" => "Utility Easement: 10-foot public utility easement along the rear lot line.",
      "severity" => "Low"
    },
    "liens_judgments" => %{
      "description" => "No Liens, Judgments, or Unreleased Mortgages Found."
    }
  },

  # ── Neighborhood ──────────────────────────────────────────────────────────
  neighborhood: %{
    "walk_score" => 45,
    "transit_score" => 30,
    "bike_score" => 25,
    "projections_url" => "https://example.com/projections",
    "local_details" => %{
      "safety_index" => 72,
      "ambient_noise" => "Low (Quiet neighborhood)",
      "clean_water_quality" => "Good",
      "watershed_grade" => "B+",
      "mining_activity_risk" => "Low"
    },
    "municipal" => %{
      "infrastructure_budget" => "$42M (5-year plan)",
      "investment_grade" => "B+",
      "summary" => "Steady investment in roads and utilities",
      "plan_grade" => "A-",
      "projected_population_growth" => "+3.2% (5yr)"
    },
    "places" => [
      %{"name" => "Star City Kroger", "category" => "grocery", "distance" => "0.3 mi"},
      %{"name" => "Aldi Food Market", "category" => "grocery", "distance" => "1.4 mi"},
      %{"name" => "Subway Restaurant", "category" => "restaurant", "distance" => "0.2 mi"},
      %{"name" => "McDonald's", "category" => "restaurant", "distance" => "0.4 mi"},
      %{"name" => "Star City Community Park", "category" => "park", "distance" => "0.5 mi"},
      %{"name" => "CVS Pharmacy", "category" => "shopping", "distance" => "0.4 mi"},
      %{"name" => "Mon Health Medical Center", "category" => "hospital", "distance" => "2.1 mi"},
      %{"name" => "WesBanco Bank", "category" => "bank", "distance" => "0.8 mi"},
      %{"name" => "WVU Student Recreation Center", "category" => "sports", "distance" => "1.2 mi"},
      %{"name" => "Star City Elementary School", "category" => "school", "distance" => "0.6 mi"},
      %{"name" => "University High School", "category" => "school", "distance" => "1.8 mi"},
      %{"name" => "WVU Main Campus", "category" => "school", "distance" => "2.3 mi"}
    ]
  },

  # ── Documents ─────────────────────────────────────────────────────────────
  documents: %{
    "deed_document_url" => nil,
    "tax_bill_document_url" => nil,
    "mortgage_statement_url" => nil
  }
}

case Ash.create(Property, attrs, action: :seed_detail) do
  {:ok, p} ->
    IO.puts("")
    IO.puts("  Created: #{p.title}")
    IO.puts("  UUID:    #{p.id}")
    IO.puts("  URL:     http://localhost:4000/properties/#{p.id}")
    IO.puts("")

  {:error, err} ->
    IO.puts("  Failed: #{inspect(err)}")
end

IO.puts("Done.")
