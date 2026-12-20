# Project add-ons

This is the project's add-on list. It ships with a default set. Bootstrap records readiness for each selected provider, client and installation scope. Use `Pending` while any check remains outstanding, `Installed` when readiness is verified, `Unavailable` when the selected client cannot use the add-on, and `Removed` for owner-rejected entries. Agents use only entries verified for their own session. The owner may edit this file directly at any time. Keep credentials, tokens and private endpoint details out of it.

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

### RTK · Pending

Claude Code, Codex, any shell. Condenses noisy terminal output. With its hook active, plain commands are rewritten. Otherwise prefix commands with `rtk`. RTK v1.4.0 licenses: OSS is Apache-2.0, full distribution is Apache-2.0 and BUSL-1.1, and the proxy is BUSL-1.1. [Source](https://github.com/rtk-ai/rtk)

- `rtk git status`, `rtk git diff`: compact view of changes.
- `rtk test npm test`: failure-focused test summary.
- `rtk gain`: estimated output savings.
- Follow RTK's printed recovery hint for truncated output. Use `rtk recall HASH` to recover saved output or `rtk recall HASH --full` for the full output.
- `rtk bypass COMMAND`: rerun without filtering only when output is unusable and the command is safe to repeat. Never repeat a mutation just to recover output.
- `rtk init -g --codex` and `rtk init -g --agent claude` change user-wide configuration and require owner approval.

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

Claude Code experiment, available for supported interactive terminals from 2.1.323. Requires explicit opt-in. Batches tool calls and filters large results once enabled. Omit from Desktop-only profiles.

## Built into the starter

- **Karpathy guidelines** in `AGENTS.md`: surface assumptions, keep changes small and verify results.
- **Shared instructions**: Codex reads `AGENTS.md`, and Claude Code loads it through `CLAUDE.md`.

## Owner notes

Paste your own add-ons or notes here, in any format.

## Configuration

- Record a short readiness line per provider, client and scope under each selected entry, including status, installed version when applicable, runtime, enabled/discoverable tools or skills, required hooks and outstanding checks. A provider listing alone establishes presence. Replace the heading's status with the individual readiness lines, including for existing entries marked `Installed`. Leave the relevant status `Pending` until verified in the intended project and session. Recheck after updates or changes to the provider, client or scope.
- Claude Code uses `claude plugin list` to check enabled plugins and scope. Codex uses `codex plugin list --json` to check installed and enabled status. Verify MCP trust separately. For Desktop-only clients, check the selected client's UI and omit terminal-only options from the owner's choices.
- Review a third-party add-on's source, publisher, access scope and license before enabling it. Verify compatibility with the selected client and choose project scope when supported. Ask before adding global configuration or authorizing a service.
- Keep the [checkpoint skill](../.agents/skills/project-checkpoint/SKILL.md) as the shared source. Codex discovers it under `.agents/skills`. Claude Code discovers the thin adapter under `.claude/skills`, which opens the shared file only when invoked.
- When writing a brief, the parent names the verified add-ons that fit the task. A delegate uses only add-ons verified for its own session. If a named add-on is unavailable there, it continues with native tools and says so in its report.
