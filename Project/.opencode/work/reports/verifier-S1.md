# V-S1 independent backend verification — PASS

Scope is S-R1,R2,R5–R11 backend only; S2 UI/docs/browser journey remains pending.

| Req | Expected / observed | Evidence | Status |
|---|---|---|---|
| S-R1 | Simplify from saved untracked baseline, preserve unrelated state | source.tar diff: API-only files removed; 68 lib files; pre-runtime protected 12/12 matched | PASS |
| S-R2 | No REST API; web session/Recorder reads/business guards/web errors remain | router:25–42 only browser+GET export; `Results.round_results/1` 173–221 and `attempt_history/2` 228–254 retained; ErrorHTML; 81 focused tests | PASS |
| S-R5 | Preview/confirmation still revalidate/version/after-commit | PublicationService:107–126,155–229; publication/race regressions in focused batch | PASS |
| S-R6 | Shared IMMEDIATE writes, rollback/version/ranking, DEFERRED reads | Repo:32–46; RoundPersistence:21–74; read callers use `mode: :deferred`; own two-Repo WAL probe below | PASS |
| S-R7 | Cache policy/fallback unchanged | config/config.exs:26–30 unchanged versus tar; cache/observer regressions included | PASS |
| S-R8 | Owner-only closed export, existing snapshot whitelist/units/privacy | Results:266–317; Export:50–90; export test asserts decoded persisted ranks/status/cs and excludes private fields | PASS |
| S-R9 | Configured server path, temp+rename, retry/no DB write; public saved-only GET | Export:51–64, controller:14–39; export+controller tests verify bytes, 404/no creation, failure/retry | PASS |
| S-R10/11 | UC guards/races/audit/cache retained; checks execute | focused 81/0; full 255/0; context race/audit/publication/cache suites included | PASS |

## Findings
No scoped product defect observed. Ponytail: `mkdir/write_tmp/rename` only pass through native tuples (Export:93–111); harmless but needless wrappers could be inlined later without changing behavior.

## Checks/evidence
`nix develop -c mix format --check-formatted`, strict compile, focused export/controller+registrations/results/races/publication/cache/observer: **81/0**; full `mix test`: **255/0** (`/tmp/opencode/vs1/mix-checks.log`). Shell wrapper then returned 1 only because zsh reserves `status`; test output itself passed. Baseline had 256 test declarations; deleting 10 API tests and adding 9 export tests reconciles 255.
Own `/tmp/opencode/vs1/deferred_probe.exs`: open DEFERRED reader allowed independent IMMEDIATE write; open IMMEDIATE reader made writer return `database is locked` (`deferred-probe.log`).
API/docs residuals (`README.md`, `docs/DEMO.md`, `docs/FINAL_REPORT.md`, plan) still mention removed `/api`/demo; explicitly S2 documentation scope, not accepted as updated. No browser run (deferred to S2/final).
Preservation: baseline source diff inspected; pre-runtime protected check passed and baseline/current index entries match. My dev `mix run` probe changed only `.data/cubemeet_dev.db-shm`; no BEAM/server remains; I did not repair the working DB artifact. Raw index-file hash differs from saved hash although entries/status/HEAD match, so byte-level index preservation cannot be independently claimed.
