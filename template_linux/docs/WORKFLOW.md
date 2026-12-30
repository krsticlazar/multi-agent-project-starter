# Workflow

The Orchestrator runs the approved plan. Codex workers are `codex exec` processes that it starts, checks and resumes. The other roles are in [docs/roles/](roles/).

When `PROJECT.md` records Git as disabled, work sequentially in the application subfolder. Compare approved files before and after each task and rerun acceptance checks. Skip the Git commands, worktrees, branch integration, Git-based review commands and publishing below. Give the Reviewer the actual changes and test evidence.

Run the Bash examples from the session root. Replace the uppercase placeholders with the recorded values. Use absolute paths for `WORKDIR` and `REPO` and keep the single quotes around each path. Escape an apostrophe inside a path as `'"'"'`. Leave Bash variable references intact. If the installed Codex CLI lacks `--effort` in the relevant command’s help, replace `--effort EFFORT` with `-c model_reasoning_effort=EFFORT`.

## Terminal layout

Bootstrap saves placement alongside `sessions` in the private `.runtime/sessions.json`. Registries without a `terminal` value keep Ptyxis tabs.

| Environment | `terminal` | `herdr` | `layout` |
| --- | --- | --- | --- |
| Ghostty GTK 1.4+ (recommended) | `ghostty` | `false` | `tabs` |
| Ptyxis | `ptyxis` | `false` | `tabs` |
| Herdr inside either terminal | `ptyxis` or `ghostty` | `true` | `grid` (default) or `tabs` |
| Manual placement | `manual` | `false` | `manual` |

Bootstrap shows `python3 .claude/sessions.py --preview` with the separate Codex choice and gets one approval for the set. It runs `python3 .claude/sessions.py --write-start` to create `START_AGENTS.sh` before first launch without overwriting an existing script. Run the executable by path from any directory or use the file manager's Run as Program action with the same PATH and Claude profile. No arguments means `--create`, which fills missing IDs and resumes existing IDs. Keep the registry intact.

Ghostty GTK 1.4+ requires a graphical session bus, `gdbus` and GNU `env -C`. The launcher creates a dedicated GTK instance and checks its D-Bus owner against the role wrapper's parent PID and checks for one window. Caller focus and surface IDs are ignored. Leave the project's tabs together. A live role can anchor single-role recovery. If targeting is uncertain, inspect existing tabs before using manual placement. For Ptyxis keep the desired window active.

Ghostty and Ptyxis leave tab titles to Claude Code. The launcher names each new session with `-n` and resumes it by ID. For example, a busy tab can show `◐ demo-director` and return to `✳ demo-director` when idle. The glyph depends on Claude Code. A fixed Ghostty `title` setting or disabled terminal title updates can hide changes. If upgrading, close the whole project window before restarting so new tabs inherit the updated launch settings.

Each dedicated Ghostty instance uses a unique application ID for routing. Desktop shells may show a generic icon when that ID has no matching desktop entry. The launcher leaves Ghostty’s theme and configuration in place. Herdr uses separate tab and pane labels.

Review **Trust this folder?**, **Security notes** about prompt injection and any **Bypass Permissions** warning in the first tab. Decline if unsure. Each tab starts after the previous writer confirms startup. The default 90-second dispatch limit does not expire a claimed role waiting for input. If a hook is broken, Ctrl+C stops the launcher only. Inspect the tab before recovery.

For Herdr, run inside the intended workspace with a shell that supports `exec`. The launcher creates a new tab without taking focus. In the default grid, Director and Orchestrator occupy the top row, Reviewer and Planner the bottom row. Only newly launched roles get panes. A single-role recovery opens a fresh tab. Use the Director for conversation and bring other roles into view when needed. Keep workers under the Orchestrator.

## Verify the sessions

