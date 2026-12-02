# Project add-ons

This is the project's add-on list. It ships with a default set. During Bootstrap the owner keeps, removes or adds entries, and Bootstrap sets each status after a read-only check: `Pending`, `Installed`, `Unavailable` or `Removed`. Agents use only `Installed` entries. The owner may edit this file directly at any time. Keep credentials, tokens and private endpoint details out of it.

## Add-ons

### Ponytail · Pending

Claude Code, Codex. Makes agents reuse existing code and make the smallest change that meets the request. [Source](https://github.com/DietrichGebert/ponytail) (MIT)

- `/ponytail [lite|full|ultra|off]` · Codex `$ponytail:ponytail`: switch the session mode, or show it without an argument.
- `/ponytail-review [target]` · Codex `$ponytail:ponytail-review`: review uncommitted, staged or branch changes, files or a PR URL.
- `/ponytail-audit [scope]` · Codex `$ponytail:ponytail-audit`: audit the repo or a folder and rank the findings.
- `/ponytail-debt [marker]` · Codex `$ponytail:ponytail-debt`: list `shortcut:` comments or another marker.
- `/ponytail-gain`, `/ponytail-help`: benchmark results and the command list. Codex uses the `$ponytail:` prefix.
- `/ponytail band [on|off|import]` (Claude Code only): status band and Task board import.

### Matt Pocock skills · Pending

Claude Code, Codex. Clarify a plan, turn decisions into a spec or tickets, or diagnose a hard bug. [Source](https://github.com/mattpocock/skills) (MIT)

- `/grill-me` · Codex `$grilling`: interview about the plan at the start of planning.
- `/setup-matt-pocock-skills` (Claude Code, separate session): one-time project setup when needed.
- `/to-spec` · Codex `$to-spec`: write the spec once decisions are settled.
- `/to-tickets` · Codex `$to-tickets`: split a plan or spec into tickets.
- `/diagnosing-bugs` · Codex `$diagnosing-bugs`: a hard bug or performance regression.

### Serena · Pending

Claude Code MCP server. Explore unfamiliar repos, find symbol definitions and references, make targeted edits. It picks the repo you launch from. [Source](https://github.com/oraios/serena) (GPL-3.0)

- `/mcp enable serena`: turn it on.

### RTK · Pending

Claude Code, Codex, any shell. Condenses noisy terminal output so the agent sees only changes and failures. With its hook active, plain commands are rewritten. Otherwise prefix them with `rtk`. [Source](https://github.com/rtk-ai/rtk) (Apache-2.0)

- `rtk git status`, `rtk git diff`: compact view of changes.
- `rtk test npm test`: failure-focused test summary.
- `rtk gain`: estimated output savings.
- `rtk recall HASH --full`: recover saved output. RTK prints the hash.
- `rtk bypass COMMAND`: rerun a command without filtering.

### CodeBurn · Pending

Terminal tool that reads Claude Code and Codex logs. Summarizes token usage and estimated API-equivalent cost. [Source](https://github.com/getagentseal/codeburn) (MIT)

- `codeburn`: interactive dashboard.
- `codeburn status`: usage totals for today and this month. Run it after longer sessions or when asked.

### Graphify · Pending

Claude Code, Codex, terminal. Maps the project to trace dependencies and see what a change might affect. Its Git hooks, if enabled, keep the map current. [Source](https://github.com/Graphify-Labs/graphify) (Apache-2.0)

- `/graphify .`: build the graph. Add `--update` to refresh it.
- `/graphify query "QUESTION"`, `/graphify path "A" "B"`, `/graphify explain "SYMBOL"`: ask the graph, trace a connection, show a symbol's connections.
- Codex `$graphify`: map the project or answer a question about it.
- Terminal: `graphify query "QUESTION"`, `graphify affected "SYMBOL"` for change impact, `graphify update .` to refresh.

### UI UX Pro Max · Pending

Claude Code skill. UI and UX design guidance for frontend work. [Source](https://github.com/nextlevelbuilder/ui-ux-pro-max-skill) (MIT)

- `/ui-ux-pro-max`: invoke it explicitly in a frontend session.

### Unslop · Pending

Claude Code. Turns AI-looking UI into a designed interface with its own character. [Source](https://github.com/heydamir/unslop) (CC-BY-4.0)

- `/unslop`: add the screen or file to clean up.

### PPT Master · Pending

Claude Code, Codex. Create or edit PowerPoint presentations. It loads when a request matches. [Source](https://github.com/hugohe3/ppt-master) (MIT)

- `/ppt-master` · Codex `$ppt-master`: add your request after it.

### Deep Research · Pending

Claude Code, Anthropic skill. Investigates a complex question across several sources and writes a cited summary.

- `/deep-research QUESTION`

### Code Mode · Pending

Claude Code experiment, off by default. Batches tool calls and filters large results once enabled. No commands.

## Built into the starter

- **Karpathy guidelines** in `AGENTS.md`: surface assumptions, keep changes small and verify results.
- **Shared instructions**: Codex reads `AGENTS.md`, and Claude Code loads it through `CLAUDE.md`.

## Owner notes

Paste your own add-ons or notes here, in any format. Bootstrap keeps the text and adds a matching entry under Add-ons for each tool you want.

## Configuration

- Review a third-party add-on's source, publisher, access scope and license before enabling it. Verify compatibility with the selected client and choose project scope when supported. Ask before adding global configuration or authorizing a service.
- Keep the [checkpoint skill](../.agents/skills/project-checkpoint/SKILL.md) as the shared source. Codex discovers it under `.agents/skills`. Claude Code discovers the thin adapter under `.claude/skills`, which opens the shared file only when invoked.
- When writing a brief, the parent names the installed add-ons that fit the task. A delegate uses only add-ons available in its own session. If a named add-on is unavailable there, it continues with native tools and says so in its report.
