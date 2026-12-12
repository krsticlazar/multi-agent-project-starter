@AGENTS.md

## Claude Code

Use the project agents under `.claude/agents/` for explicitly assigned roles. Shared role instructions live under `docs/roles/`. Read the role briefing directly if the agent picker is unavailable.

Installed plugins, skills and MCP servers from `docs/PLUGINS.md` are used through Claude Code's native skill and MCP tools. Native subagents may not have every tool of the parent session.

Give the UUID shown by `/status` to the designated writer for the private session note. For an authorized handoff to Codex, follow [provider routing](docs/COMMUNICATION.md#provider-routing).
