# Demo seed script. Run explicitly via `mix ecto.setup` or
# `mix run priv/repo/seeds.exs`. It is idempotent-safe and never runs
# automatically in production (guard in CubeMeet.DemoSeed.seed/0).
#
# Seeds the discipline catalog, demo identities (no passwords, AM3) and the
# four competition states (draft / open / running / closed with real
# results) through the public contexts. See docs/DEMO.md for the demo
# identities, the repeat policy and limitations.

CubeMeet.DemoSeed.seed()
|> then(fn summary ->
  IO.puts("Seed hotovo:")
  IO.puts("  disciplíny: #{length(summary.disciplines)}")
  IO.puts("  uživatelé:  #{length(summary.users)} (identities bez hesel, AM3)")

  IO.puts("  uzavřená:  #{summary.closed.name} (#{summary.closed.status})")

  IO.puts(
    "  nová sada: koncept ##{summary.fresh.draft.id}, otevřená ##{summary.fresh.open.id}, probíhající ##{summary.fresh.running.id}"
  )
end)
