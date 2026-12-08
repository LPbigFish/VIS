# Builder report — T1C (attempt 1): platform-fact correction from V1 F1

- Assignment: `20261130-cubemeet-backend`; task `.opencode/work/tasks/T1C.md`; input finding `verifier-plan-1.md` **F1** (verdict FAIL on plan milestone, F1 only).
- Requirements affected: R1/R4/R30 planning accuracy; prevents propagating a wrong environment claim into R31/R32 evidence.
- Result: **complete**. Only the two owned paths changed; no app code/config/workflow edits; nothing staged or committed.

## Supersession statement (express)

This report **supersedes** the platform claim in `.opencode/work/reports/builder-T1-1.md`: that report's "Noted limits: aarch64 will be eval-only unless ARM execution becomes possible" and its assumption of an x86_64 runtime baseline are **reversed and wrong**. The actual native host is **aarch64-linux** (Apple M1). Native shell and tooling execution is **proven on ARM**; **x86_64 execution is not established** (no x86 runner exists; only derivation evaluation). The earlier T1 report remains superseded only on this point; its analytical findings stand (the verifier confirmed them independently).

## Independent host confirmation (commands run this attempt)

| Check | Command | Outcome |
| --- | --- | --- |
| Kernel/arch | `uname -a` / `uname -m` | `Linux DESKTOP-349210 7.3.0 #1-NixOS SMP … aarch64 GNU/Linux`; `aarch64` |
| Nix target | `nix eval --impure --raw --expr builtins.currentSystem` | `aarch64-linux` |
| Nix config | `nix config show \| grep -E '^(system\|extra-platforms) ='` | `system = aarch64-linux`; `extra-platforms` empty |
| CPU | `grep model /proc/cpuinfo` | `model name : Apple M1` |
| Shell runtime | `elixir --version` (`IN_NIX_SHELL=impure`) | Elixir 1.18.6 (compiled with Erlang/OTP 28) — runs natively on ARM |

Consistent with V1's C4–C5 evidence; x86 runtime remains unclaimed anywhere in the living plan.

## Changed paths

1. `docs/IMPLEMENTATION_PLAN.md` — four targeted line edits (file still 250 lines; nine phases, requirements, and research untouched):
   - L164 (runtime environment): `x86_64-linux` → **natively aarch64-linux** (Apple M1; independently verified via `uname -m`, `builtins.currentSystem`, `nix config show`); shell/tooling execution proven on ARM, x86_64 only evaluated.
   - L189 (phase-9/Nix verification): both-architecture eval retained; explicit "eval ≠ execution" attribution — real execution declared only where it actually happened (native aarch64), x86_64 stays an evaluation until a real x86 run exists.
   - L238 (phase 9 checks): app run noted as native on the aarch64 host.
   - L249 (risk table): reversed — old row "aarch64 only eval, not run" → "x86_64 only eval; native execution proven only on aarch64-linux; no x86 runner created; if a real x86 run appears, verify then."
2. `.opencode/work/reports/builder-T1C-1.md` — this report. The old `builder-T1-1.md` was **not edited** (historical record).

## Checks on preservation

`git status --porcelain=v1`: staged additions (`Project/AGENTS.md`, `README.md`, `flake.lock`, `flake.nix`, `opencode.json`) intact; parent deletions `cv1.md`, `diagrams/Untitled.png` still deleted, never restored; untracked `.envrc`, `.gitignore`, `.opencode/` intact; only new untracked path remains `Project/docs/`. `git diff --no-index --check /dev/null docs/IMPLEMENTATION_PLAN.md` → no whitespace errors.

## Not applicable / limits

- No compile/test/browser checks: no app exists and T1C forbids app generation.
- App compilation on either architecture is still unverified (nothing to compile); aarch64 execution proof covers the shell/tooling only.
- x86_64 evaluation exists (V1 C6 drv paths); any x86_64 execution claim for future phases requires a real x86 runner, which was not established here.

## Handoff

Orchestrator already corrected progress/T2/T7. Recommended next: **T2**, whose flake rewrite should re-evaluate both minimal-shell derivations and attribute execution only to aarch64 unless a real x86 run becomes available.
