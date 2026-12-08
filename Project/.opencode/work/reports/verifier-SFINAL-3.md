# V-SBROWSER independent complete signoff — PASS

| Req | Expected / observed | Evidence | Status |
|---|---|---|---|
| S-R1 | API removed; concise current docs/counts, no unrelated stack | frozen manifest all matched; router browser-only + saved GET; plan historical warning | PASS |
| S-R2 | Standard web/session/errors and Recorder reads retained | retained S1 router/Results evidence; fresh connected browser | PASS |
| S-R3 | Basic public catalog/detail and simple status pagination | retained SFINAL focused LiveView evidence | PASS |
| S-R4 | Ordinary changeset draft/form → persisted publish | fresh browser created/published competition 5 | PASS |
| S-R5 | Domain Model/Service Layer and Strategy actually calculate | retained S1/results tests; browser Ao5 ranks/times assertion | PASS |
| S-R6 | IMMEDIATE writes/DEFERRED snapshots, atomic version/ranking | retained S1 two-Repo WAL probe + race tests | PASS |
| S-R7 | Cachex bounded/versioned/fallback, Observer after commit | retained S1 cache/observer tests | PASS |
| S-R8 | Owner/closed JSON whitelist, metadata/centiseconds/privacy | fresh decoded export asserted v22/ranks/units/no email | PASS |
| S-R9 | configured durable atomic/repeat export; saved-only exact GET | fresh 404/no root, blocker/retry, saved=download bytes, repeat stable | PASS |
| S-R10 | Rules/permissions/capacity/audit preserved | retained focused 56/0 incl real races/audit/LV guards | PASS |
| S-R11 | Five UC lifecycle/finalization/version/stale protection | fresh full browser journey; retained stale/capacity/attempt/publication races | PASS |
| S-R12 | Connected responsive shared editor/error/persistence/export journey | fresh 390px 10 attempts OK/+2/DNF/DNS, invalid retention, correction/audit, close/preview/final/public | PASS |
| S-R13 | Code-comment-only reduction without semantic loss | retained independent AST_MATCH 58; current 68 files/8,057 lines, leading `#` 132 (189 pre) | PASS |

## Fresh independent browser execution
Reviewed unchanged runner: all post-seed mutations are connected LiveView; SQLite reads are `-readonly`; assertions cover every listed negative/export condition without soft skips. Hashes: driver `dad6d757…b44240c`, launcher `fbfa9a9f…a82359`. Ran `.opencode/work/artifacts/SBROWSER/run.sh /tmp/opencode/v-sbrowser-verifier-1796732593 4027` (exit **0**; `/tmp/opencode/vsfinal/logs/sbrowser-run.log`). Evidence: `.../evidence/{01-published,02-registrations,03-recorder-390,04-final-preview,05-export}.png`, `assertions.log` PASS; console/page errors none, sole network error expected `404 /souteze/5/export`.

Read-only DB: `5|closed|22|2026-12-08T12:23:26Z`, 10 attempts, 1 correction; file `exports/competition-5-v22.json` (598 B, SHA256 `adde4010…cca5f3`). Runner asserts rejected registration, mandatory correction reason/audit, named #1/#2 exact averages, preview→closed version increment, post-final screen, storage-blocker immutability, privacy/units/version and exact download bytes/revisit/repeat.

## Retained checks/preservation/limits
Not rerun: independent SFINAL isolated format/strict/focused **56/0**, full **254/0**; S3C format/strict + AST_MATCH58; S1 export and DEFERRED-reader/IMMEDIATE-writer probe. Frozen product manifest, staged SHA `680e8981…f7c6432`, and dev-shm checkpoint `5649fe64…f7ef27` unchanged; `git diff --check` clean. Launcher cleaned its own server; no product/test/doc/config/dependency changes. No callable Playwright/Webtools MCP; used supplied absolute Playwright + Nix Chromium.
