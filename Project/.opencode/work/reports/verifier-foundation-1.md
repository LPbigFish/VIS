# V2 independent foundation verification — attempt 1

## Verdict: FAIL (phases 1–3 only)

The current foundation builds and its existing **40 tests pass**, but independent checks found unsafe password handling, an append-only audit bypass, incomplete database validation, nonexpiring bearer-token acceptance, and a rejected valid date boundary. **F1–F8 below remain open.** Nothing was repaired.

This is not a full-assignment verdict. Unimplemented T3–T7 services, business authorization, scoring, observer/cache read models, full API, demonstration data/script and final documentation are not automatically foundation defects. Their original requirements remain pending, not passed.

## Scope and independent inspection

- Read all **1,943 lines** of the original assignment, AGENTS, progress, V2/T2 handoffs, builder-T2-1, the complete maintained plan, and V1's second report.
- Read the complete application/configuration/migration/seed/test sources, Mix files/lock, formatter/ignore files and current flake/lock. Inspected the full tracked diff and staged index; new application files are untracked, so reviewing only `git diff` would have missed them.
- Re-read original `HEAD:cv1.md` without restoring it. Visually inspected the two ER diagrams and UML model from retained VIS5 extracts; independently compared SHA-256 against `unzip -p ../VIS5.pptx ppt/media/image{12,11,17}.png`. All matched. The eleven domain entities and relationships are retained; extra bridge keys enforce the cross-graph relationships.
- Loaded `elixir` and `ponytail`. No delegation, source/test/config/workflow edits, staging, database repair or development-data deletion.
- No additional original requirement missing from the orchestrator's acceptance table was identified. R5/R7 must retain their original security/integrity meaning rather than being reduced to the existing tests. Later milestones must still implement all original sections 7–25.

## Requirement matrix

Statuses apply **only to the assigned foundation portion**, not the entire requirement.

