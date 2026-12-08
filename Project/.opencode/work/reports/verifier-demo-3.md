# verifier-demo-3 — V7AC2 affected proof recheck / scoped T7A signoff
**Verdict: PASS (complete scoped T7A; T7B/T8/T9 excluded).**

| Req | Expected | Evidence | Status |
|---|---|---|---|
| R29/R24 | Safe same-VM causal cache proof, no named node/tracer/admin API; cleanup on all exits | Shipped one-shot block `DEMO.md:72-150`, fresh VM probes below | PASS |
| R29/R30 | Proof failure is an error/nonzero; unauthorized correction has no write | Forced counter mismatch and recorder substitution both exit 1/no OK; DB SHA unchanged for unauthorized case | PASS |
| R28/R30/R31/R25, AM2/3 | Seed/runtime/startup, filters, live 17-step/fail-fast, production guard | Retained independent V7AC: focused26/0/full200/0, seed/filter/TCP evidence | PASS (unchanged) |

## Checks / evidence
Mechanically extracted `docs/DEMO.md:90-124`, parameterized only isolated DB/port (`/tmp/opencode/v7ac2-verifier`, `4021`), then ran normal `PHX_SERVER=true mix run`: positive **exit 0/CACHE PROOF OK** and repeat **exit 0/OK**. It asserted cold canonical key, real `PublicQuery.round_snapshot` counter exactly once and canonical snapshot store, causal direct-fetch hit, HTTP correction, `ResultsObserver.sync`, old-key nil/new-key refill, and current HTTP version. Forced `== 1`→`== 2`: **exit 1**, `RuntimeError`, no OK. Recorder→unprivileged: **exit 1**, curl 403/`MatchError`, DB hash unchanged/no OK. Each run halted its own VM; no BEAM process remained. The procedure has no distribution, trace, spawned diagnostic process, or public admin endpoint.

`nix develop -c mix format --check-formatted` passed. `/tmp/opencode/v7ac2-protected.log`: all 117 protected paths OK; t7ac2 baseline/current 98-source manifests OK; staged SHA `558554…7228c`; `git diff --check` clean. Prior strict compile, focused26/0/full200/0, seed/repeat, live filters and two 17-step TCP runs are retained—not rerun because runtime code/tests/scripts were hash-unchanged. Temp logs/DBs remain under `/tmp/opencode/v7ac2-verifier/`; no owned process remains. No UI/browser/Nix evaluation or final-assignment acceptance.
