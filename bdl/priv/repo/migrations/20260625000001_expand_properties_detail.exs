defmodule Bdl.Repo.Migrations.ExpandPropertiesDetail do
  use Ecto.Migration

  def change do
    alter table(:properties) do
      # Address / basic info
      add :address, :text
      add :zip, :text
      add :year_built, :integer
      add :lot_size, :text
      add :property_type, :text
      add :description, :text

      # Pricing detail (flat for easy querying)
      add :starting_bid, :integer
      add :reserve_price, :integer
      add :current_bid, :integer
      add :bid_count, :integer, default: 0
      add :bid_increment, :integer, default: 500
      add :buyer_premium_pct, :float, default: 0.0

      # Bidding config detail
      add :bidding_start_at, :utc_datetime
      add :bidding_duration_days, :integer
      add :allowed_bidding_types, {:array, :text}, default: []
      add :bidding_terms, :map

      # Images
      add :image_urls, {:array, :text}, default: []
      add :matterport_id, :text

      # Property details (JSONB)
      add :interior_features, :map
      add :building, :map
      add :kitchen, :map
      add :basement, :map
      add :laundry, :map
      add :major_updates, :map
      add :interior_features_list, {:array, :text}, default: []
      add :exterior_features_list, {:array, :text}, default: []
      add :parking_details, :map
      add :utilities_details, :map
      add :equipment_details, :map
      add :exterior_features, :map
      add :construction, :map
      add :community_features, :map
      add :other_amenities, {:array, :text}, default: []

      # Financials
      add :hoa, :map
      add :monthly_breakdown, :map
      add :lightning_score, :map

      # Reports
      add :inspection_summary, :map
      add :title_summary, :map

      # Neighborhood & documents
      add :neighborhood, :map
      add :documents, :map
    end
  end
end
