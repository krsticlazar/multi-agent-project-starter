# Changelog

All notable changes to this project will be documented in this file.

This project follows Semantic Versioning.

## [Unreleased]

- CLI Bootstrap on Linux and Windows asks whether to mark the project folder as trusted in Codex, which the ChatGPT desktop app also uses. After approval, `.claude/trust.py` or `.claude/trust.ps1` saves that one folder through Codex and keeps an existing choice.

- Renamed the Windows template folders to `template_windows_cli/` and `template_windows_desktop/`. Installer commands and defaults stay the same.

- Linux Ghostty and Ptyxis tabs now accept Claude Code’s live status glyph and session name. For projects already using dedicated Ghostty windows, close all roles and update `.claude/sessions.py`. Keep the registry and receipts.

- Linux Bootstrap previews role permissions and prepares the launcher before starting. Ghostty opens a dedicated window, verifies its D-Bus owner and starts one tab at a time. Upgrade `.claude/sessions.py` and `.claude/role.py` together with all roles closed. Preserve the registry and receipts.

- On Windows, CLI tabs and separate role windows now prefer PowerShell 7 and automatically fall back to Windows PowerShell 5.1.

### Added

- Native Linux CLI template with Ghostty or Ptyxis tabs, Herdr layouts, manual per-role commands and session recovery. Install with `bash scripts/install.sh linux PATH`.
- Reusable project template with a Bootstrap interview, shared project knowledge, task management, and scoped agent instructions for Codex and Claude Code.
- Local session and communication workflow with durable handoffs and a coordinated usage pause.
- PowerShell and Bash installers that preserve existing project files, including hidden provider configuration.
- Installation, model, plugin, troubleshooting, and contribution guides, plus checks for archive and installer behavior.
- GitHub-first bootstrap choices and phase-scoped execution approvals.
- Bootstrap asks for a Git control mode (owner, agent on approval, or agent locally) and whether AI attribution is allowed. By default there is none, and the Claude Code settings leave out its co-author trailer and pull request line.
- One-line PowerShell and Bash installations into the current directory. Web installs support commit pinning and check the downloaded archive layout.
- A default add-on list in `docs/PLUGINS.md` with commands and sources. Bootstrap shows it, the owner keeps, removes or pastes more entries, and agents use only the installed ones.
- A code review guide in `docs/REVIEW.md`, adapted from Google's engineering practices, with a review standard, finding labels and a verdict that the closure rules use.
- Manual and authorized automated cross-session handoffs, with one designated writer for role UUIDs and the usage pause, and persistent Codex roles started as interactive sessions.
- A workspace layout next to the repository layout. Bootstrap detects or asks which one fits, and records it in `AGENTS.md`. In the workspace layout the AI records stay in an outer folder, the application repository sits inside it, and every session starts from the outer folder. It replaces the local-only workflow records option.
- A shared `.ignore` that keeps Git-ignored local Markdown records selectable through `@` in Codex and Claude Code, with placement rules in `docs/FILEMAP.md` and Claude Code `Read` deny rules for common secret files.
- `session-peer` messaging from Codex to Claude sessions that are open in Desktop, using verified live session identity, with a manual handoff route when a peer is unreachable.
- A CLI mode in `template_cli/`, installed by default with `scripts/install.ps1` or `scripts/install.sh` and recommended in the README. Four long-lived Claude Code sessions run the project in Windows Terminal: a Director the owner talks to, a Planner in plan mode, an Orchestrator that runs Codex workers through `codex exec` and `codex exec resume` with briefs, reports and logs under `.runtime/tasks/`, and a Reviewer for each completed phase. The owner relays handoffs by default and can opt into native `SendMessage`. Bootstrap records the project and permission choices, records the sessions in `.runtime/sessions.json`, starts them with `.claude/sessions.ps1` in Windows Terminal or fallback PowerShell windows, and writes the start files after the owner confirms four ready replies. The launcher resumes those sessions without adding a prompt.

### Changed

