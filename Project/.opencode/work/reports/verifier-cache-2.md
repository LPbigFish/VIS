# verifier-cache-2 — V5AC independent kernel recheck
**Verdict: PASS (scoped phase-7 kernel only).**

| Req | Expected | Evidence | Status |
|---|---|---|---|
| R20/R27 | Miss stores snapshot only at its own version; next current read hits | `fetch/3` calls `store(key_prefix, snapshot)` at `results_cache.ex:41-47`; deterministic regression and own probe pass | PASS |
| R20/R27 | Cache-aside hit/miss/invalidate/refill, TTL/size/outage/restart | Existing Cachex public-API tests rerun (8 cache cases); retained V5A inspection of TTL/prune/fallback | PASS |
| R18/R19/R21 | Supervised observer/current rebuild/post-commit best effort | Observer tests rerun (3); prior V5A hook/tree inspection retained | PASS |
| R2/R11/R15/R19/R22/R24/R25, AM2/3 | scoped kernel regressions | Full suite rerun; no contrary result | PASS (scope) |

## Disposition / checks
V5A miss-key finding is **closed**. `/tmp/opencode/v5a_race_probe2_test.exs` now prints `KEY_V1: {:ok, nil}` and `KEY_V2: {:ok, %{..., version: 2}}`; the regression’s subsequent v2 fetch preserves loader count, so it would fail the prior pre-snapshot-key implementation. Sequential format check, strict compile, focused cache+observer **11/0**, full **173/0** passed. Full output still has migration-redefinition, sandbox observer ownership, and transient SQLite lock logs without test failure. `/tmp/opencode/v5ac-protected.log`: all 97 protected paths OK; staged SHA `558554…7228c`; `git diff --check` clean.

T5B UC10 public reads, UC05 publication, real DB snapshot/concurrency integration, and API/UI remain unverified; deterministic callback interleaving is not claimed as that integration.
