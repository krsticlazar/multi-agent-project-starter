# Session communication

Use native subagents for work that fits inside one parent session. Give longer-lived roles fresh sessions with only their assigned brief and project references. A role, a provider session, a business task and a worktree each have their own identity.

## Open or resume a session

Start a fresh chat in the chosen provider and working directory. Use the role prompt in `docs/roles/` and the provider selection in [MODELS.md](MODELS.md). Ask the session to confirm its role, the project path and its immediate responsibility. Capture its actual native session ID from the provider. A session name, a locally generated UUID or the ID of an in-process worker is insufficient.

Codex can start a persistent CLI thread with `codex exec --json -` and a brief on stdin. The `thread.started` event contains `thread_id`. Add `--skip-git-repo-check` when the project has no Git repository. Set `--sandbox read-only` for an initial confirmation that needs no edits. For follow-up work, send a message to the same UUID using [provider routing](#provider-routing). See [Codex non-interactive mode](https://learn.chatgpt.com/docs/non-interactive-mode) and the [CLI reference](https://learn.chatgpt.com/docs/cli/reference).

Start a Claude role with `claude --name PROJECT-ROLE` from its working directory. Give it the role briefing and confirm it can read the authorized project files. Get the real UUID from `/status` or the full `sessionId` in `claude agents --json --all --cwd PROJECT_DIRECTORY`. If you choose `claude --bg`, use the short job `id` for `claude attach JOB_ID` and record the full `sessionId` in the role handoff. Review native background worktree isolation and its Git behavior before using it for roles authorized to edit. A background worker can stop when idle. Use `claude -p --output-format stream-json --verbose` for a one-shot readiness check in a trusted project and read the `session_id` from its `system/init` or `result` record. Check which authentication is active before a headless run. See [Claude CLI reference](https://code.claude.com/docs/en/cli-reference), [background sessions](https://code.claude.com/docs/en/agent-view) and [programmatic mode](https://code.claude.com/docs/en/headless).

### Launch Claude Code from Codex

Run Claude from the role's working directory, using the provider, model, effort and Desktop preference recorded in [MODELS.md](MODELS.md). Substitute the approved model and effort for `MODEL` and `EFFORT`. Omit either flag when that field uses the provider default. Save the authorized prompt under `.runtime/prompts/` using a unique request and role name. The examples run from the primary project root. From a linked worktree, refer to the brief by its verified absolute path in the primary checkout, or use an authorized ignored copy in that worktree. Passing a short literal instruction preserves quotes and shell syntax inside the file, including on Windows PowerShell 5.1. A short, literal task can also be supplied directly. Use the recorded directory and exact UUID for a follow-up after the previous writer exits.

| Terminal operation | Command |
| --- | --- |
| Start a named session | `claude -p --name PROJECT-ROLE --model MODEL --effort EFFORT --output-format json -- 'Read .runtime/prompts/REQ-001-planner.md and perform the authorized assignment.'` |
| Continue the same session | `claude -p --resume UUID --model MODEL --effort EFFORT --output-format json -- 'Read .runtime/prompts/REQ-001-planner.md and perform the authorized assignment.'` |

Wait for exit, check `is_error` and the answer in `result`, and capture the returned `session_id`. On resume, compare it with the recorded UUID. If the owner wants the session in the Desktop project list, run step 3 below as soon as the process exits. The handoff preserves the conversation UUID. For a new role the owner also wants to find in the interactive CLI picker, use all three steps and continue that same UUID on later turns. Claude omits sessions created with `-p` from that picker, including named sessions in the correct project. [Programmatic mode](https://code.claude.com/docs/en/headless) · [Session picker](https://code.claude.com/docs/en/sessions#where-the-session-picker-looks)

**For both the CLI picker and the Desktop project list**, have Codex perform these steps from the same absolute project directory. On Windows use the same ordinary drive path for launch and handoff, such as `D:\Projects\Example`.

1. Allocate a terminal for Claude. In Codex's shell tool set `tty: true`. Start a new role with `claude --name PROJECT-ROLE --model MODEL --effort EFFORT -- 'Read .runtime/prompts/REQ-001-planner.md and perform the authorized assignment.'`, or continue an inactive role with `claude --resume UUID --model MODEL --effort EFFORT -- 'Read .runtime/prompts/REQ-001-planner.md and perform the authorized assignment.'`. Keep the terminal handle for this process.
2. Wait for the reply and the return of Claude's input prompt. Check the result of the assignment. Send `/exit` followed by Enter to that terminal. Wait for the process to exit and take the UUID from its resume line. Record the new role's UUID in its private handoff or compare it with the UUID already recorded.
3. Open a fresh terminal in the same directory (in Codex, again use `tty: true`) and run **`claude --desktop --resume UUID`**. Let the command exit. Supply the prompt, model and effort only on the preceding turn. Redirecting the handoff's output or piping it to another program can make it fail. On Windows the handoff brought the running Desktop app to the foreground. If the command does not launch Desktop, open the app yourself and repeat the handoff. Keep one writer for the conversation across both clients. [Claude Desktop handoff](https://code.claude.com/docs/en/desktop#coming-from-the-cli) · [CLI reference](https://code.claude.com/docs/en/cli-reference)

On the verified Windows Desktop build, the project list has an on-disk record under `%APPDATA%\Claude\claude-code-sessions`. To check a handoff without opening the UI, find `local_UUID.json` there for the exact UUID. Check `cliSessionId`, `folderPlace.realPath`, a populated `indexedAt` and `isArchived: false`. These fields are version-specific diagnostics.

A Claude sender uses the same commands. If the CLI cannot create the session or you cannot capture its ID, ask the user to open a new provider chat with the role brief, and record the role as pending until its real ID is confirmed.

## Provider routing

Use the native CLI in the project directory for each authorized handoff. Check the target UUID and the shared pause before dispatch. Put the request ID, scope and expected result in the instruction or refer to a private project brief.

| Destination | Command | Verification |
| --- | --- | --- |
| Codex thread | `codex queue --thread UUID --message 'Read .runtime/prompts/REQ-001-planner.md and perform the authorized assignment.' --resume` | If a turn is running, leave the request queued. Check the subsequent turn in that thread for the request, completion and expected answer. |
| Claude session | Start Claude or resume its inactive UUID using the [terminal procedure](#launch-claude-code-from-codex). If the UUID is open in Desktop or a terminal, use that client or wait for it to close. A second `claude -p --resume` can write a different branch of the same transcript. | Check the UUID, answer and task result. If Desktop was requested, verify its project record. |

Claude runs `codex queue` directly in its own shell when sending to Codex. A Codex sender uses the same command. Use this queue command whether the target is open in Desktop, open in the terminal or unloaded. `--resume` asks the daemon to load a saved thread. An open Desktop writer can cause a resume warning after the message was queued. Inspect the original turn before considering another submission. Use the same Codex home and an available native daemon. Check it with `codex app-server daemon version`. A queue item submitted to an unloaded thread without `--resume` can wait until the thread next loads. To open a local Codex thread in Desktop, use `codex://threads/THREAD_ID` where supported. [Codex queue](https://learn.chatgpt.com/docs/developer-commands) · [Desktop commands](https://learn.chatgpt.com/docs/reference/commands)

Use a single writer per conversation. Record a terminal `REPORT` with the outcome, artifacts, verification, blockers and next action. A completed turn alone cannot establish that the requested work succeeded. If the destination is unavailable, keep the handoff in the ignored `.runtime/handoffs/` directory for the next authorized turn.

## Private session notes and project pause

Keep provider-issued UUIDs in the primary checkout's ignored `.runtime/STATE.md`. One designated writer records each persistent role, provider, project path, UUID and current assignment. Linked worktrees use this same note. Keep project decisions and results in `MEMORY.md` and the task record. Keep transcripts and credentials out of those files.

Before writing private notes in a Git project, check that `git ls-files -- .runtime` is empty and `git check-ignore .runtime/STATE.md .runtime/handoffs/example.md` lists both paths. Add `.runtime/` to local Git exclusions if necessary.

Use the provider's exit status, final turn event and actual answer to verify an outcome. Record a failure with the request it affected. For a confirmed usage limit, checkpoint active work, record the pause and any known reset time, and check the note before starting another task. The designated writer clears the pause after explicit owner approval. [Coordinated pause](WORKFLOW.md#coordinated-pause)

## Rotation

Checkpoint the old session and confirm its last turn has ended. Verify the replacement's role, workspace and native UUID. Update the shared note with the replacement UUID and current assignment, mark the old UUID retired, and use the replacement for the next authorized handoff.
