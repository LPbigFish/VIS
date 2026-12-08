# builder-T2D2-1 — F15 numeric-ID diagnostic correction (AM2/AM3, R25/R31)

Implemented, not verified. main HEAD 580a728, ARM/Nix, `nix develop path:. -c`, ponytail+elixir.

## Changed (owned only)
- `priv/repo/migrations/20261130160000_auth_removal_and_attempt_guards.exs`: BOTH root-cause occurrences fixed — the generic preflight raise (line ~178, `inspect(ids)`) and the hash guard (line ~203, `inspect(hash_ids)`) now render with `charlists: :as_lists`, so a printable-char id like 88 reports as `[88]` instead of the ambiguous `~c"X"`. No helper/abstraction; guard logic, ordering and messages otherwise unchanged.
- `test/cubemeet/migration_upgrade_test.exs`: offending fixture users switched to id 88 (printable ASCII 'X', the masking case) in BOTH branches — the F13 hash block now asserts `user ids [88]`, `refute "~c"`, no hash echo, hash row intact, versions `[120000,140000]`, and retirement of id 88 still reaches head with both users preserved; the generic email-class block now asserts `affected ids [88]`, no `~c`, row and version retention. Shared `blocked_message/0` helper replaces the duplicated try/rescue; still 11 tests.

## Checks (actual)
- `mix format --check-formatted` OK; migration recompiled during test run.
- Focused isolated migration suite: **11 tests, 0 failures**; the `[88]`/no-`~c` assertions are sensitive — they would fail under the old default `inspect` rendering.
- Preservation: all 57 protected hashes OK incl. working dev/test DBs byte-identical; source-vs-baseline delta unchanged (160000 migration + plan, plus new test files/report); staging 5-file diff untouched; temp test DBs cleaned.

## Limits
- Not rerun here (explicitly out of scope per handoff): full suite and strict app compile — prior independent 65/0 evidence retained for the verifier; only the migration module changed since, compiled clean during tests.
- Oracle sensitivity for the generic branch rests on the same `:as_lists` root cause fixed in both raises; no other diagnostic surface interpolates ids.
