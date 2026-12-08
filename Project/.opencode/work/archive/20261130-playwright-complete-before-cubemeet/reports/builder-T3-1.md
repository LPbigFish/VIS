# builder-T3-1 — Canonical corrected diagnostic report (supersedes builder-T1-1.md)

- Task T3, attempt 1. Corrects T1 deliverable per independent FAIL findings F1–F4 in
  `.opencode/work/reports/verifier-full-1.md`; addresses R1–R5 of
  `.opencode/work/assignment.md`.
- This report is **report-only**: no application, project/global config, service
  environment, restart, or reconnect was touched. `builder-T1-1.md` is retained unchanged
  as history; this document supersedes it where they differ.
- Workspace `/home/lpbigfish/Projects/VIS/Project`, branch `main`, HEAD `580a728`.
- Evidence provenance: findings observed directly in T1 are marked **[T1]**; findings
  established by the independent T2 verification are marked **[T2:xx]** (report/check
  reference) and are attributed, not re-run. No new diagnostic probes were executed this
  attempt; the only command run was a `git status --porcelain` tree-preservation check.

## Root cause (confirmed)

The shared OpenCode **background service** (PID 4034, v2.4.1, server run `63911907`)
operates in an environment without the flake's toolchain: no `node`, `npx`, or `chromium`
on its PATH (10 entries) and no browser variables. Local stdio MCP servers are spawned by
that service process and extend its environment [T2:C6 source `packages/core/src/mcp/stdio.ts:27–35,103–107`; T1 `/proc` checks], so two independent defects follow:

1. **Spawn failure (confirmed):** `spawn("npx", …)` cannot resolve on the service PATH —
   reproduced as `error.code=ENOENT` with no child exit status [T2:C6] — surfaced by
   OpenCode as `NotFound: ChildProcess.spawn (npx --yes @playwright/mcp@0.0.86 …)`.
   The MCP package never started; no browser stage was ever reached. Cross-server
   correlation confirms command lookup as the cause: `webtools` (`npx …`, no env
   substitution) and `elixir_lsp` (`mcp-language-server …`) fail identically
   [T1 log grep; T2:C5 lines 3951/4047/4067/4146 and 3952], and the spawn cwd (the project
   directory) exists. The package pin itself is valid: `npx --yes
   @playwright/mcp@0.0.86 --version` → `Version 0.0.86`, exit 0 inside the flake [T1; T2:C1].
2. **Empty executable path (confirmed):** `CHROMIUM_EXECUTABLE_PATH` is unset in the
   service environment; official V2 config behavior (and `packages/core/src/config/variable.ts:27–32`)
   substitutes an **empty string** for an unset `{env:VAR}`, producing the
   `--executable-path  --output-dir` double space in the exact logged command
   [T1 log lines 3948/4066/4145; T2:C5].

**Historical startup — inference, not observation:** the service's cwd `/home/lpbigfish`,
its systemd `--user` parentage, and cgroup `app-gnome-Alacritty-2808.scope` establish
process **context** [T1; T2:C2] consistent with an auto-start from a plain (non-flake)
terminal session, but the exact historical CLI invocation was not observed and is not
claimed here. What matters and is observed: the running service demonstrably lacks the
flake environment while the interactive client demonstrably has it
(client PID 15517: `IN_NIX_SHELL=impure`, 59-entry PATH containing flake
node/npx/chromium, both `CHROMIUM_EXECUTABLE_PATH` and `PLAYWRIGHT_MCP_EXECUTABLE_PATH`
set) [T1; T2:C2].

**Later browser launch — unexecuted, correctly framed (F2):** the confirmed facts are the
missing explicit browser selection (empty `--executable-path`) and the missing PATH
entries. No prediction that the browser "must fail because a skip-download variable
blocks fallback" is made here: `PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD` is **absent** from the
failing service environment (which has no `PLAYWRIGHT_*` variables at all) [T2:F2.1], and
the cached package's download-skip checks concern installation paths, not launching
cached browsers [T2:F2.3, `playwright-core/lib/coreBundle.js:34505–34519,77392–77406`].
The accurate residual risk, explicitly labeled **unexecuted**: with no valid
`--executable-path`, the MCP's absent-explicit-executable handling falls back to
selection [T2:F2.3, `coreBundle.js:75475,75216–75224`], and no default browser cache
(`~/.cache/ms-playwright`) nor `.local-browsers` directory exists [T2:F2.4] — so an
unintended-fallback / missing-compatible-browser outcome is plausible, but unproven and
irrelevant until the spawn itself succeeds. Note the flake-exported
`PLAYWRIGHT_MCP_EXECUTABLE_PATH` **is consumed by the MCP package**
[`coreBundle.js:75475`], so exporting it in the service environment is meaningful, not
redundant.

