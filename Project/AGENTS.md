# Phoenix project workflow

Use the configured `orchestrator` primary agent for every implementation assignment.
It plans work, records minimal state in `.opencode/work/` (`assignment.md`,
`progress.md`), and dispatches native `builder` / `verifier` subagents; only the
orchestrator launches subagents. Builder implements; verifier independently checks
at meaningful milestones and again over the complete assignment.

Records: `assignment.md` holds the user's prompt plus verbatim amendments;
`progress.md` holds a requirement→task→evidence table; workers write bounded
reports (≤40 lines) in `.opencode/work/reports/`. Small scoped amendments may be
tracked as a progress.md entry without a separate task handoff file; use handoff
files for larger bounded tasks. Read records before resuming work; keep them in
version control. Browser artifacts are ignored.

Every agent MUST load and apply `ponytail`: smallest complete change, no needless
ceremony, every requirement preserved. Load `elixir`, `playwright`, and `webtools`
skills when relevant to the work.

Enter `nix develop` from the project root before starting Mix or MCPs. Use
`phoenix-db-start`/`phoenix-db-stop` explicitly; follow the app's configuration
for its port. Use the app's `mix.lock` and existing dependency versions once present.

Preserve unrelated user edits and staging; never commit or push unless assigned.
Use `mix format --check-formatted`, `mix compile --warnings-as-errors`, focused
ExUnit/LiveView tests, and the full suite as appropriate. Browser evidence covers
requested user behavior with LiveView connected. Report failures and unavailable
checks honestly; a missing tool is not a passing check.
