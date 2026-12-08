# V1 independent verification — attempt 1

## Verdict: FAIL (planning milestone only)

The before-code plan, analytical research, nine phases and full-backend scope are substantially sound. One factual environment claim is wrong and must be corrected: this workspace actually runs on **aarch64**, not x86_64. The plan and downstream handoffs currently reverse which architecture can be exercised locally.

This is **not** a verdict on an implemented application. T2–T7, ongoing plan maintenance, all executable use cases and final assignment completion remain pending. No application was generated or repaired during verification.

## Scope and authority

- Read `AGENTS.md`, the complete original `.opencode/work/assignment.md` (1,943 lines, sections 1–26), `progress.md`, `tasks/V1.md`, `tasks/T1.md`, `reports/builder-T1-1.md`, and all 250 lines of `docs/IMPLEMENTATION_PLAN.md`.
- Also read T2–T7 handoffs, existing README/flake/ignore/envrc, original parent presentation contents and relevant diagram images.
- Loaded `elixir` and `ponytail`. No browser is applicable to a planning-only, explicitly backend-only assignment.
- Checked baseline `main`, HEAD `580a728059b91e86b66c7683fb6d1c4797963669`.
- No missing original requirement was identified in the R1–R32 acceptance table. That table remains subordinate to the original specification. The platform assumptions in progress and task checks do need correction; see F1.

## Requirement matrix

Statuses below concern **planning inputs only**, not implementation acceptance.

| ID | Expected at V1 | Observed result | Evidence | Status |
| --- | --- | --- | --- | --- |
| R1 | Research real repository/analytics before code; identify existing functionality and conflicts; create Czech phased plan with checks. | No app exists; plan exists before app generation. Real ER/UC/UML artifacts inspected and mapped; conflicts K1–K10 recorded. Nine phases have outputs/checks and all remain planned. Runtime architecture attribution is incorrect. | Plan lines 21–89, 153–160, 192–250; independent git/tree and artifact checks below; F1. | FAIL: factual inventory, otherwise satisfied |
| R2 | Plan a small layered single-OTP Phoenix monolith, four contexts, pure domain rules, thin web layer, real service transactions and direct future LiveView reuse. | Explicit architecture and public contexts; existing Ecto structs reused; no generic CRUD wrapper or unnecessary per-entity process design. | Plan lines 91–102, 149–151; original sections 5–6, 12, 14. | PASS, planned only |
| R3 | Preserve required technology stack and backend-only exclusions; verify compatible locked versions later rather than fabricate availability. | SQLite/Cachex/PubSub/Jason/ExUnit/Phoenix/Ecto planned. No UI implementation authorized. Dependency majors are candidates, adapter/generator capabilities expressly unverified. | Plan lines 80–86, 93–103, 153–178, 241–249; no mix/source files. | PASS, planned only |
| R4 | Identify tooling conflict; plan minimal default shell, preserve optional agent tools, evaluate both architectures and distinguish evaluation from actual execution. | Existing flake really contains Node/Chromium/PostgreSQL; planned default/tools split addresses this. Both existing shell derivations evaluate, and the current shell actually runs on ARM. Claimed x86 baseline and assumed ARM-only-evaluation limit are wrong. | `flake.nix` lines 18–22, 57–76; plan lines 164, 180–190, 249; independent commands C4–C6; F1. | FAIL: platform attribution |
| R6 | Use actual ER entities/relationships while retaining all current section 7 fields/rules, multiple-round capability and one demo final. | All 11 domain entities are represented in the ER inventory; format-driven attempt counts supersede old 1–5 notation. Full section 7 remains authoritative rather than being replaced by the shorter analytical field list. | Plan lines 48–70, 84–86, 105–125, 202, 212; VIS5 slides 18–19 and 30; T3 line 15. | PASS, planned only |
| R7 | Plan DB constraints/indexes, cross-competition/discipline protection and immutable serialized audit, not changeset-only integrity. | Composite FK design, CHECK/UNIQUE/index inventory and append-only audit triggers are proposed. Concrete adapter DSL/migration tests remain T2 work. See migration cautions below. | Plan lines 107–138, 169–170, 201–203, 247; T2 lines 18, 28. | PASS, planned only |
| R22 | Plan SQLite-safe check/write boundaries, WAL/timeout/IMMEDIATE investigation, explicit conflicts/retry, atomic versioning, post-commit effects and truly independent connection tests. | These are explicit plans, not asserted operational guarantees. Original snapshot-affecting changes are preserved in downstream tasks; concurrency tests are not allowed to rely on one shared Sandbox connection. | Plan lines 140–147, 157, 245; T3 lines 15–23, T4 lines 18–23, T5 lines 15–23; original section 15. | PASS, planned only |
| R30 | Initial Czech implementation plan and full defense-documentation deliverables preserved. | Czech plan exists; all required later documents, exact code/test references, analytical differences and future PG/UI integration remain assigned. Environment fact within this document needs F1 correction. | Plan lines 1–5, 80–89, 237–250; T7 lines 18–19; original section 22. | FAIL: F1 accuracy; deliverable structure satisfied |
| Workflow | Only plan/report changes for T1; preserve staged tooling and deleted user artifacts; no invented implementation/test passes. | Current state matches the supplied baseline staging/deletions; new plan is the only application-facing addition. All nine phase statuses are planned. No credentials found in the reviewed deliverable. | C1/C2/C7; builder report lines 7–23; plan lines 7–17. | PASS within observable evidence |

