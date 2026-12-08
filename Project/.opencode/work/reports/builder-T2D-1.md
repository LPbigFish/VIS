# builder-T2D-1 — auth removal + foundation corrections (AM2/AM3, R5/R6/R7/R17/R25/R30/R31, F3/F6/F9/F10/F11/F12)

Implemented, not yet verified. Workspace main HEAD 580a728, native aarch64, `nix develop path:. -c`.

## Changed paths (all owned; verified against t2d-baseline: nothing else changed, staging intact)
- NEW `priv/repo/migrations/20261130160000_auth_removal_and_attempt_guards.exs` (historical migrations untouched)
- Rewritten `lib/cubemeet/accounts.ex`, `lib/cubemeet/accounts/user.ex`; DELETED `user_token.ex`, `cubemeet_web/plugs/bearer_auth.ex` (router had no call site)
- DELETED auth-only tests: password_boundaries (7), token_expiry_boundary (7), bearer_auth_test (4); rewrote `accounts_test.exs` (9); updated `schema_integrity_test.exs` (F6/F11 + new F3/F9 cases), `fixtures.ex`, `data_case.ex` doc
- `mix.exs` (−bcrypt_elixir), `mix.lock` (−bcrypt_elixir, −orphan comeonin; elixir_make kept for exqlite; no other lock movement — diffed vs baseline tar)
- `docs/IMPLEMENTATION_PLAN.md`: phase 3 status + T2D correction paragraphs (F12 counts), deps table

## Behavior implemented
- AM3: no passwords/hashes/login/tokens/expiry/revocation/BearerAuth. Users are demo records (name, normalized unique email, can_organize, persisted ids). API: `create_user/1` (trusted provisioning only — sole path to can_organize, no self-registration), `list_users/0`, `get_user!/1` (actor lookup returns the real DB row; selection input carries no privileges; unknown id → Ecto.NoResultsError), `get_user_by_email/1`, `serialize_user/1`. Demo-only/not production-secure documented; UI/API actor wiring stays T6/T8; no role subsystem added.
- Migration 160000 (forward-safe for fresh + already-T2C DBs): drops `user_tokens` + `users.hashed_password`; F9 corrected DNF shape (NULL or positive integer; ok positive integer; dns NULL — fractional/negative/overflow still rejected; changesets already consistent); F3 parent guards (`rounds.attempt_count` shrink and `round_results.round_id` move rejected if any attempt_number would exceed the target count); F6 printable-ASCII email triggers (after trim, so padded-ASCII variants still hit the canonical UNIQUE index); F10 preflight reports table+ids of surviving-invariant violations and blocks (transactional, non-destructive).
- F11: duplicate pending INSERT removed; UPDATE asserted against the trigger message "non-blank reason" (UNIQUE error text cannot match).
- F12: precise corrections appended to plan (14 added/16 total T2C triggers, 7 tests each password/date, 11 domain + user_tokens + schema_migrations = 13 was the old "12 domain" claim); old reports untouched.

## Checks actually run (all PASS unless noted)
- `mix format --check-formatted` OK; `mix compile --warnings-as-errors` OK; full `mix test`: **54 tests, 0 failures** (72 − 18 auth-only; new: DNF ±time/changeset, parent shrink/move + valid cases, DB ASCII-email rejections, demo-user provisioning/lookup, updated F6 raw-insert tests; F2 REPLACE, append-only, graph FKs, dates, reasons regressions all retained).
- Isolated DBs under `/tmp/opencode/t2d/` (logs in `logs/`): FRESH — 12 tables, 18 triggers, no user_tokens/hashed_password, seed idempotent (5→5), rollback --all → 1 table, re-migrate OK; UPGRADE-INITIAL-VALID (120000→head) — legacy NULL-time DNF survives and stays updatable, attempt 6 still rejected, users preserved; UPGRADE-T2C-VALID (140000→head) — measured DNF preserved, NULL-time DNF now insertable; UPGRADE-INVALID — blocked with `attempts.time_cs shape: affected ids [900100006]`, offending rows/token/column intact, head version not recorded.
- Dev DB migrated in place (`mix ecto.migrate` → 160000; 5 disciplines preserved, 0 users/tokens → preflight clean). Test DB migrated via test alias. No DB reset anywhere.

## Decisions / honest limits
- Email F6 disposition: demo policy = printable-ASCII emails (no email login remains); enforced at changeset AND DB (raw Unicode/NBSP writes rejected, ASCII case/trim variants canonicalized) — coherent on the supported domain; general Unicode normalization intentionally not claimed.
- hashed_password values are discarded with the column (no verifying code can ever exist again); nonempty token data blocks the migration instead of silent discard. `down()` restores auth structures with empty placeholder hashes (`shortcut:` comment).
- Invalid upgrade aborts at the 160000 transaction; 140000 has already legitimately applied (preflight can only run last) — offending data and head-version absence verified.
- No browser/UI work (non-UI task); no x86 runtime claim; no UC01–11/cache/API behavior claimed. AM4 UI stays T8/T9.

## Handoff for verification
Rerun: format/strict compile/full tests sequentially; probe modes `fresh|upgrade-initial-valid|upgrade-t2c-valid|upgrade-invalid` with `PROBE_DB=<isolated path>` per `/tmp/opencode/t2d/probe.exs`; confirm protected paths + staging vs `t2d-baseline/` (working DBs are forward-migrated by design).
