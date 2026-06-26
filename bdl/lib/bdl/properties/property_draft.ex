defmodule Bdl.Properties.PropertyDraft do
  use Ash.Resource,
    domain: Bdl.Properties,
    data_layer: AshPostgres.DataLayer

  postgres do
    table "property_drafts"
    repo Bdl.Repo
  end

  attributes do
    uuid_primary_key :id
    attribute :seller_id, :integer, allow_nil?: false, public?: true
    attribute :current_step, :integer, default: 1, allow_nil?: false, public?: true
    attribute :form_data, :map, default: %{}, allow_nil?: false, public?: true
    create_timestamp :inserted_at
    update_timestamp :updated_at
  end

  identities do
    identity :unique_seller, [:seller_id]
  end

  actions do
    defaults [:read, :destroy]

    # Upserts by seller_id — safe to call repeatedly after each step
    create :save do
      accept [:seller_id, :current_step, :form_data]
      upsert? true
      upsert_identity :unique_seller
      upsert_fields [:current_step, :form_data]
    end

    read :by_seller do
      argument :seller_id, :integer, allow_nil?: false
      filter expr(seller_id == ^arg(:seller_id))
    end
  end
end
