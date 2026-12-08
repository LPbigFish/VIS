# verifier-demo-2 — V7AC independent complete T7A reconciliation
**Verdict: FAIL.** The corrected cache proof succeeds on its happy path but does not meet its documented cleanup/failure semantics.

| Req | Expected | Evidence | Status |
|---|---|---|---|
| R13/R23 | Only public status strings normalize at HTTP boundary; valid filters return matching nonempty data | Live `:4019`: published/running/closed each `200` with only its status; bogus/nested/draft `422` | PASS |
| R29/R24 | Safe unnamed same-VM causal cache proof, cleanup and an asserted failing outcome | Exact docs block proves happy path, but cleanup/failure probes below fail | FAIL |
| R28/R30/R31/R25 | Non-prod isolated seed/runtime: 5 disciplines, 7 identities, relative states/closed results, safe documented repeat; unconditional prod refusal | Fresh setups and seed/API tests; `guard!/1` source `demo_seed.ex:50-61` | PASS |
| R29/R30 | 17-step TCP API demo/repeat/fail-fast, incomplete publication/history/final guards | `/tmp/opencode/v7ac-live/demo1.log`, `demo2.log` exit 0; unavailable target exits 7 | PASS |
| R18–22/R27, AM2/3 | Prior cache/publication/API kernel invariants | Rerun focused cache/observer/publication/API; V5C/V6 retained where unchanged | PASS |

## Finding
1. **Medium — shipped cache proof leaks its tracer and reports a failed proof successfully.** `docs/DEMO.md:98-131` sends `:stop`, but the tracer receive loop at line 98 has no `:stop` clause; no `trace_pattern(..., false, [])` restores the pattern. Exact-block happy run (`/tmp/opencode/v7ac-verifier/proof.log`) printed `CACHE PROOF OK`; a verifier-only appended postcondition printed `TRACER_ALIVE_AFTER_DOCUMENTED_CLEANUP: true` (`proof-cleanup.log`). A mechanically copied block with only `verdict = false` printed `CACHE PROOF FAILED` yet exited `0` (`proof-forced-failure.log`). Expected tracer/pattern cleanup and a nonzero/error failure; actual interactive diagnostic can leave tracing active until VM exit and its failed verdict is not an assertion. R29/R24.

## Checks / preservation / limits
The prior V7A status-filter and named-node findings are closed: `Params.public_status` whitelist feeds existing context atoms; docs now use unnamed IEx, no distribution listener. The exact shipped block was mechanically extracted and run on fresh isolated SQLite/Cachex/unnamed IEx at `:4001`; it demonstrated cold nil → real loader miss/store → hit no loader → HTTP correction → old nil/new observer refill → cached final version, but is not sufficient to waive finding 1.

Sequential format check, strict compile, focused seed/API/cache/observer/publication **26/0**, full **200/0** passed. `/tmp/opencode/v7ac-protected.log`: all 117 protected paths OK; current source hash manifest OK; staged SHA `558554…7228c`; `git diff --check` clean. Own live server was stopped; temp DB/log artifacts remain under `/tmp/opencode/v7ac-verifier/` and `/tmp/opencode/v7ac-live/`. No UI/browser/Nix evaluation; T7B/T8/T9 remain pending.
