# builder-T5AC-2 — own-version cache miss storage + regression, attempt 2

**Compact obligation:** FULFILLED before edits — user-approved native compaction of THIS builder session (manual, evidence `artifacts/builder-compaction/result.json`, msg_23127a490001l4Boh9jgsFKEcC); `compact` skill NOT retried. Blocked report `builder-T5AC-1.md` preserved unchanged.

**Fix (sole finding, line 13 verifier-cache-1.md, R20/R27):** `results_cache.ex` `fetch/3` miss branch now stores the loader snapshot via the existing own-version `store/2` path (`store(key_prefix, snapshot)`) instead of `safe_put(key, snapshot)` under the pre-miss scalar key — a commit interleaving between the scalar read (v1) and the consistent-snapshot loader (v2) is stored ONLY under `…:v2`, never mislabeled as v1. 1 call + 3-line why-comment; `store/2` itself untouched.

**Regression (results_cache_test.exs, +1 deterministic test):** scalar v1 → loader snapshot v2 (scalar bumped inside loader = deterministic interleave) → returned snapshot v2, stored under `…:v2` AND `{:ok, nil}` under `…:v1` → subsequent fetch at current v2 is a HIT with loader_count unchanged.

**Checks (nix develop, sequential):** `mix format --check-formatted` OK; `mix compile --warnings-as-errors` OK; focused cache+observer **11/0** (8 cache incl. new regression + 3 observer); full isolated suite **173/0** (172 + 1).

**Preservation:** all 97 `t5ac-baseline/protected.before.sha` hashes match (0 changed/missing); staged diff SHA256 unchanged `5585549…7228c`; baseline `source.before.tar` = exactly the 2 owned files; parent deletions/staging untouched; no working-DB writes; owned files only (results_cache.ex, results_cache_test.exs, this report).

**Limits:** delay-tolerant contract is proven deterministically (no wall-clock timing); the observer `store/2` path was already correct and is unchanged. T5B (UC10 public reads, UC05 publication, races) remains pending; implemented only — independent recheck by verifier.
