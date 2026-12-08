# verifier-ui-manage-1 — V8-MANAGE
**Verdict: BLOCKED.** No product behavior was reached: API fixture preparation failed before a browser opened.

| Req | Expected | Observed | Evidence | Status |
|---|---|---|---|---|
| AM4/R10/R12–R14/R16/R19/R2/R30 | Real API fixture then connected browser management/public-edge journey | Published fixture competition was created, but first pending-registration API request was rejected; no browser cases executed | `browser.json` | BLOCKED |

Command: fresh own SQLite `/tmp/opencode/v8-manage/ui.sqlite3`, `PORT=4041`, create/migrate/seed, then `timeout 120s nix develop .#tools -c env CHROMIUM_EXECUTABLE_PATH=… node journey.js` (exit 1).
Exact failure: `POST /api/competitions/5/registrations?actor_id=3` returned `400 invalid_discipline_ids: discipline_ids must be a list of positive integers`; probe obtained the offered binding's `id`, not the catalog discipline ID required by the JSON endpoint. This is a probe-fixture mismatch, not evidence of an app defect.
`try/finally` would close the browser; it was never launched. Own server PID was sent TERM; subsequent PID lookup was absent (`kill: no such process`); `cleanup.log` records cleanup. No reset/broad kill/app edits.
Unrun: all required decisions, recorder/lifecycle/publication/stale/final, cancel/live-refresh, foreign/accessibility actions. Prior UC01 and actor/public subset evidence is retained, but cannot complete scoped T8.
Webtools MCP remains unavailable; no 249/55 suite or unchanged checks rerun.
