# Session communication

Use native subagents for work that fits inside one parent session. Give longer-lived roles fresh sessions with only their assigned brief and project references. A role, a provider session, a business task and a worktree each have their own identity.

## Provider prerequisites

Use native Windows and verify only the selected providers and routes before creating session records or launching roles. Each selected client must be installed, signed in and able to use its agreed model. Manual handoffs can use the signed-in Desktop clients directly.

- For automated Codex handoffs, verify the Codex CLI exposes the required launch and queue commands and can reach the intended local daemon when resuming closed threads.
- For native Claude peer discovery and messaging on Windows, require Claude Code 2.1.234 or later and verify availability of `ListAgents` and `SendMessage`.
- For automated cross-provider delivery to Claude, verify the mixed setup's `session-peer` tool and discovery support. Single-provider projects do not need it.
- For moving a Claude CLI conversation into Claude Desktop, require Claude Code 2.1.285 or later (2.1.334 or later on Windows ARM64) and an installed signed-in Claude Desktop client. Verify the CLI exposes `--desktop` and `--resume`. [Desktop handoff requirements](https://code.claude.com/docs/en/desktop#coming-from-the-cli)

Keep a failed route pending or agree to a supported manual handoff with the owner. Preserve existing permissions and inbound settings.

## Names

<!-- shared:names -->
Name every new session, worker and subagent when you create it and do not rename it later. Use `<TASK-ID> <role>: <subject>`, such as `TASK-021 reviewer: scanner tick`, or `<role>: <subject>` when there is no task. Write names in English, at most about 40 characters and easy to tell apart in a list, without secrets, paths or prompt text.

| Started as | Where the name goes |
| --- | --- |
| Claude Code session | `claude --name 'NAME'` |
| Claude subagent | The `description` of the Agent tool call |
| `codex exec` run | In the launch label: `--thread-source "claude:$CLAUDE_CODE_SESSION_ID:NAME"`. Codex has no name option for these runs, but [MAX](https://github.com/krsticlazar/multi-agent-explorer) shows the label. Also put the name on the first line of the brief and in the worker's record. |
<!-- /shared:names -->

- **Main roles:** use `PROJECT-ROLE`, such as `PROJECT-planner`. Peers are addressed by this name, and the prefix separates projects on the same machine.
- **Interactive Codex thread:** Codex has no launch option for the name. Enter `/rename NAME` as soon as the session accepts input.
- **Native Codex subagent:** Codex assigns the nickname itself. Choose the matching agent role and, if the spawn tool accepts a `task_name`, pass the name in its allowed characters, such as `task_021_reviewer`.

## Open or resume a session

**Keep one writer per conversation.** Check the [private notes](#private-session-notes-and-project-pause) before creating a role. For an existing role, follow [provider routing](#provider-routing) first. Before any resume or move to Desktop, verify the previous writer has closed. Observe the actual writer process exit or get explicit confirmation from the owner that the specific session is closed, including any background writer. An idle prompt, a finished turn or a missing inbox cannot establish closure. If uncertain, keep the handoff pending and preserve the existing route.

Start a fresh chat in the chosen provider from the session root in the [project layout](../AGENTS.md#project-layout). Use the role prompt in `docs/roles/` and the provider selection in [MODELS.md](MODELS.md). Ask the session to confirm its role, the project path and its immediate responsibility. Capture its actual native session ID from the provider. A session name, a locally generated UUID or the ID of an in-process worker is insufficient.

Record the launch time. Start a persistent Codex role as an interactive session in a terminal whose working directory is the project root (in Codex's shell tool, set `tty: true`): `codex --model MODEL -c model_reasoning_effort=EFFORT 'Read .runtime/prompts/BOOT-director.md and perform the authorized assignment.'`. Startup can take a minute or more while MCP servers load. [Name](#names) the thread. Record the first reply time and obtain the native thread ID from the interactive session using [`/statusline`](https://learn.chatgpt.com/docs/cli/slash-commands) with the session ID enabled.

If unavailable, use only the active Codex home (`CODEX_HOME`, or `~/.codex` when unset). Limit fallback lookup to session metadata for the exact project root, CLI source and a start time between launch and the first reply. Require exactly one matching thread. Keep identity pending if the match is missing or ambiguous.

If Desktop was requested, exit the session, confirm process exit, then open `codex://threads/THREAD_ID` in Codex Desktop and verify the thread and project. For follow-up work, send a message to the same UUID using [provider routing](#provider-routing). Do not create a persistent role with `codex exec`. Codex Desktop lists an exec thread as an automation run instead of a local conversation, so it does not appear among the project's chats or in remote access. Keep `codex exec` for one-shot or headless checks. A Claude Code parent adds the launch label from [Names](#names), written in PowerShell as `"claude:${env:CLAUDE_CODE_SESSION_ID}:NAME"`. A Codex parent omits it. See the [CLI reference](https://learn.chatgpt.com/docs/cli/reference).

In an open Claude session, get the real UUID from `/status`. Use the procedure below only for a new role or a verified closed session.

### Launch Claude Code from Codex

Run Claude from the session root in the [project layout](../AGENTS.md#project-layout), using the provider, model, effort and Desktop preference recorded in [MODELS.md](MODELS.md). Substitute the session's [name](#names) for `NAME` and the approved model and effort for `MODEL` and `EFFORT`. Omit the model or effort flag when that field uses the provider default. Save the authorized prompt under `.runtime/prompts/` using a unique request and role name. The examples run from the primary project root. In the repository layout, from a linked worktree, refer to the brief by its verified absolute path in the primary checkout, or use an authorized ignored copy in that worktree. Passing a short literal instruction preserves quotes and shell syntax inside the file, including on Windows PowerShell 5.1. A short, literal task can also be supplied directly.

| Terminal operation | Command |
| --- | --- |
| Start a named session | `claude -p --name 'NAME' --model MODEL --effort EFFORT --output-format json -- 'Read .runtime/prompts/REQ-001-planner.md and perform the authorized assignment.'` |
| Continue a verified closed session | `claude -p --resume UUID --model MODEL --effort EFFORT --output-format json -- 'Read .runtime/prompts/REQ-001-planner.md and perform the authorized assignment.'` |

Check the immediate result in this turn. Require exit code zero and valid JSON with `is_error` set to `false`. Record the new `session_id` or, on resume, require it to match the recorded UUID. Verify the answer in `result` against the request. If any check fails, record the failure and keep the handoff pending. If Desktop was requested, continue to step 3 only after verifying the result and process exit. For a new role the owner also wants to find in the interactive CLI picker, use steps 1 and 2 below instead of `-p`, then step 3 only if Desktop was requested. Claude omits sessions created with `-p` from that picker. [Programmatic mode](https://code.claude.com/docs/en/headless) · [Session picker](https://code.claude.com/docs/en/sessions#where-the-session-picker-looks)

**For both the CLI picker and the Desktop project list**, have Codex perform these steps from the same absolute project directory. Step 3 requires the Desktop handoff prerequisites above. For CLI picker visibility alone, stop after step 2. On Windows use the same ordinary drive path for launch and handoff, such as `D:\Projects\Example`.

1. Allocate a terminal for Claude. In Codex's shell tool set `tty: true`. Start a new role with `claude --name 'NAME' --model MODEL --effort EFFORT -- 'Read .runtime/prompts/REQ-001-planner.md and perform the authorized assignment.'`, or continue a verified closed session with `claude --resume UUID --model MODEL --effort EFFORT -- 'Read .runtime/prompts/REQ-001-planner.md and perform the authorized assignment.'`. If the owner chose [Remote Control](https://code.claude.com/docs/en/remote-control) for the Director, add `--remote-control 'NAME'` to either command. In the Claude Desktop app, or if the session is already open, the owner enters `/remote-control` in it instead. Keep the terminal handle for this process.
2. Wait for the reply and the return of Claude's input prompt. Check the result of the assignment. Send `/exit` followed by Enter to that terminal. Wait for the process to exit and take the UUID from its resume line. Record the new role's UUID in its private handoff or compare it with the UUID already recorded.
3. Open a fresh terminal in the same directory (in Codex, again use `tty: true`) and run **`claude --desktop --resume UUID`**. Supply the prompt, model and effort only on the preceding turn. Redirecting the handoff's output or piping it to another program can make it fail. Let the command exit and verify the UUID and project in Desktop. The command exiting does not mean the Desktop writer closed. If the handoff is uncertain, keep it pending without repeating it. [Claude Desktop handoff](https://code.claude.com/docs/en/desktop#coming-from-the-cli) · [CLI reference](https://code.claude.com/docs/en/cli-reference)

A Claude sender uses the same commands. If launch or ID capture is uncertain, keep the role pending and ask the owner to identify the existing session. Ask for manual creation with the role brief only if no session was created.

## Provider routing

Before dispatch or resume, match the provider, role, native UUID and absolute [session root](../AGENTS.md#project-layout) in the private notes against the provider's session details or the owner's confirmation of that session. Check the exact worktree where applicable. A name, PID or current shell directory alone is insufficient. If identity, authorization or writer status is unclear, save the handoff as pending in the ignored `.runtime/handoffs/`. Do not send, resume or start a replacement.

Use manual relay unless the owner authorized delivery to the specific receiving session. Respect refusals and approval prompts. Never enable global inbound acceptance or bypass permissions. Include the request ID, scope, expected result and reply route in the instruction or private brief. Ask the recipient to include the request ID in the reply.

| Verified destination | Authorized route |
| --- | --- |
| Live Codex thread in a terminal or Desktop | From either provider, use the same Codex home and `codex queue --thread UUID --message 'Read .runtime/prompts/REQ-001-planner.md and perform the authorized assignment.'`. Leave busy threads queued. |
| Closed Codex thread | To load it with a running local daemon, append `--resume` to the queue command. Check warnings even on exit zero. [Codex queue](https://learn.chatgpt.com/docs/cli/reference#codex-queue) can queue the message even if loading fails. |
| Live Claude session in a terminal or Desktop | From Claude, use native [`ListAgents` and `SendMessage`](https://code.claude.com/docs/en/cross-session-messaging) where available. From Codex, use the mixed setup below. If unreachable, leave the handoff pending for manual relay. |
| Closed Claude session | Use the [terminal procedure](#launch-claude-code-from-codex) with the verified UUID. Check the answer directly in this turn. |

**Mixed Codex and Claude projects only.** Run `session-peer list --agent claude` for a live Claude inbox. A terminal can expose one too. A listing proves neither Desktop ownership nor permission to deliver, and absence never proves closure. Match the listed `CWD` and current name or PID to the verified session, for example through its `/status` peer address and UUID. If the match is unique, use `session-peer send --to PID --message 'Read .runtime/prompts/REQ-001-planner.md and perform the authorized assignment.'`. Where the installed [session-peer CLI](https://github.com/abruption/session-peer/blob/main/docs/cli-reference.md) supports it, add `--with-target-generation --json` to discovery and pass that row's `targetGeneration` as `--target-generation TOKEN` on send. Leave ambiguous, stale or unverified targets pending.

**Queued or posted messages.** Record the submission outcome and end the turn without polling. [Posted or queued](https://pypi.org/project/session-peer/) confirms submission only. Keep a request pending until a later authorized turn verifies a reply or terminal [`REPORT`](WORKFLOW.md#approval-and-execution) from the intended session matching the request ID. Check the result and evidence before closing work. The next prompt may be unrelated. On a warning, missing reply or uncertain submission, inspect the original request in the target session before any retry. Never resend automatically.

## Private session notes and project pause

Keep the main roles in the primary checkout's ignored `.runtime/STATE.md`: Director, Planner, Orchestrator, reviewer and Supervisor. One designated writer records each role's provider, session name, absolute session root, UUID and current assignment. The Orchestrator owns `.runtime/subagents.md`, with one line per subagent including its name, area, provider, session root and ID. This includes Claude sessions that act as its workers. Check both notes for [name](#names) conflicts before creation. Linked worktrees use these same notes. Keep project decisions and results in `MEMORY.md` and the task record. Keep transcripts and credentials out of those files.

Before writing private notes in a Git project, follow the private-path checks in the [FileMap rules](FILEMAP.md#rules-for-agents). Add `.runtime/` to local Git exclusions if necessary. For a workspace without Git, confirm the private paths are outside any Git working tree before writing them.

Use the provider's exit status, final turn event and actual answer to verify an outcome. Record a failure with the request it affected. Usage limits follow the [coordinated pause](WORKFLOW.md#coordinated-pause).

## Rotation

Checkpoint the old session and confirm its last turn has ended. Verify the replacement's role, workspace and native UUID. Update the shared note with the replacement UUID and current assignment, mark the old UUID retired, and use the replacement for the next authorized handoff.
