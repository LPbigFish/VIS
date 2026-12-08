# builder-T4D-1 — expected-participant closure identity (T4D), attempt 1

Closes verifier-results-2 finding 1 (R14/R7/R25; preserves R11/R15/R17/R18/R19/R22/R24/R26 + AM2/AM3 — strategies, race, rollback, audit, actor/assignment logic untouched).

**Root fix (relational, no abstraction):** `RoundQuery.decided_result_count/1` (round-wide count, sole caller) replaced by `RoundQuery.undecided_expected_results/2` — expected approved participations of the round's discipline (existing approved-registration join) LEFT-JOINed to their OWN decided result on `discipline_participation_id + round_id + status ∈ complete/dnf/dns`, counting rows with no match. `RoundService.ensure_all_decided/1` now requires `undecided == 0`: a decided result of a rejected (or any non-expected) participation can never substitute for an expected participant, absent/unfinished results stay undecided, empty-expected still closes trivially, no minimum-participant rule, `:round_incomplete` shape unchanged.

**Regression (+1 → results_test 24/0):** verifier's exact scenario — one approved participant completes; its (attempt-less, pending) result is deleted; the same-discipline REJECTED registration's participation receives a `:complete` result via fixture (structurally permitted by FKs). Close returns `{:error, :round_incomplete}` with round `:active`, competition `data_version` unchanged and zero `:round_closed` events — equal totals (1 == 1) no longer satisfy closure. Prior missing-sole and missing-one-among-multiple regressions pass unchanged.

**Changed paths:** `lib/cubemeet/competitions/round_query.ex`, `lib/cubemeet/competitions/round_service.ex`, `test/cubemeet/results_test.exs`, `docs/IMPLEMENTATION_PLAN.md` (one-line T4D identity note). No other edits.

**Checks (nix develop, aarch64, sequential):** `mix format --check-formatted` OK; `mix compile --warnings-as-errors` OK (0 warnings); focused scoring+results+attempt-race **46/0** (19+24+3); full isolated suite **162/0** (161 + 1). **Preservation:** all 88 t4d-baseline protected hashes match (incl. accepted facade spec, strategies/ranking, race/rollback tests, Accounts/Repo, migrations, config, tooling/UI, working DBs); staged diff SHA256 unchanged `5585549…7228c`; no working-DB writes/reset/migration, no commits/delegation.

**Limits:** the substituted-result fixture relies on direct row insert (only way to reach that state; public APIs can't create results for rejected participants — verified by the start flow). T5 (cache/publication/public reads) not started.
