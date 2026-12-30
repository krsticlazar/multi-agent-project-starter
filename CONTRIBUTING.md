# Contributing

Keep public repository content in English. Put installable project files under `template_windows_cli/`, `template_linux/` or `template_windows_desktop/`, distribution scripts and their installer checks under `scripts/`, and starter user documentation under `guides/`. Keep native settings minimal and shared behavior in a provider-independent source whenever possible.

## Changes

- Keep project requirements, plans, and memory independent of provider session history.
- Put provider-specific arguments only where the current supported formats need them. Link to the provider's documentation and state the version and environment used for any local verification.
- Under `template_windows_desktop/`, edit the `<!-- shared:… -->` sections of `ASK_ME.md`, `AGENTS.md`, `docs/PLUGINS.md` and `docs/COMMUNICATION.md` for the common interview, engineering guidelines, add-on catalog and naming rule. Edit the single-line checkpoint description in `.agents/skills/project-checkpoint/SKILL.md`. Keep mode-specific instructions and project readiness outside the markers.
- Edit the Desktop Claude adapters in `.claude/agents/` for shared names, descriptions and instruction bodies. Keep exactly two frontmatter fields, `name` and `description` in that order, between `---` fences, with one space after each colon. Follow the frontmatter with a blank line and a nonempty Markdown body. Each value starts with an ASCII letter. Names may also contain digits, underscores and hyphens. Descriptions may also contain digits, internal spaces and `.,_()!?/-`. Quoted values, YAML comments, tags, collections, multiline values, and other YAML syntax are unsupported. Boolean and null keywords (including `y`, `n`, `yes`, `no`, `on`, and `off`, in any case) are rejected. Use LF line endings and avoid control characters other than tabs in the body. The sync script updates the corresponding Codex TOML files and rejects unsupported layouts that could contain provider-specific settings. Edit the root `.ignore` shared discovery block to update the Desktop copy.
- Run `bash scripts/sync-shared.sh --write` in the starter checkout and review the generated copies alongside the sources. The installer suite runs `bash scripts/sync-shared.sh --check` to detect drift. The CLI rules, role files, plugin catalog and inbound settings in `template_windows_cli/` also supply the Linux copies. All templates ship complete files and need no sync step after installation.
- Keep `scripts/payload.txt` in sync with the tracked files under all template folders (`git ls-files template_windows_cli template_windows_desktop template_linux`). Review every inventory change. Both installers copy only the explicitly listed, case-sensitive paths from the selected template.
- Run the [Linux checks](guides/VERIFICATION.md#linux-cli) on native Linux.
- Run the [offline Windows checks](guides/VERIFICATION.md#offline-windows-checks) from Git Bash with Git, PowerShell 7 and Windows PowerShell 5.1 installed. The installer checks cover direct, archive-based and one-line installation. Windows CI runs the same checks. Live provider and download checks require an explicitly chosen disposable project and are optional for this suite.
- Run `git diff --check`. Review new files for secrets, session IDs, runtime data, and unrelated changes. Keep `.runtime/` local. See [verification notes](guides/VERIFICATION.md) for the other checks.

## Versioned archives

Use Conventional Commits and Semantic Versioning with `vX.Y.Z` tags. Keep changes under **Unreleased** in [the changelog](CHANGELOG.md) until a release owner assigns a version. The package is a source snapshot that includes the installer, payload inventory, and all three template payloads. The installer copies the approved paths for `template_windows_cli/`, `template_linux/` or `template_windows_desktop/`, whichever it is asked for. GitHub can generate ZIP and tar archives from the chosen tag. The following command prepares a ZIP from an existing tag without a remote action.

```sh
git archive --format=zip --prefix=multi-agent-project-starter-vX.Y.Z/ -o multi-agent-project-starter-vX.Y.Z.zip vX.Y.Z
```

Substitute a real tag. Before publishing, inspect the archive for `.git` metadata, runtime artifacts, and credentials. Extract it into a scratch location and run the installer from there. A project owner performs commits, pushes, tags, and release publication. Agents can prepare the change and propose a commit message.
