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

    timestamps()
  end

  actions do
    defaults [:read, :destroy]

    create :seed do
      accept [
        :title, :city, :state, :price, :beds, :baths, :sqft, :image_url,
        :listing_type, :bidding_status, :bidding_end_at, :status, :is_featured
      ]
    end

    update :set_featured do
      accept [:is_featured]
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
