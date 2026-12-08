defmodule CubeMeet.MigrationRepo do
  @moduledoc """
  Test-only repo for the isolated migration-upgrade regressions
  (`test/cubemeet/migration_upgrade_test.exs`, F14): points at a temporary
  SQLite file so normal `mix test` runs can drive the real migration chain
  without touching the working dev/test databases. Never started in prod.
  """

  use Ecto.Repo, otp_app: :cubemeet, adapter: Ecto.Adapters.SQLite3
end
