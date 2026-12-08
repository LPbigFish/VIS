# T2 full-assignment independent verification — attempt 1

## Verdict: FAIL

The immediate diagnosis is corroborated, and the **primary restart-in-flake recommendation is supported by V2 source**. However, the diagnostic deliverable contains a reproducibly broken alternative, an unsupported explanation of a subsequent browser failure, and no explicit answer about required credentials. Correct the report; do not repair configuration or restart anything for this task.

Scope: original `assignment.md:1–8`, progress R1–R5, and `tasks/T2.md:1–24`. Read `AGENTS.md`, assignment, progress, T2 handoff, builder report, project config, flake, README, and `.envrc`. Loaded `opencode` and `ponytail`. No Phoenix application exists. Recovery/browser interaction is expressly outside this verification scope, not an unmet implementation requirement.

## Requirement matrix

| ID | Expected behavior | Independently observed result | Evidence | Status |
| --- | --- | --- | --- | --- |
| R1 | Inspect project/global/overriding config and identify the effective command. | Project `opencode.json` is the sole discovered filesystem server config. Checked direct and `.opencode/opencode.json(c)` forms from Project through `/`, global directory and `/etc/opencode`; alternatives absent. Service/client have no explicit/inline/config-directory overrides. Global service config has no persisted `env`. Logged command matches project command with an empty substitution. | `opencode.json:143–158`; config/process inspections C2, C4; log lines 3948, 4066, 4145 in C5. | PASS |
| R2 | Inspect loading/startup, server versus shell environment, dependencies, logs, and credential relevance. | Environment/dependency diagnosis verified. Service lacks `npx`, Node and Chromium on PATH and browser variables; client has flake tools/exports. Package version executes inside flake. **Builder omits whether credentials are required:** this configured public, local stdio Playwright server needs no OpenCode provider API login or MCP OAuth. | `flake.nix:58–84`; `@playwright/mcp/package.json:10–12,39–49`; C1–C5; official local/remote MCP docs; builder `R2` and `R5` sections. F3. | FAIL — report omission |
| R3 | Explain immediate spawn failure and empty path, separating facts from predictions. | Missing command lookup reproduces `ENOENT`; empty path follows unset server variable. These are distinct. Builder's later-browser explanation incorrectly invokes a flake download variable absent from that service and overstates observed startup history. | C2, C5, C6; config substitution source `variable.ts:27–32`; cached Playwright source below; builder report `9–26,98–107`. F2. | FAIL — accuracy |
| R4 | Recommend valid V2/Nix repair and meaningful recovery checks, clearly unexecuted. | CLI help and version-matched source validate the primary restart recommendation and inherited-env mechanism, subject to persisted overrides/concurrent starters. No persisted overrides here. **Config-only absolute-npx alternative fails with missing `node`**, despite browser path being supplied. Handoff also wrongly requests T2 to execute repair. | C1, C4, C6; V2 source references below; builder `111–137,179–186`. F1/F4. | FAIL — invalid alternative |
| R5 | Do not disclose credentials, preserve baseline edits, avoid unauthorized repair. | No credential values, raw global/service configs, full env/logs, auth stores or service registration were printed. Persisted config was parsed only to emit key names and relevant env presence. Service PID remains 4034; no restart/reconnect/config write. Git baseline matches supplied inventory; all five staged project files match index. | C4/C7; `git status --porcelain`, `git diff --stat`, `git diff --cached --stat`; scope statement below. | PASS |

Acceptance-table reconciliation: R1–R5 cover the original prompt; no additional app acceptance criteria apply. Do not interpret R2's provisional “implemented” status as an answer to credential relevance, or narrow R4 to checking whether `service restart` parses. Report correctness, persisted service environment precedence, and usable alternatives are part of the investigation. Actual recovery is not required by this recommendation-only assignment.

## Findings, ordered by severity

### F1 — Medium: config-only alternative still cannot execute the MCP package (R4)

Reference: builder report `132–135`.

Reproduction performed without starting an MCP/browser: read PID 4034's PATH into memory; invoke the flake's absolute `npx` with `--offline --yes @playwright/mcp@0.0.86 --version`, in Project, with only that PATH, HOME and the resolved `CHROMIUM_EXECUTABLE_PATH`.

Expected from the proposed alternative: package can execute once absolute npx and browser path are provided.

Actual:

