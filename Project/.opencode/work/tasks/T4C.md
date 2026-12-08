# T4C — three V4 corrections

- Status implemented including typespec follow-up; independent V4C acceptance pending; builder `ses_dd20c3f5dffeqmqo3J6a78R5S0` idle. Report builder-T4C-1.md (19 lines). Assignment `.opencode/work/assignment.md`, progress `.opencode/work/progress.md` final T4C section; this is the handoff.
- Objective: close all three observed V4 defects without disturbing verified scoring, transactions, audit or race behavior.
- Requirements R11/R14/R24; regressions R7/R15/R19/R22/R25/R26, AM2/AM3. AM4 UI remains scheduled.
- Dependencies: T4 implemented builder-T4-1.md (15 lines), independent FAIL verifier-results-1.md (20 lines), current T4 APIs/tests. Prior T3 PASS retained.
- Owned edits ONLY `lib/cubemeet/competitions/{round_service,round_query}.ex`, `lib/cubemeet/results/{result_service,attempt}.ex`, `test/cubemeet/results_test.exs`, brief `docs/IMPLEMENTATION_PLAN.md` correction, own `.opencode/work/reports/builder-T4C-1.md` ≤40 lines. Not every owned file needs editing.
- Shared workspace `/home/lpbigfish/Projects/VIS/Project`, main HEAD580a728, ARM/Nix. Both prior workers idle; one builder only.
- Preserve all other source/tests (especially pure strategies and real attempt race), migrations/deps/config/Accounts/Repo/UI/tool/model-config, all staging, parent deletions/history and working DBs. Exact baseline `.opencode/work/artifacts/t4c-baseline/`, inherited T4 baseline retained. No commits, delegation, working DB writes/reset/migration or later-scope stubs.
- Load/apply ponytail+elixir; bounded reads, grep all callers before root-cause fixes. Use existing Ecto casting/constraints/query/transaction facilities, no parser/framework/helper layer just for these cases.

## Corrections and durable acceptance

1. Draft start: `ensure_scheduled/2` currently accepts drafts; `ensure_running/1` then leaves draft unchanged. Permit start only in legitimate published/running state, preserve closed/state errors, canonical ownership, pending-registration check and atomic expected results/version/events. Return conventional domain error for draft before any write. Test draft scheduled round rejected with unchanged competition/round/results/version and zero events; retain positive published start and already-running next round.
2. Expected completion: `ensure_all_decided/1` only checks existing result statuses. Use expected approved discipline participations (existing RoundQuery) so any absent expected result OR unfinished expected result returns `:round_incomplete`. Test missing sole result and missing one among multiple otherwise-complete expected participants; reject without status/version/event changes. Keep normal complete closure and existing empty-expected policy; do not add a new minimum-participant rule.
3. Normalized duplicate: raw-number precheck misses string `"1"` accepted by Ecto; DB unique then raises. Use validated/cast value or existing constraint handling at the shared boundary, retaining DB uniqueness backstop and bounded `{:error, :attempt_exists}` (or conventional constraint changeset) rather than exception. No permissive manual conversion. Tests atom/integer and string/string duplicate inputs, including atom-key string number, prove no overwrite and unchanged attempt/audit/derived rankings/calculation_version/data_version/no events. Invalid numbers must still return validation errors, not crash.
4. Preserve genuine two-checkout barrier race and losing bounded error, real early-write rollback/no-event test, corrections/re-ranking and all pure §11 cases. Do not repair unrelated warning noise or change acceptance to fit results.
5. Run sequentially via `nix develop`: format-check, warnings-as-errors compile, focused scoring/results/attempt-concurrency tests, full isolated suite. Use the existing isolated DB invocation pattern (read prior report/probe if necessary), never default working DBs.
6. Report exact changed paths/API error shape, actual commands/counts, finding disposition, protected/index preservation and honest skipped checks/limits. Success is implemented only; independent verifier will recheck affected requirements before T5.

## Small error-contract follow-up

- R2/R14/R24, implemented report builder-T4C-1.md flags missing facade error union; coordinator inspection also finds service union missing it. Add `:competition_not_open` to BOTH `RoundService.start/2` and `Competitions.start_round/2` @spec unions.
- Owned exception ONLY `lib/cubemeet/competitions.ex` for that error atom, plus already-owned round_service.ex/report. All runtime code/other edits unchanged. Preserve baseline; facade snapshot `artifacts/t4c-baseline/facade-followup/` records the authorized before-state.
- Run format/strict compile via nix develop, update same ≤40-line report with exact diff/checks/preservation exception. No additional feature/test required for a typespec-only addition. Independent verifier follows completion.
