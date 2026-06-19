# This file is responsible for configuring your application
# and its dependencies with the aid of the Config module.
#
# This configuration file is loaded before any dependency and
# is restricted to this project.

# General application configuration
import Config

config :bdl,
  ecto_repos: [Bdl.Repo],
  generators: [timestamp_type: :utc_datetime],
  ash_domains: [Bdl.Accounts, Bdl.Properties, Bdl.Auctions]

# Configure the endpoint
config :bdl, BdlWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [html: BdlWeb.ErrorHTML, json: BdlWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: Bdl.PubSub,
  live_view: [signing_salt: "PA+5chWy"],
  # Suppress :econnaborted noise — browser closed connection mid-response (normal)
  http: [thousand_island_options: [silent_terminate_on_error: true]]

# Configure esbuild (the version is required)
config :esbuild,
  version: "0.25.4",
  bdl: [
    args:
      ~w(js/app.js --bundle --target=es2022 --outdir=../priv/static/assets/js --external:/fonts/* --external:/images/* --alias:@=.),
    cd: Path.expand("../assets", __DIR__),
    env: %{"NODE_PATH" => [Path.expand("../deps", __DIR__), Mix.Project.build_path()]}
  ]

# Configure tailwind (the version is required)
config :tailwind,
  version: "4.1.12",
  bdl: [
    args: ~w(
      --input=assets/css/app.css
      --output=priv/static/assets/css/app.css
    ),
    cd: Path.expand("..", __DIR__)
  ]

# Configure Elixir's Logger
config :logger, :default_formatter,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

# Use Jason for JSON parsing in Phoenix
config :phoenix, :json_library, Jason

# Oban background job queues
config :bdl, Oban,
  repo: Bdl.Repo,
  queues: [default: 5, auctions: 10]

config :phoenix_live_view, :colocated_js,
  disable_symlink_warning: true

# Dedicated JWT signing secret — separate from secret_key_base so one
# compromised secret doesn't break sessions, CSRF tokens, and auth tokens.
# Override in runtime.exs / environment config with a strong random value.
config :bdl, token_signing_secret: "CHANGE_ME_IN_PROD_USE_64_CHAR_RANDOM_STRING_HERE_xxxxxxxxxxxxxxxxxxxx"

# Hammer rate-limiting backend (ETS — in-memory, no Redis needed for MVP)
config :hammer,
  backend: {Hammer.Backend.ETS, [expiry_ms: 60_000 * 60 * 4, cleanup_interval_ms: 60_000 * 10]}

# Mailer sender identity — override via MAILER_FROM_* env vars in production
config :bdl, :mailer_from,
  email: System.get_env("MAILER_FROM_EMAIL", "rohit.arora@mandsconsulting.com"),
  name: System.get_env("MAILER_FROM_NAME", "Rohit")

# Swoosh mailer — use Finch (already in project via req) for API adapters
config :swoosh, :api_client, Swoosh.ApiClient.Finch
config :swoosh, :finch_name, Swoosh.Finch

# Import environment specific config. This must remain at the bottom
# of this file so it overrides the configuration defined above.
import_config "#{config_env()}.exs"
