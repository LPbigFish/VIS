# verifier-publication-2 — V5C independent complete-T5 reconciliation
**Verdict: PASS (complete scoped T5; not API/UI or full assignment).**

| Req | Expected | Evidence | Status |
|---|---|---|---|
| UC05/R12/R25 | Configured binding without any round is visible in preview and blocks atomic confirm | `publication_query.ex:43-54` left-joins binding→round, scoped by competition and tests only absence; `publication_service.ex:66-84,149-165` uses it in both paths | PASS |
| UC05/R22/R24 | Owner/current-version/complete revalidation, recalc/rank/close/version then post-commit invalidation/events; rollback leaves no effects | Publication source and rerun publication/race tests | PASS |
| UC10/R16/R20/R25 | Facade public DTO/privacy/draft/finality/ties/incomplete and cache refill/version safety | Rerun `public_results_test.exs`, cache tests | PASS |
| R18–21/R27, AM3 | Cache-aside/outage/TTL-size and supervised post-commit observer | Rerun cache/observer tests; unchanged V5AC kernel evidence retained | PASS |
| R2/R3/R7/R11/R14/R15/R19/R24–26/R30, AM2 | Scoped transaction/domain/write and final-write-guard behavior | Full suite; no contrary result | PASS (scope) |

## Disposition / checks
V5 finding is **closed**. Independent isolated WAL probe `/tmp/opencode/v5_missing_round_probe_test.exs` creates two configured disciplines, completes/closes one and deletes the other’s round: preview is not ready with that binding ID in `missing_rounds`; current-version confirm returns `:round_incomplete`; status/version/timestamp remain unchanged (**1/0**). The committed regression additionally checks derived fields, cache keys, and no close event (`publication_test.exs:354-436`); it is sensitive to the old existing-round-subset implementation. The query intentionally does not impose exactly-one/count equality; `missing_rounds` is an ID list with no required ordering contract.

Sequential `nix develop -c mix format --check-formatted`, strict compile, focused publication/public-read/race/cache/observer **28/0**, full **190/0** passed. `/tmp/opencode/v5c-protected.log`: all 99 protected paths OK; `t5c-implemented.sha` 4 owned files OK; staged SHA `558554…7228c`; `git diff --check` clean. Existing migration/SQLite-lock and sandbox-observer warnings occurred without failures. No browser/API/UI check; T6–T9 remain pending.
