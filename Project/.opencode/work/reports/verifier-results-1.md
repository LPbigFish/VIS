# verifier-results-1 — V4 independent results milestone
**Verdict: FAIL** — three observed UC08/UC04 defects; no T5/UI/API claim.

| Req | Expected | Observed / evidence | Status |
|---|---|---|---|
| R17/R18 | Pure Ao5/Bo3, penalties, invalid/missing, ties, Strategy | `scoring_test` 19/0; strategies/ranking inspected | PASS |
| R11/R24 | Normalized duplicate/bad input has bounded conventional result | String `"attempt_number"=>"1"` bypasses raw duplicate check then raises `Ecto.ConstraintError`; `result_service.ex:171-183,60-66`; probe below | FAIL |
| R14 | Start only valid configured/published/running state | Draft scheduled round starts and remains draft: `round_service.ex:171-176,231-238`; probe below | FAIL |
| R14 | Close only all expected participants complete | Deleting the one expected `RoundResult` lets close succeed; status-only query `round_service.ex:205-214` | FAIL |
| R15/R7 | Identity/audit/recalc/rerank/version atomically; reason/permissions | Code + `results_test` 17/0 and race rollback test inspected; no contrary result | PASS |
| R19/R22/R26 | Post-commit events, rollback/no-event, real checkout race | `attempt_concurrency_test:106-283` has two temp-marker checkouts/barrier; focused 39/0 | PASS |
| R2/R5–7/R16/R19/R25/R30, AM2/3 | scoped domain/persistence/demo actor behavior | Canonical actor lookup inside mutation tx; protected 54 hashes and index hash retained | PASS (scope) |

## Findings
1. **High — draft competition can start a round.** Repro: `/tmp/opencode/v4_state_probe_test.exs`, `nix develop -c mix test …` prints `DRAFT_START {:ok, ... active}` and `DRAFT_AFTER :draft`. Expected an invalid-state error before any write; actual active round cannot record because competition remains draft. R14.
2. **High — a missing expected result permits closing.** Repro: `/tmp/opencode/v4_close_probe_test.exs` starts one approved entrant, deletes its result in the isolated test transaction, then close returns `{:ok, %{status: :closed}}`. Expected `:round_incomplete`; actual query only detects existing pending/in-progress rows. R14.
3. **Medium — string-normalized duplicate raises instead of returning duplicate error.** Repro: `/tmp/opencode/v4_probe_test.exs` first records atom `1`, then records string `"1"`; exits 2 with `Ecto.ConstraintError` for `attempts_round_result_id_attempt_number_index`. Expected `{:error, :attempt_exists}`/`:duplicate_attempt`, no exception. R11/R24.

## Checks / limits
`nix develop -c mix format --check-formatted`; strict compile; focused scoring/results/race **39/0**; full **155/0**. Full suite reports pre-existing warnings/redefined migration modules and transient lazy-pool `database is locked` logs, but exits 0. `/tmp/opencode/v4-protected.log`: all 54 protected paths OK; staged SHA `558554…7228c`; `git diff --check` clean. No browser (context-only); publication/cache/public reads/API/UI intentionally unavailable/T5+.
