# Builder report — T2 (attempt 1): bootstrap, persistence model, accounts

- Assignment: `20261130-cubemeet-backend`; handoff `.opencode/work/tasks/T2.md`; baseline `main` @ `580a728` (unchanged).
- Requirements targeted: **R2–R7, R18 (Repo/Domain foundation), R21/R22 foundation, initial R25/R30/R31.**
- Result: **complete within T2 scope**; no blockers. Phases 1–3 implemented, formatted, strictly compiled, and tested. Nothing staged or committed; orchestrator workflow files untouched.

## What was implemented

### Phase 1 — Bootstrap (R2, R3, R4, R21 foundation)
- Phoenix 1.8.17 app generated with the real installer (`phx_new 1.8.17`, `--database sqlite3 --no-html --no-assets --no-gettext --no-mailer --no-dashboard --no-agents-md`) into `/tmp/opencode/t2`, then copied into the project root so the staged user tooling (`AGENTS.md`, `README.md`, `opencode.json`) and parent artifacts were never touched. Backend-only: no HTML/HEEx/CSS/JS/assets.
- `flake.nix` rewritten (owned): **minimal default devShell** (Erlang/OTP 28 + Elixir 1.18.6 from one `beamPackages` set, `sqlite`, `git`, `curl`, `jq`, `stdenv.cc`, `gnumake`, `pkg-config`; MIX/HEX homes under `.nix/`; no Node/PostgreSQL/Docker/Chromium, no store paths) plus optional **`devShells.tools`** preserving the previous OpenCode agent tooling (opencode, nodejs_24, chromium, postgresql `phoenix-db-start/stop`, ripgrep, fonts, browser env vars). One nixpkgs input; `flake.lock` revision unchanged. Documented as the planned deviation from the historical AGENTS/README shell description (README itself is not owned; textual doc update belongs to T7).
- Supervision tree (`lib/cubemeet/application.ex`): `CubeMeetWeb.Telemetry → CubeMeet.Repo → Ecto.Migrator → {Phoenix.PubSub, name: CubeMeet.PubSub} → {Cachex, name: :results_cache} → CubeMeetWeb.Endpoint`, `:one_for_one`, supervisor named `CubeMeet.Supervisor`. `ResultsObserver` deliberately absent until its real behavior exists in T5 (no empty placeholder). Generator's `DNSCluster` removed (unused).
- `CubeMeet.Repo` (SQLite) with `immediate_transaction/2` helper (R22, see below). Minimal public route `GET /api/health` for startup smoke checks; JSON error rendering via generated `ErrorJSON` (custom envelope mapping is T6).
- Mix aliases: `setup = deps.get + ecto.setup`, `ecto.setup = ecto.create + ecto.migrate + seeds`, `ecto.reset`, `test = ecto.create --quiet + ecto.migrate --quiet + test`. No prod secrets: prod `SECRET_KEY_BASE`/`DATABASE_PATH` required from env; dev/test use generated dev-only values.

### Phase 2 — Data model (R6, R7)
- Single migration `priv/repo/migrations/20261130120000_create_cubemeet_schema.exs` in explicit SQLite DDL (composite FKs and CHECKs must live in the table definition; SQLite-specific triggers are documented in the migration moduledoc, down-migration drops everything — verified by `mix ecto.rollback`).
- All 12 tables (11 domain entities + `user_tokens`) with every §7 field, `Ecto.Enum` status/format enums as CHECKs, and §8 indexes. Cross-graph integrity at the **DB boundary** via the planned composite-FK bridge pattern: UNIQUE `(id, competition_id)` on `competition_disciplines`/`registrations`, `(id, competition_discipline_id)` on `competition_disciplines`/`rounds`/`discipline_participations`; child tables carry the denormalized parent id with two composite FKs. Verified by **real insert tests**: the consistent chain inserts; round↔competition, participation↔competition, and round-result↔discipline mismatches all raise `Ecto.ConstraintError` (`foreign_key_constraint`).
- CHECKs: `capacity > 0`; `starts_at < ends_at`; `registration_deadline <= starts_at`; format↔attempt_count (`average_of_five`=5 / `best_of_three`=3); `penalty_seconds IN (0,2)`; `status='ok' ⇒ time_cs>0`; `status='dns' ⇒ time_cs NULL`; `rejected ⇒ rejection_reason`; `corrected ⇒ reason`; booleans 0/1. Uniqueness: user email, token hash, competition↔discipline, registration (competition,user), participation (registration,cd), round (cd,number), round result (round,participation), attempt (result,number), **recorder (round,user) across ALL rows including deactivated**. Audit: `attempt_changes` append-only via `RAISE(ABORT)` UPDATE/DELETE triggers; JSON `previous_values`/`new_values` as TEXT maps; no event sourcing.
- Ecto schemas for all 11 entities under `lib/cubemeet/{accounts,competitions,registrations,results}/`; changesets only where behavior already exists (`User`, `Attempt` incl. `effective_time/1`, `Competition.draft_changeset`) — no empty abstractions, no duplicate participation status column.
- Seeds: idempotent catalog of the 5 disciplines (`ON CONFLICT DO NOTHING`), production guard (`CUBEMET_SEED=1` required in prod); demo users/competitions explicitly deferred to T7 phase 9.

