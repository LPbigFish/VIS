# TCFG — scoped Terra model amendment

- Status: verified by VCFG PASS; dependency: baseline captured, no backend dependency.
- Native builder: `ses_dd2c22295ffezYGOgU597EOgwc`; report `.opencode/work/reports/builder-TCFG-1.md` read; exact two-hunk config diff inspected. Independent VCFG pending.
- Assignment `.opencode/work/assignment.md`: read ONLY final “Scoped tooling amendment 20261130-terra” section. Progress `.opencode/work/progress.md`: read ONLY final tooling section. This is the handoff.
- Objective A-R1–A-R4: add native-v2 `gpt-5.6-terra` model under `providers.openai.models`, set existing `agents.verifier.model` to `openai/gpt-5.6-terra`; no effort override/variant. Preserve every other config value.
- Workspace `/home/lpbigfish/Projects/VIS/Project`, main HEAD 580a728, Nix shell active, OpenCode v2.4.1. Existing staged additions, unstaged flake change, untracked app/workflow and parent deletions must remain. Config initially matches staged blob d163ced2aadcc5af65753883603cbde3ee05379b.
- Owned writes ONLY `opencode.json` and `.opencode/work/reports/builder-TCFG-1.md`; ignored diagnostic artifacts allowed. No staging/commits, app/history edits, backend checks, unrelated cleanup or nested workers.
- Load opencode+ponytail skills; consult targeted official V2 config/models docs as needed. Use smallest valid native model entry (no guessed fields). Validate JSON, `opencode debug agents`, loaded model diagnostics (discover CLI help if needed). Bound outputs to relevant IDs/fields; never print full agents/system prompts.
- Preservation baseline `.opencode/work/artifacts/terra-baseline.json` contains config_before, non-workflow file hashes and full staged-diff hash; compare untouched data. Do not modify baseline.
- Report <=60 lines: exact config diff, commands/results, loaded models/effort/permissions evidence, changed files and honest limits. Builder success means implemented, not independently verified.
