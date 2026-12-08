# V8D-CHECK independent verification
Verdict: **FAIL** — correction runtime is correct, but required durable T8D regression coverage is incomplete; do not mark T8D/T8 complete.

| ID | Expected | Observed/evidence | Status |
|---|---|---|---|
| R24 | non-draft owner PATCH is 409 `not_draft`, no mutation | TCP published/running/closed all 409; name/status/version unchanged, `live2-result.json`; mapping `fallback_controller.ex:59-63` | PASS runtime |
| R25 | repeat publish conflicts/no mutation | closed publish 409 `not_draft`, closed invariant preserved; `live2-result.json`; test `api_flow_test.exs:456-471` | PASS runtime |
| R8/R23 | draft valid update; invalid/foreign guards retained | TCP draft 200, invalid 422, foreign 403; `live2-result.json` | PASS |
| T8 regression | connected UI behavior retained | unchanged UI/driver SHA; prior independent 27/27 browser evidence retained (no UI diff) | PASS retained |
| T8D durable tests | published/running/closed name/status/**version** assertions | published test omits version (`api_flow_test.exs:135-146`); no running assertion; closed complete (`456-471`) | **FAIL** |

## Findings
1. **Medium — incomplete durable regression tests (R24/T8D):** run `mix test test/cubemeet_web/controllers/api_flow_test.exs`; it passes but only covers published name/status and closed invariant. Add published `data_version` invariant and genuine running PATCH 409/no name/status/version mutation assertion. Runtime reproduction nevertheless passes all three states.

## Checks/evidence
- `nix develop -c mix format --check-formatted` PASS; `mix compile --warnings-as-errors` PASS.
- Focused API + CompetitionFormLive: 13 tests/0 failures; full isolated suite: 249/0 (`/tmp/opencode/v8d-check/{focused,full}.log`).
- Fresh DB/seed server `127.0.0.1:4054`, direct TCP probe PASS; artifacts `/tmp/opencode/v8d-check/live2-{result,check,server,setup}.json`; own PID 40230 stopped.
- Manifests after: 137 source and 161 protected OK; index `558554…7228c`, driver `4d72d…70083` (`/tmp/opencode/v8d-check/{source,protected}-after.log`).
- Unavailable/not rerun: browser/Webtools (fallback-only diff; retained independent browser evidence); no app/source/test/config changes made. Regression risk remains until the missing state/version assertions are added and independently rechecked.
