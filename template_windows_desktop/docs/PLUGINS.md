# Project add-ons

## Project readiness

Bootstrap records selected tools and readiness for each selected provider, client and installation scope. Use `Pending` while any check remains outstanding, `Installed` when readiness is verified, `Unavailable` when the selected client cannot use the add-on, and `Removed` for owner-rejected entries. Agents use only entries verified for their own session. Keep private notes in `.runtime/owner-notes.md` after the private path checks in [Bootstrap](../ASK_ME.md#apply-the-answers). Exclude credentials, tokens and private endpoint details from both files.

<!-- shared:catalog -->
## Add-ons

Use the command or skill identifier exposed in the worker's session and verify any required hooks. Codex examples include plugin skills (`$plugin:skill`) and standalone skills (`$skill`).

### Ponytail

Claude Code, Codex. Makes agents reuse existing code and make the smallest change that meets the request. [Source](https://github.com/DietrichGebert/ponytail) (MIT)

- `/ponytail [lite|full|ultra|off]` · Codex `$ponytail:ponytail`: switch the session mode. Without an argument, enable the default mode if off or report the current level if enabled.
- `/ponytail-review [target]` · Codex `$ponytail:ponytail-review`: review uncommitted, staged or branch changes, files or a PR URL.
- `/ponytail-audit [scope]` · Codex `$ponytail:ponytail-audit`: audit the repo or a folder and rank the findings.
- `/ponytail-debt [marker]` · Codex `$ponytail:ponytail-debt`: list `shortcut:` comments or another marker.
- `/ponytail-gain`, `/ponytail-help`: benchmark results and the command list. Codex uses the `$ponytail:` prefix.
- `/ponytail band [on|off|import]` (Claude Code only): status band and Task board import.

### Matt Pocock skills

Claude Code, Codex. Clarify a plan, turn decisions into a spec or tickets, or diagnose a hard bug. [Source](https://github.com/mattpocock/skills) (MIT)

- `/grill-me` calls the `grilling` interview skill. In Codex, look for `$mattpocock-skills:grilling` or the standalone `$grilling`.
- `/setup-matt-pocock-skills` (Claude Code, separate session): one-time project setup when needed, with explicit owner approval for setup changes.
- `/to-spec` · Codex `$to-spec`: write the spec once decisions are settled. It can publish an issue to an external tracker.
- `/to-tickets` · Codex `$to-tickets`: split a plan or spec into tickets in local files or a real tracker.
- `/diagnosing-bugs` · Codex `$diagnosing-bugs`: a hard bug or performance regression.

For local drafts, use native file tools if a skill would publish automatically or cannot be verified to stay local.

### RTK

Claude Code, Codex, any shell. Condenses noisy terminal output. With its hook active, plain commands are rewritten. Otherwise prefix commands with `rtk`. RTK v1.4.0 licenses: OSS is Apache-2.0, full distribution is Apache-2.0 and BUSL-1.1, and the proxy is BUSL-1.1. [Source](https://github.com/rtk-ai/rtk)

- `rtk git status`, `rtk git diff`: compact view of changes.
- `rtk test npm test`: failure-focused test summary.
- `rtk gain`: estimated output savings.
- Follow RTK's printed recovery hint for truncated output. Use `rtk recall HASH` to recover saved output or `rtk recall HASH --full` for the full output.
- `rtk bypass COMMAND`: rerun without filtering only when output is unusable and the command is safe to repeat. Never repeat a mutation just to recover output.
- `rtk init -g --codex` and `rtk init -g --agent claude` change user-wide configuration and require owner approval.

### CodeBurn

Terminal tool that reads Claude Code and Codex logs. Summarizes token usage and estimated API-equivalent cost. [Source](https://github.com/getagentseal/codeburn) (MIT)

- `codeburn`: interactive dashboard.
- `codeburn status`: usage totals for today and this month. Run it after longer sessions or when asked.

### Graphify

Claude Code, Codex, terminal. Maps the project to trace dependencies and see what a change might affect. Its Git hooks, if enabled, keep the map current. [Source](https://github.com/Graphify-Labs/graphify) (Apache-2.0)

- `/graphify .`: build the graph. Add `--update` to refresh it.
- `/graphify query "QUESTION"`, `/graphify path "A" "B"`, `/graphify explain "SYMBOL"`: ask the graph, trace a connection, show a symbol's connections.
- Codex `$graphify`: map the project or answer a question about it.
- Terminal: `graphify query "QUESTION"`, `graphify affected "SYMBOL"` for change impact, `graphify update .` to refresh.

### UI UX Pro Max

Claude Code skill. UI and UX design guidance for frontend work. [Source](https://github.com/nextlevelbuilder/ui-ux-pro-max-skill) (MIT)

- `/ui-ux-pro-max`: invoke it explicitly in a frontend session.

### Unslop

Claude Code. Turns AI-looking UI into a designed interface with its own character. [Source](https://github.com/heydamir/unslop) (CC-BY-4.0)

- `/unslop`: add the screen or file to clean up.

### PPT Master

Claude Code, Codex. Create or edit PowerPoint presentations. It loads when a request matches. [Source](https://github.com/hugohe3/ppt-master) (MIT)

- `/ppt-master` · Codex `$ppt-master`: add your request after it.

### Deep Research

Claude Code, Anthropic skill. Investigates a complex question across several sources and writes a cited summary.

- `/deep-research QUESTION`

### Code Mode

Claude Code experiment, available for supported interactive terminals from 2.1.323. Requires explicit opt-in. Batches tool calls and filters large results once enabled. Omit from Desktop-only profiles.

## Configuration

- Record a short readiness line per provider, client and scope under Project readiness for each selected tool, including status, installed version when applicable, runtime, enabled/discoverable tools or skills, required hooks and outstanding checks. A provider listing alone establishes presence. Move older heading statuses into individual readiness lines, including for existing entries marked `Installed`. Leave the relevant status `Pending` until verified in the intended project and session. Recheck after updates or changes to the provider, client or scope.
- Claude Code uses `claude plugin list` to check enabled plugins and scope. Codex uses `timeout -k 5s 20s codex plugin list --json` on Linux (elsewhere run `codex plugin list --json` with a 20-second process limit) to check installed and enabled status. On timeout or failure, mark the check Pending and continue without assuming availability. Verify MCP trust separately. For Desktop-only clients, check the selected client's UI and omit terminal-only options from the owner's choices.
- Review a third-party add-on's source, publisher, access scope and license before enabling it. Verify compatibility with the selected client and choose project scope when supported. Ask before adding global configuration or authorizing a service.
- Decide separately whether to install or enable an add-on, configure the project and use it for a task. Get explicit owner authorization before publishing externally, including creating tracker issues or tickets.
- When writing a brief, the parent names the verified add-ons that fit the task. A delegate uses only add-ons verified for its own session. If a named add-on is unavailable there, it continues with native tools and says so in its report.
<!-- /shared:catalog -->

## Built into the starter

- **Karpathy guidelines** in `AGENTS.md`: surface assumptions, keep changes small and verify results.
- **Shared instructions**: Codex reads `AGENTS.md`, and Claude Code loads it through `CLAUDE.md`.
- Keep the [checkpoint skill](../.agents/skills/project-checkpoint/SKILL.md) as the shared source. Codex discovers it under `.agents/skills`. Claude Code discovers the thin adapter under `.claude/skills`, which opens the shared file only when invoked.
