# Changelog

All notable changes to this project will be documented in this file.

This project follows Semantic Versioning.

## [Unreleased]

### Added

- Reusable project template with a Bootstrap interview, shared project knowledge, task management, and scoped agent instructions for Codex and Claude Code.
- Local session and communication workflow with durable handoffs and a coordinated usage pause.
- PowerShell and Bash installers that preserve existing project files, including hidden provider configuration.
- Installation, model, plugin, troubleshooting, and contribution guides, plus checks for archive and installer behavior.
- Native Codex wake for registered local sessions, with one submission per relay envelope and a one-time recipient receipt.
- Claude peer handoffs and an opt-in CLI wake for a verified live Claude recipient. Claude sessions can also use the native Codex queue.
- GitHub-first bootstrap choices, local-only workflow records, phase-scoped execution approvals, and quoted Claude relay names with spaces.
- One-line PowerShell and Bash installations into the current directory. Run from the web, `scripts/install.ps1` and `scripts/install.sh` download the GitHub archive, check its ref, and support commit pinning.
- An Owner catalog section in `docs/PLUGINS.md` for the owner's own plugin, MCP and skill notes, which agents use when they name add-ons in delegate briefs.
- A code review guide in `docs/REVIEW.md`, adapted from Google's engineering practices, with a review standard, finding labels and a verdict that the closure rules use.
- Commands for Codex to start, resume or view Claude Code sessions in Desktop by default or in the terminal on request.
- A shared `.ignore` that keeps Git-ignored local Markdown records selectable through `@` in Codex and Claude Code, with placement rules in `docs/FILEMAP.md` and Claude Code `Read` deny rules for common secret files.

### Changed

- Refined the starting model profiles, bounded mechanical delegation, and approval rules for premium models and substitutions.
- Defined independent review tiers, critical task closure checks, optional scoped consultations and usage evidence in task records.
