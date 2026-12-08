# verifier-results-3 — V4D independent T4 reconciliation
**Verdict: PASS (scoped T4 only).** UC04/08/09/11 evidence is complete; T5+ remains unaccepted.

| Req | Expected | Observed evidence | Status |
|---|---|---|---|
| R14/R7/R25 | Close requires each expected approved participation's own decided result | Anti-join matches participation ID + round + `complete/dnf/dns`, `round_query.ex:43-53`; own equal-count probe returns `:round_incomplete` | PASS |
| R14 | Start/state/expected results/close/reopen/assignments | Draft guard, running next round, pending/absent/unfinished/empty policies and owner/assignment tests rerun in `results_test` | PASS |
| R11/R24 | Normalized duplicate/bad input and exact public writes | Cast-before-lookup bounded duplicate remains in `result_service.ex:173-190`; prior V4C probe retained; tests rerun | PASS |
| R15/R19/R22/R26 | Audit, correction/re-rank/version, rollback/no-event, held-checkout race | Reran `attempt_concurrency_test`: real two temp-marker checkouts/barrier, forced post-write audit failure, committed-event read | PASS |
| R17/R18 | Pure scoring/ranking and static Strategy reuse | Reran all 19 scoring cases; pure strategies/ranking unchanged | PASS |
| R2/R5–7/R16/R30, AM2/3 | scoped service/domain/persistence/demo actor behavior | Canonical actor/permission behavior retained from V4/V4C; no regression observed | PASS (scope) |

## Finding disposition
V4C identity finding is **closed**. `/tmp/opencode/v4d_identity_probe_test.exs` recreates one expected approved participation without its pending result plus a same-discipline rejected participant with a `:complete` row; it prints `EXPECTED: 1` and `COUNT_IDENTITY_CLOSE: {:error, :round_incomplete}`. This independently tests query identity sensitivity. The durable test at `results_test.exs:287` correctly deletes a pending, attempt-less expected row (not a completed row); that is sufficient to test absence/identity. Failed close leaves state/version/events unchanged in that test.

## Checks / limits
Sequential `nix develop -c mix format --check-formatted`, strict compile, focused scoring/results/race **46/0**, full **162/0**. Full suite emits existing migration-redefinition warnings and transient lazy-pool lock logs, but exits 0. `/tmp/opencode/v4d-protected.log`: all 88 protected paths OK; staged SHA `558554…7228c`; `git diff --check` clean. No browser; cache/publication/public reads/API/UI are T5+ and were not assessed. Mixed atom/string-key maps retain Ecto's documented `CastError`; atom-key context contract and uniform string maps were verified earlier, with no new contrary evidence.
