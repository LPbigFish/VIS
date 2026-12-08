# verifier-cache-1 — V5A independent cache/observer kernel
**Verdict: FAIL** — cache miss race violates the stated versioned-key/snapshot contract. T5B is not assessed.

| Req | Expected | Observed evidence | Status |
|---|---|---|---|
| R20/R27 | Versioned Cache-Aside key stores its own immutable snapshot version | `results_cache.ex:32-44` computes `key` before loader then stores loader snapshot under that old key; independent probe below | FAIL |
| R20/R27 | Cache miss/hit/invalidate/refill, TTL, 1000 bound, outage/restart | Public Cachex API only; explicit 60s `put` TTL, `prune/2`, prefix invalidate/fallback inspected; cache tests rerun | PASS |
| R18/R19/R21 | One supervised observer, current rebuild, post-commit best effort | Tree order/application and observer current-snapshot/store path inspected; observer tests rerun | PASS |
| R11/R15/R19/R22/R24/R25 | After-commit invalidation→fan-out/events; writes survive cache failure | Record/correct/round/publish notify paths execute only on `{:ok,...}` after transaction; rollback/race retained and suite rerun | PASS (kernel) |
| R2/R16, AM2/3 | scoped service/domain/cache boundaries/demo auth policy | Cache is non-authoritative; registration capacity reads DB (`registration_service.ex:148-156`) | PASS (scope) |

## Finding
1. **Medium — miss stores a newer snapshot under an older version key.** `/tmp/opencode/v5a_race_probe2_test.exs` calls `fetch` with scalar version `1` and loader snapshot version `2`; it passes while printing `KEY_V1: {:ok, %{..., version: 2}}` and `KEY_V2: {:ok, nil}`. Expected snapshot `v2` under `...:v2` (or a retry); actual `safe_put(key, snapshot)` at `results_cache.ex:33-44` mislabels it. The existing version-change test does not interleave scalar and loader. This contradicts immutable own-version keys and leaves the concurrency contract unproven. R20/R27.

## Checks / limits
Sequential `nix develop -c mix format --check-formatted`, strict compile, focused cache/observer command (10 tests) and full **172/0** succeeded. Full output includes pre-existing migration-redefinition warnings, lazy-pool lock logs, and best-effort observer sandbox-ownership warnings; no test failure. `/tmp/opencode/v5a-protected.log`: all 82 protected paths OK; staged SHA `558554…7228c`; `git diff --check` clean. Retained T4 evidence covers scoring/audit/race unchanged. T5B public reads/UC10, UC05 publication, publication-vs-write race and integration remain explicitly unaccepted; no browser/API/UI check.
