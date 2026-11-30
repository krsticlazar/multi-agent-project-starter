# Verification and platform status

Last checked on 2026-11-26. In a new environment, verify native feature availability with the installed provider and the selected account.

## Installation

- **Checked:** the installed payload and ZIP installation with Windows PowerShell 5.1, PowerShell 7.6.9 and Git Bash 5.3.15 on native Windows. The repository suite exercises the one-line PowerShell and Bash installations against offline archives.
- **Pending:** a live run of the merged `scripts/install.*` one-liners from GitHub `main` and a pinned commit.
- **Target environments not yet tested:** Linux, macOS and a separate WSL2 user distribution.

Run `python -B -m unittest discover -s scripts -v` for archive installation, collision cases and the one-line installations. It exercises the installers available on the host.

Codex detected the project guidance and the checkpoint skill through the native client. Claude Code validated the project agent and skill definitions locally without sign-in.

## Native transport

| Route | Verified on Windows | Use |
| --- | --- | --- |
| Codex → Codex | With Codex CLI 0.172.0, `queue --resume` woke a saved idle session, and an open idle Desktop session consumed an external queue item. | Use the registered UUID. Verify native acceptance, envelope receipt and task completion separately. |
| Claude Code → Claude Code | With CLI 2.1.332, a sender reached a named local peer through `SendMessage`, and the idle target answered without a user prompt. | Use the native tools with verified local peers. Keep the envelope pending until `receive`. |
| Claude Code → Codex | Uses the same Codex queue. A live run from a Claude shell is still open. | `send FILE --wake` |
| Codex → Claude Code | The official Claude `-p` client delivered a marker through native `SendMessage`, and the running target answered. | With owner opt-in, `send FILE --wake --claude-relay NAME`, then `receive`. |

The Codex App Server listed `gpt-6.2-sol` and `gpt-6.2-astra` with `low` through `ultra` reasoning, and `gpt-6-luna` through `max`, for the test account. [Codex CLI](https://learn.chatgpt.com/docs/cli/reference) · [Codex App Server](https://learn.chatgpt.com/docs/app-server) · [Claude Code messaging](https://code.claude.com/docs/en/cross-session-messaging) · [Claude Code CLI](https://code.claude.com/docs/en/cli-reference)

## Desktop

- **Codex Desktop.** A `codex://threads/<id>` link opened a headless session with its history. External queue items started turns in an open idle session, including one queued during an active turn. Automatic sidebar placement and TUI handoff are unverified. [Codex Desktop commands](https://learn.chatgpt.com/docs/reference/commands)
- **Claude Code Desktop.** CLI 2.1.332 exposes `--desktop`. CLI and Desktop keep separate session lists, so end the previous writer before opening the same UUID in Desktop. Roster discovery of Desktop-managed sessions, live cross-surface delivery and Desktop history display are open. [Claude Code Desktop](https://code.claude.com/docs/en/desktop#coming-from-the-cli)

For the first real project check, record each role's ID and workspace. Confirm native acceptance, one `receive` per envelope, and a `REPORT` visible to the Director. Check that a held or unidentified Claude peer leaves the envelope pending. Keep one writer per session.

## Local document discovery

A synthetic Windows fixture checked the [FileMap rules](../template/docs/FILEMAP.md) in the `@` pickers of Codex CLI 0.172.0, Codex Desktop 26.1120.6357.0, Claude Code CLI 2.1.332 and the Claude Desktop 6.28899.6.0 Code tab. Re-included documents were selectable in both CLIs and Codex Desktop, while dependencies, build output, datasets and dummy secrets stayed hidden, and Claude `Read` deny rules blocked the dummy secrets. The Desktop Code tab needed qualified paths, and a bare `@` in Claude Code CLI listed the unfiltered root. [Claude Code settings](https://code.claude.com/docs/en/settings)

## Live Codex workflow

A disposable Windows project ran from installation to final report with live Codex agents: Bootstrap, Director, Planner, owner approval, Orchestrator, one native worker, and a `REPORT` back to the Director. In a later fixture, two already-loaded Desktop sessions with workspace access completed a `TASK` and `REPORT` round trip without an intermediate user prompt, and replayed envelopes reused their receipts.

**Current Windows boundary.** Keep both Desktop sessions loaded with verified workspace access. The daemon can wake an unloaded session, but unattended execution in that process depends on Windows workspace provisioning. When the target cannot run the helper, the envelope stays pending.

For the project workflow, use the [getting-started guide](GETTING_STARTED.md) and the [relay procedure](../template/docs/COMMUNICATION.md).
