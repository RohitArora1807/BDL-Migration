defmodule Bdl.Workers.AuctionReminderWorker do
  use Oban.Worker, queue: :auctions, max_attempts: 3

  # Day 26: fires 1 hour before auction closes — notifies all watchers

  @impl Oban.Worker
  def perform(%Oban.Job{args: _args}) do
    :ok
  end
end
