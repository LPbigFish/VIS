# verifier-ui-final-1 — V8-SIGNOFF
**Verdict: FAIL (scoped T8 only).** One observed API state-conflict mapping violates R24; T9/T7B/full assignment remain pending.

| Req | Expected / observed | Evidence | Status |
|---|---|---|---|
| AM2/R2/R30 | Context-backed connected LV, Czech Stitch-style portal/console, selected demo actor and guarded events | retained `verifier-ui-2.md:6-8`, `verifier-ui-create-1.md:6-9`; source `OrganizerManageLive:51-183` | PASS |
| R8 | Connected create/invalid-retain/save-revisit/publish and mobile creation | independent `verifier-ui-create-1.md:6-13` | PASS |
| R9-R10/R13-R14/R16/R19/R27 | Registration/cancel/capacity; decisions; recorder/lifecycle; provisional/final read and PubSub refresh/privacy | own driver steps B2-B9, D1-D5, E2-E5 all OK; `/tmp/opencode/v8-final/artifacts/driver-results.json` | PASS |
| R12/R25 | Incomplete/stale-safe preview, fresh explicit confirmation, final closed/read-only | B9/D2-D5 OK; fixture API persisted as `closed`/final | PASS |
| AM4 accessibility | Connected desktop/mobile owner manage labels/focus/40px desktop, 44px mobile/no overflow | F1/F2 OK; `07-manage-desktop.png`, `08-manage-mobile-390.png` | PASS |
| R23 | Browser uses real UI; explicitly labelled API fixture/attempt/external approval writes | driver review `v8-driver.js:172-237,348-364,459-465`; all preflight IDs/non-vacuous API assertions passed | PASS |
| R24 | State/closed conflict must map HTTP 409 | PATCH closed fixture returned **422** `not_draft` (no mutation) | FAIL |

## Finding
1. **High — closed draft update has wrong conflict status.** Reproduce on fresh `/tmp/opencode/v8-final/t8.sqlite3`: `PATCH /api/competitions/6?actor_id=1` with `{"name":"must-not-update"}` after D4 returns `422 {error:{code:"not_draft"}}`, not required 409 for a state conflict. Fixture remains closed/final, so no data loss. `FallbackController` only lists `:invalid_state` at `:60-81`; unlisted `:not_draft` falls through to 422 at `:100-101`. Affects R24/R25.

## Checks/evidence
- Reviewed unchanged driver SHA `4d72d33e…fcd70083`: per-step 20s timeout, `try/finally` browser close, labelled API setup, positive persisted checks, negatives; no swallowed driver failure. It is a 587-line hard-coded acceptance script (verification-only; no production over-engineering found).
- Own fresh migrate+seed and harmless offset draft id 5 before run; own fixture ids differ (driver competition 6). Driver completed all **27** steps with `ok:true`, clean console/page/network: `/tmp/opencode/v8-final/artifacts/{driver-results.json,driver.log,01-08*.png}`. Wrapper's post-run `status` variable was a zsh reserved-name error, but the driver's success JSON/log are produced only by its exit-0 branch.
- Direct post-run API artifacts: `final-validation.json` confirms id6 `closed`, results `final:true`, offset id5 remains `draft`; the negative PATCH evidence is `closed-update.{status,json}` (422).
- Retained independent checks: format/strict compile/focused55/full249 from `verifier-ui-2.md:14`; no rerun needed on unchanged 137-source. Before/after 137 source +154 protected manifests, driver SHA, staged index `558554…7228c`, and `git diff --check` pass (`/tmp/opencode/v8-final-*-{before,after}.log`). Own foreground final-check server was stopped by trap; earlier background server timed out/received SIGTERM.
- Webtools MCP had no exposed diagnostic tools; Playwright/Nix Chromium evidence above. Risk: status-code contract consumers receive 422 instead of retry/conflict semantics.
