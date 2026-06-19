defmodule BdlWeb.AuctionChannel do
  use Phoenix.Channel

  # Day 24: real-time auction price feed
  # join "auction:#{sale_id}" → subscribe to bid PubSub
  # Broadcasts: {:new_bid, %{price: ..., bidder: ...}}

  def join("auction:" <> _sale_id, _params, socket) do
    {:ok, socket}
  end
end
