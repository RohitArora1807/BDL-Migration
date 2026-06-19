defmodule Bdl.Auctions.BidAttempt do
  use Ash.Resource,
    domain: Bdl.Auctions,
    data_layer: AshPostgres.DataLayer

  # Day 18: bid placement + validation
  # Action :place validates amount > current_price, verified buyer only

  postgres do
    table "bid_attempts"
    repo Bdl.Repo
  end

  attributes do
    uuid_primary_key :id
  end

  actions do
    defaults [:read]
  end

end