```text
absolute npx --version, service PATH:                    exit 0, 11.19.1
absolute npx --offline --yes @playwright/mcp@0.0.86
  --version, service PATH plus browser variable:         exit 127
  env: 'node': No such file or directory
same package-version check with Node bin prepended:      exit 0, Version 0.0.86
```

The Nix `npx` itself has an absolute patched Node shebang, but the package launcher has `#!/usr/bin/env node` (`~/.npm/_npx/d6c95a2c1e52845a/node_modules/@playwright/mcp/cli.js:1`). Absolute npx alone is insufficient for its child executable.

Correction: remove this unnecessary alternative, or explicitly include Node availability on the child PATH and qualify browser launch as untested. Keep the supported primary recommendation. No implementation change is requested.

### F2 — Medium: second-stage browser explanation exceeds the evidence (R3)

References: builder report `9–26,98–107,172–173`.

Reproduction/inspection:

1. PID 4034 has neither `CHROMIUM_EXECUTABLE_PATH` nor **any** `PLAYWRIGHT_*` variable, including `PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD`.
2. Config uses `{env:CHROMIUM_EXECUTABLE_PATH}`. Its absence explains the empty argument, not failure to spawn npx.
3. Cached pinned Playwright `playwright-core/lib/coreBundle.js` reads `PLAYWRIGHT_MCP_EXECUTABLE_PATH` at `75475`, merges CLI overrides afterward at `75216–75224`, and handles an absent explicit executable through fallback selection. Its download-skip checks at `34505–34519` and `77392–77406` concern installation paths, not a general prohibition on launching cached browsers.
4. Default browser caches `~/.cache/ms-playwright` and the package's `.local-browsers` directory are absent. No browser was launched.

Expected: distinguish the confirmed missing explicit browser selection from a predicted next failure and accurately attribute any prediction.

Actual: report says the empty path “would break” launch because a flake variable “blocks” fallback, although that variable is not in the failing service environment. A missing default browser is a plausible subsequent problem here, but that causal explanation is not established. Also, cwd `/home/lpbigfish`, current systemd parent and Alacritty cgroup establish process context, not the exact historical CLI invocation; “demonstrably spawned as a child of the invoking CLI” was not observed.

Correction: retain the confirmed PATH/variable findings; label later browser behavior unexecuted, explain the risk of unintended fallback/missing compatible browser, and describe historical startup as inference. The exported `PLAYWRIGHT_MCP_EXECUTABLE_PATH` is consumed by the MCP package, not necessarily an unused redundancy. The new restart's inheritance mechanism can now cite the V2 source below rather than historical-parentage inference.

### F3 — Low: credential relevance was not answered explicitly (R2)

Reference: builder report `51–85,139–144`.

Expected: original assignment explicitly asks about required environment variables **or credentials**.

Actual: report explains keeping credentials private but never states whether any login/key is needed for this component. The configured server is local stdio, not a remote OAuth MCP. Nothing in this command requires OpenAI/Z.AI authentication. Those README provider-login instructions are separate from local Playwright execution.

Correction: explicitly state that no API key/provider login/MCP OAuth is required for this configured local Playwright server; public npm availability/cache and local tool/browser dependencies are the relevant prerequisites. Do not inspect credential stores to add this statement.

### F4 — Low: repair instructions are incorrectly assigned to the verifier (R4)

References: builder report `120,179–186`.

Expected: diagnosis/recommendation only; T2 must not restart, reconnect, or repair anything.

Actual: “T2 can run these” and “Then apply the R4 commands” request forbidden service changes; the LiveView-style journey is irrelevant because no app exists. These instructions were ignored as required by T2's authoritative handoff.

Correction: make recovery steps a future, user-authorized action, not a prerequisite for this verifier. Warn that restarting a shared service interrupts active work/processes; schedule it appropriately.

## Independent evidence and checks run

All runtime shell checks entered the flake via `nix develop path:. -c …`. Node heredocs were inline inspection/version probes, not saved scripts. Only this report was intentionally written.

Inspection limitation: the project opencode.json was read in full (it contains no credential values), rather than extracting just its MCP fields. No global/service configuration was dumped. This was broader output than T2's requested targeted-config extraction; subsequent private configuration/log/environment inspection used allowlisted outputs.

### C1 — Baseline, installed versions, valid CLI commands

Actual commands included:

```sh
nix develop path:. -c bash -c '… git rev-parse --show-toplevel; git rev-parse --short HEAD; git branch --show-current; git status --porcelain; git diff --stat; git diff --cached --stat; … command -v opencode node npx chromium; opencode --version; node --version; npx --version; chromium --version; … opencode service --help; opencode service restart --help; … opencode service status'
nix develop path:. -c bash -c '… opencode service get --help; opencode service set --help; … npx --yes @playwright/mcp@0.0.86 --version; … ps -p 4034,15517 -o pid,ppid,lstart,comm; … test ! -f mix.exs && echo "no mix.exs"'
```

Results: repository root `/home/lpbigfish/Projects/VIS`, branch main, HEAD `580a728`; staged five additions, unrelated two parent deletions and untracked entries match the supplied baseline. OpenCode `v2.4.1`; Node `v24.22.3`; npx/npm `11.19.1`; Chromium `158.0.8127.88`; MCP `Version 0.0.86`. All executables resolve inside `/nix/store`. Service status `http://127.0.0.1:49374`. `restart` exists; only its help was run.

One cosmetic check error: Bash rejected marker calls of the form `printf "-- …"` as options; subsequent individual checks still ran. A wrapper-text probe encountered a binary wrapper and emitted binary data, not usable source evidence. Neither is counted as a successful source inspection; version-matched upstream source was used instead.

### C2 — Actual process context and config overrides

Actual invocation: `nix develop path:. -c node --input-type=module <<'JS' … JS`. Used `fs.readFileSync('/proc/<pid>/environ')` and emitted only allowlisted non-secret browser/config/XDG keys, inline-config presence booleans and PATH executable-membership results. Did not dump raw environment or arbitrary process arguments.

```text
service PID 4034: exe …opencode-2.4.1/bin/.opencode-wrapped
  cwd /home/lpbigfish; PPid 1894; started Nov 30 11:34:14 local
  PATH entries 10; executable matches node=[], npx=[], chromium=[]
  HOME present; IN_NIX_SHELL and browser variables absent
  OPENCODE_CONFIG / OPENCODE_CONFIG_DIR / inline content overrides absent
  XDG_CONFIG_HOME / XDG_DATA_HOME / XDG_STATE_HOME overrides absent
  cgroup …/app-gnome-Alacritty-2808.scope
client PID 15517: cwd Project; IN_NIX_SHELL=impure
  PATH entries 59; flake Node/npx/Chromium found
  CHROMIUM_EXECUTABLE_PATH and PLAYWRIGHT_MCP_EXECUTABLE_PATH set
```

Browser path is `/nix/store/3h8q14bfmf6wckxbkzgwvgqqpkqn4iqx-chromium-158.0.8127.88/bin/chromium`; Node bin is `/nix/store/8prd4qbj9hrbj4zp0afyz5w6kdjrf3fn-nodejs-24.22.3/bin`.

The same heredoc enumerated every ancestor through `/`, probing both direct and `.opencode` JSON/JSONC forms. Only Project/opencode.json exists. Global directory entries are `cli.json`, `service.json`; `/etc/opencode` is absent. No global personal-project overlay directory exists there.

### C3/C4 — Dependencies and persisted service settings

`nix develop path:. -c node --input-type=module` inspected the installed package derivation using `nix-store -q --deriver` and `nix derivation show`, filtering outputs to source URL/version/patch metadata. Installed package source is tag `v2.4.1`; there are no source patches and postPatch only changes build-script/schema-generation behavior. Installed source tree is not locally retained.

Parsed `~/.config/opencode/service.json` in memory; emitted **keys/presence only**, never password values: it contains only the `password` key, no `env` override. This matters because persisted service env would override caller values during service startup. No service registration or auth store was read.

### C5 — Targeted existing logs

Actual invocation: flake Node heredoc reading `~/.local/share/opencode/log/opencode.log`, selecting only `mcp connect failed` entries for playwright/webtools/elixir_lsp, and emitting line number/time/run/role/server/directory plus error/command-match booleans. No raw surrounding logs were printed.

| Log line | UTC time | Result |
| --- | --- | --- |
| 3948 | 2026-11-30T10:50:29.831Z | playwright `NotFound: ChildProcess.spawn`, exact reported command including empty path |
| 4066 | 2026-11-30T11:04:12.640Z | same |
| 4145 | 2026-11-30T11:07:32.877Z | same |