## Findings, ordered by severity

### F1 — Medium: incorrect host-platform claim and reversed runtime limitation

**Affected requirements:** R1, R4, R30 planning accuracy; future R31/R32 evidence must not inherit it.

**Reproduce in this workspace:**

```sh
nix develop --no-write-lock-file path:. -c sh -c 'printf "RUNTIME\n"; nix --version; elixir --version; mix --version; uname -m; printf "NO APP\n"; for p in mix.exs mix.lock lib priv test; do if test -e "$p"; then printf "UNEXPECTED present: %s\n" "$p"; else printf "absent: %s\n" "$p"; fi; done'
uname -a
node -p 'JSON.stringify({process_arch:process.arch,os_arch:require("node:os").arch(),os_machine:require("node:os").machine(),platform:process.platform})'
nix eval --impure --raw --expr builtins.currentSystem
head -n 24 /proc/cpuinfo
nix config show | grep -E '^(system|extra-platforms) ='
```

**Actual:**

- `uname -m`: `aarch64`; `uname -a`: Linux/aarch64.
- Node: `{"process_arch":"arm64","os_arch":"arm64","os_machine":"aarch64","platform":"linux"}`.
- Nix `builtins.currentSystem` and configured system: `aarch64-linux`; `extra-platforms` is empty.
- `/proc/cpuinfo`: Apple M1, CPU architecture 8.
- The actual Nix shell successfully runs Elixir 1.18.6 / OTP 28, erts 16.4.0.8, Mix 1.18.6, Nix 2.34.9 on that ARM host.

**Expected:** Document the observed native architecture accurately. Evaluate both shell derivations, but attribute actual execution only to the architecture exercised. Do not impose an unavailable x86 execution check or call ARM execution unavailable merely from an assumption.

**References / actual discrepancy:**

- `docs/IMPLEMENTATION_PLAN.md:164` calls the verified runtime `x86_64-linux`; line 249 treats aarch64 as evaluation-only.
- `.opencode/work/progress.md:10` repeats the x86 baseline.
- `.opencode/work/tasks/T2.md:27` and `T7.md:21` require actual x86 execution without establishing an x86 runner.
- Builder report lines 30 and 40 carry the assumed ARM limitation forward.

**Bounded correction:** Builder should correct the living plan's observed host and platform limits, retaining evaluation-versus-execution honesty. Orchestrator should separately reconcile its progress/handoffs with the actual host. Report any real x86 runner separately if available; none was established here. This finding remains open until the corrected records are independently rechecked.

## Analytical evidence independently checked

Read original PPTX archives in memory using an inline `node` program invoking `unzip -Z1` and `unzip -p`, collecting slide XML text and slide/image relationships:

- VIS1–VIS5 have respectively **8 / 16 / 23 / 33 / 38 slides**. Earlier slide text is substantially carried into VIS5; VIS3's technology wording differs in hardware formatting, not the PG/ETS/HEEx decision.
- `.stuff/VIS1.pptx` and `.stuff/VIS1.odp` contain the earlier vision/actors/processes, including judge and advancement concepts. These do not introduce omitted current-MVP requirements.
- VIS5 slide 22 really names Phoenix, ETS, HEEx and PostgreSQL. The plan's SQLite/Cachex/backend-only conflict resolutions are justified by the current original specification.
- Read the original git objects via `git -C .. show HEAD:cv1.md` and `git -C .. show HEAD:diagrams/Untitled.png` into memory, comparing them with existing `/tmp/opencode/t1` extracts. Both copies matched exactly; both deleted working-tree paths remain absent.
- Read verified existing image extracts: `/tmp/opencode/t1/VIS5/ppt/media/image{7,9,15,16,10,13,12,11,17,19,4,3,5,14,18,8,20}.png`.
- Slides 10–15: UC01–UC11 diagram and UC01–UC05 activities support the plan's success/failure/validation/versioning narrative.
- Slides 18–19: real ER parts A/B contain the named 11 entities, derived participation status, result/attempt/audit relationships and recorder assignment.
- Slide 30: domain UML contains the entity behaviors described in the plan. Slide 32 adds the result-service sequence; slides 35–37 depict layers, components and older PG deployment. These are consistent with the proposed current-spec adaptations, though not separately inventoried in the plan.
- UI mockups really contain extra waiting-list/search/notification concepts. They are not current backend requirements. A mobile mockup's approximate Ao5 after four attempts must not override the specification's incomplete-result rules.

Provenance examples (SHA-256 of original bytes; temporary extracts matched):

