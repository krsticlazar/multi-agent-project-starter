# Contributing

Keep public repository content in English. Put installable project files under `template_cli/` or `template_desktop/`, distribution scripts and their installer checks under `scripts/`, and starter user documentation under `guides/`. Keep native settings minimal and shared behavior in a provider-independent source whenever possible.

## Changes

- Keep project requirements, plans, and memory independent of provider session history.
- Put provider-specific arguments only where the current supported formats need them. Link to the provider's documentation and state the version and environment used for any local verification.
- Keep `scripts/payload.txt` in sync with the tracked files under both template folders (`git ls-files template_cli template_desktop`). Review every inventory change. Both installers copy only the explicitly listed, case-sensitive paths from the selected template.
- Run the [offline Windows checks](guides/VERIFICATION.md#offline-windows-checks) from Git Bash with Git and Windows PowerShell 5.1 installed. The installer checks cover direct, archive-based and one-line installation. Windows CI runs the same checks. Live provider and download checks require an explicitly chosen disposable project and are optional for this suite.
- Run `git diff --check`. Review new files for secrets, session IDs, runtime data, and unrelated changes. Keep `.runtime/` local. See [verification notes](guides/VERIFICATION.md) for the other checks.

## Versioned archives

Use Conventional Commits and Semantic Versioning with `vX.Y.Z` tags. Keep changes under **Unreleased** in [the changelog](CHANGELOG.md) until a release owner assigns a version. The package is a source snapshot that includes the installer, payload inventory, and both template payloads. The installer copies the approved paths for `template_cli/` or `template_desktop/`, whichever it is asked for. GitHub can generate ZIP and tar archives from the chosen tag. The following command prepares a ZIP from an existing tag without a remote action.

```sh
git archive --format=zip --prefix=multi-agent-project-starter-vX.Y.Z/ -o multi-agent-project-starter-vX.Y.Z.zip vX.Y.Z
```

Substitute a real tag. Before publishing, inspect the archive for `.git` metadata, runtime artifacts, and credentials. Extract it into a scratch location and run the installer from there. A project owner performs commits, pushes, tags, and release publication. Agents can prepare the change and propose a commit message.
