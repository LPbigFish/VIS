# V-SFINISH independent complete verification — BLOCKED

S-R13 is independently PASS; retained S1/SFINAL evidence covers S-R1–R11. The mandated retained browser fixture for the sole remaining S-R12 journey is absent, and the handoff forbids recreating/seeding it.

| Req | Expected / observed | Evidence | Status |
|---|---|---|---|
| S-R1 | LiveView-only simplification/API removal, docs/counts, no lost protections | retained S1/SFINAL; 68 files; 8,057 lines; plan historical notice lines 3–5 | PASS |
| S-R2–R7 | UI/domain/service Strategy/Observer, transactions, cache/version behavior | retained S1 matrix + SFINAL focused 56/0 | PASS |
| S-R8–R11 | JSON export auth/privacy/atomicity and capacity/race/audit/finalization | retained S1 export/WAL probe and SFINAL focused 56/0 | PASS |
| S-R12 | Complete same-competition 390px connected five-UC, final/export/download/error-retry | previously reached UI create→publish→register→approve→assign→start; remaining state unavailable (finding) | BLOCKED |
| S-R13 | Only redundant source comments removed; semantics/tests/config unchanged | fresh AST_MATCH 58, comment delta/counts below | PASS |

## Finding (blocker)
The required retained `verify.db` no longer contains its demo users/competition journey. After restarting own server with exactly `DATABASE_PATH=/tmp/opencode/vsfinal/db/verify.db EXPORT_DIR=/tmp/opencode/vsfinal/exports PORT=4011 nix develop -c mix phx.server`, fresh Chromium `GET /zapis?actor_id=2&round=5` rendered “Vybraný herec už neexistuje”, only the visitor option, and “Zápis není dostupný” (`/tmp/opencode/vsfinal/browser/recinspect2.txt`). Therefore no actual round can be selected and no permitted UI action can record/correct/close/finalize/export. Re-seeding/recreating/fixture mutation is expressly forbidden; this is an acceptance-environment blocker, not a claim of product failure.

## Fresh checks / preservation
`nix develop` with isolated `DATABASE_PATH=/tmp/opencode/vsfinal/db/ast.db EXPORT_DIR=/tmp/opencode/vsfinal/exports`: format + strict compile PASS (`logs/s3c-check.log`); independent `Code.string_to_quoted`/`Macro.to_string` comparison PASS **AST_MATCH 58** (`logs/ast.log`). Snapshot diff has no non-comment semantic changes; its sole textual formatting delta is Telemetry `[]` layout (`comment-diff-noncomment.log`). Counts: leading `#` lines **189→132** (pre snapshot/current), lib **68**, physical **8,057**. `docs/IMPLEMENTATION_PLAN.md:3–5` now immediately labels old API material historical; docs report 68/8,057.
Retained (not rerun because AST + test/config unchanged): SFINAL isolated format/strict/focused **56/0**, full **254/0** `logs/mix.log`; S1 backend JSON/DEFERRED evidence `vs1/*`. Playwright fallback used supplied absolute 1.66 client plus Nix Chromium; no callable Playwright/Webtools MCP. Browser process stopped; no fixture reseed/export mutation; dev-shm remains checkpoint hash `5649…f7ef27`.
