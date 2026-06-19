defmodule Bdl.Auctions do
  use Ash.Domain

  resources do
    resource Bdl.Auctions.PropertySale
    resource Bdl.Auctions.BidAttempt
    resource Bdl.Auctions.BidEvent
    resource Bdl.Auctions.FlexBid
  end
end
