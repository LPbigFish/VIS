# This file is responsible for configuring your application
# and its dependencies with the aid of the Config module.
#
# This configuration file is loaded before any dependency and
# is restricted to this project.

# General application configuration
import Config

config :cubemeet,
  namespace: CubeMeet,
  ecto_repos: [CubeMeet.Repo],
  generators: [timestamp_type: :utc_datetime]

# SQLite connection pragmas, verified against the locked ecto_sqlite3 0.26 /
# exqlite 0.43 adapters: `:journal_mode`, `:foreign_keys`, `:busy_timeout`
# and `:default_transaction_mode` are real adapter options (see
# Ecto.Adapters.SQLite3 moduledoc). IMMEDIATE transactions are the default
# so every check-then-write boundary serializes writers.
config :cubemeet, CubeMeet.Repo,
  journal_mode: :wal,
  foreign_keys: :on,
  busy_timeout: 5000,
  default_transaction_mode: :immediate

# Read-model cache (phase 7, R20/R27): the supervised Cachex instance holds
# versioned Cache-Aside snapshots of round/competition result reads with a
# TTL and a real size bound (LRW eviction). SQLite stays authoritative; the
# cache is only ever a rebuildable view.
config :cubemeet, :results_cache, ttl_ms: 60_000, max_entries: 1000

# Configure the endpoint
config :cubemeet, CubeMeetWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [html: CubeMeetWeb.ErrorHTML],
    layout: false
  ],
  pubsub_server: CubeMeet.PubSub,
  live_view: [signing_salt: "RaTm+R2K"]

# Persistent JSON results export (second storage beside SQLite): the
# directory is created by the export operation only — downloads read
# existing files and never create anything.
config :cubemeet, :export_dir, "exports"

# Configure Elixir's Logger
config :logger, :default_formatter,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

# Use Jason for JSON parsing in Phoenix
config :phoenix, :json_library, Jason

# Import environment specific config. This must remain at the bottom
# of this file so it overrides the configuration defined above.
import_config "#{config_env()}.exs"
