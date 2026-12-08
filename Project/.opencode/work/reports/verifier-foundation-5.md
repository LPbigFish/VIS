# V2D3 targeted foundation reconciliation
**Verdict: PASS** for AM2/AM3 and the implemented foundation scope only; T3–T9 remain unimplemented/unverified.

| ID | Expected | Evidence / observed | Status |
|---|---|---|---|
| AM2 | Smallest complete correction | Both existing `inspect` calls use `charlists: :as_lists`; no dependency/API/UI change. | PASS |
| AM3/R5 | Safe, explicit auth-data retirement diagnostic | Isolated durable cases with ID 88 assert generic `affected ids [88]` and hash `user ids [88]`, no `~c` or hash echo; pre-DDL block preserves row/version, explicit blanking reaches head. | PASS |
| R6/R7/R17 | Surviving persistence foundation | Retain V2D independent PASS evidence for F2/F3/F6/F9/F11, F10 valid/invalid upgrades, F12 factual plan; current focused suite re-exercises DNF/parent upgrade paths. | PASS, retained/targeted |
| R25 | Durable sensitive regression coverage | `migration_upgrade_test.exs` runs 11 isolated upgrade tests; ID 88 assertions would fail under the old rendering. | PASS |
| R31 | Actual checks and safe isolation | Current format + focused tests pass; prior independent strict compile and isolated full **65/0** from V2D2 are unchanged-app evidence, not rerun. | PASS, scoped |

## Disposition / checks
- **F15 CLOSED:** `160000...exs:178,203` now renders numeric lists; generic email and hash branches are covered at `migration_upgrade_test.exs:278–290,310–334`.
- **F3/F6/F9/F10/F11/F12/F13/F14 CLOSED** within this foundation based on verifier-foundation-3/4 plus this delta. No findings remain in assigned scope.
- `nix develop path:. -c mix format --check-formatted` → exit 0; focused `mix test test/cubemeet/migration_upgrade_test.exs --seed 20261130` → **11 tests, 0 failures**; `/tmp/opencode/verifier-foundation-5/{format,focused}.log`.
- All 57 protected hashes (including working DBs) match `t2d1-baseline`; `git diff --check` clean. Only assigned report and ignored artifacts written.

## Limits / risks
- Focused test output still has an unused-default warning and repeated Ecto migration-module redefinition warnings; strict app compilation previously passed, but test-output warning cleanup is not part of this narrow correction.
- No browser, API/auth, UI, UC, cache/observer, x86-runtime, or later milestone behavior was checked or passed.
