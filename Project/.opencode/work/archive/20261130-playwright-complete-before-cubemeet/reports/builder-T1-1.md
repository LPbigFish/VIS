# builder-T1-1 — Read-only Playwright MCP `NotFound: ChildProcess.spawn` investigation

- Task T1, attempt 1. Requirements R1–R5. No dependencies.
- Workspace `/home/lpbigfish/Projects/VIS/Project`, branch `main`, HEAD `580a728`.
- Write ownership respected: this report is the only file created/modified. No config, daemon, service, or workflow change was made.

## Verdict (root cause)

The shared OpenCode **background service** was auto-started from a plain GNOME Alacritty
terminal (systemd user scope `app-gnome-Alacritty-2808.scope`, cwd `/home/lpbigfish`),
**outside any `nix develop` shell**. Local MCP servers are spawned as children of that
service process, so they inherit the service's environment, not the interactive shell's.
That environment lacks two things at once:

1. **`npx` is not on the service's PATH** → `ChildProcess.spawn("npx", …)` fails
   immediately with ENOENT, surfaced by OpenCode as
   `NotFound: ChildProcess.spawn (npx --yes @playwright/mcp@0.0.86 …)`.
   `@playwright/mcp` never started; the later Chromium launch never happened. `NotFound`
   is about command lookup, not the browser.
2. **`CHROMIUM_EXECUTABLE_PATH` is unset in the service environment** → per official V2
   config docs, `{env:VAR}` with an unset variable substitutes an **empty string**,
   producing the `--executable-path  --output-dir` (double space) seen in the error.
   This is a second, independent defect that would break the browser launch even after
   PATH is fixed (empty `--executable-path` would push `@playwright/mcp` toward its
   bundled-browser fallback, which `PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD=1` in the flake
   blocks).

Fixing only the empty path would not help; fixing only PATH would leave the empty path.
The single minimal repair is restarting the shared service **from inside the flake shell**
so it inherits both. `nix develop; opencode` alone does *not* repair an already-running
service (the client merely attaches to it); the service must be restarted.

## Evidence by requirement

### R1 — Effective config and command

- Only one config source exists: `Project/opencode.json`. Confirmed absent: global
  `~/.config/opencode/opencode.json(c)` (directory holds only `cli.json`, `service.json`),
  ancestor configs at `/home/lpbigfish`, `/home/lpbigfish/Projects`,
  `/home/lpbigfish/Projects/VIS` (direct and `.opencode/` forms), and `/etc/opencode`.
  No override sources.
- Effective playwright command = `opencode.json:143-158`:
  `npx --yes @playwright/mcp@0.0.86 --headless --isolated --browser chromium
  --executable-path {env:CHROMIUM_EXECUTABLE_PATH} --output-dir .opencode/work/artifacts`.
  The log error string matches this command byte-for-byte including the empty
  substitution — direct confirmation of what the server actually attempted.
- Flake export: `flake.nix:78` `CHROMIUM_EXECUTABLE_PATH = chromium;` (line 23
  `lib.getExe pkgs.chromium`), plus `PLAYWRIGHT_MCP_EXECUTABLE_PATH` (79, unused by this
  config), `PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD=1` (80). `.envrc` = `use flake` (direnv).

### R2 — Startup/loading, environments, dependencies

- Processes: service PID 4034 `…opencode-2.4.1/bin/.opencode-wrapped serve --service`,
  started 2026-11-30 11:34:14 local (10:34Z) by systemd `--user` (parent PID 1894),
  cwd `/home/lpbigfish`; client PID 15517 cwd `…/VIS/Project`.
- Service environment (`/proc/4034/environ`, allowlisted keys only): 97 vars,
  **0 matches** for `CHROMIUM|PLAYWRIGHT`; PATH (10 entries) membership check found
  **no** `node`, `npx`, `chromium` in any entry.
