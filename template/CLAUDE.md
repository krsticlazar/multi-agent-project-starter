@AGENTS.md

## Claude Code

Use the project agents under `.claude/agents/` for explicitly assigned roles. Shared role instructions live under `docs/roles/`. Read the role briefing directly if the agent picker is unavailable.

Installed plugins, skills and MCP servers from `docs/PLUGINS.md` are used through Claude Code's native skill and MCP tools. Native subagents may not have every tool of the parent session, so name the add-on in the subagent prompt and let it report when the tool is missing.

Give the UUID shown by `/status` to the designated writer for the private session note. For an authorized handoff to Codex, run `codex queue --thread UUID --message TEXT --resume` directly from this session's shell using the target's recorded thread UUID. Verify the resulting turn in that thread. [Communication guide](docs/COMMUNICATION.md#provider-routing)

## Agent skills

- [Issue tracker](docs/agents/issue-tracker.md): use the tracker selected for the project, if any.
- [Domain docs](docs/agents/domain.md): use the project's existing glossary and decision records.
