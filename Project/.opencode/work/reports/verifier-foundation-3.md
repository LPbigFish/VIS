# V2D independent foundation verification
**Verdict: FAIL** (AM2/AM3 foundation scope only; no claim about pending T3–T9).

| ID | Expected | Observed / evidence | Status |
|---|---|---|---|
| AM2 | Ponytail applied, smallest complete change | Loaded ponytail; implementation is small/additive, no new dependency/abstraction. | PASS |
| AM3/R5 | Remove live auth; retain demo users/capabilities; do not silently discard credentials | Auth modules/callers and bcrypt/comeonin are gone; `Accounts` create/list/lookup and ASCII normalized uniqueness work. But nonempty password hashes are silently dropped (F13). | FAIL |
| R6/R7/R17 | Correct persisted attempt/user integrity | F3 parent guards, F9 NULL/positive-DNF, OK/DNS, negative/fractional/overflow rejection, F6 ASCII policy, graph FKs, F2 append-only and reasons passed focused tests/probes. | PASS, scoped |
| R25 | Durable regression coverage for new nontrivial migration/preflight | 54/0 current tests, but no test refers to `20261130160000`, `Migrator`, or upgrade/preflight; `/tmp/opencode/t2d/probe.exs` is transient. | FAIL |
| R30 | Accurate plan/evidence | F12 counts/prose at `docs/IMPLEMENTATION_PLAN.md:217` match fresh probe (12 tables/18 triggers); retired auth is labelled historical. | PASS |
| R31 | Honest, independently rerun checks and safe upgrades | format/strict compile, focused/full isolated suites, fresh and valid upgrades pass; invalid legacy preflight preserves rows/version. Hash-retirement upgrade is destructive. | FAIL |

## Findings
1. **Medium F13 — destructive password-hash retirement:** T2D.md:19 requires blocking/reporting nonempty credential data, but `160000...exs:39` unconditionally drops `users.hashed_password`; only `user_tokens` is guarded at :182–188. Reproduce: migrate isolated DB to 140000, insert `hashed_password='nonempty-hash'` and no token, then migrate: succeeds at 160000 and `PRAGMA table_info(users)` omits the column (`hash-retirement.log`). Expected explicit preflight/block or safe retirement procedure; actual irreversible silent loss. `down/0:116` only supplies empty placeholders.
2. **Low F14 — migration safety is not durably tested:** `test/` has no migration/preflight/160000 coverage (grep result); only the untracked temporary probe exercises fresh/upgrades. Add persistent isolated upgrade tests for valid initial/T2C, each surviving invalid class, non-destructive version/data assertions, and the chosen hash-retirement policy.

## Checks / artifacts
- `nix develop path:. -c sh -eu -c 'mix format --check-formatted; mix compile --force --warnings-as-errors'` → PASS; `/tmp/opencode/verifier-foundation-3/build.log`.
- Isolated full suite → **54 tests, 0 failures**; focused accounts+schema → **45, 0**; `tests.log`, `focused.log`.
- Isolated `fresh|upgrade-initial-valid|upgrade-t2c-valid|upgrade-invalid` probes → fresh 12 tables/18 triggers/idempotent 5→5; valid upgrades and DNF update pass; invalid stops at 140000 with rows retained; `probes.log` and DBs.
- Baseline diff shows only intended Accounts/auth tests/new 160000/mix/plan paths; no browser (non-UI milestone). Working DB preservation cannot be byte-proven: builder forward-migrated it and no pre-upgrade copy exists.
