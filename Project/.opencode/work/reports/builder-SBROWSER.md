# builder-SBROWSER — connected browser self-check

- Task SBROWSER-C / S-R11,R12 implementation evidence; only ignored `artifacts/SBROWSER/{driver.mjs,run.sh}` and this report changed.
- Launcher: `.opencode/work/artifacts/SBROWSER/run.sh /tmp/opencode/sbrowser-resume-10 4024`; it requires a fresh `/tmp/opencode` root, runs `DATABASE_PATH=$ROOT/cubemeet.db EXPORT_DIR=$ROOT/exports nix develop -c mix ecto.setup`, seeds that DB, starts the matching server, and kills only its PID.
- Driver: `driver.mjs BASE_URL EXPORT_DIR OUTPUT_DIR DB`, using the configured absolute Playwright client, Nix Chromium, 390px viewport, connected LiveView waits, and read-only SQLite via the Nix `sqlite3` path.
- Successful full self-run: `nix develop .#tools -c node --check .../driver.mjs && ...run.sh /tmp/opencode/sbrowser-resume-10 4024` exited 0.
- Browser journey created/published competition 5; public registrations, approve/reject, recorder/start, invalid retained input, ten attempts (DNF/DNS/+2), required correction reason/audit, close/ready preview, confirmation, and public finals all passed.
- Export checks passed: expected GET 404 before creation/no export root, regular-file storage blocker with unchanged closed state, retry, decoded v22 JSON privacy/unit/ranks/times/statuses, exact downloaded bytes, revisit/repeat stability; expected 404 is the sole network error and no unexpected console/page errors occurred.
- Retained evidence: `/tmp/opencode/sbrowser-resume-10/evidence/{01-published,02-registrations,03-recorder-390,04-final-preview,05-export}.png`, `assertions.log` (`PASS`), `server.log`; export `/tmp/opencode/sbrowser-resume-10/exports/competition-5-v22.json`.
- Read-only DB check: competition `5|closed|22|2026-12-08T12:21:13Z`, 10 attempts, 1 correction audit.
- Preservation after run: HEAD `dedacda6b1e4c79207fd63958e0abee2d73ac94c`; staged-diff SHA256 `680e8981acb540353d38fe344d0039177733a16aee0e9027e5b5068ebf7c6432` unchanged; no product/config/test/doc/dependency edits.
- Handoff: independently inspect/run this launcher on a new owned root/port; this builder self-check is not final acceptance.
