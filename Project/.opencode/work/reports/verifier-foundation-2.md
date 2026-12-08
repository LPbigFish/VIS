# V2 independent foundation verification — attempt 2 (resumed)

## Verdict: FAIL — foundation milestone only

The current suite passes **72 tests / 0 failures**, and format, forced strict compilation, startup, fresh setup, valid-data upgrade, Nix evaluation and transaction-capability checks pass. However, **F3 and F6 remain partially unresolved**, and the correction introduces a valid-DNF persistence regression. Upgrade preflight, a false-positive regression test and factual report discrepancies also require correction.

**Closed after independent recheck:** original F1, F2, F4, F5, F7 and F8. **Open:** F3, F6, new F9–F12 below. Nothing was repaired.

This is not a whole-assignment verdict. T3–T7 remain pending; their unimplemented services, API journeys, scoring, publication, observer/cache read models, demo and final documentation are not automatically foundation defects.

## Scope, resume reconciliation and acceptance coverage

- Read the complete original assignment again, including its appended procedural resume instruction (1,949 lines), current progress, updated V2/T2C handoffs, builder-T2C-1, prior verifier-foundation-1 and the maintained implementation plan. Loaded `elixir` and `ponytail`.
- Inspected actual correction sources, both migrations and persistent regressions, not just builder assertions. The application files are untracked: ordinary `git diff` alone does not show them. Inspected tracked diff/index and current file contents.
- Before interruption, this same attempt completed recorded checks in `/tmp/opencode/verifier-foundation-2/`. On resume, those files were actually present and read; protected file/database hashes still matched. The migration hashes also matched their pre-interruption tool output. Retained completed checks are identified below; the usage-limit error itself is **not** evidence of any completed check or an application defect.
- After resume, reran the complete suite, format/strict compile, current failing reproductions, real SQLite contention/persistence and a legacy-data upgrade probe. No outstanding tool/quota blocker prevented this report.
- Retain attempt 1's independent ER/UML/source-model mapping and unchanged-stack/architecture inspection (`verifier-foundation-1.md:9–15,23–25,29`), rather than pretending those analyses are new checks. Current correction sources do not remove entities or introduce UI/forbidden dependencies.
- **Acceptance-table omission:** progress R7/R17 does not explicitly preserve that DNF may have **no measured time**; “DNF measured time ignored” is insufficient. Original assignment §11, line 1042, and T2C:15 do preserve this distinction. The table must not be interpreted as authorizing mandatory DNF time. No application/specification/table edits were made by this verifier.

## Requirement matrix

Every status is restricted to the assigned foundation portion.