- Client environment (`/proc/15517/environ`, allowlisted keys only): `IN_NIX_SHELL=impure`,
  `CHROMIUM_EXECUTABLE_PATH=/nix/store/3h8q14bf…-chromium-158.0.8127.88/bin/chromium`,
  `PLAYWRIGHT_MCP_EXECUTABLE_PATH` (same) — i.e. the interactive shell was inside the
  flake, the service was not. This client-vs-server split is the whole failure.
- Service healthy: `opencode service status` → `http://127.0.0.1:49374` (no restart
  performed, per constraints).
- Toolchain inside `nix develop path:.` (verified): `npx` 11.19.1 and `node`
  (`…-nodejs-24.22.3/bin`), `chromium` 158.0.8127.88, flake vars exported,
  `IN_NIX_SHELL=impure`. Outside the shell: `node`/`npx`/`chromium` all "command not
  found"; `opencode` 2.4.1 present via `~/.nix-profile/bin`.
- Package pin valid: `npx --yes @playwright/mcp@0.0.86 --version` → `Version 0.0.86`,
  exit 0 (run inside the shell); npx cache `~/.npm/_npx` populated (19M). Network/cache
  dependency is fine once `npx` itself can spawn.
- Logs (`~/.local/share/opencode/log/opencode.log`, targeted grep only): server run
  `run=63911907` logged `mcp connect failed server=playwright … NotFound:
  ChildProcess.spawn (npx --yes @playwright/mcp@0.0.86 --headless --isolated --browser
  chromium --executable-path  --output-dir .opencode/work/artifacts)` at
  `2026-11-30T10:50:29Z`, `11:04:12Z`, `11:07:32Z` (`role=server`,
  `directory=/home/lpbigfish/Projects/VIS/Project`). All three belong to the **current**
  service instance (log timestamps are UTC; service started 10:34Z). No successful
  playwright connect ever logged (3 `server=playwright` lines, all failures).
- **Discriminating correlation**: the same log shows identical `NotFound:
  ChildProcess.spawn` for `webtools` (`npx --yes @bschauer/webtools-mcp-server@1.8.0`,
  no env substitution at all) and `elixir_lsp` (`mcp-language-server …`). Three different
  binaries, one shared cause: none exist on the service's PATH. This rules out the empty
  `--executable-path` argument, the cwd (log shows the project directory, which exists),
  and the package pin as the spawn-failure cause.

### R3 — Confirmed vs inferred

Confirmed (direct observation):
1. Service env lacks `npx` on PATH and lacks the chromium var (read from `/proc`).
2. Failure is at spawn of the interpreter, before `@playwright/mcp` ran (cross-server
   correlation above; log lines quoted).
3. Empty `--executable-path` results from unset-var substitution (official config docs:
   "If the environment variable is not set, it will be replaced with an empty string";
   matches the error string).
4. Client shell had the flake env; service did not.

Inferred (stated as such):
- Restarting the service from inside `nix develop` will give the new service the flake
  PATH and env, fixing playwright and webtools together. Basis: the current service was
  demonstrably spawned as a child of the invoking CLI inside the Alacritty scope and
  inherited that session's env/cwd; the same inheritance must apply from a flake shell.
  Not executed — restart was out of my permitted actions.
- Official V2 troubleshooting docs (per the loaded skill): client and background server
  are separate; config file edits hot-reload, but **no config reload can inject env vars
  into the already-running service process**. Hence the service restart is required, and
  `nix develop; opencode` alone is insufficient while the old service lives.

### R4 — Recommended minimal fix and verification

Recommended (do from a terminal in the project root):

```sh
cd /home/lpbigfish/Projects/VIS/Project
nix develop            # direnv works too (.envrc: use flake)
opencode service restart
opencode service status    # expect a healthy http://127.0.0.1:<port>
```

Then verify (T2 can run these):
1. `pgrep -f 'serve --service'` → new PID (≠4034).
2. `tr '\0' '\n' </proc/<pid>/environ | grep -E '^(CHROMIUM_EXECUTABLE_PATH|IN_NIX_SHELL)='`
   → flake vars present.
