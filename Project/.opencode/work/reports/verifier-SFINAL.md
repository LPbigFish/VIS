# V-SFINAL independent verification — BLOCKED

Original S-R1–S-R12 source/test checks passed where run, but the mandatory complete connected Chromium five-UC journey was not completed; S-R13 (new amendment) is pending S3C, so amended-assignment PASS is not possible.

| Req | Expected / observed | Evidence | Status |
|---|---|---|---|
| S-R1 | 68 `lib` files/8,152 physical lines; API simplification retained protections | own count; `source.sha256` all matched; S1 tar diff | PASS |
| S-R2 | API removed, browser session/errors and Recorder reads retained | router:25–42; `rg` found only historical plan API text | PASS |
| S-R3–R4 | Basic catalog/form draft→persisted-id publish; no advanced filters/steps | Catalog/Form Live + tests; live Chromium created/published `/organizace/5/sprava` | PASS |
| S-R5–R7 | Service/domain, Strategy/Observer, transactions/version/cache preserved | reuse independent S1 report rows S-R5–R7; focused race/cache/observer pass | PASS |
| S-R8–R9 | durable whitelisted JSON, atomic/retry/saved-only GET/privacy/units | reuse S1 Export/controller tests; focused pass | PASS |
| S-R10–R11 | capacity, real races/audit/finalization behavior retained | registration/attempt/publication race and results regressions in focused run | PASS |
| S-R12 | Responsive shared editor; all five interactive UCs incl correction/audit/close/final/export/download/storage retry | 390px connected browser reached create→publish→register→approve→assign→start; no completion of later required actions | BLOCKED |
| S-R13 | Reduce code comments only, semantics preserved | amendment explicitly pending S3C; no concurrent source mutation | PENDING |

## Findings
**Blocker — S-R12:** mandatory browser evidence is incomplete. At `http://127.0.0.1:4011`, connected Chromium (390px) successfully created/published competition 5, registered actors 3/4, approved, assigned recorder 2 and started the round (`browser/01-created-published.txt`, `04-pending.txt`, `start.log`, `06-started.png`). Attempts/correction/audit/close/confirmed named final/public/download/storage-failure-retry/missing-GET were not independently completed after the server restart; screenshots are not substituted for interactions. Reproduce from isolated browser DB via `/organizace/nova?actor_id=1` (actual route).

## Checks / preservation / risks
`DATABASE_PATH=/tmp/opencode/vsfinal/db/verify.db EXPORT_DIR=/tmp/opencode/vsfinal/exports nix develop -c`: format, strict compile, focused **56/0**, full **254/0**, exit 0 (`/tmp/opencode/vsfinal/logs/mix.log`; warnings are existing ResultsObserver sandbox ownership noise). Full declarations are 254: baseline 256; 9 API tests removed, 9 export tests added; two removed catalog filter tests are replaced by basic-catalog-removal coverage (`catalog_live_test.exs` diff), not silent loss.
S1 independently proved DEFERRED reader/IMMEDIATE writer behavior (`/tmp/opencode/vs1/deferred-probe.log`) and backend export details; reused unchanged after manifest match. Docs counts are accurate, but `docs/IMPLEMENTATION_PLAN.md:158–168` retains obsolete API instructions without an immediately clear historical label (risk against S-R1 docs criterion). No callable Playwright/Webtools MCP; used supplied absolute Playwright 1.66 alpha + `nix develop .#tools` Chromium. Server PID was stopped; isolated DB/export/browser/logs only; dev-shm hash still matches `S2-interrupted/dev-shm.sha256`.