| Original artifact | SHA-256 |
| --- | --- |
| Git `HEAD:cv1.md` | `0d85e087e45668a0a839ce79d6d4146e92560b6e0b492ae231e75fbfe3a08010` |
| Git `HEAD:diagrams/Untitled.png` | `488ed35fb15f0ef229fd68aaf173e11bed45ce161d8684856d8580d6ac169c86` |
| VIS5 ER A, `ppt/media/image12.png` | `ccca4514520527854026807d2374f21bae8b490e5f3d247179f8311c443d853e` |
| VIS5 ER B, `ppt/media/image11.png` | `9e9b688058d90150ee831e4e7b963098fe3d780353c39707d80a7c454b8b1852` |

The deleted use-case image and VIS5's use-case image depict the same diagram, but are **not byte-identical**: 4819×2908 versus 2048×1236. This supports the plan's visual identification, not a claim that their files have identical hashes.

## Checks actually run and outcomes

| Check | Actual command / method | Result |
| --- | --- | --- |
| C1 — repository/index baseline | `pwd`; `git rev-parse --show-toplevel`; `git branch --show-current`; `git rev-parse HEAD`; `git status --porcelain=v1`; `git diff --stat`; `git diff --cached --stat`; `git diff --cached --name-status`; `git ls-files --stage` | Main/expected HEAD. Five existing staged additions; only unstaged tracked differences are the two parent deletions. Existing untracked tooling and new docs/work records remain untracked. |
| C2 — absence of app / actual new diff | `find . -maxdepth 3 -type f \( -name mix.exs -o -name mix.lock -o -name '*.ex' -o -name '*.exs' \) -print`; root/parent/task/report listings; `git diff --no-index --stat /dev/null docs/IMPLEMENTATION_PLAN.md` | No Mix/app source files. New plan is 250 added lines. Parent presentations exist; user-deleted files were not restored. |
| C3 — analytical inspection | Inline `node` + `execFileSync('unzip', ...)`, XML text/relationship parsing, git-object byte/hash comparisons; dedicated image reads at paths above | Research conclusions substantiated, with the image-resizing distinction noted above. Initial `python3` attempt failed with command-not-found/127; Node fallback completed successfully. No extraction files written by verifier. |
| C4 — real shell runtime | Exact `nix develop --no-write-lock-file path:. -c sh -c ...` command in F1 | Exit 0; versions match except platform attribution; app paths absent. No database/server started. |
| C5 — native host diagnosis | Exact `uname`/Node/Nix/CPU commands in F1; `command -v uname` | Consistent native ARM evidence from independent sources, not merely a configured target. |
| C6 — existing shell definitions | `nix eval --no-write-lock-file --raw path:.#devShells.x86_64-linux.default.system`; corresponding aarch64 command; same commands with `.drvPath` | Both evaluations succeeded. x86 drv: `/nix/store/dh4hm1iiqidcir3phl0wlhki3gib7bn4-nix-shell.drv`; ARM drv: `/nix/store/z3pdfrgsgl3bsxffchkn95svhihh9npz-nix-shell.drv`. These are the **existing tooling shell**, not acceptance of the future minimal app shell or x86 execution. |
| C7 — preservation/document hygiene | `git diff --exit-code -- AGENTS.md README.md flake.lock flake.nix opencode.json`; repeated `git ls-files --stage` / status; `git diff --no-index --check /dev/null docs/IMPLEMENTATION_PLAN.md`; `wc -l .opencode/work/assignment.md docs/IMPLEMENTATION_PLAN.md` | No unstaged changes to staged tooling, staged blob IDs unchanged during review; no reported plan whitespace errors; 1,943/250 lines. Only verifier-owned report written. |

No persistent verifier logs/screenshots were created; command results and source artifact paths are recorded here. Existing `/tmp/opencode/t1` files are builder extracts whose provenance was checked, not new verifier artifacts.

## Unavailable/not applicable checks and regression risks

- Format/compile/ExUnit/LiveView/HTTP/demo/DB/cache/concurrency checks are **not applicable to V1**: no `mix.exs`, dependency lock, implementation, tests or server exists. They are neither passed nor implementation failures.
- No Playwright/Webtools/Tidewave used. No UI should be created to enable a browser check.
- No x86 execution established. ARM shell execution was established; this says nothing yet about app compilation on either architecture.
- Historical proof of every pre-review untracked tooling byte is unavailable; current tracked/staged state matches the supplied baseline, and the verifier observed no app or unrelated diff. No claim is made that a git diff alone proves arbitrary earlier untracked-file history.
- Migration caution: plan lines 119–122 must ultimately provide unique parent keys for both `(rounds.id, competition_discipline_id)` and `(discipline_participations.id, competition_discipline_id)` before using the proposed composite child FKs. The numbered sketch does not spell those parent indexes out. T2 must test real inserts/cross-links, not merely successful migration creation.
- Uniqueness caution: plan line 111's “active assignment” wording must not become an active-only uniqueness rule. Original section 7.11 requires uniqueness of **all** `(user_id, round_id)` assignments, with deactivation/reactivation of that row.
- IMMEDIATE support, bounded retry safety, cache read fallback/snapshot consistency and atomic versioning across **every** snapshot-affecting mutation still require locked-library inspection and real independently connected tests. Their presence in this plan is not evidence that they work.

Only F1 is an observed failing V1 finding; migration/uniqueness cautions identify future implementation checks, not invented runtime failures.