All have `run=63911907`, `role=server`, directory Project. Corroborating failures: webtools at 3951/4047/4067/4146, elixir_lsp at 3952. A second targeted pass found exactly the three playwright server entries above, all failures. This does not prove every possible older/rotated log contains no success.

### C6 — Discriminating spawn/version probes

Actual invocation: flake Node heredocs using `cp.spawnSync`, with service PATH copied into memory and only HOME/browser-path variables added; cwd Project. No MCP handshake or browser interaction.

* `spawnSync('npx', ['--version'], …service PATH…)` → `error.code=ENOENT`, no child exit status.
* Absolute flake npx `--version` under that PATH → exit 0, `11.19.1`.
* Absolute flake npx `--offline --yes @playwright/mcp@0.0.86 --version` under that PATH + browser env → exit 127, `env: 'node': No such file or directory`.
* Same package-version command with flake Node bin prepended to PATH → exit 0, `Version 0.0.86`.

These distinguish failure to find npx from a later script-interpreter dependency; they do not test Chromium launch.

### C7 — Final tree preservation check

Actual commands via a flake Node heredoc: `git hash-object <file>` versus `git rev-parse :Project/<file>` for AGENTS.md, README.md, flake.lock, flake.nix, opencode.json; all equal. `git diff --exit-code -- AGENTS.md README.md flake.lock flake.nix opencode.json .envrc .gitignore` → 0. `git status --porcelain` unchanged from C1. `/proc/4034` still exists; no mix.exs.

## V2 documentation/source verification of the primary fix

Fetched official pages: <https://opencode.ai/docs/config>, <https://opencode.ai/docs/mcp-servers>, <https://opencode.ai/docs/troubleshooting>, <https://opencode.ai/docs/cli>, <https://opencode.ai/docs/build/client>. Used version-tagged source from the official repository, not V1 guidance. Source URLs use base `https://github.com/anomalyco/opencode/blob/v2.4.1/`:

* `packages/cli/src/commands/handlers/service/restart.ts:10–15`: obtains service options, stops, ensures replacement.
* `packages/cli/src/services/service-config.ts:137–151`: saved env supplied in options; excludes XDG_STATE_HOME.
* `packages/client/src/effect/service.ts:45–66`: ensure reuses a healthy compatible service; new contenders receive env.
* `packages/client/src/service-contender.ts:14–24`: detached child spawned with `{ ...process.env, ...env }`.
* `packages/cli/src/server-process.ts:79–80`: service startup also overlays persisted env.
* `packages/core/src/mcp/stdio.ts:27–35,103–107`: local stdio MCP spawn extends the host/server environment.
* `packages/core/src/config/variable.ts:27–32`: unset environment substitution becomes empty.

Consequently, a **future authorized** `cd Project; nix develop path:.; opencode service restart; opencode service status` is a valid primary recommendation for the observed environment, assuming no competing old-environment client wins startup. Merely starting another flake client while PID 4034 remains healthy reuses its bad environment. This is not a config-hot-reload repair.

Recovery must subsequently confirm the actual new service's PATH/browser values, current MCP connected state, and a successful browser action; absence of a fresh failure log alone is insufficient. No such recovery was attempted here.

## Unavailable/out-of-scope checks and regression risks

* No restart, stop/start, service env configuration, MCP reconnect, isolated server, handshake, browser launch, rendered-page/Webtools inspection, or screenshots. Intentionally not requested/authorized. No browser artifact paths exist.
* No Mix compilation/ExUnit/LiveView/responsive journeys: no application or mix.exs exists and this is a tooling investigation. Elixir/Playwright/Webtools skills/tools were not needed for these non-browser inspections.
* No independent fresh npm-network/download test; package version succeeds from available installation/cache.
* No proof of historical startup command beyond current context/logs; source shows default behavior, not an execution trace of that historical launch.
* Restart affects the shared service and running work; coordinate before applying. Persisted env overrides, concurrent clients, later plain-shell starts, browser sandbox/runtime compatibility, and flake changes can affect recovery. Browser-version output is not proof of browser launch.
* The sibling elixir_lsp missing-binary report is not repaired or fully investigated.

Only `.opencode/work/reports/verifier-full-1.md` is the verifier-authored deliverable. Findings F1–F4 remain open for builder report correction and independent recheck; no application/configuration fix is authorized.