### Phase 3 — Accounts (R5)
- `CubeMeet.Accounts` (context facade): `register_user/1` — public, **cannot cast `can_organize`** (tested: `can_organize: true` input is ignored); `create_user/1` — the single trusted provisioning path that may set it (seeds, future admin tooling); `authenticate_user/2` — bcrypt verify, email normalization, `Bcrypt.no_user_verify()` on unknown email so timing/existence do not leak, uniform `:invalid_credentials`; `generate_login_token/1` — opaque 32-byte url-encoded token, **only its SHA-256 hash stored** with `expires_at` (14 days) and context `"bearer"`; `authenticate_token/1` — hash+context+expiry lookup returning the user or indistinguishable `:invalid_token`; `revoke_token/1` — idempotent logout; `get_user_by_email/1`, `get_user!/1`; `serialize_user/1` — public map (id/name/email/can_organize), never hash or token.
- `CubeMeet.Accounts.User` / `UserToken` schemas with bcrypt hashing in the changeset (min 8 / max 72 password), `redact: true` on secrets; `CubeMeetWeb.Plugs.BearerAuth` — identity solely from `Authorization: Bearer`, otherwise JSON 401 envelope `{"error":{"code":"unauthorized",…}}` + halt (a test caught and fixed a missing `{:error, :invalid_token}` clause here).
- Tests: registration/validation/normalization/duplicate-email, `can_organize` isolation, login success/failure, token generate/authenticate/expiry/revocation/tamper/hash-only-at-rest/safe-serialization, plug 200/401 paths.

### R22 — SQLite transactions, verified against the locked adapter and at runtime
- Locked deps verified from fetched sources, not docs: `ecto_sqlite3 0.26.0` / `exqlite 0.43.0` expose `:journal_mode` (WAL), `:foreign_keys :on`, `:busy_timeout`, per-transaction `mode: :immediate` **and** `:default_transaction_mode` (adapter moduledoc even recommends an `immediate_transaction` helper). Config (`config/config.exs`): `journal_mode: :wal`, `foreign_keys: :on`, `busy_timeout: 5000`, `default_transaction_mode: :immediate`.
- Runtime evidence: `PRAGMA journal_mode` → `wal`; `PRAGMA foreign_keys` → `1`; an FK-violating insert is rejected (`FOREIGN KEY constraint failed`). Contention probe (`mix run /tmp/opencode/t2/tx_probe.exs`, two independent pool connections): holder keeps `BEGIN IMMEDIATE` open 6 s → contender fails **explicitly** with `Exqlite.Error "database is locked / BEGIN IMMEDIATE TRANSACTION"` after the 5 s busy timeout; holder's row committed, contender's aborted work absent. Note: `PRAGMA busy_timeout` reads 0 because exqlite sets the timeout via its own NIF to protect its custom busy handler — expected adapter behavior, not a misconfiguration.
- Transaction pattern for T3–T7: business operations run inside `Repo.immediate_transaction` (BEGIN IMMEDIATE by default, so check-then-write serializes); SQLite busy surfaces as `Exqlite.Error` message containing `database is locked` — services may retry the whole idempotent transaction a bounded number of times or return an explicit error; no `SELECT FOR UPDATE`; atomic version bumps will be `UPDATE competitions SET data_version = data_version + 1`.

## Changed paths (all owned; nothing staged/committed)

