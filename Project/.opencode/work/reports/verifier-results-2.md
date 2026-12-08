# verifier-results-2 — V4C independent T4 recheck
**Verdict: FAIL** — V4 findings 1–3 are fixed, but the replacement close check can still close with an expected participant missing.

| Req | Expected | Observed evidence | Status |
|---|---|---|---|
| R11/R24 | Cast-normalized duplicates are bounded/no write | `/tmp/opencode/v4_probe_test.exs` prints `{:error, :attempt_exists}`; `result_service.ex:173-190` casts before lookup | PASS |
| R14 | Draft cannot start; published/running can | state probe returns `:competition_not_open`; `round_service.ex:171-177`; durable tests 144–183 | PASS |
| R14 | Every expected approved participant has its own decided result before close | `decided_result_count/1` is merely a round-wide count (`round_query.ex:35-41`), not matched to expected IDs; identity probe below | FAIL |
| R15/R7/R19/R22/R26 | Correct audit/identity/recalc/rank/version, rollback/events, real race | Re-ran `results_test` + held-checkout/early-write `attempt_concurrency_test`: 45/0; source test and service inspected | PASS |
| R17/R18 | Pure scoring/ranking Strategy and reuse | Re-ran `scoring_test` (19/0), static strategies/ranking unchanged from V4 | PASS |
| R2/R5–7/R16/R25/R30, AM2/3 | scoped context/persistence/demo actor behavior | Canonical actor/assignment code retained; no contrary result in rerun | PASS (scope) |

## Finding
1. **High — equal counts permit a wrong participant to satisfy closure.** In isolated `/tmp/opencode/v4_count_identity_probe5_test.exs`, start with one approved expected participant, remove that result, then insert a `:complete` result for a rejected participant of the same competition discipline. The probe prints `EXPECTED: 1`, `DECIDED: 1`, then `COUNT_IDENTITY_CLOSE: {:ok, ... status: :closed}`. Expected `:round_incomplete`: the approved participant has no result. `RoundService.ensure_all_decided/1:210-217` compares counts only, so it cannot establish identity. A fixture/raw DB write makes this reproducible; structural FKs allow the rejected participation result. A query joining each expected participation to its decided result is required. R14/R7.

## Checks / preservation / limits
Sequential `nix develop -c mix format --check-formatted`, strict compile, focused scoring/results/race **45/0**, full **161/0**. Separate original probes: draft is rejected; missing sole result returns `:round_incomplete`; string duplicate is bounded. Full suite retains migration-redefinition warnings and transient pool-lock logs but exits 0. All 102 protected entries match except the authorized one-line `competitions.ex` spec atom (exact facade snapshot diff); staged SHA remains `558554…7228c`; `git diff --check` clean. No browser; T5 cache/publication/public reads, API and UI not assessed. Mixed atom/string-key maps still raise Ecto `CastError`, but the public context documents atom keys and uniform JSON strings are verified; no extra finding asserted.
