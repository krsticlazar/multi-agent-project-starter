# Changelog

All notable changes to this project will be documented in this file.

This project follows Semantic Versioning.

## [Unreleased]

- Both modes currently support native Windows with Windows PowerShell 5.1 or Git Bash. Linux and macOS testing is planned, starting with Fedora.

### Added

- Reusable project template with a Bootstrap interview, shared project knowledge, task management, and scoped agent instructions for Codex and Claude Code.
- Local session and communication workflow with durable handoffs and a coordinated usage pause.
- PowerShell and Bash installers that preserve existing project files, including hidden provider configuration.
- Installation, model, plugin, troubleshooting, and contribution guides, plus checks for archive and installer behavior.
- GitHub-first bootstrap choices and phase-scoped execution approvals.
- Bootstrap asks for a Git control mode (owner, agent on approval, or agent locally) and whether AI attribution is allowed. By default there is none, and the Claude Code settings leave out its co-author trailer and pull request line.
- One-line PowerShell and Bash installations into the current directory. Run from the web, `scripts/install.ps1` and `scripts/install.sh` download the GitHub archive, check its ref, and support commit pinning.
- A default add-on list in `docs/PLUGINS.md` with commands and sources. Bootstrap shows it, the owner keeps, removes or pastes more entries, and agents use only the installed ones.
- A code review guide in `docs/REVIEW.md`, adapted from Google's engineering practices, with a review standard, finding labels and a verdict that the closure rules use.
- Cross-session handoffs through the native CLIs only, with one designated writer for role UUIDs and the usage pause, and persistent Codex roles started as interactive sessions.
- A workspace layout next to the repository layout. Bootstrap detects or asks which one fits, and records it in `AGENTS.md`. In the workspace layout the AI records stay in an outer folder, the application repository sits inside it, and every session starts from the outer folder. It replaces the local-only workflow records option.
- A shared `.ignore` that keeps Git-ignored local Markdown records selectable through `@` in Codex and Claude Code, with placement rules in `docs/FILEMAP.md` and Claude Code `Read` deny rules for common secret files.
- `session-peer` messaging from Codex to Claude sessions that are open in Desktop, addressed by session name, with the terminal procedure kept for sessions that are not loaded there.
- A CLI mode in `template_cli/`, installed by default with `scripts/install.ps1` or `scripts/install.sh` and recommended in the README. Four long-lived Claude Code sessions run the project in their own Windows Terminal windows: a Director the owner talks to, a Planner in plan mode, an Orchestrator that runs Codex workers through `codex exec` and `codex exec resume` with briefs, reports and logs under `.runtime/tasks/`, and a Reviewer for each completed phase. They message each other with native `SendMessage`. Bootstrap records the project and permission choices, starts the sessions with `.claude/sessions.ps1`, checks that each one answers, records them in `.runtime/sessions.json` and writes `START_AGENTS.cmd`, which resumes the same sessions without a prompt.

### Changed

- CLI Bootstrap now asks separately about Codex worker permissions. The worker check, launch and resume use the recorded choice, defaulting to the workspace sandbox.
- The add-on guide includes an opt-in Context Mode entry for long Claude Code test runs.
- Both modes: the Director shows the owner a short phase summary with the plan file path and starts execution only after the owner approves.
- CLI mode: the owner approves through the Director, which relays the answer. A new Git control mode, agent, lets the Orchestrator commit and push on its own.
- The CLI mode no longer keeps Bootstrap as a single lead. Bootstrap separates unattended messaging from isolated Director and Orchestrator permission bypass, disables the [retiring Advisor tool](https://code.claude.com/docs/en/advisor) even for older registries, and ends after the four sessions answer. A project set up with the single lead needs the new template files and a new Bootstrap run.
- Both templates ship synchronized copies of the common interview, engineering guidelines and add-on catalog. Desktop checkpoint discovery metadata comes from the shared skill. Installer tests check for drift.
- Bootstrap records add-on readiness separately from the catalog. It keeps sanitized pasted notes and the answer to "Anything else to note before we start?" in `.runtime/owner-notes.md` after private path checks. Only owner-approved summaries may be shared.
- The CLI worker commands use `MODEL`, `EFFORT` and `WORKDIR` placeholders, including `-C` on resume, and the Orchestrator treats a last `events.jsonl` line other than `turn.completed` as an interrupted run. Workers leave secret files unopened unless the brief names them, research goes to Codex workers, and repeated text is gone from the CLI template.
- `bash scripts/test-installers.sh` checks both installers with both templates without requiring Python.
- The Desktop template moved to `template_desktop/`.
- An optional persistent reviewer checks each completed phase as a whole, and the Orchestrator records repeated mistakes as review lessons for new briefs. Development can pause while it reviews. The Supervisor and the reviewer each keep one session per project, and the Director offers "Ask the Supervisor" as an option. Research workers use an installed deep research add-on.
- A second mixed profile, Claude leads Codex executes. A Sonnet Director writes prompts and reports progress. Opus runs the Planner (in plan mode, with Sonnet research workers) and the reviewer. A Sol Orchestrator delegates to Sol, Luna and Sonnet Claude workers for design and domain logic, and reuses the same subagent for the same part of the code.
- Plans use numbered phases (`Phase 0`, `Phase 1`) with numbered steps (`3.3`). The Planner drafts in `.runtime/plans/` and returns the draft's path and a summary. `PLAN.md` is written after the owner approves.
- Refined the starting model profiles, bounded mechanical delegation, and approval rules for premium models and substitutions.
- Defined independent review tiers, critical task closure checks, optional scoped consultations and usage evidence in task records.
- CLI mode: the Orchestrator reads only the first and last line of events.jsonl; README adds a /compact tip.
- CLI mode: workers get the absolute path of `AGENTS.md`, the review worker runs read-only, the Director records owner decisions under `## Decisions` in `PROJECT.md`, and `sessions.ps1` accepts an empty session ID and reports an open session that never started.
- Installers: `scripts/install.ps1` and `scripts/install.sh` now install either template, `-Template cli|desktop` in PowerShell and the first argument in Bash, and `scripts/install-cli.*` are gone. The default is `cli`, so the one-liner that used to install the Desktop template needs `-Template desktop` or `bash -s -- desktop`. The Bootstrap registry example uses `MODEL` and `EFFORT` placeholders, and `sessions.ps1` detects an open session from any process, such as an npm install.
- Removed Serena from the optional tools list.