| ID | Expected behavior | Observed result | Evidence | Status |
|---|---|---|---|---|
| R2 | Runnable single OTP layered Phoenix foundation; Accounts/domain/Repo/web separated, no placeholder services. | Real Endpoint starts and returns health JSON. Accounts owns auth queries; domain schemas/effective-time function remain separate. Later contexts/services explicitly pending. | `application.ex:18–29`, `accounts.ex`, `router.ex:8–12`; `independent.log` HTTP 200, build logs; retained attempt-1 inspection. | PASS, foundation only |
| R3 | Locked compatible required backend stack, standard crypto/server/ORM/cache, no prohibited UI/infrastructure. | Phoenix 1.8.17, Ecto 3.14.3/SQL 3.14.0, SQLite adapter 0.26.0/exqlite 0.43.0, Cachex 4.1.1, PubSub 2.4.1, Jason 1.4.5, bcrypt 3.3.2 still compile/run. No new dependency or frontend introduced by T2C. | Current `mix.exs`, `mix.lock`, `build.log`, `build-resume-final.log`, source inspection. | PASS |
| R4 | Minimal single-input shell, both target evaluations, actual native execution distinguished, preserved optional tools and Mix aliases. | Both default/tools derivations evaluate; both default package lists contain only the intended nine packages. ARM compilation/tests/startup work. Lock commit remains T7, not silently passed. | `flake.nix:4–22,63–139`; `nix.log`; setup/test alias executions below; unchanged protected hashes. | PASS; x86 evaluation only |
| R5 | Safe bcrypt boundaries, normalized unique users, nonexclusive capabilities, random hash-only expiring/revocable tokens, server-verified identity. | F1/F4 corrected; normal auth/serialization/privilege/plug behavior passes. Canonical index still permits duplicates equal under the application's Unicode normalization. | F6; `accounts/user.ex:51–99`, `accounts.ex:55–103`; current suite, `independent.log`, `edges-resume.log`, legacy NULL-token rejection. | **FAIL** |
| R6 | Original fields/enums/relationships and valid attempt semantics, including optional measured DNF time. | Eleven domain schemas plus token table and multi-round model remain. Valid `dnf,time_cs=nil` changeset cannot persist. | F9; original §11:1040–1044; correction migration `32–46`; `independent.log`, `edges-resume.log`. | **FAIL** |
| R7 | DB integrity beyond changesets: indexes/FKs/uniqueness/numeric/status/reason/audit constraints, consistent graph. | Required indexes and cross-graph FKs remain; REPLACE and previous numeric/ASCII-reason bypasses now fail. Parent updates bypass attempt count; normalized Unicode duplicates and legacy invalid rows remain. | F3/F6/F9/F10; migration; `schema-final.log`, current 72-test suite, independent probes. | **FAIL** |
| R18 | Actual Repo/domain foundation without generic CRUD wrappers or empty pattern modules. | Real Repo/IMMEDIATE helper and pure effective-time function unchanged; later Strategy/Observer/Cache-Aside remain pending. | `repo.ex:11–24`, `results/attempt.ex:55–60`; retained source inspection and runtime probes. | PASS, current pattern foundation |
| R21 | one_for_one; Repo/PubSub/Cachex before Endpoint/later dependants; persistent data survives cache/app restart. | Actual children and strategy checked. Cachex public API and PubSub deliver; holder DB row survives cache and full app restart. Observer appropriately deferred. | `application.ex:18–29`; `contention-resume.log`, `restarts-resume.log`. | PASS |
| R22 | Actual WAL/FK/timeout/IMMEDIATE support, explicit contention, rollback; no false sandbox concurrency proof. | Independent normal pool connections: IMMEDIATE holder locks before writes, separate read succeeds, contender fails at BEGIN after measured **5,018 ms**, callback never enters. Holder commits; forced rollback leaves no row. | `config.exs:20–24`, `repo.ex:20–24`; `contention-resume.log`; retained locked-adapter inspection. | PASS, capability only |
| R25 | Meaningful foundation auth/domain/integrity regressions and independent negative checks. | Current suite 72/0, but independent in-memory suite 12/5 fails; current resumed probes reproduce all five failures. One persistent reason-update test passes on the wrong exception before reaching its UPDATE. | F11; `tests.log`, `tests-resume.log`, `independent.log`, `edges-resume.log`. | **FAIL** |
| R30 | Accurate Czech living plan and factual evidence/report references; preserve original semantics. | Original F8 composite-key/recorder wording corrected with explicit historical amendment. New plan prose mandates DNF time contrary to assignment; builder trigger counts and some per-file test counts are wrong. | F9/F12; plan `111,206–207`; builder report `9,17,26,29–30,38,42,49`. | **FAIL** |
| R31 | Relevant build/test/fresh/upgrade/startup/seed/Nix checks actually run and honestly attributed. | Infrastructure checks pass; functional independent checks and legacy upgrade validation fail. Earlier quota interruption is resolved, not counted as a pass. | Commands/artifacts below, F3/F6/F9–F12. | **FAIL** for current functional acceptance |
| Preservation | No source/test/config/plan/workflow/staging edits; keep user deletions and upgraded dev DB. | Same HEAD/index/protected-file and DB hashes; source manifest unchanged through resumed checks; parent files remain absent. | Preservation section. | PASS within observed baseline |

## Original finding disposition

