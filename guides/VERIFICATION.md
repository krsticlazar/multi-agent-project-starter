# Verification and platform status

Checked on native Windows 11 with Codex CLI 0.172.0, Codex Desktop 26.1120.6357.0, Claude Code 2.1.332–2.1.333 and Claude Desktop 6.28899.6.0, from 2026-11-30 to 2026-12-02.

## Installation

- **Checked:** the installed payload and ZIP installation with Windows PowerShell 5.1, PowerShell 7.6.9 and Git Bash 5.3.15. The installer checks also run the one-line installations against offline archives: `bash scripts/test-installers.sh`.
- **Pending:** a live run of the `scripts/install.*` one-liners from GitHub `main` and from a pinned commit.
- **Not yet tested:** Linux, macOS and WSL2.

## Native transport

| Route | Result |
| --- | --- |
| Any session → Codex | `codex queue --thread UUID --message TEXT --resume` delivered to a thread open in Desktop, open in a terminal, busy, or not loaded. Each delivery was confirmed in the target's turn history. |
| New Codex role | A thread started with `codex exec` (`source: exec`) appeared in Codex Desktop as an automation run. A thread started as an interactive `codex` session from the project root (`source: cli`) opened through `codex://threads/THREAD_ID` as a local conversation and ran in Desktop. |
| Codex → Claude Code | `claude -p` created or continued a closed session by UUID. `claude --desktop --resume UUID` then added it to the Desktop project list from PowerShell, Git Bash and the Codex shell. |
| Claude Code → Claude Code | Native `SendMessage` reached a local peer, which answered without a user prompt. |

Each conversation has one writer. Codex refuses `codex resume` on a thread open in Desktop, but `codex queue` still delivers to it. Claude has no lock, and a second `claude -p --resume` on an open session wrote a separate branch of the same transcript, so close a Claude session before resuming it elsewhere. The [communication guide](../template_desktop/docs/COMMUNICATION.md) has the commands.

**Untested:** Claude Desktop cold start, automatic Codex sidebar placement, and whether Claude Desktop keeps a turn written from outside while the session is open there.

## Workspace layout

Checked on 2026-12-03 with an outer folder that is not a Git repository and an application repository in a subfolder. Codex (`codex exec`) and `claude -p` started from the outer folder loaded its `AGENTS.md`. Codex started inside the application repository loaded only the repository's own `AGENTS.md`. From the outer session, Codex wrote into the repository, created a worktree under `.worktrees/` with `git -C` and edited it. `rg --files --hidden` hid `.worktrees/` and non-Markdown runtime files. The interactive Codex start showed a trust prompt that called the outer folder a Git project. Without trust, Codex ignored the project `.codex/config.toml`.

**Untested:** a trusted outer folder (project config and agents), the Claude Desktop handoff, Codex and Claude Desktop, and the `@` pickers.

## Local document discovery

A Windows fixture checked the [FileMap rules](../template_desktop/docs/FILEMAP.md) in the `@` pickers of Codex CLI, Codex Desktop, Claude Code CLI and the Claude Desktop Code tab. Re-included documents were selectable and secrets stayed hidden. The Desktop Code tab needed qualified paths.

## Live Codex workflow

A disposable Windows project ran from installation to final report with live Codex agents: Bootstrap, Director, Planner, owner approval, Orchestrator, one native worker, and a `REPORT` back to the Director. A queued instruction runs with the target's native permissions, so verify its workspace access before assigning work.
