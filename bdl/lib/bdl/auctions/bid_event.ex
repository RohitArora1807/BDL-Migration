defmodule Bdl.Auctions.BidEvent do
  use Ash.Resource,
    domain: Bdl.Auctions,
    data_layer: AshPostgres.DataLayer

  # Day 18: append-only audit log — every bid, outbid, win recorded
  # No update or destroy policy = Ash.Error.Forbidden automatically

  postgres do
    table "bid_events"
    repo Bdl.Repo
  end

  attributes do
    uuid_primary_key :id
  end

  actions do
    defaults [:read]
  end

end