| Finding | Independent recheck | Disposition |
|---|---|---|
| F1 bcrypt truncation | Leading/interior NUL and >72-byte input now return changeset errors; supported ASCII 8/72-byte and multibyte 72-byte secrets authenticate; unsafe login suffixes fail closed. Full password regressions pass. | **CLOSED** |
| F2 audit REPLACE | Raw UPDATE/DELETE/INSERT OR REPLACE rejected; original audit map survives. Persistent Ecto upsert regression passes; valid auto-id audit inserts work. Upgrade probe also rejects replacement. | **CLOSED** |
| F3 attempt values/count | Previous fractional/negative/direct number-6 inserts rejected; Ao5 1–5/Bo3 1–3 persist. Parent mutation bypass remains, and NULL DNF was incorrectly forbidden (F9). | **OPEN, partial fix** |
| F4 NULL expiry | New NULL insertion/update rejected; current exact/past/future/revocation tests pass. A genuine legacy NULL-expiry row created before migration also returns `:invalid_token` afterward, without dropping any triggers. | **CLOSED** for auth/new-write boundary; see F10 legacy preflight |
| F5 date equality | Deadline==start now valid; start==end and deadline>start rejected on correct fields. | **CLOSED** |
| F6 normalized email | Original ASCII padding/case bypass rejected with friendly changeset constraint declarations retained. Unicode case and Unicode whitespace bypass both still succeed. | **OPEN, partial fix** |
| F7 reasons | Previous NULL/empty/spaces/tabs/newlines/CR insert paths rejected. Independently exercised actual rejected-registration UPDATE without the persistent test's accidental duplicate INSERT; it correctly rejects blank text and permits meaningful text. | **CLOSED** for original reproductions; F11 test defect remains |
| F8 schema prose | Plan now says recorder uniqueness across all rows and correct composite parent pairs; builder-T2C-1:9 explicitly amends the old report instead of rewriting it. | **CLOSED**; separate new accuracy issue F12 |

## Open findings — ordered by severity

### F9 — Medium: correction rejects valid DNF attempts without measured time

- **IDs:** R6/R7/R25/R30/R31; original §11:1040–1044, T2C:15. **Files:** `priv/repo/migrations/20261130140000_foundation_integrity_corrections.exs:32–46`; `docs/IMPLEMENTATION_PLAN.md:207`; builder report `17`. `Attempt` itself still permits optional time (`attempt.ex:3–6,42–51`).
- **Reproduce** on a valid fixture result:
  ```elixir
  cs = Attempt.changeset(%Attempt{}, %{
    round_result_id: result.id, attempt_number: 2,
    status: :dnf, time_cs: nil, penalty_seconds: 0
  })
  cs.valid?       # true
  Repo.insert(cs) # raises Exqlite.Error: positive integer or NULL only for dns
  ```
- **Expected:** DNF may omit measured time; if present it must be a positive integer and ignored by scoring. It is not an absent attempt or DNS.
- **Actual:** both new triggers group `ok` and `dnf` as mandatory measured time. A legitimate pre-correction NULL-time DNF survives upgrade but even `UPDATE attempts SET updated_at=updated_at` then fails.
- **Evidence:** failed independent ExUnit case; resumed `edges-resume.log`; `upgrade-legacy.log`.
- **Correction:** preserve optional DNF time on INSERT/UPDATE and valid-data upgrades, retain rejection of fractional/negative measured values, add positive DNF-with/without-time tests, correct plan/report prose. This is not permission to postpone the existing persistence regression to scoring work.

### F3 — Medium, still open: parent updates bypass attempt-count integrity

- **IDs:** R6/R7/R25/R31. **File:** correction migration `61–78` guards only writes to `attempts`, not updates to the referenced round/result.
- **Reproduce** separately on two valid Ao5 fixture chains containing attempt 5:
  ```sql
  UPDATE rounds SET format='best_of_three',attempt_count=3 WHERE id=<ao5 round>;
  -- or, on the other chain with a same-discipline Bo3 round:
  UPDATE round_results SET round_id=<bo3 round> WHERE id=<ao5 result>;
  ```
- **Expected:** neither operation may leave a stored attempt number beyond its referenced round's count.
- **Actual:** both UPDATEs succeed (`num_rows=1`); joining attempts→results→rounds returns two invalid `[attempt_number=5,attempt_count=3]` records. Composite graph FKs remain satisfied and `foreign_key_check` is empty.
- **Evidence:** two failing independent ExUnit cases; current `edges-resume.log`.
- **Correction:** cover changes to all referenced values that can invalidate the invariant (or prohibit those mutations at the DB boundary); add parent-update regressions, not only attempt reassignment tests.

