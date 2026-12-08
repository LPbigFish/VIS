# builder-T7AC2-1 — doc-only cache-proof correction (resumed, sole builder)

Scope: assignment §20–22+AM2/3 (R29/R24/R30); handoff = progress.md final T7AC2 section; fixing verifier-demo-2.md finding 1 (tracer leak, forced-false exit 0). Own edits ONLY docs/DEMO.md (cache section rewritten) + this report + ignored /tmp/opencode/t7ac2/* artifacts.

Shipped fix (docs/DEMO.md:70–150): one-shot `PHX_SERVER=true DATABASE_PATH=… PORT=4001 mix run -e '…'` (no `--no-halt`: mix halts the VM itself — exit 0 on success, ANY mismatch raises → nonzero). Counter-loader wraps the REAL `PublicQuery.round_snapshot/1` (returns `{:ok, snap}` — fetch/3 contract) and is passed to the REAL `ResultsCache.fetch(prefix, round_version, loader)` with the exact facade prefix `results:round:<id>:`; asserts active seeded round, cold canonical entry nil, loader==1, store `== snap` under canonical `v<snap.version>`, causal hit loader==1, HTTP PATCH by seeded recorder, deterministic `ResultsObserver.sync()` (replaces sleep), old key nil / refill v+1 non-nil, public `version == v+1`. No process/tracer/trace anywhere (grep 0).

Executed on fresh isolated DB (`nix develop` /tmp/opencode/t7ac2/cubemeet.db, ecto.setup exit 0), shipped block mechanically extracted (proof.exs) and run verbatim:
- POSITIVE: `CACHE PROOF OK`, exit 0; log shows real fetch path (results_cache.ex:33). REPEAT run on same DB: OK, exit 0, version 9→10 (repeat claim proven).
- FORCED-FALSE (1-token sed `== 1`→`== 2`, diff in artifacts): RuntimeError "cache miss must call the real loader exactly once", exit 1, no OK.
- REAL-ERROR (sed recorder→"Demo Nepověřený"): PATCH rejected, curl `-f` exit 22 → MatchError `{"", 22}`, exit 1, no OK, no DB write.
- Cleanup: `pgrep -x beam.smp` empty after success AND both error runs (mix ends its own VM); nothing to stop/monitor.

Preservation: protected-source.sha all 97 OK; source.before.sha 98 → only owned docs/DEMO.md differs; staged SHA `5585549049…7228c` == baseline index.before.sha; HEAD 580a728; no working-DB writes; all runtime code/tests/script/seeds/guard/filter/config/deps untouched (hash-proven). `mix format --check-formatted` exit 0.

Attribution: full 200/0, focused 26/0, strict compile = prior independent V7AC evidence, not rerun (runtime unchanged). Limits: probe DB artifacts in /tmp/opencode/t7ac2/ persist (ignored); interactive-IEx variant of the block not separately documented — the one-shot IS the procedure.

Handoff for V7AC2: extract block from shipped docs/DEMO.md, rerun positive+forced-false+error on own isolated DB/port, verify exits 0/1/1 + no beam leftovers + preservation lists above; then independent milestone verdict before T8/T9/T7B.
