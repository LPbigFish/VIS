# builder-S2 — LiveView simplification, export UI and current docs

- Task S2; implemented portions of S-R1–R5,R7–R12 after the interrupted checkpoint (S1 backend remains independently PASS).
- Completed the one-table/one-editor recorder: retained integer parser, OK/+2/DNF/DNS, correction reason/audit, target guards, duplicate/context errors and editor values across reloads. One 390px horizontal-scroll table replaces duplicate mobile UI.
- Completed basic catalog/status/detail pagination, ordinary changeset competition form, versioned ranked preview, and closed-owner export button/saved-link/retryable storage error. Fixed look-ahead catalog pagination offset (page 2 had skipped its last row).
- Added focused LiveView regressions for pagination/export; repaired their invalid patch and missing temporary export-directory setup. Added `EXPORT_DIR` runtime override so isolated export paths work without touching the tree.
- Updated active Czech README/DEMO/architecture/pattern/final-report docs; documented LiveView-only defense flow and JSON saved-file semantics. Plan only appends a clearly current amendment; old API history stays historical.
- Changed paths include four owned LiveViews/templates, `Competitions`/`CompetitionQuery`, `config/runtime.exs`, four LiveView tests, and the listed docs/plan. No dependency, auth, framework, API, S1 export, staging, or working-DB edits.
- Counts (sorted regular `lib` files + `wc -l`): baseline 79/9,329; current **68/8,146**. This includes S1 removals and S2 changes.
- Checks (all under `nix develop`, isolated `DATABASE_PATH`/`EXPORT_DIR`): format OK; strict compile OK; four changed LiveView files **33/0**; full suite **252/0** (`/tmp/opencode/s2/full-test.log`). Full output has pre-existing sandbox ResultsObserver warnings; no failure.
- Browser fallback (no Playwright/Webtools MCP and no installed Node Playwright): Nix Chromium, connected seed server `http://127.0.0.1:4011`; 390px recorder rendered active five-attempt table and controls; closed owner export screen rendered button. Evidence: `artifacts/S2/recorder-390.png`, `export-desktop.png`, `recorder-dom.html`; Chromium GPU warnings only.
- Browser clicks/export retry are covered by connected LiveView tests; final verifier should use its installed browser launcher for the full five-UC journey and exported-file download/retry assertions.
- Handoff: rerun format/strict/full suite, then independently exercise `/organizace/novy`, `/zapis?actor_id=2` at 390px, and closed `/organizace/1/sprava?actor_id=1` with an isolated `EXPORT_DIR`; download must remain read-only.