## R1–R5 coverage

### R1 — Effective configuration and command [preserved from T1, independently confirmed]

Sole discovered config source: `Project/opencode.json`. Absent, checked by both attempts:
direct and `.opencode/opencode.json(c)` forms for every ancestor through `/`, global
`~/.config/opencode/opencode.json(c)` (directory holds only `cli.json`, `service.json`),
`/etc/opencode`, and inline/directory overrides (`OPENCODE_CONFIG`,
`OPENCODE_CONFIG_DIR`, inline content, XDG overrides — all absent from the service env)
[T2:C2]. `~/.config/opencode/service.json` contains no persisted env override (keys/
presence only were parsed; no values emitted) [T2:C4]. Effective playwright command =
`opencode.json:143–158`, and the logged failing command matches it byte-for-byte
including the empty substitution [T1; T2:C5].

### R2 — Startup/loading, environments, dependencies, credentials

- Versions [T1; T2:C1]: OpenCode v2.4.1; Node v24.22.3; npx/npm 11.19.1; Chromium
  158.0.8127.88; `@playwright/mcp` 0.0.86 (pin resolves, exit 0). All executables resolve
  inside `/nix/store` when inside the flake; outside it `node`/`npx`/`chromium` are not
  found.
- Service (PID 4034): PATH 10 entries with zero `node`/`npx`/`chromium`; `IN_NIX_SHELL`
  and browser variables absent; `CHROMIUM_EXECUTABLE_PATH` unset [T1 `/proc`; T2:C2].
- Client (PID 15517): flake environment present (see above) [T1; T2:C2].
- Logs: exactly three playwright server failures (`run=63911907`, `role=server`,
  `directory=Project`) at `2026-11-30T10:50:29.831Z`, `11:04:12.640Z`, `11:07:32.877Z`
  (log line refs 3948/4066/4145) [T1; T2:C5]. No logged success in the checked log; note
  this does not rule out unexamined/rotated logs [T2:C5 caveat].
- **Credentials (F3, explicit):** this configured Playwright MCP is a **local, public
  stdio server** (`npx @playwright/mcp`); it requires **no API key, no OpenCode provider
  account/login, and no MCP OAuth**. Nothing in the configured command performs
  authentication. The README's provider-login instructions concern model providers and
  are separate from this component. Relevant prerequisites are only: the package itself
  (public npm/cache), the Node toolchain on the service PATH, and a browser executable.
  No credential store, auth store, or service-registration content was read to establish
  this — none was needed.
- Startup/loading model [official V2 docs + T2 source]: client and background server are
  separate; the service owns session/MCP/tool execution; config file edits hot-reload,
  but no config reload injects environment into an already-running service process.

### R3 — Cause explanation, facts vs predictions

Confirmed: (1) spawn ENOENT for `npx` on the service PATH [T2:C6]; (2) empty
`--executable-path` from unset-variable substitution [T2 source `variable.ts:27–32` +
logged command]; (3) the two are distinct defects with one shared root (service env
lacking the flake environment). Inference (labeled): historical startup context.
Unexecuted (labeled): any actual browser-launch stage, including fallback behavior.

### R4 — Primary recommendation and required recovery checks (F1, F4)

**Primary fix — future, USER-authorized action only.** Supported by version-matched V2
source [T2]: `service restart` stops and ensures a replacement (`restart.ts:10–15`); the
contender is a detached child spawned with `{ ...process.env, ...env }`
(`service-contender.ts:14–24`), i.e. the caller's shell environment; persisted env would
be overlaid (`server-process.ts:79–80`, `service-config.ts:137–151`) but **none is
persisted here** (`service.json` has no `env` key) [T2:C4]. A healthy compatible service
is otherwise **reused** (`client/effect/service.ts:45–66`) — so merely opening a new
flake-shell client does **not** repair the running daemon; only a restart does.

```sh
cd /home/lpbigfish/Projects/VIS/Project
nix develop path:.
opencode service restart
opencode service status
```

**Warning (must accompany any execution):** restarting the shared service interrupts the
daemon and all work running through it (active sessions, agents, background jobs).
Schedule at a safe point with user authorization. These are **not** directives to any
verifier or subagent, and no LiveView/app journey is relevant (no application exists).

