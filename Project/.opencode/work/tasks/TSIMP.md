# TSIMP — simplify workflow docs, cut auth from plan, add UI phases

- Amendment assignment.md final section "simplify workflow, cut auth, UI in scope" + progress.md amendment section (AM1–AM5). This is the handoff; no other task file needed (AM1 itself allows progress-entry tracking, but this handoff already exists).
- Docs-only turn: edit exactly these five files, nothing else:
  1. `AGENTS.md` (English, target ≤ ~30 lines)
  2. `.opencode/prompts/orchestrator.md` (target ≤ ~55 lines)
  3. `.opencode/prompts/builder.md` (small edit)
  4. `.opencode/prompts/verifier.md` (small edit)
  5. `docs/IMPLEMENTATION_PLAN.md` (Czech, living document)
- Read `ui_stitch/cubemeet_precision_engine/DESIGN.md` and glance at the 7 screen dirs (code.html) as needed for the plan; ui_stitch is READ-ONLY.

## AM1+AM2 — workflow simplification + ponytail everywhere

- AGENTS.md: keep the essential rails only — orchestrator plans, records minimal state, dispatches native builder/verifier; builder implements; verifier independently checks at meaningful milestones + final. Records: assignment.md (verbatim amendments) + progress.md (requirement→task→evidence table) + per-phase builder reports ≤40 lines. Small scoped amendments may be tracked as a progress.md entry WITHOUT a separate task handoff. Remove the rigid per-task handoff-file mandate. Every agent MUST load and apply `ponytail`. Keep: nix develop, preserve user edits/staging, no commits unless assigned, skills elixir/playwright/webtools when relevant.
- orchestrator.md: compress ceremony; keep: verbatim amendment append, resume reconciliation, requirement/evidence table, native subagent dispatch only, one builder at a time, verifier per milestone + final PASS gate, FAIL→bounded correction, 3-strike stop, honest completion labeling. Add: minimal ceremony (progress-entry tracking for small tasks, bounded reads/reports/prompts to save tokens), ponytail always (yours and workers'). Do NOT delete the honesty rules (no desired verdicts, no silent criteria changes).
- builder.md: add "always load `ponytail`; smallest complete change; delete dead/superseded code when the assignment removes a feature; keep validation/error handling at trust boundaries; `shortcut:` comments for known ceilings". Keep existing safety lines (owned paths, no scope cuts, no delegation, no commits, honest reports).
- verifier.md: add "load `ponytail`; also flag needless complexity/over-engineering as findings without narrowing requirements". Keep verdict discipline, matrix, no-repair rules.

## AM3+AM4 — IMPLEMENTATION_PLAN.md (Czech)

- Add to §2 conflicts: K11 spec §16 auth → demo identity (AM3); K12 spec §3 "no UI in this phase" → UI in scope per ui_stitch (AM4).
- §3: replace auth bullets: identity = seeded demo users + explicit actor (UI switcher / API actor param, demo-only documented); bcrypt/token machinery removed; business authorization (can_organize, ownership, recorder assignment, pending-only transitions) stays in services.
- §6 JSON API: drop `/api/auth/*`; `/api/me` returns demo actor; actor via explicit param/header; error envelope unchanged.
- §7 tests: drop auth/token test bullets; add LiveView UI journey tests (per screen, connected process) + Playwright spot-checks.
- §8: bcrypt row → marked for removal in T2D (AM3); no new frontend build chain (adapt Stitch markup → HEEx + one vendored stylesheet derived from the exports; document the exact choice; no Node build in default shell).
- §10: phase table gains row 10 (UI). Phase 3 status: "implementováno (T2/T2C); úklid auth dle AM3 plánován (T2D)". Add "Fáze 10 — UI (LiveView, ui_stitch)": screens mapping — procházení soutěží → UC06/UC10 public portal; vytvoření nové soutěže → UC01 organizer wizard (sidebar admin layout); zápis výsledků pokus 1–3 → UC04 recorder (desktop table, time input + OK/+2/DNF/DNS toggles); mobilní zápis pokusu → UC04 mobile. DESIGN.md system: colors, Geist/Inter + tabular-nums, CZ status badges, leaderboard with strikethrough trimmed times, stepper, modals. Demo user switcher in header (replaces login). Sequencing note: UI after phase 8, alongside/before phase 9 demo; LiveViews call contexts directly (no internal HTTP). Update top phase table too.
- §1.2 note: VIS5 UI slides "samostatný UI agent" → superseded, UI now in this project (K12).
- History rule: append amendment notes, never rewrite past status paragraphs or old findings; keep honest wording.

## Constraints

- Do NOT touch: app code, tests, config/, mix files, opencode.json, README, ui_stitch/, staging (no git add/commit), workflow records outside your builder report.
- Report `.opencode/work/reports/builder-TSIMP-1.md` ≤40 lines: per-file summary of changes, preserved history confirmation, honest limits. Final response brief.
