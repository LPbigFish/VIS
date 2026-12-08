# verifier-ui-create-1 — V8-UC01-DIAG
**Verdict: PASS (scoped UC01 creation/mobile only).** T8 remaining lifecycle/publication and T9/T7B remain unverified.

| Req | Expected | Observed | Evidence | Status |
|---|---|---|---|---|
| AM4/R8 | Organizer switcher → ordinary New link, invalid draft retains inputs/no write; save/revisit/edit | Connected 1440×1000 journey switched Demo Organizátor, used exact sidebar link; invalid name retained with field errors and draft API count unchanged; saved draft reloaded and edited location persisted | `browser.json`, screenshots | PASS |
| AM4/R8 | Explicit publish consent creates public competition | Alertdialog required explicit confirmation; navigated to manage, then public `/souteze/5`, both visibly show `UC01 Browser Published` | `desktop-{draft-revisited,manage-published,public-detail}.png` | PASS |
| R2/AM4 | Connected LiveView and context-backed persistence | `.phx-connected` awaited after each navigation/reload; fresh own SQLite `/tmp/opencode/v8-uc01-create/ui.sqlite3` | `setup.log`, `browser.json` | PASS |
| R30/AM4 | Stitch-style accessible mobile creation | 390×844: six required Czech labels, keyboard focus, save target 150×44, no horizontal overflow (390=390); desktop composition compared to creation Stitch reference | `mobile-create.png`, `browser.json:15-40` | PASS |

Checks: `DATABASE_PATH=... MIX_ENV=dev mix ecto.create/migrate; mix run priv/repo/seeds.exs`; own server `PORT=4037`; `timeout 120s nix develop .#tools -c env CHROMIUM_EXECUTABLE_PATH=... node journey.js` exit 0. Playwright 1.66/Nix Chromium; console/page errors/network ≥400: none.
Diagnosis: original probe failed only on ambiguous `Nová soutěž` role locator and leaked its browser; preserved as `browser-first-failure.json`. Scoped probe now uses exact sidebar role, label click for CSS-hidden checkbox, and `try/finally` browser close; own PID 19698 stopped.
Preservation before browser: 137-source and 154-protected manifests OK, staged SHA `5585549049a776421bae2a0855ce4c06ea40dc6fe906feb672ea6a4c3757228c`, `git diff --check` clean (`source-check.log`, `protected-check.log`, `index-check.log`).
Webtools MCP discovery returned no tools; screenshots/console/network were captured through the permitted Playwright client. No app defect found in this scope; no full suite rerun (prior 249/0 retained only).
