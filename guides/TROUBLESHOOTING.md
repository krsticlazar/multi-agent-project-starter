# Troubleshooting

## The installer kept an existing path

Review the existing path and compare it with the file under the extracted `template/`. Merge required Bootstrap references or provider settings deliberately. If a file blocks a template directory or a template path points to a link, the installer skips that path. Resolve the collision before relying on that part of the template.

Use the real filesystem path if PowerShell reports a linked destination. Both installers require the destination's parent directory to exist.

If PowerShell blocks a downloaded script, review the source and follow your organization's execution policy. On an unmanaged system where the downloaded-file marker is the cause, you can unblock just the verified `scripts/install.ps1` file with `Unblock-File -LiteralPath .\scripts\install.ps1`. Git Bash is another Windows install path. [PowerShell execution policies](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_execution_policies)

## Bootstrap could not open Director

Start a new session in the same project root and paste the handoff prompt Bootstrap printed. If the provider exposes a session ID, record it in the private session note. If it exposes neither an ID nor a link, record the handoff and use the role prompt on return. Resume a saved session only after its writer exits. [Communication workflow](../template/docs/COMMUNICATION.md)

If the native Windows sandbox blocks the Bootstrap session's filesystem commands, check the current client and its permission profile. Continue in a supported project session with authorized workspace access. Keep the pending handoff until that session can read and update the project files. [Codex Windows sandbox](https://learn.chatgpt.com/docs/windows/windows-sandbox)

## A CLI session does not appear in the desktop app

Confirm the client, account and workspace, project directory, and OS runtime. A saved session ID can be valid even when the client does not show it in the current sidebar. Check the native session list in the same environment. [Verification results](VERIFICATION.md) · [Communication workflow](../template/docs/COMMUNICATION.md)

Codex Desktop lists a thread created with `codex exec` as an automation run, not a local chat. Its rollout file shows `source: exec`. Start the role again as an [interactive session](../template/docs/COMMUNICATION.md#open-or-resume-a-session), record the new thread ID and retire the old one.

Claude's interactive picker omits sessions created with `-p`. Continue one by its saved UUID, or follow the [terminal procedure](../template/docs/COMMUNICATION.md#launch-claude-code-from-codex) for a role that must appear in both lists.

## Codex says “This conversation is open in another app”

Each thread has one writer, so `codex resume` cannot take over a thread open in Desktop. Send to it with `codex queue` as described in [provider routing](../template/docs/COMMUNICATION.md#provider-routing).

## A turn stopped, a handoff failed, or a provider hit a limit

Check the assigned task and local runtime status. A terminal task report needs an explicit outcome and evidence. Keep the pending report and checkpoint, then send it only once when the destination becomes available. If a subscription limit triggered a pause, checkpoint ongoing work and wait for explicit approval before resuming. [Project workflow](../template/docs/WORKFLOW.md) · [Communication workflow](../template/docs/COMMUNICATION.md)

If `codex queue` exits 0 without a target response, check the thread's history and `codex app-server daemon version` before sending again. A Claude session open in another client must be closed before you resume it. See [provider routing](../template/docs/COMMUNICATION.md#provider-routing).

## Runtime state appears in `git status`

Check `git ls-files -- .runtime` for tracked paths. For an ignored probe file, `git check-ignore -v -- .runtime/probe.txt` shows the matching rule. Keep `/.runtime/` in the root `.gitignore` or the runtime's internal ignore rule when setup uses one. If runtime files are already tracked, resolve that index state with the project owner before writing session data. Git ignore rules do not protect files already in the index.

## Native settings, models, or agents are missing

Check that the session is rooted at the installed directory and that the native client trusts that project when prompted. Inspect installer collisions and restart a session when the client requires it. Use the provider's model picker to verify current access. Then update the project profile after an approved change. [Models](MODELS.md) · [Plugins and skills](PLUGINS.md)
