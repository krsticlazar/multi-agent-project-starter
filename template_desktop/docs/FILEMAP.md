# Local document discovery

FileMap keeps useful Git-ignored documents selectable through the `@` file picker of Codex and Claude Code. `.gitignore` decides what Git tracks. The root `.ignore` re-includes selected ignored paths for search tools only. Both clients read it natively, so no script, hook or custom file suggestion is needed.

## Where documents belong

Track a document when everyone who clones the repository needs it and it holds no private data. This covers source documentation, `docs/`, `tasks/` and the root records in the repository layout. In the workspace layout the outer folder is not a Git repository, so its `.gitignore` has no effect there and `.ignore` alone decides what the pickers hide.

Put any other local document under `.runtime/` as Markdown:

| Path | Content |
| --- | --- |
| `.runtime/STATE.md` | Main role UUIDs, workspaces, assignments and project pause |
| `.runtime/owner-notes.md` | Sanitized free-form owner notes for which sharing requires explicit approval |
| `.runtime/subagents.md` | The Orchestrator's subagents and Claude workers, by area |
| `.runtime/docs/` | Local task notes and internal documentation |
| `.runtime/plans/` | Plan drafts awaiting owner approval |
| `.runtime/prompts/` | Local prompts and briefs |
| `.runtime/handoffs/` | Handoff notes and reports awaiting the next authorized turn |
| `.runtime/archive/` | Stale local documents, hidden from discovery |

Only `*.md` under `.runtime/` is discoverable. Non-Markdown files are excluded from the search rules below.

## Rules for agents

1. Decide tracked or local before you create a document. Never track a local document to make it visible, and never use `git add -f`.
2. Keep Git exclusions in `.gitignore` or `info/exclude`. Use `.ignore` only for anchored re-includes and the trims they need. Do not copy `.gitignore` rules into it.
3. Keep re-includes narrow. Add a single file as `!/path/FILE.md`. For a local directory outside `.runtime/`, copy the four-line Markdown block that `.ignore` uses for `.runtime/`, then trim unwanted subfolders such as `/dir/raw/`. Never add `!*`, `!.*`, unanchored names or a bare `!/dir/`.
4. Claude Code lists everything under a re-included directory, even paths `.gitignore` excludes. Codex still applies `.gitignore` inside it. The Markdown-only block keeps both clients consistent and keeps dependencies, build output, caches, datasets, ETL output and secrets hidden.
5. Before writing private state and after changing either ignore file, locate every enclosing Git working tree with `git rev-parse --show-toplevel` from the installation root and its ancestors. In each enclosing repository, use its root-relative paths. Run `git ls-files -- PATH` separately for each private tree (`.runtime/`, `.worktrees/` when used) and any private file outside them. Require exit 0 and empty output. Run `git check-ignore --quiet -- PATH` (exit 0 required) for each private directory and each actual file to be written, including paths inside the tree. A successful check of a probe file alone is insufficient. Resolve any tracked files, failed checks or missing exclusions with the owner before writing private state. Never untrack files automatically. In a workspace with no enclosing Git repository, confirm the private paths are outside all application repositories. Only skip Git checks for paths outside every Git working tree. An unexpected Git error is a blocked check. Where ripgrep is available, `rg --files --hidden` approximates what the pickers list.
6. Read only the documents the current task needs, on demand. Do not import local documents into `AGENTS.md` or `CLAUDE.md`, and do not search or read `.runtime/` wholesale.
7. Ignore rules and picker filtering are not access control. Every client can still open an explicit path. Keep secrets out of the project tree. Claude Code's shipped `Read` deny rules block its native reads of `.env`, `.env.*`, `*.pem` and `*.key` files, including `.env.example`. They do not filter the picker or isolate the filesystem.
8. Ignored files are absent from fresh clones, new worktrees and cloud sessions. Pass explicit paths in the primary checkout.

## Client behavior

Observed on Windows with Codex CLI 0.172.0, Codex Desktop 26.1120.6357.0, Claude Code CLI 2.1.332 and Claude Desktop 6.28899.6.0 (Code tab).

| Client | Behavior |
| --- | --- |
| Codex CLI | Works. Search by file name. Path queries may need backslashes on Windows, such as `@.runtime\docs`. |
| Codex Desktop | Works. Prefer exact file names, because files share the menu with conversations and apps. Check the selected reference before sending. |
| Claude Code CLI | Works with `respectGitignore` left at its default `true`, from version 2.1.311. Setting it to `false` lists every ignored file and disables the re-include. |
| Claude Desktop Code tab | Builds its own list. Use qualified paths such as `@./PLAN.md` or `@.runtime/docs/NOTES.md`. Short names are unreliable, and browsing a directory such as `@.runtime/` can show ignored paths. |

- A bare `@` can list the folder unfiltered, unlike a typed query.
- Claude Code's Glob tool ignores ignore files by default and can find paths the picker hides. Its Grep tool follows `.gitignore` and `.ignore`.
- Shell searches with ripgrep also follow `.ignore`, so re-included documents can appear in repository-wide searches. Keep `.runtime/` focused and archive stale documents.
- Claude Code reads `.ignore` only from the repository root and the working directory. Keep every rule in the root file.