### F6 — Medium, still open: DB and application email normalization disagree

- **IDs:** R5/R7/R25/R31. **Files:** correction migration `27,142–147`; `accounts/user.ex:51–61`; `accounts.ex:154`.
- **Reproduce:** register `é-check@example.test`, then raw-insert another otherwise-valid user with `String.upcase(user.email)`. Separately register an ASCII email and raw-insert `"\u00a0" <> user.email <> "\u00a0"`.
- **Expected:** no second identity equal under the application's supported `String.trim |> String.downcase` normalization.
- **Actual:** both inserts succeed, and normalizing each bypass value in Elixir produces the already-existing email. SQLite `lower()` is ASCII-only and the explicit trim list omits Unicode whitespace.
- **Evidence:** two failing independent ExUnit cases; resumed `edges-resume.log` prints `{1,true}` for both variants. Original ASCII replay passes.
- **Impact:** DB-boundary defect, not a claim of an ordinary public-registration bypass. Current public registration accepts Unicode addresses, so no consistent restricted-input policy closes the gap. Builder's disclosed limitation (`builder-T2C-1:49`) is not authorization to cut normalized uniqueness.
- **Correction:** enforce one consistent supported normalization/storage policy at both boundaries and test raw inserts/updates. Do not claim F6 closed while retaining currently accepted values that the DB cannot protect.

### F10 — Medium: upgrade silently leaves legacy rows violating corrected invariants

- **IDs:** R7/R25/R30/R31. **Files:** correction migration `29–148` (no preflight); builder report `26`; T2C safe-upgrade requirement `24`.
- **Reproduce:** create an isolated DB migrated only through `20261130120000`; insert the old F3 examples (negative DNF, fractional `ok` time, attempt 6), NULL-expiry token and whitespace rejection/correction reasons; then migrate through `20261130140000`.
- **Expected:** preserve data but report incompatible existing rows/IDs as a migration blocker or explicit diagnostic requiring a safe resolution; do not silently declare the database corrected.
- **Actual:** migration succeeds and records the new version. Negative/fractional/out-of-range attempts, NULL expiry and blank reasons remain stored with no warning/blocker. Prospective triggers do not validate old rows. Auth correctly rejects the NULL-expiry token, but that does not validate the rest of the migrated data.
- **Evidence:** `upgrade-legacy.log` shows migration version, all offending persisted rows, failed update of valid legacy DNF and empty FK check. A separate clean-data upgrade preserves complete snapshots correctly (`upgrade-valid.log`).
- **Correction:** add non-destructive preflight/diagnostics and upgrade tests using populated legacy data. Do not delete/modify existing audit/competition data automatically. Amend the false claim that these trigger additions would report invalid old rows.

### F11 — Low: reason-update regression passes without executing the UPDATE

- **IDs:** R25/R31. **File:** `test/cubemeet/schema_integrity_test.exs:536–545,580–587`.
- **Reproduce:** follow that block after the earlier registration already exists. Its first pending-registration INSERT duplicates `(competition_id,user_id)` and raises before the UPDATE.
- **Expected:** reach and specifically verify blank-reason UPDATE rejection.
- **Actual:** the helper accepts the unrelated UNIQUE failure because the Exqlite exception includes the SQL text containing `rejection_reason`, which matches the broad `"reason"` substring. UPDATE is never reached.
- **Evidence:** `edges-resume.log` records `{update_reached=false,unique_error=true,substring_matches=true}`. The actual UPDATE was tested separately and does reject blank reason, so this is a test-integrity defect, not an observed service defect.
- **Correction:** remove the accidental duplicate operation and assert the intended constraint/message independently of echoed SQL.

### F12 — Low: correction report/schema counts are factually wrong

- **IDs:** R30/R31. **Files:** `builder-T2C-1.md:29–30,38,42`; plan `206`.
- **Expected:** evidence matches actual schema and tests.
- **Actual:** report claims 12 added/14 total triggers; migration adds **14**, actual total **16** (2 original +14). It also attributes 8 tests each to password/date files, which contain 7 each. The **72 total / 0 failures** claim is independently correct. Plan calls all 12 application tables “domain” tables: there are 11 original domain tables plus `user_tokens`, then `schema_migrations` makes 13.
- **Evidence:** actual named triggers/counts in `independent.log`, `upgrade-valid.log`, `schema-final.log`; reviewed migration and test definitions.
- **Correction:** append precise report corrections and keep the plan factual; original F8's corrected composite-key prose should remain intact.

