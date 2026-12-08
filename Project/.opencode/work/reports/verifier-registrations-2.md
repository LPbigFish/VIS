# V3C competitions/registrations correction verification
**Verdict: PASS** for R8/R9/R10/R13 and the assigned related T3 scope only; T4+/API/UI remain unverified.

| ID | Expected | Observed / evidence | Status |
|---|---|---|---|
| AM2/AM3/R5 | Demo selected ID resolves a canonical persisted actor; stored fields authoritative; bounded bad actors | `Accounts.get_actor/1` resolves only positive ids (`accounts.ex:40-50`) inside all 7 write transactions (`competition_service:28,48,74`; `registration_service:44,66,81,104`). Isolated probe verified forged fields ignored, deliberate existing-ID selection, unknown/malformed errors. | PASS |
| R8/R22 | Owner/capability draft lifecycle and atomic snapshot versions | `update_draft` now replaces bindings then atomically increments once in its transaction (`competition_service:47-59`); focused tests cover field/binding v1→v2 and failed-edit invariance. | PASS |
| R9/R10/R13 | Atomic submit/participations; pending decisions/capacity; cancel/catalog/privacy | Existing context guards and positive/negative UC tests reran: publication/window/selection/duplicates, owner/pending/reasons/full rejection, cancellation and public/draft reads. | PASS |
| R19/R24 | Scoped events after real commit, never rollback; useful tuple errors | Temp-DB forced second-participation failure proves no row/version/event (`registration_concurrency_test:169-196`); submit event’s version equals an independent-connection committed read (`:200-229`). Events remain post-transaction (`registration_service:247-261`). | PASS |
| R26/R22 | Actual overlapping independent-connection last-place race | Two normal-pool checkouts hold distinct temp markers before release barrier (`registration_concurrency_test:93-136`); race asserts one approval, durable rows/capacity and rejected-or-busy loser (`:138-165`). | PASS |
| R2/R6/R7/R18/R25/R30 | Small, layered contexts/domain/query services and meaningful regressions | One shared Accounts lookup replaces duplicated trust boundary; no needless abstraction found. Schemas/constraints and prior foundation evidence retained; 10 focused correction regressions are meaningful. | PASS |

## Finding disposition
- Previous actor-trust, missing edit-version, and race-evidence findings are **CLOSED**. The prior R19 BLOCKED check is now independently exercised and **CLOSED**.
- No new scoped findings. AM3 intentionally permits selecting any existing demo-user ID; this is not authentication or identity continuity.

## Checks / limits
- Main sequential: `nix develop path:. -c mix format --check-formatted` → 0; then `mix compile --warnings-as-errors` → 0 (`/tmp/opencode/verifier-registrations-2/{format,compile}.log`).
- Isolated copy (no shared DB writes): full `mix test --seed 20261130` → **116/0**; focused three modules → **51/0**; independent actor/version probe → **1/0**. Artifacts: `/tmp/opencode/verifier-registrations-2/`.
- `sha256sum -c t3c-baseline/protected.before.sha` → **45/45 OK**; `git diff --check` clean. Full test output retains known migration-module redefinition warnings; strict compile is clean. No browser/API/UI, scoring/cache, or later UC checks were applicable.