| ID | Expected at this milestone | Observed result | Evidence | Status |
|---|---|---|---|---|
| R2 | Runnable single OTP Phoenix app, separated Accounts/domain/Repo/web foundations, documented important interfaces; no empty service placeholders. | Application starts; health controller is stateless/thin, Accounts owns authentication queries, schemas represent domain data, effective-time function is pure. Other contexts/services explicitly deferred. | `application.ex:18–29`, `accounts.ex`, `results/attempt.ex:55–60`, `router.ex:8–12`; startup2/build logs. | PASS, foundation only |
| R3 | Required locked compatible backend stack, standard crypto/server/ORM/cache, no UI or forbidden infrastructure. | Phoenix 1.8.17, Ecto 3.14.3/SQL 3.14.0, SQLite adapter 0.26.0/exqlite 0.43.0, Cachex 4.1.1, PubSub 2.4.1, Jason 1.4.5, bcrypt 3.3.2 compile/run. No application HTML/HEEx/CSS/JS, direct ETS, PostgreSQL adapter or forbidden service. | `mix.exs:40–55`, `mix.lock`, full source inspection, `build-final.log`. | PASS |
| R4 | Minimal single-input two-target shell, compatible BEAM, SQLite/build dependencies, no default Node/Postgres/Docker/store literals; preserve optional tools and aliases. | Both default/tools derivations evaluate on both targets. Native ARM executes Elixir/OTP/SQLite. Both default nativeBuildInputs contain only nine intended packages. Staged lock unchanged; commit deferred to T7. setup/test aliases work with isolated configuration. | `flake.nix:4–22,63–139`, `mix.exs:61–69`, `nix.log`, `nix-final.log`, `tests.log`, `startup2.log`. | PASS, x86 evaluation only |
| R5 | Normalized unique users, safe password hashing, untrusted privilege isolation, random hash-only tokens with expiry/revocation and verified identity. | Normal public registration/privilege isolation/token generation/revocation/plug work. NUL and multibyte passwords are silently truncated by bcrypt; NULL expiry authenticates; DB normalization can be bypassed. | F1/F4/F6; `auth-probes.log`, `schema-probes.log`, `independent-exunit.log`; Accounts/User/UserToken/plug sources. | **FAIL** |
| R6 | All specified domain fields, relationships, enums, nonexclusive capabilities and multiround-capable schemas; no duplicated participation status. | Eleven domain schemas plus token table contain specified fields; all enum lists match the original prompt. Round number supports multiple rounds. Participation has no mutable status. | All schemas; migration `22–282`; `sql-schema.log`, `sql-check.log`, existing constraint tests. | PASS, shape/relationships only |
| R7 | Required DB FK/NOT NULL/UNIQUE/CHECK/indexes, cross-graph protection, valid attempt values/reasons and append-only audit. | All seven required index access paths exist (several supplied by leading columns of UNIQUE indexes). Composite FKs reject mismatched inserts and updates, ordinary audit updates/deletes fail. REPLACE bypasses audit triggers; fractional/negative/out-of-format attempt values and whitespace reasons persist; normalized email uniqueness is not DB-enforced. | F2/F3/F6/F7; migration `22–33,219–265`; `schema-probes.log`, `sql-check.log`, `enum-boundaries.log`, `tests.log`. | **FAIL** |
| R18 | Actual Repo and domain-model foundation, no generic CRUD wrapper/empty pattern modules. | Real SQLite Repo/helper and pure effective-time behavior exist; standard Ecto used directly. Strategies, observer, query modules and cache-aside are genuinely later work, not claimed implemented. Existing date validation has F5. | `repo.ex`, `attempt.ex:55–60`, application source; plan phases 6–8. | PASS, currently applicable pattern foundation |
| R21 | one_for_one, real Repo/PubSub/Cachex before later dependants/Endpoint; persistent data survives restarts. | Runtime supervisor is one_for_one; Repo, migrator, PubSub, Cachex and Endpoint are running in configured order. PubSub delivery and Cachex public API work. A database row survives cache and application restart. Observer appropriately deferred to T5. | `application.ex:18–29`; `schema-probes.log`, `contention.log`. | PASS |
| R22 | Actual WAL/FK/timeout/IMMEDIATE capability and explicit contention; usable transaction/rollback foundation, not fake sandbox concurrency proof. | Two independent normal pool connections: holder obtains IMMEDIATE lock before any write, concurrent read succeeds, contender fails explicitly at BEGIN after **5,019 ms**, callback never enters, only holder commits. Forced rollback removes inserted work. | `config.exs:20–24`, `repo.ex:20–24`; locked adapter sources; `contention.log`, `schema-probes.log`. | PASS, capability only |
| R25 | Meaningful current auth/domain/integrity checks, including relevant negative boundaries. | Existing suite 40/0, but independently added in-memory edge checks produce **8 tests / 4 failures**. The existing suite misses F1–F7; it does not establish foundation security/integrity completeness. | `tests.log`, `independent-exunit.log`, SQL probes; F1–F7. | **FAIL** |
| R30 | Maintained Czech plan accurately describes implemented foundation and pending work. | Phase statuses distinguish implemented from verified and retain later work, but index descriptions contain factual errors and an active-only uniqueness description contradicts both specification and code. | F8; plan `111,206`; builder report `18`. | **FAIL**, small documentation correction |
| R31 | Independently run relevant format/build/tests/fresh DB/seed/startup/evaluation checks and report honestly. | Format/forced strict compile, existing tests, fresh setup/rollback/remigration/seeds/HTTP startup and both shell evaluations pass. Independent required edge behavior fails. No full demo or x86 execution claimed. | Commands/artifacts below. | **FAIL** for current functional checks; infrastructure checks pass |
| Preservation | Preserve unrelated staged additions, owned unstaged flake rewrite, user deletions and development data. | Same HEAD/index hashes and protected files; both user-deleted files remain absent. Development/test DB hashes unchanged. No working-tree status change before writing this report. | Preservation checks below. | PASS within observable baseline |

## Findings (open, ordered by severity)

### F1 — High: bcrypt silently accepts weakened/truncated passwords

- **IDs:** R5, R25. **Files:** `lib/cubemeet/accounts/user.ex:64–73`; `lib/cubemeet/accounts.ex:49–54`; locked bcrypt warning `deps/bcrypt_elixir/lib/bcrypt.ex:27–35`.
- **Reproduce through current public context:**
  ```elixir
  Accounts.register_user(%{name: "NUL", email: "fresh-nul@example.test",
                          password: <<0>> <> "abcdefgh"})
  Accounts.authenticate_user("fresh-nul@example.test", "")
  # both return {:ok, user}

  p = String.duplicate("é", 36) <> "A" # 37 graphemes, 73 bytes
  Accounts.register_user(%{name: "UTF8", email: "fresh-utf8@example.test", password: p})
  Accounts.authenticate_user("fresh-utf8@example.test", String.duplicate("é", 36) <> "B")
  # both return {:ok, user}; changed suffix is ignored
  ```