## Actual checks, commands and artifact paths

**Artifact root:** `/tmp/opencode/verifier-foundation-2/`. All Mix invocations used `nix develop path:. -c` from the project root. All acceptance DB writes used separate files beneath this root; development/test DBs were not reset, migrated or otherwise written by this verifier.

### Current resumed checks

1. `nix develop path:. -c sh -eu -c 'mix format --check-formatted; echo FORMAT_OK; mix compile --force --warnings-as-errors; echo STRICT_COMPILE_OK'` → exit 0, 23 application files, no warnings. `build-resume-final.log`.
2. Full suite, independently isolated:
   ```sh
   nix develop path:. -c env MIX_ENV=test mix run --no-start -e '
     cfg = Application.fetch_env!(:cubemeet, CubeMeet.Repo)
     Application.put_env(:cubemeet, CubeMeet.Repo,
       Keyword.put(cfg, :database, "/tmp/opencode/verifier-foundation-2/suite-resume.db"))
     Mix.Task.run("test", ["--seed", "20261201"])
   '
   ```
   → **72 tests, 0 failures**, exit 0; `tests-resume.log`. No persistent test files changed.
3. Resumed current reproductions use `mix run --no-start --no-compile -e` with the same process-local database override, `ecto.create`, `ecto.migrate`, `Application.ensure_all_started(:cubemeet)` and `Code.require_file("test/support/fixtures.ex")`. Actual operations are reproduced in F3/F6/F9/F11 above. `edges-resume.db`, `edges-resume.log` confirm all five previously observed independent failures plus F11; command exit 0 means the diagnostic wrapper completed, **not** that expected behavior passed.
4. Legacy upgrade: same isolated runner, `Mix.Task.run("ecto.migrate", ["--to","20261130120000"])`, insert acceptance legacy data, then `Ecto.Migrator.with_repo(Repo, fn repo -> Ecto.Migrator.run(repo,"priv/repo/migrations",:up,all: true) end)`. `upgrade-legacy.db/log`; migration succeeds while retaining F10's invalid records. No triggers were dropped to produce this result.
5. Genuine contention: `contention-resume.db/log`; normal pool size 5, no Sandbox. Holder calls `Repo.immediate_transaction`, signals before any write and waits for explicit release; a separate read succeeds; another Task/connection attempts IMMEDIATE and receives explicit `Exqlite.Error "database is locked\nBEGIN IMMEDIATE TRANSACTION"` after measured **5,018 ms**; its callback does not execute. Holder commits. Forced rollback leaves no inserted row. Config and actual WAL/FK pragmas logged.
6. Supervision/cache/PubSub/restarts: `restarts-resume.log`; actual one_for_one children also logged in contention check. Public Cachex put/get and independent temporary PubSub subscriber work; cache and full app restarts preserve the holder row. Exit 0.
7. `nix develop path:. -c sqlite3 .../suite-resume.db "PRAGMA integrity_check; PRAGMA foreign_key_check; SELECT type,count(*) FROM sqlite_schema GROUP BY type ORDER BY type; SELECT name FROM sqlite_schema WHERE type='index' ORDER BY name; SELECT version FROM schema_migrations ORDER BY version;"` → `ok`, no FK rows, **13 tables /19 indexes /16 triggers**, both migration versions. `schema-final.log`. Physical integrity/FK checks do not prove domain invariants.

### Completed pre-interruption evidence retained, read and reconciled on resume

