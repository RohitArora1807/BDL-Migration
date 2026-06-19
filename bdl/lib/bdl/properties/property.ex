defmodule Bdl.Properties.Property do
  use Ash.Resource,
    domain: Bdl.Properties,
    data_layer: AshPostgres.DataLayer

  # Day 7-9: add attributes (title, price, location, status, type, images),
  # actions (:publish, :archive), owner policy

  postgres do
    table "properties"
    repo Bdl.Repo
  end

  attributes do
    uuid_primary_key :id
  end

  actions do
    defaults [:read]
  end

end
