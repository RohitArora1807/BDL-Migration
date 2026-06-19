defmodule BdlWeb.WebhookController do
  use BdlWeb, :controller

  # Day 15: Stripe webhook handler
  # POST /webhooks/stripe → verify signature → dispatch event

  def stripe(conn, _params) do
    send_resp(conn, 200, "ok")
  end
end
