# T2C — Foundation corrections F1–F8

- Status implemented; attempt 1, builder-T2C-1.md; independent V2 attempt 2 pending.
- Assignment/progress `.opencode/work/assignment.md`, `.opencode/work/progress.md`; original T2 task.
- Dependency `.opencode/work/reports/verifier-foundation-1.md` FAIL, all eight findings and reproductions; T2 source/report and maintained plan.
- Objective fix actual foundation security/integrity/date/documentation failures R5/R6/R7/R25/R30/R31 before T3. Do not narrow acceptance to existing tests.
- Workspace `/home/lpbigfish/Projects/VIS/Project`, main HEAD 580a728; T2 existing app and owned flake rewrite; preexisting staged AGENTS/README/flake.lock/flake.nix/opencode additions, parent user deletions and untracked tools preserved. No other worker. Do not stage/commit or edit workflow specs.
- Owned paths affected accounts/User/UserToken/domain Attempt/Competition, migration/config where required, focused tests, docs/IMPLEMENTATION_PLAN.md, `.opencode/work/reports/builder-T2C-1.md`. Keep old builder report as history, explicitly amend F8 prose in new report. No broad cleanup/unrequested features.
- Load elixir+ponytail; actual locked libs, all Mix in nix develop, native ARM only runtime; no browser needed.

## Corrections and acceptance

1. **F1 high:** bcrypt-compatible boundaries: reject NUL anywhere and >72 bytes at registration with changeset (not just grapheme max). Fail closed for unsupported login inputs. No custom crypto. Tests leading/interior NUL, ASCII 7/8/72/73, multibyte 72/73+ bytes and changed ignored suffix must not authenticate. Never print plaintext production secrets.
2. **F2 high:** audit append-only at DB boundary incl INSERT OR REPLACE as well as UPDATE/DELETE, every application connection. Test attempted replacement preserves original row/map/history. Choose smallest correct DB mechanism; do not rely on "current API doesn't call REPLACE".
3. **F3:** positive INTEGER times or NULL only when status permits, including DNF measured positive or absent; no floats by SQLite affinity loophole. Attempt numbers INTEGER and within linked round attempt_count on INSERT and UPDATE (incl result reassignment). Test legitimate Ao5 1–5 and Bo3 1–3, missing allowed, fractional/negative/overflow invalid at DB and friendly changeset/service boundary where available. Format-specific service validation later cannot substitute for DB invariant now.
4. **F4:** missing expiry cannot authenticate. Enforce required expiry at persistence boundary for bearer tokens and fail closed on malformed persisted records. Test NULL/past/exact/future and revoke. Existing valid tokens retain expiry.
5. **F5:** deadline <= starts_at allowed, starts_at < ends_at strict; tests before/equal/after for both rules.
6. **F6:** normalized unique email enforced at DB last defense (canonical storage or normalized uniqueness). Test raw SQL uppercase/padded bypass cannot create duplicate identity. Keep ordinary normalized public registration and unique_constraint friendly errors.
7. **F7:** whitespace-only rejection/correction reasons rejected at DB and available changesets; include empty/NULL/spaces/tabs/newlines and meaningful text. No silent reason stripping to accept blank.
8. **F8:** correct living plan active-only wording and nonexistent competition_disciplines.competition_discipline_id pair. Correct pairs are (id,competition_id) on cd/registrations; (id,competition_discipline_id) on rounds/participations. Amend old report explicitly without rewriting history or changing correct FK schema.

## Validation/report

- Preserve existing data: migrations must work for fresh and already-created T2 databases; no destructive reset/wipe just to apply changed initial migration. If constraints reveal truly invalid existing data, return exact migration blocker and safe options, do not silently delete it.
- Add persistent ExUnit regression tests for all findings including raw insert/update/replace DB paths; run focused tests then full suite, format check, warnings-as-errors. Verify migration upgrade plus fresh init/seed/rollback where safe isolated DB.
- Report exact changed paths, commands/outcomes, schema choices, limitations and explicit F1–F8 resolution map in `.opencode/work/reports/builder-T2C-1.md`. Builder implemented only; independent V2 attempt 2 will re-run reproductions.
