# T7B / AM5 — implemented; final independent verdict pending

- Requirements: R4, R30–R32, §20–26, AM2–AM6. Changed owned paths: README, API/DEMO/plan, `priv/static/assets/app.css`, `scripts/demo.sh`, and new `docs/{ARCHITECTURE,DOMAIN_MODEL,PATTERNS,USE_CASES,FINAL_REPORT}.md`.
- CSS is the only UI code change: at ≤767px recorder/editor/correction use shrinkable width, one-column input and two-column 44px modifiers; no JS or feature change.
- Connected Playwright smoke: `/tmp/opencode/t9-smoke/run.sh` exit 0, including recorder write, correction/audit, public refresh and post-open editor/correction 390px overflow=0. Screens: `mobile-editor-390.png`, `mobile-recorder-390.png` (also desktop evidence there).
- Fresh own DB: `/tmp/opencode/t7b-evidence/demo.db`; `DATABASE_PATH=… mix ecto.setup`, repeat seed, loopback `:4191`, then `BASE_URL=… scripts/demo.sh` all 17 steps, exit 0. Exact listener PID was killed; no listener remains.
- Checks (builder): `nix develop -c mix format --check-formatted` and `mix compile --warnings-as-errors` exit 0; full isolated `mix test` 256 tests, 0 failures (known sandbox observer/SQLite lock log noise); both locked default-shell drvPath evaluations returned paths (native ARM only; x86 eval-only; ARM eval emitted ignored busy eval-cache notice).
- `scripts/demo.sh` now uses portable `mktemp`; docs correct binding-vs-catalog IDs, persisted full-capacity rejection, `not_draft`, round-result IDs, actor demo mode, cache procedure and limits.
- The prior own no-message commit stayed in an interactive wait; it was ended with SIGTERM (exit 143), no lock file remained. Noninteractive retry succeeded: `dedacda6b1e4c79207fd63958e0abee2d73ac94c` (`Lock CubeMeet Nix dependencies`), whose tree contains only `Project/flake.lock` (27 additions).
- Exact staged blobs for AGENTS/README/flake.nix/opencode.json still equal `artifacts/t7b-baseline/unrelated-index.before.txt`; only the requested lock index entry was consumed. No own listener/process remains.
- No tests, runtime/domain/API/config/flake.nix/UI template changes, staging cleanup, reset, dependency change, push or broad process kill. `git diff --check` was clean before the lock commit.

Handoff: verify docs against source, mobile screenshots + connected state, fresh startup/demo logs in `/tmp/opencode/t7b-evidence`, full suite result, Nix eval distinction, and lock-only commit/index preservation. This is builder evidence, not final acceptance.
