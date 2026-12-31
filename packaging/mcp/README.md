# One-click MCP, local

`server.json` and `links.json` start the original Blood Browser's npm package: `npx -y @context-dot-dev/blood-browser@latest mcp`
(stdio). It doesn't have this fork's Chrome profiles, and the fork publishes no npm package. Register the program
you built instead: `codex mcp add blood-browser -- "$(command -v blood-browser)" mcp --profile chrome`. Other MCP
clients run the same command.

- `server.json`: the entry for the MCP registry (registry.modelcontextprotocol.io). The npm package carries the
  matching `mcpName`, which the registry checks. [Publish](../README.md#publishing-from-main) sets both
  version fields in a temporary copy, waits for npm and registers that version automatically.
- `links.json`: install links. Cursor: the `cursor` URL (web page that opens Cursor) or `cursorDeepLink`.
  VS Code: the `vscode` URL or `vscodeDeepLink`. Regenerate them if the command changes: the Cursor config is
  base64 JSON, the VS Code one URL-encoded JSON.

The registry entry pins a release. The links instead request npm's latest on
launch; `-y` approves installing it without another prompt. For a repeatable
setup replace `@latest` with an exact version such as `@0.1.13`, then restart
the MCP server.
