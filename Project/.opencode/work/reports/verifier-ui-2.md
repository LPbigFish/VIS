# verifier-ui-2 — V8C independent UI correction/full-scope recheck
**Verdict: BLOCKED.** The actor defect is fixed, suites pass, and an independent connected-browser subset passes; the required complete independent browser journey was not completed.

| Req | Expected | Observed | Status |
|---|---|---|---|
| AM3/T8.1/R2/R30 | Switch persists through ordinary links/reload; visitor loses owner rights | Real redirect/cookie flow passed organizer→query-free dashboard/new/reload and contestant→detail/register→query-free my-regs; visitor state rendered | PASS |
| T8.2 | Czech, local Stitch-style responsive accessible portal | Connected desktop/mobile render; labels present, 390px document has no horizontal overflow | PASS (sampled) |
| T8.3–6, R8–R27 | Catalog, registrations, owner lifecycle, publication/results/privacy/PubSub/API behavior | Fresh connected LV+API **55/0** and full **249/0** cover positive/negative context-backed paths | PASS (suite) |
| T8.8 | Independent complete desktop/mobile real-browser journey: create/validation/revisit/publish/decisions/recorder/lifecycle/stale preview/final/live refresh/cancel/foreign paths, 44px/focus | Only the actor/catalog/detail/register/my-regs/mobile subset below was independently exercised | BLOCKED |

## Evidence / checks
`DemoActor.switch/3` now uses full `redirect` (`lib/cubemeet_web/demo_actor.ex:55-65`), so `ActorSession.persist_actor/2` runs on the HTTP request. Own fresh SQLite `/tmp/opencode/v8c-verifier/ui.db`, server `http://127.0.0.1:4023`: Playwright 1.66 from `/tmp/phoenix-tooling-npm-cache/_npx/d6c95a2c1e52845a/node_modules/playwright`, launched via `nix develop .#tools` with Nix Chromium. `journey.js` waited for `.phx-connected`; desktop 1440×1000 screenshots `desktop-{catalog,detail,myregs}.png`, mobile 390×844 `mobile-catalog.png`; `browser.json` reports zero console errors/network ≥400 and no overflow. It used switcher redirects, not manual actor URLs, and asserted ordinary-link/reload persistence and visitor reset.

Fresh `nix develop -c mix format --check-formatted`, strict compile, focused LV+API 55/0, full 249/0 passed (SQLite observer sandbox warnings only). `/tmp/opencode/v8c-protected.log`: all 154 protected paths OK; current 137-source manifest OK; staged SHA `558554…7228c`; `git diff --check` clean. Own server stopped; artifacts/DB/script/logs remain in `/tmp/opencode/v8c-verifier/`. Missing complete independent browser actions/44px-focus testing prevents scoped PASS; no wrong behavior observed. T9/T7B/whole-assignment remain pending.
