# One-click MCP, local

`server.json` and `links.json` start the original Blood Browser's npm package: `npx -y @context-dot-dev/blood-browser mcp`
(stdio). It doesn't have this fork's Chrome profiles, and the fork publishes no npm package. The Claude Code plugin
starts the `blood-browser` you built instead.

- `server.json`: the entry for the MCP registry (registry.modelcontextprotocol.io). The npm package carries the
  matching `mcpName`, which the registry checks. [Publish](../README.md#publishing-from-main) sets both
  version fields in a temporary copy, waits for npm and registers that version automatically.
- `links.json`: install links. Cursor: the `cursor` URL (web page that opens Cursor) or `cursorDeepLink`.
  VS Code: the `vscode` URL or `vscodeDeepLink`. Regenerate them if the command changes: the Cursor config is
  base64 JSON, the VS Code one URL-encoded JSON.
- `../claude-plugin`: a Claude Code plugin with that MCP server, listed by `/.claude-plugin/marketplace.json`.
  `/plugin install blood-browser --marketplace rohan-patra/blood-browser`, with `blood-browser` on PATH. Without the plugin:
  `claude mcp add blood-browser -- "$(command -v blood-browser)" mcp`.
