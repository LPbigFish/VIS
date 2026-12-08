# V-S1 — independent backend milestone

Assignment `.opencode/work/assignment.md` latest `2026-12-08` section.
Progress `.opencode/work/progress.md` latest `20261208-simplify`.
Task V-S1; requirements S-R1,R2,R5–R11 backend portions ONLY. S2 UI/docs still pending, not grounds for whole-task PASS.
Dependencies tasks/S1.md, reports/builder-S1.md, baseline artifacts/simplify-baseline/source.tar + protected/index hashes. Source is largely untracked, so git diff alone is NOT the full change.

Load/apply ponytail+elixir. Independently inspect connected affected callers/config/tests and snapshot diff, run checks, report PASS/FAIL/BLOCKED without repairs. Own writes only `.opencode/work/reports/verifier-S1.md` ≤40 lines plus own ignored probes/logs/temp DB/exports under /tmp/opencode or artifacts/V-S1. Preserve all app/docs/tests/history/staging/tooling/working DBs/parent deletions. No nested workers/commits/reset. Use nix develop, SQLite no unused PostgreSQL; no concurrent _build commands.

Check actual API removal incl endpoint/controller macro/error config: standard web 404/500, DemoActor/ActorSession, Recorder Results reads and business guards remain; substantive API-test protections retained elsewhere. Check shared transaction/results persistence preserves atomicity/rollback/version counts/after-commit events/final revalidation; DEFERRED snapshot transactions actually avoid writer reservation while IMMEDIATE writes remain. Cache version/TTL/size/fallback unchanged.

Independently exercise real export file and decoded whitelist/units/competition+version/disciplines/rounds/competitors/ranks/statuses vs existing snapshot; owner/closed checks, unauthorized/premature errors leave filesystem+DB unchanged; configured/server-only path, repeated same-version byte/content safety and atomic exposure; storage failure/retry doesn't alter closed/version/published data. GET downloads actual saved bytes and never creates missing export. Public GET of closed already-public finals is current design interpretation; creation remains owner-only. Inspect error cases rather than assume file existence is enough.

Relevant modules: Results facade, Export, PublicQuery, Repo/RoundPersistence, 5 services, router/endpoint/web/controller, config and export/controller tests. Known review questions (not verdict): three File helpers merely return native tuples; repeated export test currently reads both variables after rewrite, so use a non-vacuous independent assertion/probe; report actual test counts since builder summary differs from test source count.

Run format, warnings-as-errors compile, focused backend/export/controller/regression tests incl capacity/real races/audit/publication-version/cache, full suite if cheap. No browser required for this bounded milestone; explicitly defer connected UI/user-visible errors to S2/final. Save exact commands/log paths and independent evidence per scoped requirement. Check protected/index unchanged and no own runtime left. Do not waive unavailable checks or create app fixes.
