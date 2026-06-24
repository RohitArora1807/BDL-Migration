defmodule Bdl.Repo.Migrations.AddPropertyCardFields do
  use Ecto.Migration

  def up do
    alter table(:properties) do
      add :title, :text, null: false, default: ""
      add :city, :text, null: false, default: ""
      add :state, :text, null: false, default: ""
      add :price, :integer, null: false, default: 0
      add :beds, :integer, null: false, default: 0
      add :baths, :integer, null: false, default: 0
      add :sqft, :integer, null: false, default: 0
      add :image_url, :text
      add :listing_type, :text, null: false, default: "proxy"
      add :bidding_status, :text, null: false, default: "Upcoming"
      add :bidding_end_at, :utc_datetime
      add :status, :text, null: false, default: "active"
      add :is_featured, :boolean, null: false, default: false
      add :inserted_at, :utc_datetime_usec, null: false, default: fragment("(now() AT TIME ZONE 'utc')")
      add :updated_at, :utc_datetime_usec, null: false, default: fragment("(now() AT TIME ZONE 'utc')")
    end
  end

  def down do
    alter table(:properties) do
      remove :title
      remove :city
      remove :state
      remove :price
      remove :beds
      remove :baths
      remove :sqft
      remove :image_url
      remove :listing_type
      remove :bidding_status
      remove :bidding_end_at
      remove :status
      remove :is_featured
      remove :inserted_at
      remove :updated_at
    end
  end
end
