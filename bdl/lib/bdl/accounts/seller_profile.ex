defmodule Bdl.Accounts.SellerProfile do
  use Ash.Resource,
    domain: Bdl.Accounts,
    data_layer: AshPostgres.DataLayer

  # Day 5: add attributes, actions, policies

  postgres do
    table "seller_profiles"
    repo Bdl.Repo
  end

  attributes do
    uuid_primary_key :id
  end

  actions do
    defaults [:read]
  end

end
