# T9 — responsive recorder (AM5), implemented only

Task/attempt: T9 (`tasks/T9.md`), AM2–AM5; UC04/09/10 + R11/R15/R16/R19/R25/R27 UI surface. No T8D test-only assertions (superseded AM5).

## Implemented
- `lib/cubemeet_web/live/recorder_live.ex` + `.html.heex` (NEW): ONE shared responsive LiveView `/zapis` — assigned-round discovery (auto-prefers writable active round), participant/attempt editor, violet active state, OK/+2/DNF/DNS modifiers, desktop dense attempt table + inline editor, mobile stacked cards + 56px `inputmode="decimal"` time field (native keyboard, no keypad), mandatory-reason correction with visible before→after + real authorized audit (`Results.attempt_history`), duplicate never overwrites (stale-editor race → `:attempt_exists` + correction route), PubSub round+competition topics refresh live, closed/revoked states honest, stale editor/correction cleared on actor/round switch, forged targets rejected.
- Edits (all in `artifacts/t9-baseline/owned.paths`): `RoundQuery.rounds_for_recorder/1` + `Competitions.list_assigned_rounds/1` (authorized discovery read only), `Presentation.parse_time_cs/1` (strict bounded integer-cs parser: seconds `6.84`/`6,84` or minutes `1:02.34`, 2 fraction digits max, ceiling 99:59.99, no floats/arbitrary atoms), router `/zapis`, portal+console nav links, organizer round link, app.css recorder styles (44px targets, tabular nums, local fonts reused).
- New tests: `test/cubemeet_web/live/recorder_live_test.exs` (5), `test/cubemeet_web/presentation_test.exs` (2) — parser table; modifiers incl. penalties/DNF/DNS; invalid preserved + duplicate race; correction reason+audit; visitor/unassigned/owner-not-recorder/forged-target guards; live event refresh; closed competition not writable.

## Checks run (actual)
- `nix develop -c mix format --check-formatted` clean; `mix compile --warnings-as-errors` clean.
- Focused: 21/0 (new 7 + existing organizer_manage 14); `mix test test/cubemeet_web` 66/0. Full suite deferred to T7B per handoff.
- Connected smoke (`/tmp/opencode/t9-smoke/{journey.js,run.sh,server.log}`, Playwright + Nix Chromium via proven tools shell, own DB/port 4180/PID, try-finally cleanup, server stopped, 0 BEAM left): 10/10 PASS exit 0 — visitor + unassigned write denials, seeded recorder→record missing #4→correct with reason→audit visible, public provisional page shows corrected 5.99, mobile 390px no overflow + 32px decimal field + 44px toggles + completed 5/5, zero console/page errors. Screenshots: `desktop-recorder.png`, `mobile-recorder.png` (match recorder1/2 + mobile refs).
- Preservation: all 151 protected hashes incl. working DBs unchanged; source delta exactly 8 owned paths + 4 new files; no deps/config/model/staging/commit changes.

## Decisions / limits
- Skipped (AM5): reference cosmetics — status filter tabs, search, pagination, custom keypad, "Online synchronizace"/station/WCA-ID claims (no fakes), plain-OK chips, trimmed-time strikethrough (aggregates shown stored-only; no duplicate scoring).
- `shortcut:` default selection of first writable round is convenience, not a rule; context re-authorizes every write. Correction panel stays open post-save showing refreshed audit (local-assign bug found by tests, fixed).
- Do NOT reuse broad `pkill` patterns: killing `nix develop` wrapper leaves beam alive (hit during smoke, cleaned by exact listener PID via `ss -ltnp`).

Handoff: implemented, not independently verified. Next: T7B concise docs/final suite/lockfile-only commit, then ONE whole-assignment verifier covering the new recorder.