- Codex workers with the `workspace-write` choice now also get `-c approval_policy=never`, and reviews do too. Codex CLI 0.180.0 otherwise lets an automatic reviewer approve commands outside the sandbox. In an existing CLI project, update `docs/WORKFLOW.md`.
- Windows worker commands use `--effort`, as on Linux. Codex CLI versions without it use the documented `-c model_reasoning_effort` form.
- Linux Bootstrap recommends Ghostty GTK 1.4+ with four named tabs in one window per project. Ptyxis, Herdr and manual placement stay available, and existing registries keep their terminal. Tabs started from Ghostty open in that window even if focus moves.
- CLI tabs show the session name with Claude Code's own status icon, so you can see which session is working or done.
- New CLI projects open their tabs in this order: Director, Orchestrator, Reviewer, Planner. In an existing project, reorder the entries in `.runtime/sessions.json`.
- `START_AGENTS.cmd` can request administrator rights by itself when the owner asks for it.
- The CLI workflow notes that ChatGPT and Codex share one usage allowance.
- In CLI mode the Planner, Orchestrator and Reviewer send every question to the Director and never ask the owner in their own chat. Bootstrap recommends unattended messaging for this.
- `START_AGENTS.cmd` opens the four CLI sessions as tabs in one Windows Terminal window, with clickable fullscreen rendering. Sessions opened by Bootstrap keep their colors, and a session whose window was closed can be reopened without cleanup. In an existing project, replace `.claude/sessions.ps1` and `.claude/role.ps1`.
- Bootstrap starts with `--dangerously-skip-permissions` in CLI mode and asks whether the Director, the Orchestrator and the Codex workers should run in full auto, on any machine. The Planner and Reviewer stay in plan mode.
- Bootstrap asks whether a Claude Code Director should use Remote Control (recommended), so the owner can also reach it from the Claude mobile app or claude.ai/code. In CLI mode the launcher applies the choice on every start.
- After an Orchestrator restart, the CLI workflow finds a worker by its attempt path, so an attempt without an exit record can be confirmed as running or ended.
- Both modes name new sessions, workers and subagents by task, role and subject when they start. The main role names stay the same. Codex cannot name a `codex exec` run or accept a chosen subagent nickname, so the brief and worker record carry the name.
- Codex runs started by a Claude Code session carry a `--thread-source` label with that session's ID and the run's name, so MAX can show them under it. The Director may start a separate unlabeled run when the owner asks. `.runtime/workers.md` rows have a fixed field order.
- CLI mode now requires Claude Code 2.1.354 or later, the first version whose `opus` and `sonnet` aliases run Claude Opus 5.6 and Sonnet 5.6. Role models and effort levels are unchanged.
- CLI Bootstrap now asks separately about Codex worker permissions. The worker check, launch and resume use the recorded choice, defaulting to the workspace sandbox.
- The add-on guide includes an opt-in Context Mode entry for long Claude Code test runs.
- Both modes: the Director shows the owner a short phase summary with the plan file path and starts execution only after the owner approves.
- CLI mode: the owner approves through the Director, which relays the answer. A new Git control mode, agent, lets the Orchestrator commit and push on its own.
- The CLI mode no longer keeps Bootstrap as a single lead. Bootstrap asks about unattended messaging and permission bypass separately, disables the [retiring Advisor tool](https://code.claude.com/docs/en/advisor) even for older registries, and ends after the four sessions answer. A project set up with the single lead needs the new template files and a new Bootstrap run.
- All templates ship synchronized copies of the common interview, engineering guidelines and add-on catalog. Desktop checkpoint discovery metadata comes from the shared skill. Installer tests check for drift.
- Bootstrap records add-on readiness separately from the catalog. It keeps sanitized pasted notes and the answer to "Anything else to note before we start?" in `.runtime/owner-notes.md` after private path checks. Only owner-approved summaries may be shared.
- The CLI worker commands use `MODEL`, `EFFORT` and `WORKDIR` placeholders, including `-C` on resume, and the Orchestrator treats a last `events.jsonl` line other than `turn.completed` as an interrupted run. Workers leave secret files unopened unless the brief names them, research goes to Codex workers, and repeated text is gone from the CLI template.
- `bash scripts/test-installers.sh` checks the Windows templates and, on Linux, the Linux payload without requiring Python.
- The Desktop template moved to `template_desktop/`.
- An optional persistent reviewer checks each completed phase as a whole, and the Orchestrator records repeated mistakes as review lessons for new briefs. Development can pause while it reviews. The Supervisor and the reviewer each keep one session per project, and the Director offers "Ask the Supervisor" as an option. Research workers use an installed deep research add-on.
- A second mixed profile, Claude leads Codex executes. A Sonnet Director writes prompts and reports progress. Opus runs the Planner (in plan mode, with Sonnet research workers) and the reviewer. A Sol Orchestrator delegates to Sol, Luna and Sonnet Claude workers for design and domain logic, and reuses the same subagent for the same part of the code.
- Plans use numbered phases (`Phase 0`, `Phase 1`) with numbered steps (`3.3`). The Planner drafts in `.runtime/plans/` and returns the draft's path and a summary. `PLAN.md` is written after the owner approves.
- Refined the starting model profiles, bounded mechanical delegation, and approval rules for premium models and substitutions.
- Defined independent review tiers, critical task closure checks, optional scoped consultations and usage evidence in task records.
- CLI mode: the Orchestrator reads only the first and last line of events.jsonl; README adds a /compact tip.
- CLI workers get the absolute path of `AGENTS.md`, the review worker runs read-only, and the Director records owner decisions under `## Decisions` in `PROJECT.md`.
- The Bootstrap registry example uses `MODEL` and `EFFORT` placeholders. `sessions.ps1` allows missing session IDs only at creation, serializes launches and checks each role for readiness.
- `scripts/install.ps1` and `scripts/install.sh` now install either template and replace `scripts/install-cli.*`. The default is `cli`. Select Desktop mode with `-Template desktop` or the Bash mode argument `desktop` in the [commit-pinned recipes](guides/GETTING_STARTED.md).
- Removed Serena from the optional tools list.
