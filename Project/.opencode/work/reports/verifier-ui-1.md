# verifier-ui-1 — V8 independent public/organizer checkpoint
**Verdict: FAIL.** The selected demo actor is lost on ordinary navigation, contrary to AM3/T8 actor persistence.

| Req | Expected behavior | Observed evidence | Status |
|---|---|---|---|
| AM3/T8.1, R2/R30 | Actor switch persists across reload **and navigation**; all private state/action rights rebuild | Switch only `push_patch`s URL; normal header links omit `actor_id`; cookie plug is HTTP-only | FAIL |
| T8.2 | Czech responsive Stitch-style local UI/accessibility/static assets | Fresh seeded `GET /` rendered connected LV markup, self-hosted CSS/fonts, Czech nav/cards/filter labels | PASS (rendered) |
| T8.3–6 | Real catalog/detail/registrations and owner management use contexts/guards | 48 connected LV tests exercise these; source routes/context calls reviewed | PASS (test evidence) |
| T8.7/R8–R27 | Connected LV/API regressions | Focused LV+API **54/0**, full **248/0** | PASS |
| T8.8 | Independent desktop/mobile connected browser journeys, console/network/screenshots | Playwright MCP discovery returned no tools; Nix dev shell has no `node`/Chromium executable | BLOCKED |

## Finding
1. **High — switching actor then following any standard navigation link reverts to the old session actor (normally visitor).** Reproduce: choose a contestant/organizer in `#actor-switcher-form`, then click “Moje přihlášky” or “Organizátor”. `DemoActor.switch/3` only calls `push_patch` (`lib/cubemeet_web/demo_actor.ex:55-65`), which cannot execute `ActorSession.persist_actor/2`; that plug writes the cookie only during an HTTP request (`actor_session.ex:18-22`). The links contain no actor query (`components/layouts/app.html.heex:9-12`), so the new HTTP request sees the stale cookie and `ActorSession.put/1` selects it (`:30-36`). Existing `catalog_live_test` only reloads the patched `/?actor_id=<id>` URL (lines 115-139), not navigation. Expected selected actor to survive navigation; actual selection/private registration/organizer context disappears.

## Checks / limits
Ran `nix develop -c mix format --check-formatted`, strict compile, focused LV+API and full suite: all passed (observer/SQLite sandbox warnings only). Fresh isolated `DATABASE_PATH=/tmp/opencode/v8-verifier/ui.db`, server `:4022`, rendered `/` (`root.html`); stopped own server. Browser verification was unavailable as above, not treated as success. `/tmp/opencode/v8-protected.log` all 111 protected paths OK; 137-source manifest OK; staged SHA `558554…7228c`; `git diff --check` clean. T7B/T9 and whole-assignment acceptance remain pending.
