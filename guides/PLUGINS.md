# Plugins, skills, and MCP

Record optional additions in the project's `docs/PLUGINS.md` during Bootstrap. Check the installation scope, granted tools, data sharing, and terms before opting in. Keep credentials in the provider's supported credential store and out of project files.

## Default list

Both [CLI](../template_cli/docs/PLUGINS.md) and [Desktop](../template_desktop/docs/PLUGINS.md) ship a default list. To reuse your own list, edit the template in your fork or paste entries during Bootstrap. The installers only copy files. Bootstrap checks installation status where possible and asks before installing anything.

## Optional Context Mode

From the project root, run `claude plugin install context-mode --marketplace mksglu/context-mode --scope local` and restart Claude Code. The plugin is local to this project. Claude Code adds the marketplace to user settings if it is missing.

Paste the entry below under **Add-ons** in the project's `docs/PLUGINS.md`. If Bootstrap already ran, change `Pending` to `Installed` once `claude plugin list` confirms the plugin is enabled for this project.

```markdown
### Context Mode · Pending

Claude Code only in this starter. Keep RTK enabled. Use Context Mode for long test runs with sanitized output. It stores output locally, so keep secrets and .env contents out of commands, logs and indexed files. [Source](https://github.com/mksglu/context-mode) (Elastic-2.0)

- In v2.2.21, Bash output can be excerpted around 5 KB. Use `ctx_search` to check omitted output.
- Whole-file `Read` over 16 KB is blocked. Use `offset` and `limit`, especially in plan mode where `ctx_execute` is unavailable.
```

## Scope and capabilities

- A **plugin** packages capabilities that may include skills, agents, hooks, or MCP servers. Inspect provider-specific installation scope before running a marketplace command. [Codex plugins](https://learn.chatgpt.com/docs/plugins) · [Claude Code plugins](https://code.claude.com/docs/en/discover-plugins)
- A **skill** loads reusable instructions for a task. The Desktop template keeps a shared checkpoint skill in `.agents/skills/` with a light Claude Code adapter where appropriate. [Codex skills](https://learn.chatgpt.com/docs/build-skills) · [Claude Code skills](https://code.claude.com/docs/en/skills)
- **MCP** exposes tools. For Codex, review a project-scoped `.codex/config.toml`; the CLI `codex mcp add` typically writes user settings. For Claude Code, `claude mcp add --scope project` creates or updates `.mcp.json`. Project settings are subject to trust and approval. [Codex MCP](https://learn.chatgpt.com/docs/extend/mcp) · [Claude Code MCP](https://code.claude.com/docs/en/mcp)
- A **hook** runs at a native lifecycle event. Review what it executes and keep it project-scoped. [Codex hooks](https://learn.chatgpt.com/docs/hooks) · [Claude Code hooks](https://code.claude.com/docs/en/hooks)
- A **subagent** receives a scoped assignment. A **worktree** isolates filesystem changes. **Project memory** preserves durable facts in the project files. Those components remain useful without external add-ons. [Project workflow](../template_desktop/docs/WORKFLOW.md)
