---
name: webtools
description: Inspect rendered pages, screenshots, and browser console or network failures through Webtools MCP.
---

Use the `webtools` MCP for page extraction, screenshots, and targeted browser
debugging. The configured DEBUG preset keeps these tools available without loading
the full performance-analysis catalog. Read the exposed tool schemas before
calling them; the server uses names such as webtool_readpage, webtool_screenshot,
and webtool_debug.

Use JavaScript rendering for LiveView page inspection. For interactions requiring
session state, use Playwright instead: Webtools page loads do not share its
browser session. Check the actual development URL and inspect console/network
output when a page appears but events or assets fail.

Webtools may return resource URIs instead of inline content. Retrieve those with
OpenCode's `opencode_read_mcp_resource` tool (server `webtools`) before analyzing
the page or screenshot; the resource summary alone is not the evidence.

The Nix shell provides `PUPPETEER_EXECUTABLE_PATH` and `CHROME_PATH` pointing at
Chromium, and disables browser downloads. A browser lookup failure usually means
OpenCode was started outside the shell. Do not substitute a downloaded Linux
browser binary that cannot run on NixOS or on the machine's architecture.

Save useful evidence in `.opencode/work/artifacts/` and report tool failures.
For a requested Lighthouse/performance audit, enable the relevant Webtools preset
explicitly and record device/network conditions; no score is a substitute for
assignment-specific functional checks.

Source: https://github.com/misterboe/webtools-mcp-server.