- **Expected:** reject unsupported NUL/over-byte-limit secrets at registration with a changeset, and fail closed for unsupported login inputs. Validate the library's actual byte boundary, not only grapheme length.
- **Actual:** NUL terminates the effective bcrypt password; a leading NUL creates an account accessible using an empty password despite the nominal eight-character minimum. The 72-grapheme limit also admits multibyte inputs beyond bcrypt's 72-byte limit.
- **Evidence:** `auth-probes.log` (`NUL_password: :ok`, multibyte `{73,37,:ok}`), `schema-probes.log` (`leading_NUL_register_then_empty_password_login: :ok`), two failing independent ExUnit cases. Ordinary ASCII 7/8/72/73 checks correctly return error/ok/ok/error.
- **Builder correction:** enforce bcrypt-compatible password boundaries without inventing cryptography; add registration and login regression tests for leading/interior NUL and multibyte byte overflow.

### F2 — High: append-only audit can be overwritten using REPLACE

- **IDs:** R7, R25. **Files:** migration `240–265`; `config/config.exs:20–24`; `results/attempt_change.ex:5–7`.
- **Reproduce:** insert a valid audit row, then on a normal Repo connection:
  ```sql
  INSERT OR REPLACE INTO attempt_changes
    (id,attempt_id,user_id,changed_at,change_type,new_values)
  VALUES (<existing audit id>,<same attempt>,<same user>,
          '2026-11-30 00:00:00','created','{"time_cs":9999}');
  ```
- **Expected:** replacement of existing audit history is rejected and original values survive.
- **Actual:** operation succeeds and overwrites the original `new_values`. Runtime `PRAGMA recursive_triggers` is `0`, so REPLACE's implicit delete does not fire the delete trigger. Ordinary UPDATE and DELETE do fail as intended.
- **Evidence:** `schema-probes.log`: `audit_replace: %{"time_cs" => 9999}`, alongside rejected UPDATE/DELETE and recursive-triggers value.
- **Impact/correction:** this is a **DB-boundary** integrity failure, not a demonstrated exposed HTTP exploit. Ensure append-only protection also covers replacement on every application connection; test REPLACE as well as UPDATE/DELETE.

### F3 — Medium: attempt persistence permits invalid numeric values and out-of-format numbers

- **IDs:** R6/R7, R25. **Files:** migration `219–230`; `results/attempt.ex:32–39`; original specification §7.5/§7.9, plan `112`.
- **Reproduce on a valid fixture chain:**
  - Insert attempt 2 with raw SQL `time_cs=684.5,status='ok',penalty_seconds=0`. Stored query returns `[[684.5,"real"]]` for `time_cs,typeof(time_cs)`.
  - `Fixtures.attempt(result, 3, status: :dnf, time_cs: -1)` succeeds.
  - `Fixtures.attempt(ao5_result, 6)` succeeds; the existing changeset also has only a lower-bound check.
- **Expected:** persisted times are positive integer centiseconds or permitted absence, not floating-point/negative values; attempt numbers fit the parent round's format/count.
- **Actual:** SQLite INTEGER affinity is not type enforcement, positive-time CHECK applies only to `ok`, and no upper format limit is enforced.
- **Evidence:** all three successful invalid inserts in `schema-probes.log`; SQL schema snapshot.
- **Builder correction:** close these database boundaries and add real insert/update tests. Keep format-specific service validation for friendly errors; it cannot substitute for the required last-line DB integrity.

### F4 — Medium: NULL-expiry bearer tokens authenticate indefinitely

- **IDs:** R5, R7, R25. **Files:** migration `36–43`; `lib/cubemeet/accounts.ex:80–83`.
- **Reproduce:** generate a valid token, set its stored `expires_at=NULL`, then call `Accounts.authenticate_token(raw)`.
- **Expected:** every bearer token expires; missing expiry is rejected or impossible to persist.
- **Actual:** nullable schema plus `is_nil(t.expires_at) or ...` explicitly accepts a nonexpiring token.
- **Evidence:** `auth-probes.log` (`NULL_token_expiry: :ok`), failing independent ExUnit case. Generated tokens normally have the correct 14-day expiry and exact-expiry rejection works.
- **Impact/correction:** no normal issuance path currently creates NULL expiry; nevertheless the authentication trust boundary must fail closed rather than blessing malformed persisted token records. Enforce expiry and test NULL/past/exact/future cases.

### F5 — Medium: valid registration deadline equal to competition start is rejected

