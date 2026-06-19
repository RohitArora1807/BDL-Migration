defmodule BdlWeb.AuctionComponents do
  use Phoenix.Component

  # Day 18+: reusable auction UI pieces
  # <.countdown_timer end_time={@sale.end_time} />
  # <.live_price amount={@current_price} />
  # <.bid_history_feed bids={@bids} />
end
