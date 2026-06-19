defmodule Bdl.Properties.Favourite do
  use Ash.Resource,
    domain: Bdl.Properties,
    data_layer: AshPostgres.DataLayer

  # Day 10: join resource — User ↔ Property many-to-many
  # identity :unique_user_property prevents duplicate favourites

  postgres do
    table "favourites"
    repo Bdl.Repo
  end

  attributes do
    uuid_primary_key :id
  end

  actions do
    defaults [:read]
  end

end
