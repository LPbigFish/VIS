# builder-T2D1-1 — bounded F13/F14 correction (AM2/AM3, R25/R31)

Implemented, not verified. main HEAD 580a728, native aarch64, `nix develop path:. -c`, ponytail+elixir.

## Changed paths (verified vs `.opencode/work/artifacts/t2d1-baseline/`)
- `priv/repo/migrations/20261130160000_auth_removal_and_attempt_guards.exs` — F13: preflight (still first in `up/0`, before any schema change) now also blocks while any `users.hashed_password` is nonempty; reports count + affected **user ids only** (never hash values) with the safe explicit path (archive backup → set `hashed_password = ''` → re-run); token guard unchanged; moduledoc + `down/0` placeholder comment corrected (only empty hashes can reach the DROP).
- NEW `test/support/migration_repo.ex` — test-only `CubeMeet.MigrationRepo` (Ecto/SQLite3, prod-never) for isolated temp-file databases.
- NEW `test/cubemeet/migration_upgrade_test.exs` — 11 durable isolated upgrade regressions runnable by normal `mix test` (Ecto.Migrator on temp SQLite files; setup creates, `on_exit` removes `db`/`-wal`/`-shm`; no dependency on `/tmp/opencode/t2d/probe.exs`). T2D1-oracle fix in the fresh-path assertion: the old oracle took `List.last` of `PRAGMA table_info` rows (the pk flag, never a string) so it could not detect a retained `hashed_password`; it now asserts on the column-name field (`[cid, name, type, notnull, dflt_value, pk]` → index 1), `refute "hashed_password" in column_names`, which is genuinely sensitive to a retained auth column.
- `docs/IMPLEMENTATION_PLAN.md` — T2D paragraph extended with the F13 hash-retirement guard and the F14 durable-test location/scope (historical statuses not rewritten).

## Coverage (F14, each assertion specific)
- Valid: fresh→head (3 versions, 12 tables, no user_tokens/hashed_password, inline seed idempotent), populated 120000→head and 140000→head with explicitly empty legacy credentials; DNF with NULL time survives, stays updatable, and NULL-time DNF becomes insertable on head (F9).
- Blocked (each: expected RAISE message, version stays `[120000, 140000]`, offending row/credential intact): fractional ok time, non-integer attempt number, attempt beyond parent count, blank rejection reason, blank corrected audit reason, non-ASCII email, nonempty token, **F13 nonempty hash** (asserts id printed, hash material `refute`d in message, credential preserved, then explicit retirement unblocks the same DB → head with users preserved).

## Commands / results (sequential, single _build)
- `mix format --check-formatted` OK; `mix compile --warnings-as-errors` OK.
- Focused migration file: **11 tests, 0 failures** (after fixing 5 fixture bugs: attempt id arithmetic `base004`=base·1000+4, attempt_changes has no timestamp columns, blank-reason fixture needed a distinct user to avoid the UNIQUE pair, and negative attempt_number is unreachable through the base CHECK — the reachable shape class is non-integer 2.5). Rerun after the coordinator's oracle fix: **11 tests, 0 failures** again; only `migration_upgrade_test.exs` touched in the follow-up.
- Focused accounts+schema: **45, 0**; full suite: **65 tests, 0 failures** (54 + 11).
- Preservation: all 57 protected hashes OK **including working dev/test DBs byte-identical** (no migration/reset this round); staged 5-file diff unchanged; temp test DBs cleaned up (0 leftovers). Re-verified after the oracle fix: protected hashes still all OK; only the test file and this report changed.

## Disposition / limits
- F13 closed at the only place that can protect the DROP (editing 160000 preflight was authorized); DBs already at 160000 need no action; working DBs had no users/tokens (verified by V2D), no recovery or reset performed.
- F14 closed: upgrade safety is now durably tested in-repo; probes remain for ad-hoc use only.
- No auth restoration, no new dependency, no migration framework; historical migrations 120000/140000 untouched.
- Remaining limits (unchanged scope): preflight reports the first matching class per run (single-class fixtures isolate each); coverage proves migration behavior, not T3+ UC behavior; AM4 UI stays T8/T9.

## Handoff
Independent recheck of F13/F14 + foundation regressions: rerun format/strict-compile/full suite; confirm protected hashes and staging; spot-check `migration_upgrade_test.exs` assertions reach the intended preflight branches.
