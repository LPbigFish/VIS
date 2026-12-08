# verifier-publication-1 — complete T5 independent verification
**Verdict: FAIL (complete scoped T5).** UC05 can close and publish a competition after a configured discipline's round is absent.

| Req | Expected behavior | Observed evidence | Status |
|---|---|---|---|
| UC05/R12/R25 | Preview/confirm load configured expected rounds and refuse incomplete structure | `PublicationQuery.rounds_with_discipline/1` returns only extant rounds (`publication_query.ex:16-31`); `ensure_publishable/1` validates that subset (`publication_service.ex:146-159`) | FAIL |
| UC05/R22/R24 | Owner-only, atomic stale-guarded close; recompute/persist derived/ranks/version then post-commit events/cache | `publication_service.ex:95-113,161-250`; publication and real held-checkout/WAL/rollback race tests rerun | PASS except finding |
| UC10/R16/R20/R25 | Public facade DTOs, draft/privacy/finality/ties/incomplete semantics; versioned cache read/refill | `public_results_test.exs`; cache/observer tests rerun | PASS |
| R18–21/R27, AM3 | Cache-aside own-version, TTL/size/outage and supervised delayed observer | Retained unchanged V5AC evidence plus rerun cache/observer tests | PASS |
| R2/R3/R7/R11/R14/R15/R19/R24–26/R30, AM2 | Scoped services/domain, transactions, recording/correction closure gates | Full suite rerun; no contrary result | PASS (scope) |

## Finding
1. **High — incomplete configured competition can be published.** Reproduction artifact `/tmp/opencode/v5_missing_round_probe_test.exs`: create competition with two configured disciplines, complete/close one round, delete the other round in its isolated WAL DB, then call `confirm_publication` at current version. It passed (`1 test, 0 failures`) and printed `MISSING_CONFIGURED_ROUND: {:ok, %Competition{status: :closed, ...}}`. Expected `{:error, :round_incomplete}` and open competition. The confirmation only checks existing rows; it never compares configured disciplines/expected round structure. This also lacks a regression test. UC05/R12/R25.

## Checks / preservation / limits
Sequential `nix develop -c mix format --check-formatted`, strict compile, focused public/publication/race/cache/observer **27/0**, and full **189/0** passed. Full output contains existing migration-redefinition, SQLite-lock, and sandbox-observer ownership warnings/errors but no test failure. `/tmp/opencode/v5-protected.log`: all 94 protected paths OK; staged SHA `558554…7228c`; `git diff --check` clean. Real publication-race tests cover held-connection serialization, deferred-WAL snapshot, and forced rollback; prior kernel evidence is retained only where unchanged. No API/UI/browser acceptance was attempted (out of scope).
