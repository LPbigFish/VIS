# builder-T4-1 — Canonical addendum amending T3 per verifier-full-2 F5 (R4 only)

**Canonical deliverable: `builder-T3-1.md` AS AMENDED BY this addendum.** All T3 content
remains authoritative except the two statements below; historical files (T1, T3,
verifier-full-1/2) are unchanged. Report-only; no probes run, no config/service change,
no restart/reconnect; baseline edits preserved.

1. **T3 lines 119–120 ("only a restart does") — narrowed (F5):** opening a new flake
   client or reloading the unchanged configuration does **not** replace the existing
   daemon's inherited environment; replacing that environment is achieved only by
   restarting the service. Scope: the daemon's own environment only — this is not a
   universal statement about possible MCP repairs.
2. **T3 lines 153–154 ("Config-side hot reload cannot fix this class of failure") —
   replaced (F5):** a *changed* MCP configuration can supply a newly spawned MCP child's
   command/environment, so configuration-based recovery of these missing child values is
   not generally impossible [verifier-full-2 F5: `packages/core/src/mcp/stdio.ts:27–35,103–107`
   passes the server config's environment to the child with `extendEnv: true`;
   `config/plugin/mcp.ts:24–30` reloads MCP config on `config.updated`; verifier-full-1 C6
   shows a child PATH containing Node flips the package check from exit 127 to 0]. No
   such alternative is recommended, implemented, or tested here, and adding
   `{env:CHROMIUM_EXECUTABLE_PATH}` to a child environment would not retroactively change
   the parent's already-substituted argument.
3. **Recommendation unchanged:** the chosen fix remains a future, user-authorized
   restart from the flake (`cd Project; nix develop path:.; opencode service restart;
   opencode service status`) with T3's shared-service interruption warning, its required
   recovery checks (new daemon env/PATH, actual connected state, successful browser
   action), its no-credentials assessment, and its unexecuted-recovery caveat — all
   preserved by reference, unexecuted.
