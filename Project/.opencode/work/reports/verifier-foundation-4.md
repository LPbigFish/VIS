# V2D2 independent F13/F14 recheck
**Verdict: FAIL** (AM2/AM3 foundation scope; no T3–T9 verdict).

| ID | Expected | Observed / evidence | Status |
|---|---|---|---|
| AM2 | Small complete change | Loaded ponytail; one preflight branch plus test-only Repo/regressions, no deps/API/UI. | PASS |
| AM3/R5 | Retire no nonempty credential silently; report affected IDs safely | Guard runs before DDL and blocks/preserves hash/version, but small numeric ID 88 is emitted as `~c"X"`, not an explicit ID (F15). | FAIL |
| R6/R7/R17 | Existing attempt/data foundation stays correct | Prior V2D PASS retained for F2/F3/F6/F9/F11 and graph integrity; new durable tests exercise NULL/positive DNF and parent bounds. | PASS, retained + targeted |
| R25 | Durable, sensitive upgrade regressions | In-repo 11-test isolated `MigrationUpgradeTest` covers fresh/120000/140000, six invariant classes, token/hash block, retirement; corrected PRAGMA name oracle works. It misses small-ID rendering. | FAIL |
| R31 | Actual sequential validation and safe isolated upgrade | Format and strict compile pass; focused 11/0 and isolated full 65/0. F13 block preserves 120000/140000 and row, then explicit retirement reaches head. | FAIL (F15) |

## Finding
1. **Low F15 — hash preflight does not reliably report affected user IDs.** `priv/repo/migrations/20261130160000_auth_removal_and_attempt_guards.exs:202–205` interpolates `inspect(hash_ids)`. Reproduce isolated migration with legacy user `id=88`, nonempty hash: it blocks before DDL, but message says `user ids ~c"X"` (`f13-probe.log`), not `88`; hashes are not echoed. Expected unambiguous numeric IDs for every user. The durable test uses `370100` (`migration_upgrade_test.exs:294–316`), so it masks Erlang charlist rendering. Render IDs as lists explicitly and add a small-ID assertion.

## Checks / evidence
- `nix develop path:. -c 'mix format --check-formatted; mix compile --force --warnings-as-errors'` → PASS; `build.log`.
- Focused `mix test test/cubemeet/migration_upgrade_test.exs` → **11/0**; full suite under process-local `/tmp/.../suite.db` → **65/0**; `migration-focused.log`, `full.log`. Both emit test-harness warnings (unused default and repeated migration-module redefinition); strict application compile is clean.
- Independent F13 probe: blocked, version `[120000,140000]`, original `TOPSECRET_HASH` row intact, `secret_echo:false`; blanking it explicitly then reaches 160000, retains user and removes column; `f13-probe.log`.
- Baseline protected manifest: all 57 paths, including working DBs, hash-match; expected delta only migration/test repo/test/plan. Browser not applicable; no working DB writes.