3. Membership check for `npx` over the new service's PATH → found under
   `…-nodejs-24.22.3/bin/npx`.
4. Open a session, trigger the playwright MCP (e.g. `/mcps` in the TUI shows connected;
   or any browser-tool use), then
   `grep 'server=playwright' ~/.local/share/opencode/log/opencode.log | tail` → no new
   `status.status=failed`; substitution no longer empty.
5. Optional browser journey via the playwright skill (headless chromium from nix).

Alternatives, with caveats (not recommended as primary):
- Config-only: absolute store-path `npx` in `command` plus an `environment` block with
  the resolved chromium path on the playwright server. Breaks on every flake update
  (store paths change), and does not fix `webtools`/`elixir_lsp`.
- Wrapping the command in `nix develop path:. -c npx …`: env-independent but heavier and
  again playwright-only.

### R5 — Credentials, scope, tree preservation

- No credentials exposed: no global/service config contents dumped (`service.json` never
  read), only allowlisted env keys printed, log access was targeted greps (no full-log
  dump; a credential-update log line near the tail was excluded from this report), no
  auth stores, no process command-line/env dumps beyond the allowlist.
- No repairs applied: config untouched, service not restarted/stopped/reconfigured, no
  MCP reconnect forced.
- Tree preserved: `git status --porcelain` confirms staged additions
  (`Project/AGENTS.md`, `README.md`, `flake.lock`, `flake.nix`, `opencode.json`),
  unrelated deletions (`cv1.md`, `diagrams/Untitled.png`), untracked (`.envrc`,
  `.gitignore`, `.opencode/`) — all as before. Changed files: only this report.

## Commands run (all read-only or harmless version checks)

`ps` discovery; `/proc/<pid>/environ` allowlisted extraction (service 4034, client 15517,
parent 1894 read attempted — parent unreadable and not needed); `readlink` cwd/exe;
service-PATH membership lookups; targeted `grep` on `~/.local/share/opencode/log/opencode.log`;
`systemctl --user status 4034` (scope identification only); `opencode --version`;
`opencode service status`; `nix develop path:.` version checks (`node/npx/chromium`,
flake vars, `chromium --version`, `npx --yes @playwright/mcp@0.0.86 --version`);
`ls /etc/opencode`; ancestor config existence checks; `git status --porcelain`.
Doc fetch: <https://opencode.ai/docs/config> (locations, precedence, `{env:}` empty-string
behavior, MCP hot-reload context).

## Limits / not tested

- `opencode service restart` from the flake shell — **recommended, not executed**
  (forbidden for T1). The end-to-end recovery is therefore unverified; the inheritance
  mechanism behind it is inferred from observed parentage, not directly observed.
- No isolated MCP handshake was attempted for playwright (would have failed identically
  and risks disruptive reconnects; spawn impossibility is already proven from `/proc`).
- npm network reachability not probed beyond the successful cached/online `npx … --version`.
- Whether OpenCode ever consumes `PLAYWRIGHT_MCP_EXECUTABLE_PATH` (flake exports it;
  the project config only reads `CHROMIUM_EXECUTABLE_PATH`) — untested, harmless redundancy.
- Out-of-scope sibling note: `elixir_lsp` will **still** fail after the recommended fix —
  `mcp-language-server` and `elixir-ls` are not provided by the flake (absent even inside
  `nix develop`). Same NotFound mechanism, different missing dependency; flagged for the
  orchestrator, not investigated further.

## Handoff for verification (T2)

Reproduce the diagnosis: confirm service PID env via `/proc` (no chromium vars, no npx on
PATH), the three failure log lines for `run=63911907`, the single config source, and the
in-shell toolchain. Then apply the R4 commands, run the R4 verification steps 1–5, and
confirm a real playwright browser journey works with LiveView-style post-interaction
checks. Confirm R5 by `git status --porcelain` unchanged plus this report being the only
new file.
