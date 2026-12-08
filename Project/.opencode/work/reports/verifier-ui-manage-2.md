# verifier-ui-manage-2 — V8-MANAGE-PROBE
**Verdict: BLOCKED.** Corrected API fixture reached connected organizer actions, but the single bounded journey stopped at its next probe assertion; no product failure established.

| Req | Expected | Observed | Evidence | Status |
|---|---|---|---|---|
| API fixture prerequisite | Use catalog ID to create; configured binding ID to register; round-result ID from results DTO | Corrected previous report: `detail.disciplines[0].id` was undefined (not a catalog ID); registration used positive `competition_discipline_id=10`; result path corrected to `.results[0].round_result_id` with positive-ID assertions | `journey.js`, `browser.json:10-14`, `scripts/demo.sh:87-99,123-128` | PASS |
| R10/R14 | Browser decisions and start rejection while a pending registration remains | Connected organizer approved one, required a rejection reason then rejected another, clicked start while pending; probe waited for an assumed Czech phrase that never appeared within 30s | `browser.json:5-18` | BLOCKED |
| R12/R16/R19/R2/R30 | Recorder/lifecycle/publication/cancel/live refresh/foreign/mobile | Not reached | `browser.json` | BLOCKED |

One run only: fresh own SQLite/server `http://127.0.0.1:4042`; `timeout 120s nix develop .#tools -c env CHROMIUM_EXECUTABLE_PATH=… node journey.js`, exit 1. Console/page errors/network ≥400 were empty before failure; `try/finally` wrote evidence and closed browser; own server stopped (`cleanup.log`).
The prior claim that registration needed a catalog discipline ID was wrong: create uses catalog `.data[0].id`; registration uses configured `competition_discipline_id`. The 30s failure was the probe's exact-message wait after a real control click, not evidence that the start was accepted or that app behavior is wrong.
No unchanged suites/source checks rerun; remaining required cases stay unverified. T9/T7B/whole assignment pending.
