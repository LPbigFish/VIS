# verifier-demo-1 — V7A independent runtime/demo checkpoint
**Verdict: FAIL.** Required public status filters fail, and the documented cache diagnostic is not loopback-safe.

| Req | Expected | Evidence | Status |
|---|---|---|---|
| R13/R23 | `/api/competitions?status=published|running|closed` filters public catalog | Live TCP at `:4017` returned `422 invalid_status` for all three | FAIL |
| R28/R31/AM3 | Isolated non-prod setup/seed yields catalog, 7 identities, usable draft/open/running/closed; repeat preserves prior data | Fresh `/tmp/opencode/v7a-verifier/cubemeet.db` `ecto.setup`, then two seed reruns; closed skips and fresh trios append | PASS |
| R29/R30/R4/R25 | Live 17-step HTTP demo, early incomplete rejection, final guard, repeat/fail-fast | `demo-run1.log` and `demo-run2.log` both exit 0 (competitions 5/6); unavailable target exits 7 | PASS |
| R28/R30 | No automatic production seeding; non-prod runtime DB override only | `guard!` rejects prod unforced (exit 1); explicit `CUBEMET_SEED=1` returns `:ok` without DB creation | PASS |
| R29/R24 | Safe local same-VM cache diagnostic, no public cache API | No public endpoint; but documented distribution command is externally listening; independent same-VM cold/hit/invalidate/refill not completed safely | FAIL |

## Findings
1. **High — documented “safe local” diagnostic exposes a known-cookie BEAM distribution listener.** `docs/DEMO.md:72-94` instructs `elixir --name demo@127.0.0.1 --cookie cubemet-demo`. Safe isolated probe with a *different random* cookie and that hostname recorded `0.0.0.0:4369` (epmd) and `0.0.0.0:39419` (beam) in `/tmp/opencode/v7a-verifier/dist-listeners.txt`; `@127.0.0.1` did not constrain the distribution socket. Expected loopback-only diagnostic or a same-VM IEx procedure; actual documented fixed cookie permits remote node control where reachable. R29/R24.
2. **Medium — documented supported status filters always reject.** `competition_controller.ex:25-30` forwards raw query strings, while `competitions.ex:27,258-261` accepts atom statuses. Repro above gives `422 {"error":{"code":"invalid_status"}}`; expected 200 filtered data. No regression covers valid filters. R13/R23.

## Checks / limits
Sequential `nix develop -c mix format --check-formatted`, strict compile, focused seed/API/publication/cache/observer **25/0**, full **199/0** passed. `/tmp/opencode/v7a-protected.log`: all 118 protected paths OK; `t7a-implemented/source.sha` current sources OK; staged SHA `558554…7228c`; `git diff --check` clean. Existing migration/SQLite-lock/observer sandbox warnings occurred without failures. Own server was stopped; artifacts/DB/logs remain under `/tmp/opencode/v7a-verifier/`. Cache kernel unit evidence is retained, but no independent live cache proof is claimed because the prescribed diagnostic is unsafe. No UI/browser/Nix evaluation; T7B/T8/T9 remain pending.
