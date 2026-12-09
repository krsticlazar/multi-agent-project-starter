# Session communication

Use native subagents for work that fits inside one parent session. Give longer-lived roles fresh sessions with only their assigned brief and project references. A role, a provider session, a business task and a worktree each have their own identity.

## Open or resume a session

Start a fresh chat in the chosen provider from the session root in the [project layout](../AGENTS.md#project-layout). Use the role prompt in `docs/roles/` and the provider selection in [MODELS.md](MODELS.md). Ask the session to confirm its role, the project path and its immediate responsibility. Capture its actual native session ID from the provider. A session name, a locally generated UUID or the ID of an in-process worker is insufficient.

Start a persistent Codex role as an interactive session in a terminal whose working directory is the project root (in Codex's shell tool, set `tty: true`): `codex --model MODEL -c model_reasoning_effort=EFFORT 'Read .runtime/prompts/BOOT-director.md and perform the authorized assignment.'`. Startup can take a minute or more while MCP servers load. Wait for the reply, then find the rollout file under `~/.codex/sessions/` whose first user message names the brief file. Take the thread ID from `session_meta.id` in its first line, and check that its `cwd` is the project root and its `source` is `cli`. Exit the session so the thread has one writer, then open `codex://threads/THREAD_ID` in Codex Desktop. For follow-up work, send a message to the same UUID using [provider routing](#provider-routing). Do not create a persistent role with `codex exec`. Codex Desktop lists an exec thread as an automation run instead of a local conversation, so it does not appear among the project's chats or in remote access. Keep `codex exec` for one-shot or headless checks. See the [CLI reference](https://learn.chatgpt.com/docs/cli/reference).

In an open Claude session, get the real UUID from `/status`. To start or continue a Claude role from another session, use the procedure below.

### Launch Claude Code from Codex

Run Claude from the session root in the [project layout](../AGENTS.md#project-layout), using the provider, model, effort and Desktop preference recorded in [MODELS.md](MODELS.md). Substitute the approved model and effort for `MODEL` and `EFFORT`. Omit either flag when that field uses the provider default. Save the authorized prompt under `.runtime/prompts/` using a unique request and role name. The examples run from the primary project root. In the repository layout, from a linked worktree, refer to the brief by its verified absolute path in the primary checkout, or use an authorized ignored copy in that worktree. Passing a short literal instruction preserves quotes and shell syntax inside the file, including on Windows PowerShell 5.1. A short, literal task can also be supplied directly.

| Terminal operation | Command |
| --- | --- |
| Start a named session | `claude -p --name PROJECT-ROLE --model MODEL --effort EFFORT --output-format json -- 'Read .runtime/prompts/REQ-001-planner.md and perform the authorized assignment.'` |
| Continue the same session | `claude -p --resume UUID --model MODEL --effort EFFORT --output-format json -- 'Read .runtime/prompts/REQ-001-planner.md and perform the authorized assignment.'` |

Wait for exit, check `is_error` and the answer in `result`, and capture the returned `session_id`. On resume, compare it with the recorded UUID. If the owner wants the session in the Desktop project list, run step 3 below as soon as the process exits. The handoff preserves the conversation UUID. For a new role the owner also wants to find in the interactive CLI picker, use all three steps and continue that same UUID on later turns. Claude omits sessions created with `-p` from that picker, including named sessions in the correct project. [Programmatic mode](https://code.claude.com/docs/en/headless) · [Session picker](https://code.claude.com/docs/en/sessions#where-the-session-picker-looks)

**For both the CLI picker and the Desktop project list**, have Codex perform these steps from the same absolute project directory. On Windows use the same ordinary drive path for launch and handoff, such as `D:\Projects\Example`.

1. Allocate a terminal for Claude. In Codex's shell tool set `tty: true`. Start a new role with `claude --name PROJECT-ROLE --model MODEL --effort EFFORT -- 'Read .runtime/prompts/REQ-001-planner.md and perform the authorized assignment.'`, or continue an inactive role with `claude --resume UUID --model MODEL --effort EFFORT -- 'Read .runtime/prompts/REQ-001-planner.md and perform the authorized assignment.'`. Keep the terminal handle for this process.
2. Wait for the reply and the return of Claude's input prompt. Check the result of the assignment. Send `/exit` followed by Enter to that terminal. Wait for the process to exit and take the UUID from its resume line. Record the new role's UUID in its private handoff or compare it with the UUID already recorded.
3. Open a fresh terminal in the same directory (in Codex, again use `tty: true`) and run **`claude --desktop --resume UUID`**. Let the command exit. Supply the prompt, model and effort only on the preceding turn. Redirecting the handoff's output or piping it to another program can make it fail. On Windows the handoff brought the running Desktop app to the foreground. If the command does not launch Desktop, open the app yourself and repeat the handoff. [Claude Desktop handoff](https://code.claude.com/docs/en/desktop#coming-from-the-cli) · [CLI reference](https://code.claude.com/docs/en/cli-reference)

A Claude sender uses the same commands. If the CLI cannot create the session or you cannot capture its ID, ask the user to open a new provider chat with the role brief, and record the role as pending until its real ID is confirmed.

## Provider routing

Use the native CLI in the project directory for each authorized handoff. Check the target UUID before dispatch. Put the request ID, scope and expected result in the instruction or refer to a private project brief.

| Destination | Command | Verification |
| --- | --- | --- |
| Codex thread | `codex queue --thread UUID --message 'Read .runtime/prompts/REQ-001-planner.md and perform the authorized assignment.' --resume` | If a turn is running, leave the request queued. Check the subsequent turn in that thread for the request, completion and expected answer. |
| Claude session | Run `session-peer list --agent claude`. If the target is listed, it is loaded in Desktop, and a Codex sender must use `session-peer send --to NAME --message 'Read .runtime/prompts/REQ-001-planner.md and perform the authorized assignment.'`. If it is not listed, because Desktop is closed or the session was never opened there, start Claude or resume its UUID using the [terminal procedure](#launch-claude-code-from-codex). | For `session-peer`, check that the listed `CWD` is this project and that the reply says the message was posted. Then check the answer and task result. If Desktop was requested, verify its project record. |

Claude runs `codex queue` directly in its own shell when sending to Codex. A Codex sender uses the same command. Use this queue command whether the target is open in Desktop, open in the terminal or unloaded. `--resume` asks the daemon to load a saved thread. An open Desktop writer can cause a resume warning after the message was queued. Inspect the original turn before considering another submission. Use the same Codex home and an available native daemon. Check it with `codex app-server daemon version`. A queue item submitted to an unloaded thread without `--resume` can wait until the thread next loads. [Codex queue](https://learn.chatgpt.com/docs/developer-commands) · [Desktop commands](https://learn.chatgpt.com/docs/reference/commands)

`session-peer` reaches only sessions that `session-peer list` shows, which covers the case where `claude -p --resume` fails because the session is open in Desktop. Address the session by its name, because the PID changes when the session restarts. If the name appears more than once, use the PID of the entry whose `CWD` is this project, and report the duplicate to the Orchestrator. The Orchestrator sends its reports to the Director this way. Setup is in the README prerequisites. Without `session-peer`, a Codex sender waits until the Desktop session closes and then resumes its UUID. It uses computer use only if the owner allows it, because driving the Desktop window costs far more tokens than one terminal command.

A message to another session never returns its answer in the same turn. Before sending, record in your handoff or notes what remains and what you wait for from whom. Send all pending messages together, and name your session name or Codex thread UUID for the reply. Then end the turn at once: no waiting, polling or other work. The reply arrives as your next prompt. This applies to every role and provider, also when no reply is expected, and not to native subagents inside your session.

Use a single writer per conversation. Record a terminal `REPORT` ([contents](WORKFLOW.md#approval-and-execution)). A completed turn alone cannot establish that the requested work succeeded. If the destination is unavailable, keep the handoff in the ignored `.runtime/handoffs/` directory for the next authorized turn.

## Private session notes and project pause

Keep the main roles in the primary checkout's ignored `.runtime/STATE.md`: Director, Planner, Orchestrator, reviewer and Supervisor. One designated writer records each role's provider, session name, project path, UUID and current assignment. The Orchestrator owns `.runtime/subagents.md`, with one line per subagent: name, area, provider and ID. This includes Claude sessions that act as its workers. Name each one after its area, such as `PROJECT-ui-design` or `PROJECT-domain-logic`. Before creating any session, check these notes and `session-peer list` so that no two sessions in a project share a name. Linked worktrees use these same notes. Keep project decisions and results in `MEMORY.md` and the task record. Keep transcripts and credentials out of those files.

Before writing private notes in a Git project, verify that `.runtime/` is ignored ([FileMap rules](FILEMAP.md#rules-for-agents)). Add `.runtime/` to local Git exclusions if necessary.

Use the provider's exit status, final turn event and actual answer to verify an outcome. Record a failure with the request it affected. Usage limits follow the [coordinated pause](WORKFLOW.md#coordinated-pause).

## Rotation

Checkpoint the old session and confirm its last turn has ended. Verify the replacement's role, workspace and native UUID. Update the shared note with the replacement UUID and current assignment, mark the old UUID retired, and use the replacement for the next authorized handoff.
