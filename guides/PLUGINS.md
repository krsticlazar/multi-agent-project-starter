# Plugins, skills, and MCP

Start with the shipped agent definitions and checkpoint skill. Record optional additions in the project's [`docs/PLUGINS.md`](../template/docs/PLUGINS.md) during Bootstrap. Check the installation scope, granted tools, data sharing, and terms before opting in. Keep credentials in the provider's supported credential store and out of project files.

## Default list

The installed [`docs/PLUGINS.md`](../template/docs/PLUGINS.md) ships with a default list: each add-on with its purpose, commands, source and license. Bootstrap shows the list and asks which entries to keep or remove and whether to paste more. To reuse your own list in every project, edit that file in your fork, or paste it under `## Owner notes` before Bootstrap. The starter does not install or verify these add-ons on your account.

## Scope and capabilities

- A **plugin** packages capabilities that may include skills, agents, hooks, or MCP servers. Inspect provider-specific installation scope before running a marketplace command. [Codex plugins](https://learn.chatgpt.com/docs/plugins) · [Claude Code plugins](https://code.claude.com/docs/en/discover-plugins)
- A **skill** loads reusable instructions for a task. The starter keeps a shared checkpoint skill in `.agents/skills/` with a light Claude Code adapter where appropriate. [Codex skills](https://learn.chatgpt.com/docs/build-skills) · [Claude Code skills](https://code.claude.com/docs/en/skills)
- **MCP** exposes tools. For Codex, review a project-scoped `.codex/config.toml`; the CLI `codex mcp add` typically writes user settings. For Claude Code, `claude mcp add --scope project` creates or updates `.mcp.json`. Project settings are subject to trust and approval. [Codex MCP](https://learn.chatgpt.com/docs/extend/mcp) · [Claude Code MCP](https://code.claude.com/docs/en/mcp)
- A **hook** runs at a native lifecycle event. Review what it executes and keep it project-scoped. A stopped turn is insufficient evidence of task completion. [Codex hooks](https://learn.chatgpt.com/docs/hooks) · [Claude Code hooks](https://code.claude.com/docs/en/hooks)
- A **subagent** receives a scoped assignment. A **worktree** isolates filesystem changes. **Project memory** preserves durable facts in the project files. Those components remain useful without external add-ons. [Project workflow](../template/docs/WORKFLOW.md)
