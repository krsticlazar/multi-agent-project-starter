# Git setup and publishing

## Inspect and agree

1. Identify the project directory and the application repository from the layout in `AGENTS.md`. Run `git rev-parse --show-toplevel` there and compare it with the intended root. A starter folder can have no local repository or sit within a parent's checkout. If the root matches, inspect `git branch --show-current`, `git status --short --branch`, `git diff --cached`, and `git remote -v`. Preserve existing staged changes and redact any embedded credentials when reporting URLs. A blank branch can indicate a detached checkout.
2. Ask whether a GitHub repository exists, its URL, or whether the owner wants a new empty repository. Check that remote separately with existing sign-in, for example `git ls-remote --symref APPROVED_URL HEAD` and `git ls-remote APPROVED_URL`. A successful listing with no refs differs from a failed access check. Confirm the intended branch and history before linking an existing remote. Ask before initializing Git or changing a remote.
3. If the owner will create the remote, give a short first response with a suggested repository name, one-line description and visibility recommendation. Ask the owner to leave README, `.gitignore` and license unset for the empty remote. Wait for confirmation and the URL. Confirm the license choice separately before adding a license. Keep repository creation, visibility and checkpoint publication explicit. [Create a GitHub repository](https://docs.github.com/en/repositories/creating-and-managing-repositories/creating-a-new-repository)

## Workspace layout

In the workspace layout, the outer folder is not a Git repository. Run every Git command against the application repository with `git -C PATH`, for example `git -C ./REPO-NAME status --short --branch`. Keep runtime, real environment files, credentials, private prompts, session IDs, handoffs and private logs out of the application repository. The outer folder has no Git history, so keep your own backup of it.

On the first start in the outer folder, Codex asks to trust it and may call it a Git project. Trust the outer folder only, never the application repository. Until it is trusted, Codex ignores the project `.codex/config.toml` and project MCP servers. If Git reports dubious ownership of the application repository, pass `-c safe.directory=PATH` on that command and leave the global Git config unchanged.

## Publish an approved checkpoint

Skip empty checkpoints when the working tree and index are clean. Otherwise propose a Conventional Commit with exact paths and the target branch. Follow the Git control mode in `PROJECT.md`. Owner: the owner commits and pushes. Agent on approval: after the owner approves the checkpoint, the agent stages, commits and pushes it through the local terminal. Agent locally: the agent commits within the approved scope without asking each time, and pushes only after the owner approves. Reuse the configured Git identity and existing sign-in. Inspect staged paths and content before committing, and verify the updated remote branch points to the expected commit after pushing. Preserve other staged changes and existing history. Keep tags and releases with the owner. Unless the owner allowed AI attribution, check the final message for `Co-Authored-By` trailers, AI signatures and promotion and remove them before committing.
