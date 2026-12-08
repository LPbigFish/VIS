# VCFG — independent Terra config verification

Verdict: **PASS** — all scoped amendment requirements A-R1–A-R4 have independent evidence.

## Requirement matrix

| ID | Expected behavior | Observed result | Evidence | Status |
|---|---|---|---|---|
| A-R1 | Native-v2 OpenAI Terra model; verifier selects it at default effort | `providers.openai.models.gpt-5.6-terra` is exactly `{}`; verifier is `openai/gpt-5.6-terra`, with no variant/effort fields or `#` suffix | `opencode.json` diff; `jq` structural checks; `opencode debug config` | PASS |
| A-R2 | Preserve other config, application/staging, active assignment/history | Normalized current config (removing only Terra and restoring prior verifier model) byte-matches saved prior config. All 62 protected file hashes, both preserved-history prefixes, and 19 history hashes match; staged-diff hash matches baseline | Commands below; baseline artifacts | PASS |
| A-R3 | Native builder then independent verifier workflow; orchestrator remains sole delegator | Handoff records native builder and verifier session acceptance. Loaded agents retain only orchestrator allows for `subagent builder`/`verifier`; builder/verifier deny `subagent *` | `VCFG.md:3-11`; filtered `opencode debug agents` | PASS |
| A-R4 | Valid JSON and actually loaded model/agents diagnostics | JSON parses; project config diagnostic resolves Terra and verifier; model listing includes `openai/gpt-5.6-terra` | Commands below | PASS |

## Checks run

- `opencode --version` → `opencode v2.4.1`.
- `jq -e . opencode.json` → OK; `git diff --check -- opencode.json` → OK.
- `jq` structural assertions → Terra entry `{}`, verifier exact model, empty Terra key set, and no verifier `#` suffix → all OK.
- `jq -S` semantic comparison against `terra-baseline.json` after removing only Terra/restoring the old verifier model → OK.
- `git diff --unified=0 -- opencode.json` → only two intended hunks: Terra `{}` and verifier model replacement.
- `opencode debug config | jq ...` → project document resolves verifier `{providerID:"openai",model:"gpt-5.6-terra"}` and Terra `{}`.
- `opencode debug agents | jq ...` → verifier loaded as Terra without variant; orchestrator alone allows subagents `builder` and `verifier`; both children deny `subagent *`.
- `opencode models | grep -i terra` → includes `openai/gpt-5.6-terra`.
- Preservation: `git rev-parse :./opencode.json` → `d163ced2…`; cached-diff SHA-256 → baseline `5585549049a776421bae2a0855ce4c06ea40dc6fe906feb672ea6a4c3757228c`; 62 files, assignment/progress prefixes, and 19 historical task/report hashes → all OK; HEAD `580a728059b91e86b66c7683fb6d1c4797963669`.

## Findings

None.

## Limits and regression risk

No live model request was made (outside scope and would consume tokens); diagnostics establish configuration loading, not provider-account availability or runtime inference. No backend files, tests, staging, history, or cleanup were changed by this verification. Report path: `.opencode/work/reports/verifier-config-1.md`.