- **IDs:** R6/R7, R25; upcoming R8. **File:** `lib/cubemeet/competitions/competition.ex:56–75`.
- **Reproduce:** `Competition.draft_changeset/2` with valid name/location/capacity, `starts_at=~U[2027-01-01 12:00:00Z]`, later `ends_at`, and `registration_deadline` equal to `starts_at`.
- **Expected:** valid: original §7.2 prohibits a deadline **after** start, not equality; migration correctly permits `<=`.
- **Actual:** shared strict `<` helper rejects equality with `starts_at: "registration_deadline must not be after starts_at"`.
- **Evidence:** `auth-probes.log` and failing independent ExUnit case. This is existing authored validation, not a demand to implement future competition services now.
- **Builder correction:** distinguish strict start/end ordering from inclusive deadline/start ordering; test equal/before/after boundaries.

### F6 — Medium: normalized-email uniqueness is not protected at the DB boundary

- **IDs:** R5/R7, R25. **Files:** migration `22–33`; `accounts/user.ex:51–60`.
- **Reproduce:** create a user through Accounts, then insert another `users` row with `" " <> String.upcase(user.email) <> " "` and otherwise valid required fields.
- **Expected:** normalized-email uniqueness cannot be violated by another persistence path.
- **Actual:** one row inserted; the plain binary UNIQUE index regards the normalized and padded/uppercase emails as different identities.
- **Evidence:** `auth-probes.log` (`normalized_unique_email_at_DB: 1`).
- **Impact/correction:** public registration currently normalizes correctly, so this is not a public-registration duplicate bypass. Enforce canonical email storage or normalized uniqueness at the database boundary and test raw bypass attempts.

### F7 — Medium: whitespace-only rejection/correction reasons satisfy DB constraints

- **IDs:** R7, R25. **Files:** migration `151,249`.
- **Reproduce:** insert a rejected registration with `rejection_reason: "   "`; insert corrected AttemptChange with `reason: "   "` and valid before/after maps.
- **Expected:** meaningful nonblank reasons, especially explicit §10 UC09's nonempty correction reason; missing reason must not pass the integrity boundary.
- **Actual:** both persist because CHECK tests only `<> ''`.
- **Evidence:** `schema-probes.log` (`whitespace_rejection_reason_at_DB` and `whitespace_correction_reason_at_DB`).
- **Builder correction:** consistently reject blank/whitespace reasons in DB and eventual service changesets; retain the existing NULL/empty rejection tests.

### F8 — Low: maintained schema descriptions contradict actual constraints

