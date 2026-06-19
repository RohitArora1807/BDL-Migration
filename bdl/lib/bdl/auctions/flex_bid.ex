defmodule Bdl.Auctions.FlexBid do
  use Ash.Resource,
    domain: Bdl.Auctions,
    data_layer: AshPostgres.DataLayer

  # Day 19: flex bid state machine
  # States: pending → accepted | rejected | countered
  # Actions: :submit, :accept, :reject, :counter
  # Policy: only verified buyers can submit; only property owner can decide

  postgres do
    table "flex_bids"
    repo Bdl.Repo
  end

  attributes do
    uuid_primary_key :id
  end

  actions do
    defaults [:read]
  end

end
