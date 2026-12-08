# T2 — Full-assignment verification, attempt 2

## Verdict: FAIL

Canonical deliverable reviewed: `.opencode/work/reports/builder-T3-1.md` (T3), explicitly superseding historical T1. **F1–F4 are closed.** The full assignment's diagnosis, credential assessment and primary future restart recommendation are substantiated. One inaccurate generalization remains in T3 about configuration-based recovery (F5 below). Delete or narrow that claim; no implementation/configuration repair or additional recovery experiment is requested.

Original scope remains `assignment.md:1–8`: investigate configuration, loading, environment/credentials, dependencies and logs; explain cause and recommend a fix without exposing credentials. R1–R5 cover it without omissions. Recovery, browser/app journeys and service changes are not acceptance requirements for this recommendation-only assignment. This FAIL is about diagnostic accuracy, not the deliberately unrepaired service.

Read AGENTS.md, original assignment, current progress, T2/T3 tasks, canonical T3, and historical verifier-full-1. Historical T1 and earlier direct observations remain available in this session. Loaded `opencode` and `ponytail`. Only this report is writable.

## Full requirement matrix

| ID | Expected behavior | Observed result | Evidence | Status |
| --- | --- | --- | --- | --- |
| R1 | Inspect relevant project/global/ancestor/system/env overrides and identify effective command. | Sole discovered filesystem server config remains Project/opencode.json; no config env overrides or persisted service env. Effective command is `npx --yes @playwright/mcp@0.0.86 --headless --isolated --browser chromium --executable-path {env:CHROMIUM_EXECUTABLE_PATH} --output-dir .opencode/work/artifacts`; logs match with empty substitution. | T3:66–76; refreshed B1; opencode.json:143–158; historical independent C2/C4/C5. | PASS |
| R2 | Inspect startup/loading, server/client environments, dependencies, logs and credential relevance. | Actual server lacks tools/browser variables; client has flake environment. Installed versions and existing failure logs corroborated. T3 explicitly and correctly separates local public stdio Playwright from provider login/OAuth. Source supports server-owned execution and inherited environment. | T3:17–45,78–101; B1/B2; verifier-full-1 C1–C6 and source section. | PASS |
| R3 | Explain immediate spawn failure and empty browser argument, distinguishing confirmed facts from inference/untested behavior. | ENOENT for command lookup and unset-var empty substitution are correctly distinct. Historical startup is inference; subsequent browser behavior remains unexecuted, not blamed on an absent download-skip variable. | T3:22–62,103–109; B1; prior independent C6 and Playwright source inspection/F2. | PASS |
| R4 | Recommend valid V2/Nix repair and meaningful recovery checks; state limits accurately. | Primary future `nix develop path:.` → `opencode service restart/status` is valid and source-supported, with shared-service interruption warning, persisted-env/concurrency caveats, actual connection and browser checks. Broken alternative is no longer recommended. **T3:153–154 incorrectly rules out config-side fixes for the entire failure class.** | T3:111–159; B2; F5; earlier CLI help, version-matched source and discriminating probes. | FAIL |
| R5 | Preserve baseline and confidentiality; no unauthorized repair. | Five staged source/tooling files and index hashes equal attempt 1; baseline status matches. Original PID remains. Only targeted non-secret config fields, env presence/membership and log metadata emitted. No restart/reconnect/config changes, credentials, auth-store or service-registration access. | B1; post-report B3; historical C7. | PASS |

Acceptance reconciliation: do not narrow R4 to merely validating the primary command while ignoring contradictory loading/recovery claims in the same deliverable. Conversely, do not demand actual recovery as a condition of this investigation's PASS.

## Findings, ordered by severity

### F5 — Medium, OPEN: report falsely excludes config-side recovery of this failure class (R4)

Affected text: canonical `builder-T3-1.md:153–154`:

> Config-side hot reload cannot fix this class of failure: the defect is the running process environment, not configuration content.

The related “only a restart does” at `119–120` is valid **when scoped to replacing the existing daemon environment after opening a new flake client**, not as a universal statement about possible MCP repairs.

**Reproduction/inspection:** read the quoted paragraph; compare it with official V2 MCP documentation's local `environment` field and version-matched implementation:

* `packages/core/src/mcp/stdio.ts:27–35,103–107` passes the server configuration's environment to the child with `extendEnv: true`.
* `packages/core/src/config/plugin/mcp.ts:24–30` handles `config.updated` by reloading MCP configuration.
* Earlier independently executed version probes (`verifier-full-1.md:C6`) already distinguish the inadequate absolute-npx-only workaround from a child environment that includes Node: package version exits 127 under the bad PATH, but exits 0 after the Node bin is prepended.

**Expected:** distinguish inability to mutate an already-running daemon's own environment from ability to configure a newly spawned MCP child's environment/command.

**Actual:** T3 says config reload cannot fix the entire class. A configured child PATH containing Node/npx, together with a literal resolved browser argument, can address these MCP-specific missing values without changing the parent daemon's environment. Merely adding `{env:CHROMIUM_EXECUTABLE_PATH}` to a child environment would not retroactively change the parent's substitution; that is a separate distinction. No such configuration was installed or recovery claimed here.

**Correction requested:** delete `153–154`, or narrow it to: “Reloading the unchanged config or launching another client does not replace the daemon's inherited environment; the chosen recommendation is to restart that service from the flake.” Do not add/recommend/test another alternative; keep the valid primary fix and all existing authorization/untested-recovery qualifications.

This is a report-only correction. F5 must remain visible until independently rechecked.

## F1–F4 closure and regression review

| Finding | Independent recheck | Result |
| --- | --- | --- |
| F1 — broken absolute-npx alternative | T3:145–152 withdraws rather than recommends it; cites the independently observed child-Node failure. Wrapper is also not recommended. Primary fix retained. The new blanket exclusion is tracked separately as F5. | CLOSED |
| F2 — unsupported later-browser and historical-startup claims | T3:37–62 explicitly labels historical invocation inferred and browser behavior unexecuted; acknowledges no PLAYWRIGHT variables on the service and package consumption of PLAYWRIGHT_MCP_EXECUTABLE_PATH. No browser success/failure was fabricated. | CLOSED |
| F3 — credential relevance omitted | T3:91–98 explicitly states no API key/provider login/MCP OAuth is required for this local public stdio command; README model-provider authentication is separate. Consistent with local/remote docs and actual configuration. | CLOSED |
| F4 — verifier told to repair | T3:113–143,192–198 makes steps future user-authorized actions, warns shared-service interruption, requires actual new-daemon env, connected MCP and successful browser action, and excludes irrelevant LiveView work. | CLOSED |

No need to repeat earlier successful dependency-version/spawn probes merely to close textual corrections. Their prior direct evidence is retained, not attributed to a new builder run.

## Checks run and evidence provenance

### B1 — Fresh baseline/config/environment/log/dependency regression check

Actual command: `nix develop path:. -c node --input-type=module <<'JS' … JS` (inline inspection heredoc; no script saved).

It executed `git rev-parse --short HEAD`, `git branch --show-current`, `git status --porcelain`, `git hash-object <file>`, `git rev-parse :Project/<file>` and `git diff --exit-code -- AGENTS.md README.md flake.lock flake.nix opencode.json .envrc .gitignore`; parsed only relevant config/env data; emitted allowlisted metadata from existing log entries; and ran these version commands:

```text
opencode --version   exit 0   opencode v2.4.1
node --version       exit 0   v24.22.3
npx --version        exit 0   11.19.1
chromium --version   exit 0   Chromium 158.0.8127.88
```

Results:

* HEAD `580a728`, branch `main`. Baseline status unchanged: staged additions AGENTS.md/README.md/flake.lock/flake.nix/opencode.json; parent deletions cv1.md/diagrams/Untitled.png; untracked .envrc/.gitignore/.opencode.
* Working/index hashes for all five staged files equal the recorded attempt-1 hashes (C7). Source/config unstaged diff exit 0. Untracked entries' presence is checked, not a retrospective byte-hash comparison against unavailable initial untracked snapshots.
* PID 4034 still uses installed OpenCode 2.4.1, cwd `/home/lpbigfish`, PATH entries 10, node/npx/chromium lookup all false; IN_NIX_SHELL and CHROMIUM_EXECUTABLE_PATH absent; zero PLAYWRIGHT env names and zero matching config/XDG-home overrides.
* Client PID 15517 still has cwd Project, 59-entry PATH with node/npx/chromium, IN_NIX_SHELL=impure and browser variables.
* Every direct and `.opencode/opencode.json(c)` candidate from Project through `/`, global directory and `/etc/opencode` was checked. Only Project/opencode.json exists. Global directory contains cli.json and service.json; system config directory absent.
* Persisted service settings were parsed in memory to emit only `persistedEnvPresent=false` and key count 0; no raw private config/password values printed.
* Targeted project MCP extraction confirms local command above, no local environment overrides and no OAuth settings.
* Existing log `~/.local/share/opencode/log/opencode.log` still contains the exact three matching playwright failures at lines 3948/4066/4145, UTC `2026-11-30T10:50:29.831Z`, `11:04:12.640Z`, `11:07:32.877Z`, run `63911907`. Each is NotFound with the exact empty-path command. No full log dump.
* `mix.exs` absent. No browser, service-restart or reconnect command was run.

Historical-report hashes recorded now (not misrepresented as pre-T3 byte snapshots):

```text
builder-T1-1.md   e80f46427b6a7618de6d71afc6e0d1a7a7f2c1bc3552ca85da597978bb575448
verifier-full-1.md 17bcb9ac96013275c33e4a0aff0f2140a0c998f52878a660d65803ad69c46ef2
builder-T3-1.md   a1cc92c69e8151fd0d882304985c2b7703cd7ba57dc4581c211c3d85f3b96186
```

### B2 — Official V2 docs and targeted source verification

Refetched <https://opencode.ai/docs/config> and <https://opencode.ai/docs/mcp-servers>. Confirm unset-env substitution, local child environment configuration, and remote-versus-local authentication distinction. Earlier official troubleshooting/CLI/client pages remain directly inspected evidence from attempt 1, not new fetches.

Fetched targeted public source excerpts at `https://raw.githubusercontent.com/anomalyco/opencode/v2.4.1/` for:

* `packages/cli/src/commands/handlers/service/restart.ts:10–15`: stop then ensure replacement.
* `packages/client/src/service-contender.ts:19–24`: detached spawn with caller env plus overrides.
* `packages/core/src/mcp/stdio.ts:27–35,103–107`: configured child env and inherited host env.
* `packages/core/src/config/plugin/mcp.ts:24–30`: config update triggers MCP reload.

All fetches HTTP 200. This refresh supports the primary recommendation **and** exposes F5. Attempt 1 independently matched the installed package derivation to tag v2.4.1, checked persisted-env handling/reuse behavior, CLI syntax, package version and spawn distinctions; those results are retained rather than needlessly rerun.

### B3 — Post-report preservation

Ran a second `nix develop path:. -c node --input-type=module` inspection heredoc after saving this report: `git status --porcelain` remains baseline; `git diff --exit-code -- AGENTS.md README.md flake.lock flake.nix opencode.json .envrc .gitignore` exits 0; `/proc/4034` remains present; this report exists and is nonempty. SHA-256 comparisons for historical T1, verifier-full-1 and canonical T3 all return `unchangedDuringAttempt2=true`.

## Unavailable/out-of-scope checks, limitations and risks

* **Recovery remains unexecuted.** No service restart/stop/config mutation/MCP reconnect, handshake, browser launch or rendered-page inspection. This is authorized scope, not a successful recovery claim.
* No Mix/ExUnit/LiveView/responsive checks: no Phoenix app or URL exists. Elixir/Playwright/Webtools skills/tools are unnecessary without application or browser interaction.
* No fresh npm-network/browser-download test; earlier package version succeeds from available installation/cache. No historical startup execution trace.
* No browser screenshots/artifacts were produced. Evidence paths are the canonical T3 report, both verifier reports and the targeted existing OpenCode log/source references above.
* Shared-service restart can interrupt active work. Concurrent/plain-shell starts, persisted env changes, flake store-path changes and browser sandbox/runtime compatibility remain recovery risks. Browser-version output is not a launch test.
* History remains history: prior FAIL is superseded only as findings are fixed/rechecked; F1–F4 are now closed, F5 is open. No orchestrator/task/acceptance records were changed by this verifier.
