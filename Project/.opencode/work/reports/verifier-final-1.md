# VFINAL independent whole-assignment verification
**Verdict: PASS.** Effective §§1–26 plus AM2–AM6 are accounted for; AM3 intentionally replaces auth with stored-capability demo actor selection, AM4 requires the verified UI, and AM5 waives only the historical extra T8D test gate/polish.

| Req | Expected / observed result | Independent evidence | Status |
|---|---|---|---|
| R1,R30,R32 | Research/maintained Czech plan and all §22/§26 defense docs are real, concise and source-linked. | `verifier-plan-2`; `README.md:22-99`, `docs/{ARCHITECTURE,DOMAIN_MODEL,PATTERNS,USE_CASES,FINAL_REPORT}.md` reviewed; paths/functions/statuses match source. | PASS |
| R2,R3,R6,R7,R17,R21,R22 | OTP layered four-context Phoenix/SQLite model, constraints, pure Ao5/Bo3, supervision and SQLite-safe transactions. | retained `verifier-foundation-5`, `verifier-results-3`; source review `application.ex:21-34`, `result_service.ex:52-106`. | PASS |
| R4 | Locked single-input flake exposes default shells for ARM and x86; ARM is native only, x86 evaluation-only. | `nix eval --raw .#devShells.{aarch64,x86_64}-linux.default.drvPath` → `/nix/store/1s450…` and `/nix/store/7wdy…`; `flake.nix:4-13,118-140`. | PASS |
| R5,AM3 | No auth is required after amendment; canonical persisted demo actor plus capability/ownership/recorder guards remain. | retained `verifier-registrations-2:6-15`, `verifier-api-1:6-15`; `docs/API.md:7-30`. | PASS |
| R8-R10,R13-R15,R19,R24,R26 | UC01-04/06-09 ownership, state, event, audit, atomicity, real-connection race and error behavior. | retained `verifier-registrations-2`, `verifier-results-3`, `verifier-api-1`; T8D TCP 409 evidence retained (`verifier-T8D-check-1:6-9`). | PASS |
| R11,R12,R16,R18,R20,R27 | UC05/10/11 scoring/public privacy, Strategy/Observer, cache-aside/versioning/outage behavior. | retained `verifier-cache-2`, `verifier-publication-2`; patterns source/doc review. | PASS |
| R23 | All effective non-auth JSON API routes are context-backed and demonstrable. | retained `verifier-api-1:6-15`; fresh live demo below. | PASS |
| R25 | Meaningful unit/integration/API/LiveView regressions including recorder guards; AM5 explicitly waives only extra T8D published/running durable assertions. | fresh full suite **256 tests, 0 failures**; `recorder_live_test.exs:75-273` covers modifiers, invalid preservation, duplicate, audit, guards and PubSub refresh. | PASS |
| R28,R29,R31 | Relative seed and executable fail-fast 17-step HTTP demo, clean setup/startup/final checks. | own `/tmp/opencode/vfinal/{setup-seed,server,demo,final-suite}.log`: `DATABASE_PATH=… mix ecto.setup`, repeat seed, port 4199, `BASE_URL=… scripts/demo.sh` → all 17 steps/exit 0; format + strict compile + full suite exit 0. | PASS |
| AM4 mobile recorder | Connected assigned-recorder record→reasoned correction/audit→public refresh; visitor/unassigned denial; opened editor/correction at 390px has no overflow and ≥44px controls. | independently reran inspected `/tmp/opencode/t9-smoke/run.sh`; `/tmp/opencode/vfinal/browser.log`: 12 PASS, overflow=0, input 56px/toggle 44px, zero console/page errors; screenshots `/tmp/opencode/t9-smoke/{desktop-recorder,mobile-editor-390,mobile-recorder-390}.png`. | PASS |
| Preservation | Required sole commit contains only lockfile; source baseline and own listener cleanup preserved. | `git show dedacda` = `Project/flake.lock` 27 additions only; `sha256sum -c artifacts/final-baseline/source.sha` = **151 OK**; exact port-4199 listener PID 18072 stopped. | PASS |

## Findings
None. Historical T8D missing durable published/running assertions remains visible in `verifier-T8D-check-1.md:10-13`, but is an AM5-waived extra gate; its actual TCP 409 behavior remains independently retained.

## Checks, limits, risks
Ran from `nix develop`: format, `mix compile --warnings-as-errors`, one full isolated suite (256/0; known sandbox observer/SQLite-lock log noise), setup/seed/demo, ARM+x86 locked evaluations, source manifest, commit/index inspection, and one connected Chromium journey. Webtools MCP exposed no callable tools (recorded unavailable); Playwright captured console/page errors directly. No x86 runtime was possible/claimed. Risk: SQLite remains a demo single-writer and explicit `actor_id` is intentionally not production authentication.
