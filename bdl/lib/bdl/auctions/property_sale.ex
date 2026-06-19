defmodule Bdl.Auctions.PropertySale do
  use Ash.Resource,
    domain: Bdl.Auctions,
    data_layer: AshPostgres.DataLayer

  # Day 17: auction lifecycle state machine
  # States: draft → active → closing → sold | passed
  # Actions: :open, :close, :cancel

  postgres do
    table "property_sales"
    repo Bdl.Repo
  end

  attributes do
    uuid_primary_key :id
  end

  actions do
    defaults [:read]
  end

end
