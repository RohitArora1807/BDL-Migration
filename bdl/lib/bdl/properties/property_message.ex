defmodule Bdl.Properties.PropertyMessage do
  use Ash.Resource,
    domain: Bdl.Properties,
    data_layer: AshPostgres.DataLayer

  # Day 10: buyer-to-seller messaging on a property listing

  postgres do
    table "property_messages"
    repo Bdl.Repo
  end

  attributes do
    uuid_primary_key :id
  end

  actions do
    defaults [:read]
  end

end
