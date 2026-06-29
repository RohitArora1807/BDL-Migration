defmodule Bdl.Properties.Property do
  use Ash.Resource,
    domain: Bdl.Properties,
    data_layer: AshPostgres.DataLayer

  postgres do
    table "properties"
    repo Bdl.Repo
  end

  attributes do
    uuid_primary_key :id

    # Card fields — safe to expose on homepage
    attribute :title, :string, allow_nil?: false, public?: true
    attribute :city, :string, allow_nil?: false, public?: true
    attribute :state, :string, allow_nil?: false, public?: true
    attribute :price, :integer, allow_nil?: false, public?: true
    attribute :beds, :integer, allow_nil?: false, public?: true
    attribute :baths, :integer, allow_nil?: false, public?: true
    attribute :sqft, :integer, allow_nil?: false, public?: true
    attribute :image_url, :string, allow_nil?: true, public?: true

    # Bidding
    attribute :listing_type, :string, allow_nil?: false, public?: true
    attribute :bidding_status, :string, allow_nil?: false, default: "Upcoming", public?: true
    attribute :bidding_end_at, :utc_datetime, allow_nil?: true, public?: true

    # Visibility
    attribute :status, :string, allow_nil?: false, default: "active", public?: true
    attribute :is_featured, :boolean, allow_nil?: false, default: false, public?: true

    # Address / basic info
    attribute :address, :string, allow_nil?: true, public?: true
    attribute :zip, :string, allow_nil?: true, public?: true
    attribute :year_built, :integer, allow_nil?: true, public?: true
    attribute :lot_size, :string, allow_nil?: true, public?: true
    attribute :property_type, :string, allow_nil?: true, public?: true
    attribute :description, :string, allow_nil?: true, public?: true

    # Pricing detail
    attribute :starting_bid, :integer, allow_nil?: true, public?: true
    attribute :reserve_price, :integer, allow_nil?: true, public?: true
    attribute :current_bid, :integer, allow_nil?: true, public?: true
    attribute :bid_count, :integer, allow_nil?: true, default: 0, public?: true
    attribute :bid_increment, :integer, allow_nil?: true, default: 500, public?: true
    attribute :buyer_premium_pct, :float, allow_nil?: true, default: 0.0, public?: true

    # Bidding config detail
    attribute :bidding_start_at, :utc_datetime, allow_nil?: true, public?: true
    attribute :bidding_duration_days, :integer, allow_nil?: true, public?: true
    attribute :allowed_bidding_types, {:array, :string}, allow_nil?: true, default: [], public?: true
    attribute :bidding_terms, :map, allow_nil?: true, public?: true

    # Images
    attribute :image_urls, {:array, :string}, allow_nil?: true, default: [], public?: true
    attribute :matterport_id, :string, allow_nil?: true, public?: true

    # Property details (JSONB)
    attribute :interior_features, :map, allow_nil?: true, public?: true
    attribute :building, :map, allow_nil?: true, public?: true
    attribute :kitchen, :map, allow_nil?: true, public?: true
    attribute :basement, :map, allow_nil?: true, public?: true
    attribute :laundry, :map, allow_nil?: true, public?: true
    attribute :major_updates, :map, allow_nil?: true, public?: true
    attribute :interior_features_list, {:array, :string}, allow_nil?: true, default: [], public?: true
    attribute :exterior_features_list, {:array, :string}, allow_nil?: true, default: [], public?: true
    attribute :parking_details, :map, allow_nil?: true, public?: true
    attribute :utilities_details, :map, allow_nil?: true, public?: true
    attribute :equipment_details, :map, allow_nil?: true, public?: true
    attribute :exterior_features, :map, allow_nil?: true, public?: true
    attribute :construction, :map, allow_nil?: true, public?: true
    attribute :community_features, :map, allow_nil?: true, public?: true
    attribute :other_amenities, {:array, :string}, allow_nil?: true, default: [], public?: true

    # Financials
    attribute :hoa, :map, allow_nil?: true, public?: true
    attribute :monthly_breakdown, :map, allow_nil?: true, public?: true
    attribute :lightning_score, :map, allow_nil?: true, public?: true

    # Reports
    attribute :inspection_summary, :map, allow_nil?: true, public?: true
    attribute :title_summary, :map, allow_nil?: true, public?: true

    # Neighborhood & documents
    attribute :neighborhood, :map, allow_nil?: true, public?: true
    attribute :documents, :map, allow_nil?: true, public?: true

    # Seller submission fields
    attribute :country, :string, allow_nil?: true, public?: true
    attribute :subdivision, :string, allow_nil?: true, public?: true
    attribute :preferred_inspection_date, :date, allow_nil?: true, public?: true
    attribute :inspection_notes, :string, allow_nil?: true, public?: true
    attribute :seller_id, :integer, allow_nil?: true, public?: true

    # Publish flow fields
    attribute :inspector_id, :integer, allow_nil?: true, public?: true
    attribute :admin_notes, :string, allow_nil?: true, public?: true

    timestamps()
  end

  actions do
    defaults [:read, :destroy]

    create :seller_submit do
      accept [
        :title, :city, :state, :beds, :baths, :sqft, :image_url,
        :address, :zip, :country, :subdivision, :year_built, :lot_size,
        :property_type, :description,
        :starting_bid, :reserve_price, :price, :current_bid,
        :bid_increment, :bidding_duration_days, :allowed_bidding_types,
        :building, :kitchen, :basement, :laundry, :major_updates,
        :interior_features, :interior_features_list,
        :exterior_features, :exterior_features_list,
        :parking_details, :utilities_details, :equipment_details,
        :community_features, :other_amenities,
        :hoa, :monthly_breakdown,
        :matterport_id, :preferred_inspection_date, :inspection_notes,
        :title_summary, :documents,
        :seller_id
      ]
      change set_attribute(:status, "pending_review")
      change set_attribute(:bidding_status, "Upcoming")
      change set_attribute(:listing_type, "active_auction")
      change set_attribute(:is_featured, false)
      change set_attribute(:bid_count, 0)
      change set_attribute(:buyer_premium_pct, 2.5)
    end

    create :seed do
      accept [
        :title, :city, :state, :price, :beds, :baths, :sqft, :image_url,
        :listing_type, :bidding_status, :bidding_end_at, :status, :is_featured
      ]
    end

    create :seed_detail do
      accept [
        :title, :city, :state, :price, :beds, :baths, :sqft, :image_url,
        :listing_type, :bidding_status, :bidding_end_at, :status, :is_featured,
        :address, :zip, :year_built, :lot_size, :property_type, :description,
        :starting_bid, :reserve_price, :current_bid, :bid_count, :bid_increment,
        :buyer_premium_pct, :bidding_start_at, :bidding_duration_days,
        :allowed_bidding_types, :bidding_terms, :image_urls, :matterport_id,
        :interior_features, :building, :kitchen, :basement, :laundry,
        :major_updates, :interior_features_list, :exterior_features_list,
        :parking_details, :utilities_details, :equipment_details,
        :exterior_features, :construction, :community_features, :other_amenities,
        :hoa, :monthly_breakdown, :lightning_score,
        :inspection_summary, :title_summary, :neighborhood, :documents
      ]
    end

    update :set_featured do
      accept [:is_featured]
    end

    # ── Publish flow actions ───────────────────────────────────────────────────

    update :schedule_inspection do
      require_atomic? false
      accept [:inspector_id, :preferred_inspection_date, :admin_notes]
      change set_attribute(:status, "inspection_scheduled")
    end

    update :complete_inspection do
      require_atomic? false
      accept [:inspection_summary]
      change set_attribute(:status, "inspection_completed")
    end

    update :publish do
      require_atomic? false
      accept [
        :starting_bid, :reserve_price, :bid_increment, :buyer_premium_pct,
        :bidding_start_at, :bidding_duration_days, :lightning_score, :price
      ]
      change set_attribute(:status, "active")
      change set_attribute(:bidding_status, "Upcoming")
    end

    update :reject do
      require_atomic? false
      accept [:admin_notes]
      change set_attribute(:status, "rejected")
    end

    # ── Publish flow read actions ──────────────────────────────────────────────

    read :pending_review do
      filter expr(status == "pending_review")
    end

    read :inspection_scheduled do
      filter expr(status == "inspection_scheduled")
    end

    read :inspection_completed do
      filter expr(status == "inspection_completed")
    end

    read :by_inspector do
      argument :inspector_id, :integer, allow_nil?: false
      filter expr(inspector_id == ^arg(:inspector_id) and status == "inspection_scheduled")
    end

    read :by_inspector_completed do
      argument :inspector_id, :integer, allow_nil?: false
      filter expr(
        inspector_id == ^arg(:inspector_id) and
        status in ["inspection_completed", "active", "rejected"]
      )
    end

    read :by_seller do
      argument :seller_id, :integer, allow_nil?: false
      filter expr(seller_id == ^arg(:seller_id))
    end

    read :featured do
      filter expr(is_featured == true and status == "active")
    end

    read :search do
      argument :listing_type, :string, allow_nil?: true
      argument :bidding_status, :string, allow_nil?: true

      filter expr(status == "active")

      filter expr(
        is_nil(^arg(:listing_type)) or ^arg(:listing_type) == "" or
          listing_type == ^arg(:listing_type)
      )

      filter expr(
        is_nil(^arg(:bidding_status)) or ^arg(:bidding_status) == "" or
          bidding_status == ^arg(:bidding_status)
      )
    end
  end
end
