# TCFG — Terra config amendment (builder)

Task/attempt: TCFG (builder-1), assignment amendment "Scoped tooling amendment 20261130-terra", requirements A-R1–A-R4. Workspace `/home/lpbigfish/Projects/VIS/Project`, HEAD 580a728, OpenCode v2.4.1.

## Implemented behavior (A-R1)

Exact config diff (`git diff -- Project/opencode.json`), the only worktree change I made:

```diff
@@ -15,7 +15,8 @@  (providers.openai.models)
-        }
+        },
+        "gpt-5.6-terra": {}
@@ -114,7 +115,7 @@  (agents.verifier)
-      "model": "openai/gpt-6.1-sol#xhigh",
+      "model": "openai/gpt-5.6-terra",
```

- Native-V2 entry `"gpt-5.6-terra": {}` — smallest valid shape per opencode.ai/docs/providers (empty model objects are the documented minimal form; no guessed fields, no variant/effort override → provider/default reasoning effort).
- Verifier model set to `openai/gpt-5.6-terra` (no `#variant` = default effort). All other config values byte-identical.

## Commands and results (A-R4)

- `jq -e . opencode.json` → JQ_JSON_OK (valid JSON). Node/python absent in this shell env; jq used instead.
- `opencode --version` → v2.4.1; `opencode debug --help` discovered subcommands.
- `opencode debug agents` (jq-filtered, prompts stripped): builder → zai-coding-plan/glm-5.3-flash; orchestrator → openai/gpt-6.1-sol; verifier → **openai/gpt-5.6-terra**; build/plan/general/explore absent (disabled). Unchanged built-ins compaction/summary/title show null model (fallback).
- `opencode models | grep -i terra` → `openai/gpt-5.6-terra` listed (also -fast/gpt-6.1-terra variants of catalog).
- `opencode debug agents` permissions: orchestrator `subagent builder|verifier allow` (global `subagent * deny` overridden by order); builder and verifier each deny `subagent *`; verifier edit deny `*` + allow `.opencode/work/reports/verifier-*`. Matches the amendment's delegation-permission follow-up check; no permission values changed.
- `opencode debug config` → sources: `~/.config/opencode` (contains only cli.json/.ponytail-active/service.json — no global opencode.json override), project `opencode.json` document (parsed with new model), `.opencode` directory (no nested opencode.json).

## Preservation (A-R2)

- Baseline `.opencode/work/artifacts/terra-baseline.json` untouched; all 62 non-workflow file hashes re-verified OK (`sha256sum -c`, zero failures/missing).
- Full staged diff SHA256 recomputed `5585549049a776421bae2a0855ce4c06ea40dc6fe906feb672ea6a4c3757228c` — exact baseline match.
- `git status --porcelain` unchanged in kind: staged additions (AGENTS.md, README.md, flake.lock), `AM flake.nix` (existing unstaged flake change), untracked app/.opencode dirs, parent deletions (cv1.md, diagrams/Untitled.png). HEAD 580a728.
- Index blob for opencode.json still d163ced2aadcc5af65753883603cbde3ee05379b (my edit is unstaged; worktree sha256 now b4f9bdc2…, differs from baseline hash only by the intended diff). No staging, commits, history edits, backend reads/tests, or cleanup performed. No nested workers launched.

## Changed paths

- `opencode.json` (2 hunks, exact diff above)
- `.opencode/work/reports/builder-TCFG-1.md` (this report)

## Decisions, limits, handoff

- Decision: empty model object rather than modelID/name duplicates — map key is the OpenCode model ID per V2 docs; `openai/gpt-5.6-terra` resolves in `opencode models`, so no override fields needed.
- Limits: diagnostics prove config load, model listing, and agent/permission resolution; no live model request was made (would spend tokens and exceeds scope). `debug agents` output does not echo variants, so orchestrator's `#xhigh` was confirmed from the parsed config document, not the agents dump. Effort "default" is asserted structurally (no variant suffix, no variants/settings on the model entry); not directly observable in agent dump.
- Honest status: implemented, not independently verified — VCFG verifier check remains with the orchestrator.
- Verifier handoff: confirm the two-hunk diff above is the only worktree delta on `opencode.json` vs index blob d163ced, re-run `jq -e . opencode.json`, `opencode debug agents` (verifier model `openai/gpt-5.6-terra`, delegation permissions intact), `opencode models | grep terra`, and baseline hash comparisons; do not modify opencode.json or the baseline artifact.
