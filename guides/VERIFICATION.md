# Verification and platform status

Session communication was checked on native Windows 11 with Codex CLI 0.172.0. The Desktop and picker tests used Claude Code 2.1.332 on 2026-11-30. The direct CLI checks were repeated with Claude Code 2.1.333 on 2026-12-01.

## Installation

- **Checked:** the installed payload and ZIP installation with Windows PowerShell 5.1, PowerShell 7.6.9 and Git Bash 5.3.15 on native Windows. The repository suite exercises the one-line PowerShell and Bash installations against offline archives.
- **Pending:** a live run of the merged `scripts/install.*` one-liners from GitHub `main` and a pinned commit.
- **Target environments not yet tested:** Linux, macOS and a separate WSL2 user distribution.

Run `python -B -m unittest discover -s scripts -v` for archive installation, collision cases and the one-line installations. It exercises the installers available on the host.

Codex detected the project guidance and the checkpoint skill through the native client. Claude Code validated the project agent and skill definitions locally without sign-in.

## Native transport

| Route | Verified on Windows | Use |
| --- | --- | --- |
| Codex → Codex | With CLI 0.172.0 the Codex shell queued a marker to a loaded idle thread and verified the matching completed turn. A separate queue item sent without `--resume` while the target was unloaded waited until the thread was loaded. An earlier check verified delivery to an open idle Desktop session. | Use the provider-issued thread UUID. Verify the new completed turn and the requested output. |
| Existing Claude conversation | Claude CLI 2.1.332 continued a closed conversation by UUID and returned a new answer with its earlier context. | Continue in the recipient's terminal, or resume it after its writer exits. |
| Claude Code → Codex | Claude's Bash tool queued two distinct markers. A saved `notLoaded` thread completed the first with `--resume`. The same thread, confirmed loaded and idle, completed the second without it. Both replies were verified in the target's turn history. | Run `codex queue` from Claude's shell. Check the completed target turn. |
| Codex → Claude Code | Terminal creation, UUID continuation and handoff to the Desktop project folder all worked. | Use the [terminal procedure](../template/docs/COMMUNICATION.md#launch-claude-code-from-codex). |

The owner verified the single-writer lock in both directions. For a thread open in Codex Desktop, `codex resume UUID "PROMPT"` stopped with “This conversation is open in another app” and offered retry or fork. `codex queue --thread UUID --message TEXT` delivered the instruction to the same open thread.

With `codex queue --thread UUID --message TEXT --resume`, a throwaway thread open in Desktop completed the requested turn despite an active-writer warning. An idle terminal TUI completed separate queued turns with and without that option. For an unloaded target the queue option loaded the saved thread and delivered the message. When the terminal was busy, the queue accepted a message during the current turn. The next turn started 62 ms after the first completed and returned the requested marker.

With Claude Code 2.1.333, `claude -p --resume` wrote to a throwaway UUID already open in Desktop. Its Desktop index retained the earlier activity time. Whether Desktop displayed the new turn or preserved it after later input could not be established from disk. In a separate idle terminal session, the original client and the second process wrote replies with divergent parent chains under the same UUID. Close the session in its current client before resuming from elsewhere.

The Codex App Server listed `gpt-6.2-sol` and `gpt-6.2-astra` with `low` through `ultra` reasoning, and `gpt-6-luna` through `max`, for the test account. [Codex CLI](https://learn.chatgpt.com/docs/cli/reference) · [Codex App Server](https://learn.chatgpt.com/docs/app-server) · [Claude Code CLI](https://code.claude.com/docs/en/cli-reference)

## Desktop

- **Codex Desktop 26.1120.6357.0.** The Windows package registers the `codex:` URL scheme. The interactive CLI's `/app` command uses `codex://threads/<id>` for the current thread. An earlier Windows check opened a headless thread by that link and delivered queued turns to an idle Desktop thread. Automatic project sidebar placement remains unverified. [Codex Desktop commands](https://learn.chatgpt.com/docs/reference/commands) · [CLI 0.172.0 handoff implementation](https://github.com/openai/codex/blob/rust-v0.172.0/codex-rs/tui/src/app/history_ui.rs)
- **Claude Desktop 6.28899.6.0.** With Desktop running, PowerShell 5.1, Git Bash and the Codex shell with a PTY all transferred a closed CLI session using `claude --desktop --resume UUID` (exit 0). Desktop indexed the original UUID under the exact project folder, for both print-mode and interactive histories. Adding a prompt to `--desktop`, with or without `--resume UUID`, exited 1. The Codex shell with redirected output also exited 1. The foreground process changed to Claude Desktop after a successful handoff. Cold start was untested because Desktop was already running. [CLI handoff procedure](../template/docs/COMMUNICATION.md#launch-claude-code-from-codex)
- **Claude CLI picker.** In the same project, exact-name searches found the interactive session and a stopped background session. The picker omitted a named print-mode session whose explicit UUID resumed successfully. New print sessions started with lowercase and extended-length drive paths used the same transcript directory as the ordinary uppercase path on this host. The lowercase spelling persisted in the individual transcript. A supervised interactive turn followed by `/exit` preserved the UUID for handoff. [Claude sessions](https://code.claude.com/docs/en/sessions#where-the-session-picker-looks)

For a new project, confirm the role UUID and workspace, send one authorized instruction, and verify the expected reply and task output. Keep one writer per session.

## Local document discovery

A synthetic Windows fixture checked the [FileMap rules](../template/docs/FILEMAP.md) in the `@` pickers of Codex CLI 0.172.0, Codex Desktop 26.1120.6357.0, Claude Code CLI 2.1.332 and the Claude Desktop 6.28899.6.0 Code tab. Re-included documents were selectable in both CLIs and Codex Desktop, while dependencies, build output, datasets and dummy secrets stayed hidden, and Claude `Read` deny rules blocked the dummy secrets. The Desktop Code tab needed qualified paths, and a bare `@` in Claude Code CLI listed the unfiltered root. [Claude Code settings](https://code.claude.com/docs/en/settings)

## Live Codex workflow

A disposable Windows project ran from installation to final report with live Codex agents: Bootstrap, Director, Planner, owner approval, Orchestrator, one native worker, and a `REPORT` back to the Director.

**Current Windows boundary.** A queued instruction runs with the target's native permissions. Verify its workspace access before assigning work.

For the project workflow, use the [getting-started guide](GETTING_STARTED.md) and the [CLI procedure](../template/docs/COMMUNICATION.md).
