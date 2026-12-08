# verifier-api-1 — complete V6 independent API verification
**Verdict: PASS (complete scoped T6; AM3 deliberately has no authentication).**

| Req | Expected behavior | Evidence | Status |
|---|---|---|---|
| §17/R23 | All non-auth discovery, competition, registration, round, attempt/result, publication routes; next-step IDs JSON-discoverable | Router `router.ex:11-52`; full endpoint UC01→05 flow plus own health/revoke probe | PASS |
| AM3/R24 | Any persisted `actor_id` is deliberate demo selection; canonical stored capability/ownership, no Bearer/401 | `actor.ex:22-38`, controller whitelists; flow checks missing/malformed/unknown/ineligible and forged fields | PASS |
| R2/R3/R5/R8–16/R25/R30 | Thin web calls contexts; owner/draft/mine/decision, exact-round active-recorder audit, privacy/finality/DTO behavior | Controller/DTO inspection and API flow checks owner/outsider, audit, close guards, public final reads | PASS |
| §18/R23/R24 | Strict safe input/status envelope, no internals; parser, unknown route and unexpected exception render JSON | `params.ex`, fallback; malformed/unknown test; own input and Endpoint.call probes | PASS |
| R18–22/R27, AM2/3 | Existing cache/observer/publication/race invariants survive API layer | Focused T5 regressions rerun; V5C evidence retained unchanged | PASS |

## Checks and disposition
`/tmp/opencode/v6_input_probe_test.exs` (**1/0**) verified nested/empty actor, overflow/nested page, zero ID and JSON-array body → documented 400 envelopes. `/tmp/opencode/v6_endpoint_500_probe_test.exs` (**1/0**) injected an invalid `path_info` into an otherwise real `Endpoint.call/2`; `Plug.Static` raised `FunctionClauseError`, and endpoint returned the generic 500 envelope (no stack leak). `/tmp/opencode/v6_route_probe_test.exs` (**1/0**) exercised HTTP health, create/publish/discover-round, assign and DELETE-revoke recorder. These complement the flow’s every remaining router action, malformed JSON/unknown route, stale/incomplete/final guards, privacy and final-read assertions. No mutation-service/kernel diff was found; controllers contain no Repo/Cachex/scoring/transaction calls.

Sequential `nix develop -c mix format --check-formatted`, strict compile, focused API+T5 **34/0**, full **197/0** passed. `/tmp/opencode/v6-protected.log`: all 88 protected paths OK; `t6-implemented/source.sha` all listed current files OK; staged SHA `558554…7228c`; `git diff --check` clean. Existing migration, SQLite-lock and sandbox-observer warnings/errors appeared without failures. `docs/API.md` matches routes, actor convention, DTO/error/finality contracts and correctly excludes auth.

No live server, browser/UI, seed/Nix or final-delivery check was run; T7–T9 remain pending.