**Post-restart verification — all required; absence of new failure logs alone is
insufficient:**
1. New daemon PID (≠4034) is running: `opencode service status` healthy.
2. Actual new-service environment: allowlisted `/proc/<pid>/environ` shows flake PATH
   membership for `node`/`npx`/`chromium` and `CHROMIUM_EXECUTABLE_PATH` set.
3. Actual current MCP connected state: `/mcps` in the TUI or `opencode mcp list` shows
   playwright **connected** (not merely "no new failure").
4. A successful browser action through the playwright MCP (e.g. a headless navigation
   returning rendered content). `chromium --version` output alone is not proof of a
   browser launch.

**Removed alternatives (F1):** the T1 "config-only" alternatives are deleted as broken:
- Absolute-nix-store `npx` in `command`: **fails in practice** — the absolute npx runs
  (exit 0, 11.19.1) but the package launcher is `#!/usr/bin/env node`
  (`~/.npm/_npx/d6c95a2c1e52845a/node_modules/@playwright/mcp/cli.js:1`), so under the
  service PATH the package exits 127 with `env: 'node': No such file or directory`;
  it succeeds only when the flake Node bin is prepended [T2:C6, F1 reproduction].
- `nix develop path:. -c npx …` wrapper command: unnecessary once the primary fix is
  applied; adding it would be redundant complexity around an already-supported repair.
Config-side hot reload cannot fix this class of failure: the defect is the running
process environment, not configuration content.

**Recovery caveats:** a concurrently or later started plain-shell service could win
startup and reintroduce the bad environment; flake changes alter store paths; browser
sandbox/runtime compatibility under the service environment is untested. None of these
materialized in current observation (no persisted overrides found) [T2:C4].

### R5 — Credentials and tree preservation [preserved]

No credential values, raw global/service configs, full environment dumps, full logs,
auth stores, or service registration content were emitted by T1 or T2 (T2 parsed
`service.json` to key/presence only) [T1; T2:C4/C7]. Baseline preserved: this attempt
verified `git status --porcelain` still shows exactly the five staged additions
(`Project/AGENTS.md`, `README.md`, `flake.lock`, `flake.nix`, `opencode.json`), the two
unrelated parent deletions (`cv1.md`, `diagrams/Untitled.png`), and untracked
(`.envrc`, `.gitignore`, `.opencode/`) — unchanged. Only this report was written.

## F1–F4 resolution summary

| Finding | Resolution in this report |
| --- | --- |
| F1 broken config-only alternatives | Removed both (absolute-npx, wrapper); T2's exit-127 `env: 'node'` proof cited; only the restart-in-flake primary fix retained. |
| F2 unsupported browser-failure claim | Dropped. Later browser launch labeled unexecuted; risk restated as unintended fallback / missing compatible browser (no default cache present); no claim ties it to `PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD` (absent from the failing service). Historical startup downgraded to context/inference. `PLAYWRIGHT_MCP_EXECUTABLE_PATH` noted as consumed by the MCP package. |
| F3 credential relevance unstated | Explicit: no API key, provider login, or MCP OAuth required for this local public stdio server; README provider auth is separate; no credential stores read. |
| F4 repair assigned to verifier | Recovery commands are user-authorized future actions with an explicit shared-service interruption warning; verification steps demand real connected state and a successful browser action, not log absence; no LiveView journey; verifier not directed to repair. |

## Checks performed this attempt and limits

- Run this attempt: `git status --porcelain` (tree preservation). Everything else cites
  T1 observations or T2's independent checks; nothing was re-probed, per handoff.
- Not executed anywhere in this assignment: service restart/stop, MCP reconnect, config
  writes, browser launch, credential reads, npm network tests, historical startup
  trace. **The recovery remains unexecuted** — the diagnosis is confirmed; the fix is
  recommended, not claimed complete.
- Sibling note (unchanged, out of scope): `elixir_lsp` needs `mcp-language-server`/`elixir-ls`,
  which the flake does not provide; it will still fail after the primary fix until that
  gap is addressed separately.

## Handoff

Accept this as the corrected canonical diagnostic deliverable for T2's F1–F4. If recovery
is later authorized: apply the R4 commands at a safe point, then run verification steps
1–4 in order and require all four to pass. Recheck R5 via `git status --porcelain` and by
confirming historical reports (including `builder-T1-1.md` and `verifier-full-1.md`)
remain byte-unchanged.