- `flake.nix` (rewritten), `flake.lock` (**unchanged**, same nixpkgs rev), `.gitignore` (merged: added `/priv/repo/*.db`, `/priv/repo/*.db-*`; existing entries kept)
- `mix.exs`, `mix.lock` (new), `.formatter.exs` (new)
- `config/config.exs`, `config/dev.exs`, `config/test.exs`, `config/prod.exs`, `config/runtime.exs` (SQLite paths under git-ignored `.data/`, pragmas, no dev_routes)
- `lib/cubemeet.ex`, `lib/cubemeet/application.ex`, `lib/cubemeet/repo.ex`
- `lib/cubemeet/accounts.ex`, `accounts/{user,user_token}.ex`
- `lib/cubemeet/competitions/{competition,discipline,competition_discipline,round,recorder_assignment}.ex`
- `lib/cubemeet/registrations/{registration,discipline_participation}.ex`
- `lib/cubemeet/results/{round_result,attempt,attempt_change}.ex`
- `lib/cubemeet_web/{web,endpoint,router}.ex`, `lib/cubemeet_web/telemetry.ex`, `controllers/{health_controller,error_json}.ex`, `plugs/bearer_auth.ex`
- `priv/repo/migrations/20261130120000_create_cubemeet_schema.exs`, `priv/repo/seeds.exs`, `priv/static/{favicon.ico,robots.txt}`
- `test/test_helper.exs`, `test/support/{data_case,conn_case,fixtures}.ex`, `test/cubemeet/{accounts,schema_integrity}_test.exs`, `test/cubemeet_web/controllers/error_json_test.exs` (generated, passing), `test/cubemeet_web/plugs/bearer_auth_test.exs`
- `docs/IMPLEMENTATION_PLAN.md` — phases 1–3 → **implementováno** with actual evidence; §5 transaction status; §8 locked versions + adapter verification results; §11 risks resolved (IMMEDIATE/generator/CHECK-DSL/bcrypt) with x86-eval-only row retained

Preservation verified at the end (`git status --porcelain=v1`): staged additions `AGENTS.md`, `README.md`, `flake.lock`, `flake.nix`, `opencode.json` intact (flake.nix carries my owned unstaged modification on top, `AM`); user deletions `../cv1.md`, `../diagrams/Untitled.png` still absent; untracked `.envrc`, `.gitignore`, `.opencode/` present; HEAD still `580a728`; no `git add`/`commit` performed. Pre-existing `erl_crash.dump` (ignored) untouched.

## Checks actually run (all inside `nix develop path:. -c`)

| Check | Outcome |
| --- | --- |
| `nix eval …#devShells.{x86_64,aarch64}-linux.{default,tools}.drvPath` | all 4 evaluate OK; `nix flake check --no-build path:.` → "all checks passed!" |
| Native shell run (`uname -m`, versions) | aarch64; Elixir 1.18.6 / OTP 28 (erts-16.4.0.8), Mix 1.18.6, SQLite 3.54.0. **x86_64 remains evaluation-only — no x86 runner exists; no x86 execution is claimed** |
| `mix deps.get` | locked in `mix.lock` (phoenix 1.8.17, bandit 1.15.0, ecto 3.14.3, ecto_sql 3.14.0, ecto_sqlite3 0.26.0, exqlite 0.43.0, cachex 4.1.1, phoenix_pubsub 2.4.1, jason 1.4.5, bcrypt_elixir 3.3.2, db_connection 2.10.3) |
| Adapter option verification (read of locked `deps/ecto_sqlite3/lib/ecto/adapters/sqlite3.ex`, `deps/exqlite/lib/exqlite/{connection,pragma}.ex`) | WAL/foreign_keys/busy_timeout/default_transaction_mode + per-tx `mode: :immediate` confirmed real APIs |
| Runtime pragmas + FK insert violation | `wal`, `1`, insert rejected |
| `mix run /tmp/opencode/t2/tx_probe.exs` (fresh tmp script, not a repo file) | IMMEDIATE commit OK; contender `{:busy, "database is locked\nBEGIN IMMEDIATE TRANSACTION"}`; holder committed, contender work absent |
| `mix ecto.drop`/`create`/`migrate`/`rollback`/`migrate`/`ecto.reset`; fresh `rm -rf .data` + `ecto.setup` | migration up/down OK; empty-DB init OK; 13 tables (12 + schema_migrations); 5 disciplines seeded, second seed run idempotent |
| `mix format --check-formatted` | OK (repo formatted) |
| `mix compile --warnings-as-errors` | OK, no warnings |
| `mix test` (full current suite) | **40 tests, 0 failures** (schema integrity 19, accounts 14, bearer plug 4, error_json + probe tests) |
| `mix phx.server` + `curl /api/health` | `{"status":"ok"}` HTTP 200 (run twice: initial and after fresh DB init) |
| Browser artifacts | none — backend-only task; no UI journey exists to exercise |