After reconnecting, verify the four writers with `./START_AGENTS.sh --check`. A restored terminal layout alone cannot confirm session identity. Avoid independent agent restore. If a start fails, inspect the affected tab or pane before [recovering that role](../ASK_ME.md#recover-one-role). For custom placement, `./START_AGENTS.sh --manual` prints one command per role. Run each in a separate terminal or pane.

Run `./START_AGENTS.sh --verify` or `python3 .claude/sessions.py --verify` with the same Claude profile. Both inspect local evidence without launching, writing state or sending messages. Exit 0 means every check passed. Exit 1 means at least one check is UNKNOWN, including skipped exchanges or unsupported placement. Exit 2 means a conflict, invalid input or invalid evidence. A failure takes precedence.

- Identity uses the live writer lease, matching SessionStart receipt, wrapper and child process arguments, working directory and recorded session name. Ghostty needs one shared GTK owner and one D-Bus window. Check placement visually for Ptyxis, Herdr and manual terminals. An existing starter script forwards the new flags. Older receipts still work with `--check`. A new launch records the transcript boundary needed for `--verify`.
- Permissions report the last recorded mode in this launch and the configured inbound policy. An unrecorded change may be invisible. Check the live indicator if the mode is missing or changed. The initial `ready` must answer the exact role prompt. That historical reply survives a resume. A receipt alone proves no reply.
- For approved unattended messaging, generate one new tag per round with `python3 -c 'import uuid; print(uuid.uuid4())'`. Use the same tag for all three peers. For each peer, have Director send `verify request TAG PEER` through native messaging. After receiving it, have that peer send `verify reply TAG PEER` to Director. Substitute the UUID and the peer's full registered name, such as `demo-planner`, with single spaces and no extra text. Run `./START_AGENTS.sh --verify --challenge TAG` within ten minutes. Never reuse a tag for a new round.

Each direction needs a distinct incoming user event in the recipient's current launch. The verifier checks the transcript prefix recorded at resume. It requires a complete `cross-session-message` envelope with matching `from-session` and `from-name`, an event UUID, `origin` equal to `{"kind":"cross-session"}`, exact body and a timezone-aware timestamp. The request must precede the reply. Duplicate evidence fails. Offline tests use synthetic transcripts. Unsupported transcript formats and missing evidence need independent confirmation. Check `ListAgents` and any Remote Control indicator separately.

## Models

| Role | Default | Use for |
| --- | --- | --- |
| Director | Claude Code `sonnet`, effort `medium` | Owner conversation, decisions and reports |
| Planner | Claude Code `opus`, effort `high`, plan mode | Initial plan and major changes |
| Orchestrator | Claude Code `sonnet`, effort `medium` | Tasks, briefs, workers, integration and Git |
| Reviewer | Claude Code `opus`, effort `high` | One review per completed phase |
| Worker | Codex `gpt-6.2-sol`, effort `medium` | Bounded work, including scripts, tests, documentation, debugging and features |
| Cross-cutting worker | Codex `gpt-6.3-astra` | Hard work spanning multiple components |

`PROJECT.md` records the owner's choices, which override these defaults. Start bounded work at medium effort and escalate the same task to high only after a failed review. Reserve Astra workers for hard cross-cutting work and use them only with owner authorization. Use `codex debug models` to discover model and effort selectors. A successful run probes only the tested combination, and an unsupported effort can still exit 0. Use a Claude subagent (Sonnet) only for a second opinion when needed.

## Names

<!-- shared:names -->
Name every new session, worker and subagent when you create it and do not rename it later. Use `<TASK-ID> <role>: <subject>`, such as `TASK-021 reviewer: scanner tick`, or `<role>: <subject>` when there is no task. Write names in English, at most about 40 characters and easy to tell apart in a list, without secrets, paths or prompt text.

| Started as | Where the name goes |
| --- | --- |
| Claude Code session | `claude --name 'NAME'` |
| Claude subagent | The `description` of the Agent tool call |
| `codex exec` run | In the launch label: `--thread-source "claude:$CLAUDE_CODE_SESSION_ID:NAME"`. Codex has no name option for these runs, but [MAX](https://github.com/krsticlazar/multi-agent-explorer) shows the label. Also put the name on the first line of the brief and in the worker's record. |
<!-- /shared:names -->

The four role sessions keep their `PROJECT-role` names. The launcher checks them against the registry, and messages are addressed by them.

## Plan

For work larger than one task, the Planner proposes numbered phases (`Phase 0`, `Phase 1`) with numbered steps (`1.1`, `1.2`), each with an observable check. Mark critical steps: security, authentication, secrets, sensitive data, migrations, deletions, public contracts, payments and deployment. `PLAN.md` holds the approved plan, each step's task ID and status, decisions, and one-line review lessons.

Start each phase with a fresh parent session (the Orchestrator or an owner-approved Astra parent). Hand off dispatch only after the previous parent has stopped dispatching. Recover the checkpoint from `PLAN.md` and reconcile active attempts before assigning work. Update progress after each task and commit verified changes when the Git control mode permits so a usage limit cannot erase the handoff.

## Worker permissions

For the Bootstrap check, each start and every resume, replace `WORKER_FLAGS` using `Codex worker permissions` in `PROJECT.md`. Use `-s workspace-write -c approval_policy=never` for `workspace-write` or a missing choice. Since Codex CLI 0.180.0, `-s workspace-write` alone lets an automatic reviewer approve commands outside the sandbox. Keep the override inside `WORKER_FLAGS`, because `codex -a never exec` does not apply it. Use `--yolo` only for an explicit owner choice of `--yolo`. Codex CLI 0.180.0 accepts this alias for `--dangerously-bypass-approvals-and-sandbox`, the spelling shown by `codex exec --help`. Both disable sandboxing and approval prompts. Use one spelling only. If the sandbox blocks a task, report the blocker to the Director. Never retry with broader permissions on your own. Keep reviews read-only.

## Run a worker

1. The parent analyzes the task, then takes the next task ID, such as `TASK-001`, and writes a short, self-contained `.runtime/tasks/TASK-001/brief.md`, headed with the worker's [name](#names), before delegating implementation and tests:
   - the goal and an acceptance check that can be rerun
   - the files or areas the worker may change, and what it must not touch
   - the context to read (paths, decisions, constraints), without transcripts
   - the worker rules: follow `SESSION_ROOT/AGENTS.md` (write the absolute path, because a worker started in the application repository loads only that repository's own `AGENTS.md`), and if scope or a needed decision is unclear, change nothing and ask
   - the reply format: `STATUS:` (`COMPLETED`, `PARTIAL`, `BLOCKED`, `QUESTION` or `FAILED`), `SUMMARY:`, `CHANGED:` files, `CHECKS:` each command and its result, and `QUESTION:` when needed
2. Choose the working directory: the application repository, or a worktree for parallel code changes. Record the intended integration branch and starting commit from the application repository before dispatch, resolving any ambiguity with the Director. Record the working directory's starting Git status, staged and unstaged diff, and existing untracked paths. For pre-existing in-scope untracked files, record their before-state contents under the Git-ignored `.runtime/` so edits to them can be compared. Respect the secret-file restrictions in `AGENTS.md`; leave the task blocked if the required comparison cannot be made safely. Preserve existing work and keep it out of the task's changes.
3. Use a single dispatching Orchestrator. Check for active attempts on this task or thread and reconcile them before allocating work. Create an unused attempt directory `.runtime/tasks/TASK-001/attempt-001/` (increase the number on every retry or resume). Write `status.md` there with the task ID, attempt number, working directory, thread ID if known, start time and status `RUNNING`. Never reuse an attempt directory. Start the worker from the session root as a background command (`run_in_background: true`), because the shell tool stops foreground commands after 2 minutes. The brief goes in through stdin:

   ```bash
   set +e
   task_dir="$(pwd -P)/.runtime/tasks/TASK-001"
   attempt_dir="$task_dir/attempt-001"
   codex exec --skip-git-repo-check --thread-source "claude:$CLAUDE_CODE_SESSION_ID:NAME" WORKER_FLAGS -m MODEL --effort EFFORT -C 'WORKDIR' --json -o "$attempt_dir/report.md" - < "$task_dir/brief.md" > "$attempt_dir/events.jsonl" 2> "$attempt_dir/stderr.log"
   worker_exit=$?
   printf '%s\n' "$worker_exit" > "$attempt_dir/exit.txt"
   exit "$worker_exit"
   ```

   The label places the run under this Claude session in MAX. `NAME` is the worker's [name](#names), without double quotes, `$`, backslashes or backticks. Claude Code sets `CLAUDE_CODE_SESSION_ID`: use the variable, never a typed or copied ID. An Astra parent omits `--thread-source`.

   Run the entire block in the same background shell. The absolute task and attempt paths anchor the output at the session root even when `-C` points elsewhere. The wrapper preserves the process exit code even if the completion notification is lost.

   Record the background task handle in `status.md` immediately. Add one line for the worker to `.runtime/workers.md`, in this field order: `TASK-021 | scanner | gpt-6.2-sol | medium | .worktrees/TASK-021 | thread: THREAD_ID | TASK-021 worker: scanner tick`. As soon as the first complete `thread.started` event appears in `events.jsonl`, verify its thread ID against the expected ID on resume and record it in both places. A missing or mismatched ID blocks acceptance. Preserve the original binding on a mismatch. Send later work on the same area to the same worker through resume. Allow only one active attempt per task and per thread, including attempts started by another session.

   Then continue with other work or end the turn. The completion notification starts the next turn. While the attempt runs, read only the first event to capture the thread ID; the other output is still being written.
4. When it finishes, or when restarting with an unresolved attempt:
   - Use `status.md`, the background task state and `exit.txt` to reconcile the attempt. Confirm the process has ended before reading its final files or retrying. After a restart, ignore the old task handle: a resumed session reports the task as stopped even while the worker runs. If `exit.txt` is missing, check the exact attempt path from the same Linux account and PID namespace. Substitute the recorded task and attempt numbers:

     ```bash
     python3 - "$(pwd -P)/.runtime/tasks/TASK-001/attempt-001/report.md" <<'PY'
     import os
     import sys
     from pathlib import Path

     report = os.fsencode(sys.argv[1])
     matches = []
     for process in Path("/proc").iterdir():
         if not process.name.isdecimal():
             continue
         try:
             if process.stat().st_uid != os.getuid():
                 continue
             args = (process / "cmdline").read_bytes().split(b"\0")
         except (FileNotFoundError, ProcessLookupError):
             continue
         if any(flag == b"-o" and path == report for flag, path in zip(args, args[1:])):
             matches.append(process.name)
     for pid in matches:
         print("Worker PID", pid)
     if not matches:
         print("No worker process")
     PY
     ```

     The check prints only PIDs with the exact `-o` report argument. Treat a match as active and wait, or stop the worker and check again. If the check succeeds with `No worker process` and you can confirm there is no pending launch or active writer, record the interruption. Step 5 may then resume it. If the check fails or leaves doubt, leave the task open.
   - Read only this attempt's `events.jsonl` first and last lines (`head -n 1` and `tail -n 1`). Recover the first event's thread ID if needed and apply the same identity check as at launch. A nonzero exit code or a last `turn.failed` event means failure. Open `stderr.log` for the failure details. Missing exit evidence, contradictory exit evidence, or a last event other than `turn.completed` leaves the attempt interrupted or unresolved. Never count it as a completed run.
   - Require `exit.txt` containing 0, a final `turn.completed` for the current attempt and its own `report.md`. Read the worker's reported status. Record the terminal status and exit evidence in `status.md`, including any failure or interruption.
   - Treat `COMPLETED` as a claim. Check `git -C 'WORKDIR' status --short` and the actual diff (staged, unstaged and the full contents of new task files) against the brief, starting state and report. Compare in-scope untracked files with their before-state if they already existed. Flag unexpected paths without opening private files. Independently rerun the acceptance check. The parent evaluates only the diff and test results without rereading whole delegated files. Record the observed changes and check result in `status.md`. Accept only after [independent review](#review-and-integrate). Leave the task open if the evidence does not match or a check fails.
   - Copy the reconciled attempt's `report.md`, `events.jsonl` and `stderr.log` to the task directory for existing readers; remove any earlier snapshot if its corresponding current file is missing. Only the numbered attempt directory and its recorded evidence establish completion.
5. To answer a question, correct the work or finish an interrupted run, create the next unused attempt directory and write the message to `.runtime/tasks/TASK-001/answer.md`. Save a copy of the answer in the new attempt directory. Reconcile the previous attempt and confirm no active writer before resuming the same thread in the background, using the same status and exit recording as step 3:

   ```bash
   set +e
   attempt_dir="$(pwd -P)/.runtime/tasks/TASK-001/attempt-002"
   codex exec --skip-git-repo-check WORKER_FLAGS -C 'WORKDIR' resume -m MODEL --effort EFFORT THREAD_ID --json -o "$attempt_dir/report.md" - < "$attempt_dir/answer.md" > "$attempt_dir/events.jsonl" 2> "$attempt_dir/stderr.log"
   worker_exit=$?
   printf '%s\n' "$worker_exit" > "$attempt_dir/exit.txt"
   exit "$worker_exit"
   ```

   Fill `THREAD_ID`, `MODEL`, `EFFORT` and `WORKDIR` from the worker's line in `.runtime/workers.md`. Update the recorded effort when escalating after a failed review. Pass these values and `WORKER_FLAGS` again to avoid falling back to the user's Codex defaults. The thread keeps its original label, so do not add `--thread-source`. Start a new thread only when the old context would mislead.

## Worker limits

- Run at most 3 workers at once unless `PROJECT.md` sets another limit. Parallel code changes need one worktree each, based on the recorded integration branch or its recorded starting commit: `git worktree add ".worktrees/TASK-001" -b task-001 BASE`, or `git -C 'REPO' worktree add "../.worktrees/TASK-001" -b task-001 BASE` in the workspace layout. Replace `BASE` with that branch or commit. Research and read-only work can share a checkout.
- Stop a stuck worker with `TaskStop` on its background task. Confirm it has ended, record the interruption and reconcile its files before resuming it with an instruction to finish. Its finished steps stay in the thread.

## Review and integrate

Send each change to one fresh read-only reviewer with only the actual task diff, brief and test output. Resolve blocking findings before acceptance. After fixes, rerun the checks and send the revised change to a fresh reviewer.

For the separate phase review, send the Reviewer one message with the phase, the current accepted attempt records, the commit range or working directory and actual task diff (including untracked task files), and the checks the workers reported. Send its fixes to the workers through resume, require acceptance of the new attempt and ask the Reviewer to recheck the blocking fixes. Add a review lesson to `PLAN.md` when a mistake repeats.

The following read-only commands remain available for the separate whole-phase review of an isolated checkout. They carry the same label as a [worker start](#run-a-worker), with the review's name. Then read `review.md`:

```bash
task_dir="$(pwd -P)/.runtime/tasks/TASK-001"
codex exec --skip-git-repo-check --thread-source "claude:$CLAUDE_CODE_SESSION_ID:NAME" -s read-only -c approval_policy=never -C 'WORKDIR' review --uncommitted -m MODEL --effort EFFORT -o "$task_dir/review.md" > "$task_dir/review.log" 2>&1
```

Integrate one task at a time:

1. Require the current attempt's reconciled completion evidence, matching in-scope changes and passing independent acceptance checks from step 4 of [Run a worker](#run-a-worker). Complete required reviews and resolve all blocking findings before integration. Compare the actual changes with the recorded before-state, including pre-existing in-scope untracked files. Repeat acceptance and required review if the diff changes.
2. Follow the Git control mode in `AGENTS.md`. In owner mode, hand off the working directory, actual task diff, checks and integration branch to the owner through the Director. Only the owner commits or integrates; preserve the worktree until the owner integrates the changes. In agent on approval mode, obtain the owner's checkpoint approval before committing or integrating. In agent and agent locally modes, commit and integrate within approved scope. Keep approval and integration status in `PLAN.md`.
3. For a separate worktree, transfer the accepted changes by an authorized task-only commit followed by a merge into the recorded integration branch, or by a complete task-only patch including new files, applied to that branch without overwriting existing work. A complete patch may be handed to the owner in owner mode or while awaiting approval. A merge transfers commits only. Never assume a branch merge transfers uncommitted worker changes. For work already in the integration checkout, verify the task changes there directly. Keep pre-existing staged, unstaged and untracked work intact; stop if conflict or overlap prevents a safe task-only transfer.
4. Verify the actual integrated changes against the accepted diff, including new files and expected Git line-ending conversions, rerun the acceptance and relevant integration checks on the intended integration branch, and record the results in `PLAN.md`. Leave the task open while verification fails or owner handoff is pending. Before pushing, verify the intended commits contain the accepted changes and exclude unrelated work. A patch applied only to the working tree still needs an authorized commit. Push only after verification and when the Git control mode permits it: owner pushes in owner mode, agent pushes within approved scope, agent on approval pushes the approved checkpoint, and agent locally pushes only after owner approval.
5. Remove the task worktree and branch only after verified integration and when no untransferred changes or unrelated work remain there. Preserve any dirty worktree or unmerged branch. Update the task status in `PLAN.md`.

## Usage limits

On ChatGPT Plus, Pro and Business plans, Codex and ChatGPT [share one allowance](https://help.openai.com/en/articles/20001625-understanding-chatgpt-and-codex-shared-usage-limits), and deep research in ChatGPT can draw from it too. Check what is left before starting parallel workers.

A Codex `turn.failed` or `error` event that mentions a usage or rate limit, or a Claude usage limit, pauses the project. Start no new workers. Let running ones finish, record open tasks and their status in `PLAN.md`, and tell the Director, with the reset time if the provider states one. After the reset, recover the checkpoint and resume the open threads. Never switch to paid API credits without the owner's approval.

## Records

- `.runtime/sessions.json`: the four Claude sessions, in the format `ASK_ME.md` shows. `.claude/sessions.py` reads it.
- `.runtime/plans/`: the Planner's plan files.
- `.runtime/workers.md`: one line per worker (step 3).
- `.runtime/tasks/TASK-NNN/`: `brief.md`, `answer.md`, `review.md`, `review.log` and latest reconciled `report.md`, `events.jsonl` and `stderr.log` snapshots.
- `.runtime/tasks/TASK-NNN/attempt-NNN/`: `status.md`, `exit.txt` when recorded, `report.md`, `events.jsonl`, `stderr.log` and `answer.md` on resume. Keep every attempt's files.

Create any other record only when it has real content. After a restart, read `PROJECT.md`, `PLAN.md` and the attempt status records of open tasks. Reconcile unresolved attempts before starting new work on those tasks or threads.
