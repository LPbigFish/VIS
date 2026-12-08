# verifier-docs-1 — VDOC (AM1–AM5)

Verdict: **PASS** — AM1–AM5 have independent evidence.

| ID | Expected | Observed / evidence | Status |
|---|---|---|---|
| AM1 | Small amendments may use progress; milestone-only verifier; bounded reports | `AGENTS.md:3-14`, `orchestrator.md:12-15,36-37` say this; reports are ≤40 lines. | PASS |
| AM2 | Ponytail mandatory in AGENTS and all prompts | `AGENTS.md:16-18`; orchestrator `:3-4`, builder `:6-8`, verifier `:8-10`. | PASS |
| AM3 | Future plan removes auth mechanism, uses demo actor, retains business authorization | K11 `PLAN:93`, architecture `:108`, API `:160`, tests `:168`, phase 9 `:249`, and amendment `:281` remove auth endpoints/tokens and retain authorization. §8/§10 bcrypt/auth text is explicitly historical/T2D cleanup, preserving required history. | PASS |
| AM4 | LiveView phase matches Stitch design/screens | Seven `ui_stitch/` directories found; `DESIGN.md:173-218,251-288` substantiates colors, typography, layouts, responsive/mobile, badges, inputs, leaderboard, stepper and modals reflected at `PLAN:253-264`. | PASS |
| AM5 | Docs-only, no staging/app/config/UI mutation; history retained | Resolved below: staged AGENTS and full staged-diff hashes match the pre-TSIMP artifact; all 12 UI files predate handoff. Plan preserves `Stav po T2` (`:156`), bcrypt evidence (`:184,273`), and T2C paragraph (`:216`). | PASS |

## AM5 resolution
- Read `.opencode/work/artifacts/tsimp-baseline.json`. `git show :./AGENTS.md | sha256sum` returned `0f048d1c35b2b36361cca8df76e5256d15c52c95eeb6e9a932a73e575cc73892`, exactly the recorded pre-TSIMP staged blob; `git diff -- AGENTS.md` is the sole worktree rewrite examined, and `git diff --check -- AGENTS.md` passed.
- `git diff --cached | sha256sum` returned the unchanged pre-TSIMP `5585549049a776421bae2a0855ce4c06ea40dc6fe906feb672ea6a4c3757228c`; staging was untouched.
- `find ui_stitch -type f` returned 12; newest `stat` epoch is `1796031284` (`...pokus_3/code.html`), and zero files are newer than handoff epoch `1796056993`. Seven UI directories remain read-only.
- Current line counts are 28/50/36/38/283 versus artifact pre-dispatch 38/84/32/36/253, consistent with the five declared docs edits.

## Checks and limits
- Read final assignment/progress amendment, builder report, five edited files, plan and DESIGN.md; loaded `ponytail`.
- Read-only Stitch spot-check: `cubemeet_proch_zen_sout/code.html` and `cubemeet_vytvo_en_nov_sout_e_a02/code.html` have Czech portal/admin markup but no `<title>` elements; no title was inferred.
- No Mix/Nix/browser checks: docs-only scope; no application behavior was claimed or tested. No needless implementation complexity found in this documentation diff.
- Residual honesty limit: untracked pre-edit prompt/plan bytes have no hashes; their line-count deltas plus the content/history checks above are the available evidence.
