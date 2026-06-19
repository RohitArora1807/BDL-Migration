defmodule Bdl.Workers.AuctionEndWorker do
  use Oban.Worker, queue: :auctions, max_attempts: 3

  # Day 26: closes auction, determines winner, sends emails
  # Scheduled at auction end_time when auction is created

  @impl Oban.Worker
  def perform(%Oban.Job{args: _args}) do
    :ok
  end
end
