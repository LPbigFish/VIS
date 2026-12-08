# T3C — canonical demo actors, edit versioning, race evidence

- Status implemented, not verified; assignment `.opencode/work/assignment.md` AM3 + unchanged UC01/02/03/06/07/versions/events; progress final T3C section; this is handoff.
- Native builder `ses_dd20c3f5dffeqmqo3J6a78R5S0` completed; report `.opencode/work/reports/builder-T3C-1.md` read. V3 attempt2 next.
- Final disposition verified PASS `.opencode/work/reports/verifier-registrations-2.md`, all assigned findings and event check closed.
- Requirements AM2/AM3, R5/R8/R9/R10/R13/R19/R22/R24–R26/R30. Dependency T3 implemented, independent FAIL `.opencode/work/reports/verifier-registrations-1.md` (22 lines). Fix observed defects and complete rollback/event evidence; no new feature scope.
- Workspace Project mainHEAD580a728 ARM/Nix. Prior T3 builder and verifier idle. Load/apply ponytail+elixir, grep all changed API callers, use locked facilities.
- Owned ONLY minimal shared demo-user lookup in `lib/cubemeet/accounts.ex`, T3 facades/services and necessary domain code, T3 tests/minimal fixtures, current plan note, `.opencode/work/reports/builder-T3C-1.md` ≤40 lines. No new auth/policy/role framework, deps/migration/config/UI/controller changes. Preserve other source/tests/history/staging/deletions and all working DBs; no commits/delegation.
- Exact before-state `.opencode/work/artifacts/t3c-baseline/` (source/test tar, manifests/index;45 protected paths). Accounts is the single newly authorized foundation path for shared canonical lookup; no other protected changes.

## Corrections

1. **Canonical demo actors:** select real current user by submitted/stored ID at the business boundary; ignore caller `can_organize/name/email` values. Reuse a tiny lookup in existing Accounts if needed by both contexts, no new subsystem. Cover ALL actor-gated public reads/writes; mutations resolve/check actor within their write transaction where relevant. Unknown/deleted actors return conventional errors, not raw FK exceptions; malformed selection stays bounded.
2. AM3 intentionally permits selecting ANY existing seeded ID (future UI switcher). Never require evidence of the caller's prior identity. A struct with changed ID selects that actual row with its stored capabilities; it is not an authentication failure. Correct/report misleading T3 claims, don't add passwords/session/privilege tokens or compare untrusted names/emails as an identity proof.
3. **Draft versions:** every successful name/date/capacity/discipline-configuration edit increments `data_version` once atomically with the whole edit, returning that new version. Failed edits leave fields/bindings/version unchanged; no “increment then rollback manually” or read-modify-write.
4. **Race proof:** update durable last-place test using two simultaneous independently checked-out normal-pool connections, both workers ready BEFORE release. Assert real overlap/independence from checkout barrier/connection evidence, not merely Task scheduling or one Sandbox connection. Exercise actual public service calls, exactly one approved; loser rejected+reason or explicit busy, durable counts/capacity/version invariant. No sleep/poll loops or production test hooks.
5. Add persistent regressions for forged/stale true/false capabilities, unknown/deleted IDs, intentional demo switch semantics, edit-version success/failure/binding changes. Add one real partial-write forced failure (isolated constraint is sufficient) proving rollback leaves no partial data/version and emits no event; positive events must observe committed state from an independent connection. No test-only behavior flags in production.

## Checks / report

- Focused T3/race regressions, sequential format/warnings-as-errors compile/full isolated suite; inspect meaningful oracles and protected/index hashes. Use isolated temp DBs/standard Ecto APIs, no working DB migration/reset.
- Report changed paths/helper contract/error semantics, actual commands/counts/concurrency/rollback-event evidence, corrected prior claims and limits ≤40 lines. “Implemented” is not verified; independent V3 attempt2 follows. Do not repair unrelated foundation warnings or implement T4/UI.