## Decisions / assumptions

- Generated in a temp dir and copied rather than generating into the root: the installer cannot safely target a directory containing staged user files; result is equivalent with zero collateral.
- Migration is explicit SQL (single file): SQLite demands table-level composite FKs/CHECKs; readability kept by section comments; future-PG translation documented for `ARCHITECTURE.md` (T7).
- Denormalized `competition_id` / `competition_discipline_id` columns on bridge tables are the price of DB-level graph consistency — schemas expose them via plain `belongs_to`; services must set them consistently (fixtures show how).
- `CubeMeet.Supervisor` is the name of the application supervisor (no extra wrapper module); Cachex runs named `:results_cache` now, TTL/size bounds arrive with the T5 `ResultsCache` module.
- Bearer validity 14 days; password 8–72 chars; `users.email` uniqueness via DB unique index + `unique_constraint` (schema stays Repo-free, no `unsafe_validate_unique`).
- Tokens deleted on revoke (hard revocation); expiry check happens in the token query.
- Acceptance `AM flake.nix`: my rewrite sits unstaged over the user's staged version, as instructed ("no staging/commit yet").

## Remaining defects / pending items (honest)

- No blockers for T2 scope. Dev-mode 404s render Phoenix's built-in debugger HTML (`debug_errors: true`, no matched pipeline); production renders `ErrorJSON`. The full §18 JSON error envelope + 400/401/403/404/409/422 mapping is **T6** work and must include API 404 JSON.
- Seeds contain only the discipline catalog (users/competitions deferred to T7, as permitted by the T2 handoff).
- x86_64: evaluation only (verified derivations); native execution proven solely on aarch64-linux.
- `busy_timeout` real-contention behavior under simultaneous writers is evidenced by the probe above; the formal R26 concurrency tests belong to T7 (and must use independent non-sandboxed connections — the current suite uses the SQL sandbox for speed, never as a concurrency proof).
- `auth` endpoints, contexts `Competitions`/`Registrations`/`Results` services, events, cache-aside, publication — later phases (T3–T7), untouched here.

## Handoff for T3 (APIs + transaction approach)

- **Auth for services:** contexts receive an `actor` (a `CubeMeet.Accounts.User`); HTTP layer gets it exclusively via `CubeMeetWeb.Plugs.BearerAuth` (`conn.assigns.current_user`). Useful calls: `Accounts.register_user/1`, `Accounts.create_user/1` (trusted `can_organize`), `Accounts.authenticate_user/2`, `Accounts.generate_login_token/1`, `Accounts.authenticate_token/1`, `Accounts.revoke_token/1`, `Accounts.serialize_user/1`.
- **Transactions:** wrap each nontrivial use case in `Repo.immediate_transaction(multi_or_fun)`; `Ecto.Multi` works as-is. Busy conflict = raised `Exqlite.Error` whose message contains `database is locked` → retry the whole idempotent transaction (bounded) or return an explicit domain error; never swallow. Atomic `data_version` bump: `CubeMeet.Repo.update_all` with `inc: [data_version: 1]` on `Competition`.
- **Schema constraints services must satisfy:** insert `Round` with `competition_id == cd.competition_id`; `DisciplineParticipation` with `competition_id == registration.competition_id`; `RoundResult` with `competition_discipline_id == round.competition_discipline_id == participation.competition_discipline_id`; rejected registrations need a non-blank reason; rounds need `attempt_count == Round.attempt_count_for(format)`.
- **Fixtures:** `CubeMeet.Fixtures` (`user/1`, `organizer/0`, `competition/2`, `competition_discipline/2-3`, `round/3`, `registration/3`, `participation/3`, `round_result/3`, `attempt/3`, `full_chain/0`) are the intended base for T3+ integration tests; `errors_on/1` from DataCase for changeset assertions.
- **Test DB:** file SQLite `.data/cubemeet_test.db` with `Ecto.Adapters.SQL.Sandbox` (manual mode; async-capable tests keep `shared: false`). Concurrency tests later must bypass the sandbox with real independent connections.
- **Verification entry points for the verifier:** commands in the table above are reproducible verbatim; `mix test` is the fastest signal, then `sqlite3 .data/cubemeet_dev.db` for schema inspection, then the probe script content for the IMMEDIATE claim.
