# V3 competitions/registrations verification
**Verdict: FAIL** — persisted demo-actor authorization and versioning are observably wrong; the supplied race test also does not prove an overlap.

| ID | Expected | Observed / evidence | Status |
|---|---|---|---|
| R8/R5/AM3 | Stored actor capability and ownership, never caller struct | A stored non-organizer forged with `can_organize: true` created a draft; a stored organizer forged false could not publish. `CompetitionService:22-28,67-70,106-107` trusts actor. | FAIL |
| R9/R5/AM3 | Submission belongs to resolved selected demo user | Forged `{attacker | id: victim.id}` created a pending registration for victim (`RegistrationService:38-46,162-170`). | FAIL |
| R10/R13 | Owner/pending decisions and cancel; public draft privacy/catalog reads | Positive/negative existing integration coverage passed in full suite; source has owner/pending/window checks and draft exclusion (`registration_service:116-239`, `competitions:56-110`). Actor flaw affects every actor-gated write. | FAIL |
| R8/R22 | Every snapshot-changing draft configuration edit atomically increments version | Create returns v1; successful `update_draft` leaves persisted v1 in probe. No bump at `CompetitionService:41-53`; publish/participation paths do bump. | FAIL |
| R19/R24 | Post-commit best-effort scoped events/errors | Publish/submission/decision paths broadcast only after transaction (`competition_service:85,200-210`; `registration_service:49,67,85,107,241-255`); rollback/event-negative case not independently exercised. | BLOCKED |
| R26 | Real independent, overlapping last-place approval race with durable proof | Isolated race passed, uses temp WAL DB/pool 2 (`registration_concurrency_test:18-42`), but tasks have no start barrier or separate-connection assertion (`:78-88`); run logged second connection `database is locked`. It cannot substantiate actual overlap/independence. | FAIL |
| R2/R6/R7/R18/R25 | Context/service/domain/query structure and meaningful tests | Facades, pure changesets, named queries, IMMEDIATE transactions and 40 new tests are present; no needless abstraction found. Actor/version/race tests are insufficient. | PARTIAL |

## Findings
1. **High — forged/stale demo actors bypass business authorization (R5/R8–R10/R13/AM3).** In the isolated probe, `%{user | can_organize: true}` created a competition and `%{attacker | id: victim.id}` registered the victim; expected resolution/re-read of the persisted demo actor and `:forbidden`/`:not_found`. Reproduce: `/tmp/opencode/verifier-registrations-1/probe.log`; misleading promise is `competitions.ex:7-9` (same issue through `registrations.ex:5-9`).
2. **High — draft updates omit required data-version bump (R8/R22).** Probe created v1 then changed its name; returned and reloaded rows remain v1. Expected atomic increment for configuration/snapshot change. `competition_service.ex:41-53`.
3. **Medium — race test is not durable evidence of a last-place race (R26).** Add a two-worker start barrier and prove two checked-out connections/overlap; current `Task.async_stream` scheduling may serialize before either service transaction.

## Checks / limits
- Main: `nix develop path:. -c mix format --check-formatted` and `mix compile --warnings-as-errors` → exit 0 (`/tmp/opencode/verifier-registrations-1/{format,compile}.log`).
- Isolated copy (no shared DB write): full `mix test --seed 20261130` → **106/0**; focused race → **1/0**, with the logged lock; actor/version probe → **1/0** (reproduces defects). Artifacts under `/tmp/opencode/verifier-registrations-1/`.
- `sha256sum -c .../t3-baseline/protected.before.sha` → 46/46 OK; `git diff --check` clean. No browser/API/UI required or checked for this context-only milestone.
