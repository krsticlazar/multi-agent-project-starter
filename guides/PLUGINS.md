# Plugins, skills, and MCP

Record optional additions in the project's `docs/PLUGINS.md` during Bootstrap. Check the installation scope, granted tools, data sharing, and terms before opting in. Keep credentials in the provider's supported credential store and out of project files.

## Default list

Both [CLI](../template_windows_cli/docs/PLUGINS.md) and [Desktop](../template_windows_desktop/docs/PLUGINS.md) ship the same default catalog. To customize it in a fork, follow the [sync instructions](../CONTRIBUTING.md#changes). For an installed project, put selected tools and approved additions under **Project readiness**. Bootstrap keeps sanitized pasted notes in `.runtime/owner-notes.md` after private path checks. The installers only copy files. Bootstrap checks readiness for the selected providers and clients and asks before installing anything.

## Verify readiness

Record readiness separately for each provider, client and installation scope. Probe the selected project and session. A listing establishes presence. An `Installed` entry requires confirmation that the add-on is enabled, the required runtime is available, the tools or skills are discoverable and any required hooks work. Use `Pending` where any check remains outstanding and `Unavailable` where the selected client cannot use the add-on. Recheck after updates, scope changes or switching clients. Replace a single heading status with separate readiness lines, including for existing entries marked `Installed`. Keep a short sanitized record of the installed version, checks and outstanding steps.

Check the worker's own session for the plugin or standalone command shown in the installed catalog. Treat installation, project setup and task use as separate decisions. Even with a configured issue tracker, publishing a draft externally requires explicit owner authorization.

- **Claude Code:** Use `claude plugin list` and check the project's effective scope and enabled status. With owner approval, [update an individual plugin](https://code.claude.com/docs/en/plugins/install) using `claude plugin update NAME@MARKETPLACE`. Restart as needed and verify the running session.
- **Codex:** Check `timeout -k 5s 20s codex plugin list --json` on Linux (elsewhere run `codex plugin list --json` with a 20-second process limit) for both installed and enabled status. On timeout or failure, mark the check Pending and continue without assuming availability. With owner approval, `codex plugin add NAME@MARKETPLACE` installs a plugin. `codex plugin marketplace upgrade NAME` refreshes the Git marketplace. Check the installed version again independently and verify access in the selected client. MCP server trust and project settings require their own checks.
- **Desktop-only clients:** Verify the capabilities actually exposed in the selected client's UI. Hide terminal-only options from the owner's add-on choices.

## Optional Context Mode

For Claude Code 2.1.292 or later, from the project root, run the following only with owner approval:

```powershell
claude plugin install context-mode --marketplace mksglu/context-mode --scope local
```

The plugin is local to this project. Claude Code adds the marketplace to user settings if it is missing. For [Context Mode v2.2.21](https://github.com/mksglu/context-mode/blob/v2.2.21/README.md) on Windows, verify Node.js 24.15.0 or later and Git for Windows. Restart Claude Code, check `claude plugin list`, run `/ctx-doctor` and check tool availability and required hooks in the intended session. If an approved update is needed, use `claude plugin update context-mode@context-mode` and repeat the checks.

Paste the entry below under **Project readiness** in the project's `docs/PLUGINS.md`. Add a `Pending` line for each selected provider, client and scope until readiness is verified.

```markdown
### Context Mode

Claude Code only in this starter. Keep RTK enabled. Use Context Mode for long test runs with sanitized output. It stores output locally, so keep secrets and .env contents out of commands, logs and indexed files. [Source](https://github.com/mksglu/context-mode) (Elastic-2.0)

- In v2.2.21, applicable post-tool hooks can replace output above 4,096 bytes with a variable-length excerpt. Follow the returned recovery hint (for example, `ctx_search`) to retrieve omitted output.
- Whole-file `Read` over 16,384 bytes can be blocked. Use `offset` and `limit`, especially in plan mode where `ctx_execute` is unavailable.
```

## Optional Code Mode

[Code Mode](https://code.claude.com/docs/en/code-mode#requirements) is a separate, opt-in Claude Code experiment for supported interactive terminals from 2.1.323. Verify opt-in and availability in the intended session. Hide it from Desktop-only profiles.

## Scope and capabilities

- A **plugin** packages capabilities that may include skills, agents, hooks, or MCP servers. Inspect provider-specific installation scope before running a marketplace command. [Codex plugins](https://learn.chatgpt.com/docs/plugins) · [Claude Code plugins](https://code.claude.com/docs/en/discover-plugins)
- A **skill** loads reusable instructions for a task. The Desktop template keeps a shared checkpoint skill in `.agents/skills/` with a light Claude Code adapter where appropriate. [Codex skills](https://learn.chatgpt.com/docs/build-skills) · [Claude Code skills](https://code.claude.com/docs/en/skills)
- **MCP** exposes tools. For Codex, review a project-scoped `.codex/config.toml`; the CLI `codex mcp add` typically writes user settings. For Claude Code, `claude mcp add --scope project` creates or updates `.mcp.json`. Project settings are subject to trust and approval. [Codex MCP](https://learn.chatgpt.com/docs/extend/mcp) · [Claude Code MCP](https://code.claude.com/docs/en/mcp)
- A **hook** runs at a native lifecycle event. Review what it executes and keep it project-scoped. [Codex hooks](https://learn.chatgpt.com/docs/hooks) · [Claude Code hooks](https://code.claude.com/docs/en/hooks)
- A **subagent** receives a scoped assignment. A **worktree** isolates filesystem changes. **Project memory** preserves durable facts in the project files. Those components remain useful without external add-ons. [Project workflow](../template_windows_desktop/docs/WORKFLOW.md)
