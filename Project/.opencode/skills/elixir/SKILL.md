---
name: elixir
description: Implement and verify Elixir, Phoenix, LiveView, Ecto, and HEEx features in this project.
---

Read mix.exs, mix.lock, router, contexts, and nearby tests before choosing APIs.
If the assignment requires a new app, use the installed Phoenix generator and
preserve the existing workflow files. Keep app setup separate from shell entry.

Keep domain logic in Phoenix contexts and validation in Ecto changesets. Use
transactions when related writes must succeed together. Enforce authorization
on the server, including LiveView events. Match the app's existing component,
stream, form, and navigation patterns rather than adding a second UI framework.

For LiveView behavior, test the connected process with Phoenix.LiveViewTest;
assert the user-visible outcome after render_click/render_submit or navigation.
Exercise invalid input and relevant access boundaries. Browser checks supplement
these tests for interactions, hooks, layout, and complete user journeys.

Run from `nix develop`. Use `mix format --check-formatted`,
`mix compile --warnings-as-errors`, focused `mix test <path>`, and the full suite
when the change is ready. Start local PostgreSQL explicitly with
`phoenix-db-start` if the app uses it; respect the separate test database.

The `elixir` MCP is dev-only Tidewave runtime inspection at
`http://127.0.0.1:4000/tidewave/mcp`. It is initially disabled; README documents
installation. Use it for runtime/docs/log investigation when enabled, with
source searches for code navigation. Compiler and test results remain necessary.

Official references: https://hexdocs.pm/phoenix/ and
https://hexdocs.pm/phoenix_live_view/ (select the project's installed version).