- `build.log`: format, forced strict compile, installed locked dependency checks all pass; native Elixir/Mix 1.18.6, OTP28/erts16.4.0.8. `tests.log`: separate `suite.db`, seed20261130 → 72/0.
- `independent.log`: fresh `ecto.setup` via process-local override/reenabled run alias, **13 tables /5 seed disciplines**, repeated seeds remain 5, real Endpoint at loopback4418 and `curl --fail-with-body --silent --show-error -i http://127.0.0.1:4418/api/health` → HTTP200/application-json/`{"status":"ok"}`. Independent in-memory ExUnit module then runs **12 tests /5 failures**, exit2: NULL DNF, two Unicode duplicate variants, two parent-count bypasses. Other old-finding replays pass. Current resumed probes independently reconfirm the five failures.
- `upgrade-valid.log`: populated database created using **only initial migration**, full valid chain/audit/user/token/seeds; applying correction returns `[20261130140000]`. Complete ordered row snapshots of all 12 domain/token tables compare identical. REPLACE and removal of valid expiry rejected, original audit/map/token preserved. Correction rollback leaves 2 triggers, remigrate restores16, snapshots remain identical; FK check empty. Same-VM migration module reloads emit redefinition warnings, separate strict compilation is clean.
- `nix.log`: `nix flake check --no-build --all-systems path:.`, four explicit `nix eval --raw path:.#devShells.{aarch64,x86_64}-linux.{default,tools}.drvPath`, and both default `nativeBuildInputs` JSON evaluations. All derivations evaluate; intended nine packages only, no default Node/PostgreSQL/Docker. One ignored Nix evaluation-cache busy diagnostic is unrelated to application SQLite. Native `uname -m`/Nix currentSystem identify ARM; **no x86 execution** inferred.
- Attempt1's locked adapter API and production-secret guard evidence remains applicable to unchanged configuration/dependency sources (`verifier-foundation-1.md:160–164`). No newly claimed production deployment or timing guarantees.

### Harness/environment limitations disclosed

- The earlier service usage-limit interruption produced no verdict/report; only the completed, actually retained artifacts above are used. Tools worked after explicit resume.
- First resumed strict compile overlapped another dev Mix invocation and failed while both used the same `_build` protocol-consolidation output (`build-resume.log`). This was a verifier harness race, not a proven source failure. Reran sequentially: `build-resume-final.log` passes.
- Initial contention wrapper later ended with a linked-process `shutdown` during restart testing, after recording the contention/rollback evidence. It is not counted as a whole-run pass. Separate restart harness with an isolated subscriber and trap-exit in the verifier process passes all restart assertions (`restarts-resume.log`); application source was not changed.
- No browser/Playwright/Webtools/LiveView: unavailable browser catalog and intentionally inapplicable backend-only scope. Actual HTTP health was checked. No browser success inferred.
- No x86 runtime/build, production release packaging, fresh external dependency download, full API/demo, business race proof or finished cache-aside/observer checks. These remain later milestones. Current Sandbox tests do not prove approval/attempt/publication concurrency.

## Preservation and remaining risks

- HEAD remains `580a728059b91e86b66c7683fb6d1c4797963669`. Staged diff SHA-256 remains `5585549049a776421bae2a0855ce4c06ea40dc6fe906feb672ea6a4c3757228c`; no staging/commit.
- `protected-before.sha` verifies upgraded dev DB `10bb37bd79005b46e36df31323fda0249d5e285cbc7e4f2d573e6a0c6bfe71d4`, existing test DB `1d010594d6ae9832ce89c002b6a0f3bbf28f31a44a36d48cba3efcac2a972200`, AGENTS/README/flake.lock/owned flake rewrite/opencode and prior verifier report unchanged. This deliberately compares the **post-builder-upgrade** dev baseline, not the old pre-correction DB hash.
- All files in `source-resume.sha` remain unchanged. `git diff --check` and protected-file `git diff --exit-code` pass; before/after status snapshots compare identical before report creation. Parent user deletions remain absent.
- Only this assigned report and ignored temporary acceptance logs/databases were written. No source/test/config/plan/workflow/previous-report repair, no delegation. Arbitrary historical untracked-file bytes cannot be reconstructed from Git.
- Future services must map/retry raw SQLite busy errors appropriately, use atomic versions and post-commit cache/events, enforce business permissions, and complete JSON error mapping (including documented dev debugger behavior). None of that is passed by current foundation capability tests.
- Keep F3/F6/F9–F12 visible until builder correction and independent recheck. Do not turn disclosed limitations or a passing 72-test suite into acceptance of narrower original requirements.
