---
name: playwright
description: Exercise real browser user journeys and verify connected Phoenix LiveView behavior using Playwright MCP and Nix Chromium.
---

Use the `playwright` MCP for navigation, forms, clicks, assertions, and screenshots.
Start OpenCode inside `nix develop`; the MCP uses the shell's Chromium executable
with an isolated headless profile. Do not install a second browser to fix paths.

Use the running app's actual URL (normally http://127.0.0.1:4000). Capture an
accessibility snapshot, act through current semantic roles/labels or snapshot
refs, and refresh the snapshot after the page changes. Wait for LiveView's
connected state (for example `[data-phx-main].phx-connected`) before testing
events. Await an observable result; avoid arbitrary sleeps.

Follow the requirement's complete journey: submit data, check validation,
observe success, revisit/reload when persistence matters, and check relevant
empty/error states. Capture console/page errors if an event fails. Use a fresh
context or explicitly reset designated test data for repeatable scenarios.

Save evidence under `.opencode/work/artifacts/<task-id>/`. Record the URL,
viewport, actions, expected and observed results, and artifact paths in the
worker report. A screenshot alone does not prove an interactive requirement.

Source: https://github.com/microsoft/playwright-mcp.
