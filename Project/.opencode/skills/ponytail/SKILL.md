---
name: ponytail
description: Apply the Ponytail plugin's simplification approach to implementation or review while preserving the complete assignment.
---

The project loads the upstream `@dietrichgebert/ponytail` OpenCode plugin. This
local skill explains how to apply it within the three-agent workflow; it is not
a separate MCP server or a vendored copy of upstream's skill.

Before adding a dependency, abstraction, configuration surface, or custom state
machine, look for an existing Phoenix/Elixir facility or a smaller implementation.
During review, identify unnecessary branches and duplicated domain logic. Keep
changes justified by the assigned task; avoid unrelated cleanup.

Simplification must preserve every acceptance criterion, authorization boundary,
error path, and meaningful test. Preserve the assignment/progress files and the
builder/verifier handoffs. Route implementation changes through builder and
require verifier to check affected behavior after simplification.

Use the upstream plugin's `/ponytail` commands for its mode controls. If the
plugin is unavailable, report that limitation and continue the assigned task
using these local guidelines.

Source and mode documentation: https://github.com/DietrichGebert/ponytail.