- **IDs:** R30 (also R1's ongoing accuracy). **Files:** `docs/IMPLEMENTATION_PLAN.md:111,206`; `.opencode/work/reports/builder-T2-1.md:18`.
- **Reproduce:** compare these descriptions with migration indexes `103–106,135–138,189–192`.
- **Expected:** precise descriptions of composite parent pairs and unconditional recorder uniqueness.
- **Actual:** plan line 111 describes active recorder assignments, while the specification and actual index cover **all** assignments. Plan line 206 and builder report line 18 claim `(id,competition_discipline_id)` exists on `competition_disciplines`; that table has no `competition_discipline_id` column. Its actual pair is `(id,competition_id)`; the `(id,competition_discipline_id)` pair exists on rounds/participations.
- **Correction:** update the living plan and append a factual report amendment; do not change the correct cross-graph schema to match the prose.

## Commands, actual results and artifacts

All Mix commands ran from the project root through **`nix develop path:. -c`**. All acceptance database writes were under **`/tmp/opencode/verifier-foundation-1/`**. No PostgreSQL was started.

### Reproducible isolated runner pattern

Configuration currently hardcodes dev/test DB paths, so I overrode **only the running verifier process**, before starting the application/tasks:

```sh
nix develop path:. -c mix run --no-start -e '
  cfg = Application.fetch_env!(:cubemeet, CubeMeet.Repo)
  Application.put_env(:cubemeet, CubeMeet.Repo,
    Keyword.put(cfg, :database, "/tmp/opencode/verifier-foundation-1/<fresh-name>.db"))
  # Run inspection/acceptance operations below; do not edit config files.
'
```

- Format/strict forced compilation: `nix develop path:. -c sh -eu -c 'mix format --check-formatted; echo FORMAT_OK; mix compile --force --warnings-as-errors; echo STRICT_COMPILE_OK; mix deps'` → exit 0, 23 files compiled, no application warnings, every locked dependency `ok`. Artifact: `build-final.log`.
- Complete existing suite:
  ```sh
  nix develop path:. -c env MIX_ENV=test mix run --no-start -e '
    cfg = Application.fetch_env!(:cubemeet, CubeMeet.Repo)
    Application.put_env(:cubemeet, CubeMeet.Repo,
      Keyword.put(cfg, :database, "/tmp/opencode/verifier-foundation-1/suite.db"))
    Mix.Task.run("test", ["--seed", "20261130"])
  '
  ```
  → **40 tests, 0 failures**, exit 0; `tests.log`. This exercises the real test alias on a separate SQLite file.
- Independent in-memory ExUnit module via `mix run --no-start -e`: **8 tests, 4 failures**, exit 2; `independent-exunit.log`. Failures: F1 NUL, F1 multibyte overflow, F4 NULL expiry, F5 equality. Passing: exact effective time/DNF/DNS, untrusted string-key privilege/id isolation, malformed auth inputs, exact-expiry rejection. No repository tests changed.
- Additional context/SQL acceptance probes: `auth-probes.log`, `schema-probes.log`, `enum-boundaries.log`. Fresh files `auth.db`/`schema.db`; explicit `ecto.create`, `ecto.migrate`, `Application.ensure_all_started(:cubemeet)` and acceptance fixture inserts. All twelve attempted invalid enum/boolean/required-field/capacity/version/format/penalty updates in `enum-boundaries.log` returned errors. Cross-competition/different-discipline updates and the additional binding/participation/result duplicates were independently rejected.
- Actual SQLite contention: `contention.log`, `contention.db`. `Repo.immediate_transaction/2` holder sends a message **before any write** and waits for explicit release. Contender is a separate Task/normal pool connection, not a sandbox borrower. Actual config: WAL/on/5000 ms/immediate/pool_size 5. Contender gets `Exqlite.Error "database is locked\nBEGIN IMMEDIATE TRANSACTION"` after measured 5,019 ms; callback never starts. A simultaneous separate read works. Holder then commits; only its row exists. Cache and full app restarts preserve that row. Forced rollback separately verified absent inserted work.
- Locked adapter inspection: `deps/ecto_sqlite3/lib/ecto/adapters/sqlite3.ex:16,45,211–240`; `deps/exqlite/lib/exqlite/connection.ex:301–312,540–543,610–621`. Confirms real `mode: :immediate`, global default and NIF timeout APIs. Did not use `PRAGMA busy_timeout` as evidence for NIF configuration.
- Fresh setup/rollback/remigration/seed/HTTP: `startup2.log`, `startup2.db`. Process-local DB override; `Mix.Task.run("ecto.create")`, `Mix.Task.run("ecto.migrate")`, `Mix.Task.run("ecto.rollback", ["--all"])` leaves only `schema_migrations`; stop temporary Repo, reenable migration/run tasks, `Mix.Task.run("ecto.setup")` remigrates and seeds. Assertions: 13 tables, 5 catalog disciplines, repeated seed still 5. Start configured real Endpoint on loopback port 4417; actual `curl --fail-with-body --silent --show-error -i http://127.0.0.1:4417/api/health` → HTTP 200, application/json, `{"status":"ok"}`. Application stopped afterward; command exits 0. Same-VM repeated migration-module loading emitted redefinition warnings; strict application compilation was separately warning-free.
- Schema: `nix develop path:. -c sqlite3 /tmp/opencode/verifier-foundation-1/schema.db ".schema"` → complete schema in `sql-schema.log`; corrected index/integrity query in `sql-check.log` → `integrity_check=ok`, 13 tables, all 18 indexes, empty `foreign_key_check`. Note this does not mean the deliberately inserted invalid domain values are valid.
- Production config guards (without starting prod app): process-local deletion of env vars, `Config.Reader.read!("config/runtime.exs", env: :prod)` → explicit missing DATABASE_PATH error, then missing SECRET_KEY_BASE error after setting only a safe temporary path; `prod-config.log`.
- Nix:
  ```sh
  nix eval --raw path:.#devShells.aarch64-linux.default.drvPath
  nix eval --raw path:.#devShells.aarch64-linux.tools.drvPath
  nix eval --raw path:.#devShells.x86_64-linux.default.drvPath
  nix eval --raw path:.#devShells.x86_64-linux.tools.drvPath
  nix flake check --no-build --all-systems path:.
  nix eval --json path:.#devShells.aarch64-linux.default.nativeBuildInputs \
    --apply 'xs: map (x: x.name) xs'
  # same nativeBuildInputs inspection for x86_64-linux
  ```
  All evaluate, all-systems check passes. `nix.log`, `nix-final.log`. Both default lists: erlang-28.5.0.9, elixir-1.18.6, sqlite-3.54.0, git, curl, jq, gcc-wrapper, gnumake, pkg-config-wrapper; no forbidden default packages. Initial concurrent eval-cache busy diagnostics were Nix-cache warnings, not application database errors; subsequent all-systems evaluation passed.
- Native versions: `uname -m=aarch64`, Nix `builtins.currentSystem=aarch64-linux`; Elixir/Mix 1.18.6, OTP 28/erts 16.4.0.8, SQLite CLI 3.54.0. Initial `build.log`; native execution is ARM only.

**Artifact root for every relative log above:** `/tmp/opencode/verifier-foundation-1/`.

### Harness failures (not hidden or counted as passing checks)

- Temporary-script `patch` creation was permission-denied; no script file was created. Probes were subsequently executed in memory, not by writing application/test source.
- First probe wrapper called the setup alias from an already-running `mix run --no-start` task without reenabling the run task/starting the app; Repo lookups failed. `probes.log` is not a passing runtime check.
- A compressed second inline probe had a sigil-spacing syntax error (`probes2.log`); corrected readable auth/schema commands ran successfully afterward.
- First SQL index-list query misquoted the SQL string literal; schema/integrity output was produced but the command exited 1. Corrected query passed in `sql-check.log`.
- First HTTP/setup wrapper obtained HTTP 200 but ended with a mistaken verifier-only match expression (`startup.log`, exit 1). Entire corrected fresh setup/rollback/remigration/HTTP check was rerun successfully in `startup2.log`, exit 0.

## Preservation

- HEAD remains `580a728059b91e86b66c7683fb6d1c4797963669`.
- `git diff --cached --binary | sha256sum` before/after: **`5585549049a776421bae2a0855ce4c06ea40dc6fe906feb672ea6a4c3757228c`**.
- Staged blob IDs match V1's retained baseline: AGENTS `1477d78d…`, README `312796c2…`, lock `ee98518e…`, flake `fd5f7f4e…`, opencode `d163ced2…`. No staging/commit performed; the owned flake rewrite remains unstaged over the original addition.
- `git diff --exit-code -- AGENTS.md README.md flake.lock opencode.json` and `git diff --check` return 0. Parent `cv1.md` and diagram remain absent.
- `status-before.txt` and `status-after.txt` compare identically before report creation. Protected working-file SHA-256 hashes unchanged.
- Development DB SHA-256 remains `c6c36505cd9fcd040394678d07a2f1adb8f2fe6c9594bf90646a7df7f5947f83`; existing test DB remains `2c43485d7c3b7f2a90d991df387968faae67c5ed5424bf2e91a06e713096291f`.
- Only this assigned report and temporary acceptance logs/databases were written. Historical byte preservation of arbitrary untracked files cannot be reconstructed from Git; no stronger claim is made.

## Limits and regression risks

- **No browser/Playwright/Webtools/LiveView checks:** intentionally inapplicable backend-only scope, not a missing passing UI check. Actual HTTP startup was tested with curl. No Tidewave dependency or MCP repair was introduced.
- **No x86 runtime/build:** only evaluation is proven on x86; native compilation/tests/startup ran on ARM. No fresh network dependency download or production release packaging/deployment was tested.
- **No business race proof:** the genuine two-connection test proves transaction capability/timeout behavior only. Last-place approval, duplicate attempt and publication-vs-correction races still require T3–T7 tests. Sandbox tests do not prove those invariants.
- Repo currently raises explicit raw Exqlite busy errors. Future contexts must convert/retry whole safe transactions as specified and never expose SQL/stack traces. No business conflict mapping is passed here.
- T5 must still add bounded/TTL/versioned ResultsCache and real ResultsObserver; current running Cachex alone is not cache-aside/observer acceptance.
- T6 must still resolve documented dev debugger HTML/API error-envelope behavior, wire BearerAuth into actual protected routes, ensure safe logging/serialization, and check every business permission in services. Current plug tests do not prove future endpoint authorization.
- Catalog-only seeds and the preserved historical README are explicitly deferred, not claimed complete. Full demonstration data, final docs, demo script and requested lock commit remain pending.
- Keep pure entity transition behavior in later domain modules rather than interpreting the current schema moduledocs' “context” wording as permission to concentrate all business rules in facades.
- **Do not clear F1–F8 on builder assertions. Independently rerun affected edge/DB checks after correction, then the full current suite.**
