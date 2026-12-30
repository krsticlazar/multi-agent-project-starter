# Troubleshooting

## The installer kept an existing path

Review the existing path and compare it with the file in the extracted template you selected (`template_windows_cli/`, `template_linux/` or `template_windows_desktop/`). Merge required Bootstrap references or provider settings deliberately. If a file blocks a template directory or a template path points to a link, the installer skips that path. Resolve the collision before relying on that part of the template.

Use the real filesystem path if PowerShell reports a linked destination. Both installers require the destination's parent directory to exist.

If PowerShell blocks a downloaded script, review the source and follow your organization's execution policy. On an unmanaged system where the downloaded-file marker is the cause, you can unblock just the verified `scripts/install.ps1` file with `Unblock-File -LiteralPath .\scripts\install.ps1`. Git Bash is another Windows install path. [PowerShell execution policies](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_execution_policies)

## Bootstrap could not open Director

For CLI mode, follow the single-role recovery instructions for [Linux](../template_linux/ASK_ME.md#recover-one-role) or [Windows](../template_windows_cli/ASK_ME.md#recover-one-role).

For Desktop mode, start a new session in the same project root and paste the handoff prompt Bootstrap printed. If the provider exposes a session ID, record it in the private session note. If it exposes neither an ID nor a link, record the handoff and use the role prompt on return. [Communication workflow](../template_windows_desktop/docs/COMMUNICATION.md)

If the native Windows sandbox blocks the Bootstrap session's filesystem commands, check the current client and its permission profile. Continue in a supported project session with authorized workspace access. Keep the pending handoff until that session can read and update the project files. [Codex Windows sandbox](https://learn.chatgpt.com/docs/windows/windows-sandbox)

## A CLI session does not appear in the desktop app

Confirm the client, account and workspace, project directory, and OS runtime. A saved session ID can be valid even when the client does not show it in the current sidebar. Check the native session list in the same environment. [Verification results](VERIFICATION.md) · [Communication workflow](../template_windows_desktop/docs/COMMUNICATION.md)

Codex Desktop lists a `codex exec` thread as an automation run, not a local chat (its rollout file shows `source: exec`). Restart the role as an [interactive session](../template_windows_desktop/docs/COMMUNICATION.md#open-or-resume-a-session).

Claude's interactive picker omits sessions created with `-p`. See the [terminal procedure](../template_windows_desktop/docs/COMMUNICATION.md#launch-claude-code-from-codex) for a role that must appear in both lists.

## Mouse clicks do nothing in a Claude Code window

Claude Code handles clicks only in [fullscreen rendering](https://code.claude.com/docs/en/fullscreen), and it can switch to the classic view after failed starts. The CLI mode launcher turns it on. In a session started another way, run `/tui fullscreen`. From the keyboard, `Ctrl+X` then `Ctrl+A` collapses a plugin's band.

## Codex says “This conversation is open in another app”

`codex resume` cannot take over a thread open in Desktop. Send to it with `codex queue` as described in [provider routing](../template_windows_desktop/docs/COMMUNICATION.md#provider-routing).

## A turn stopped, a handoff failed, or a provider hit a limit

Check the assigned task and local runtime status. Keep the pending report and checkpoint, then send it only once when the destination becomes available. If a subscription limit triggered a pause, follow the [coordinated pause](../template_windows_desktop/docs/WORKFLOW.md#coordinated-pause). [Communication workflow](../template_windows_desktop/docs/COMMUNICATION.md)

If `codex queue` exits 0 without a target response, see [provider routing](../template_windows_desktop/docs/COMMUNICATION.md#provider-routing).

## Runtime state appears in `git status`

Before writing private state, find every enclosing Git working tree, including a parent checkout, with `git rev-parse --show-toplevel` from the installed root and its ancestors. Use repository-relative paths for the checks. Require `git ls-files -- PATH` to exit 0 and return no paths for the full private trees (`.runtime/`, `.worktrees/` when used) and private files outside them. Use `git check-ignore --quiet -- PATH` to confirm effective exclusions (exit 0) for the directories and each actual private file to be written. Use `git check-ignore -v -- PATH` to diagnose a missing or negated exclusion. Keep `/.runtime/` in the repository's `.gitignore` or the appropriate local Git exclusions. A probe can pass while another file is tracked or unignored. Resolve any tracked files, failed checks or missing exclusions with the owner before writing private data. Never untrack files automatically. A non-Git outer workspace may hold private files when they are outside all Git working trees. An unexpected Git error still blocks writing.

## Native settings, models, or agents are missing

Check that the session is rooted at the installed directory and that the native client trusts that project when prompted. Inspect installer collisions and restart a session when the client requires it. Use the provider's model picker to verify current access. Then update the project profile after an approved change. [Models](../template_windows_desktop/docs/MODELS.md) · [Plugins and skills](PLUGINS.md)
