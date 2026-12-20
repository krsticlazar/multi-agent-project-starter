# Workflow

The Orchestrator runs the approved plan. Codex workers are `codex exec` processes that it starts, checks and resumes. The other roles are in [docs/roles/](roles/).

Run the commands below as written in Bash. In PowerShell, wrap each one as `cmd /c "COMMAND"`: Windows PowerShell 5.1 has no `<` redirection and can re-encode redirected files.

## Models

| Role | Default | Use for |
| --- | --- | --- |
| Director | Claude Code `sonnet`, effort `medium` | Owner conversation, decisions and reports |
| Planner | Claude Code `opus`, effort `high`, plan mode | Initial plan and major changes |
| Orchestrator | Claude Code `sonnet`, effort `medium` | Tasks, briefs, workers, integration and Git |
| Reviewer | Claude Code `opus`, effort `high` | One review per completed phase |
| Worker | Codex `gpt-6.2-sol`, effort `medium` | Features, debugging, refactoring, research and anything that needs judgment |
| Light worker | Codex `gpt-6-luna`, effort `medium` | Mechanical edits, boilerplate, search, simple tests and docs with a deterministic check |

`PROJECT.md` records the owner's choices, which override these defaults. When either worker fits and the brief has a deterministic check, choose Luna. `codex debug models` lists the models and efforts the account accepts. Use Astra only when the owner asks. Use a Claude subagent (Sonnet) only for a second opinion when needed.

## Plan

For work larger than one task, the Planner proposes numbered phases (`Phase 0`, `Phase 1`) with numbered steps (`1.1`, `1.2`), each with an observable check. Mark critical steps: security, authentication, secrets, sensitive data, migrations, deletions, public contracts, payments and deployment. `PLAN.md` holds the approved plan, each step's task ID and status, decisions, and one-line review lessons.

## Worker permissions

For the Bootstrap check, each start and every resume, replace `WORKER_FLAGS` using `Codex worker permissions` in `PROJECT.md`. Use `-s workspace-write` for `workspace-write` or a missing choice. Use `--yolo` only in an isolated disposable environment with an explicit owner choice of `--yolo`. If the sandbox blocks a task, report the blocker to the Director. Never retry with broader permissions on your own. Keep reviews read-only.

## Run a worker

1. Take the next task ID, such as `TASK-001`, and write `.runtime/tasks/TASK-001/brief.md`:
   - the goal and an acceptance check that can be rerun
   - the files or areas the worker may change, and what it must not touch
   - the context to read (paths, decisions, constraints), without transcripts
   - the worker rules: follow `SESSION_ROOT/AGENTS.md` (write the absolute path, because a worker started in the application repository loads only that repository's own `AGENTS.md`), and if scope or a needed decision is unclear, change nothing and ask
   - the reply format: `STATUS:` (`COMPLETED`, `PARTIAL`, `BLOCKED`, `QUESTION` or `FAILED`), `SUMMARY:`, `CHANGED:` files, `CHECKS:` each command and its result, and `QUESTION:` when needed
2. Choose the working directory: the application repository, or a worktree for parallel code changes.
3. Start the worker from the session root as a background command (`run_in_background: true`), because the shell tool stops foreground commands after 2 minutes. The brief goes in through stdin:

   ```text
   codex exec --skip-git-repo-check WORKER_FLAGS -m MODEL -c model_reasoning_effort=EFFORT -C WORKDIR --json -o .runtime/tasks/TASK-001/report.md - < .runtime/tasks/TASK-001/brief.md > .runtime/tasks/TASK-001/events.jsonl 2> .runtime/tasks/TASK-001/stderr.log
   ```

   Add one line for the worker to `.runtime/workers.md`: task ID, area, model, effort and working directory. Add its thread ID from the first line of `events.jsonl` after the completion notification. Send later work on the same area to the same worker through resume.

   Then continue with other work or end the turn. The completion notification starts the next turn. Until it arrives, do not read the task's files or start the task again: the files are still being written, and a second run would collide with the first.
4. When it finishes:
   - `events.jsonl` is the worker's full JSON event log and can be large, so read only its first line (the thread ID) and its last line: `head -1`/`tail -1` in Bash, `Get-Content -TotalCount 1`/`Get-Content -Tail 1` in PowerShell. Open `stderr.log` only when a run failed.
   - A nonzero exit code in the notification, or a last line that is a `turn.failed` event, means the run failed. Its message says why, and the end of `stderr.log` has more. Otherwise, if the last line is not a `turn.completed` event, the run was interrupted. Earlier lines can hold the failure of an earlier run that a resume finished, so ignore them.
   - Otherwise read `report.md`. Exit code 0 does not mean success: read the status.
   - Treat `COMPLETED` as a claim. Check `git -C WORKDIR status --short` and the diff stat against the report. Rerun the acceptance check only when the report or the diff looks wrong.
5. To answer a question, correct the work or finish an interrupted run, write the message to `.runtime/tasks/TASK-001/answer.md` and resume the same thread in the background:

   ```text
   codex exec --skip-git-repo-check WORKER_FLAGS -C WORKDIR resume -m MODEL -c model_reasoning_effort=EFFORT THREAD_ID --json -o .runtime/tasks/TASK-001/report.md - < .runtime/tasks/TASK-001/answer.md >> .runtime/tasks/TASK-001/events.jsonl 2>> .runtime/tasks/TASK-001/stderr.log
   ```

   Fill `THREAD_ID`, `MODEL`, `EFFORT` and `WORKDIR` from the worker's line in `.runtime/workers.md`. Pass these values and `WORKER_FLAGS` again to avoid falling back to the user's Codex defaults. Start a new thread only when the old context would mislead.

## Worker limits

- Run at most 3 workers at once unless `PROJECT.md` sets another limit. Parallel code changes need one worktree each: `git worktree add .worktrees/TASK-001 -b task-001`, or `git -C REPO worktree add ../.worktrees/TASK-001 -b task-001` in the workspace layout. Research and read-only work can share a checkout.
- Stop a stuck worker with `TaskStop` on its background task. Its finished steps stay in the thread. Resume it with an instruction to finish.

## Review and integrate

Send the Reviewer one message with the phase, the commit range or worktree, and the checks the workers reported. Send its fixes to the workers through resume, ask it to recheck the blocking ones, and add a review lesson to `PLAN.md` when a mistake repeats.

Within a phase, a larger Luna diff can get a quick Sol review, run in the background like a worker. Then read `review.md`:

```text
codex exec --skip-git-repo-check -s read-only -C WORKDIR review --uncommitted -m MODEL -c model_reasoning_effort=EFFORT -o .runtime/tasks/TASK-001/review.md > .runtime/tasks/TASK-001/review.log 2>&1
```

Integrate one task at a time: commit as the Git control mode in `AGENTS.md` allows, merge a worktree branch into the main branch, rerun the checks, then remove the worktree and its branch. Update the task status in `PLAN.md`.

## Usage limits

A Codex `turn.failed` or `error` event that mentions a usage or rate limit, or a Claude usage limit, pauses the project. Start no new workers. Let running ones finish, record open tasks and their status in `PLAN.md`, and tell the Director, with the reset time if the provider states one. After the reset, resume the open threads. Never switch to paid API credits without the owner's approval.

## Records

- `.runtime/sessions.json`: the four Claude sessions, in the format `ASK_ME.md` shows. `.claude/sessions.ps1` reads it.
- `.runtime/plans/`: the Planner's plan files.
- `.runtime/workers.md`: one line per worker (step 3).
- `.runtime/tasks/TASK-NNN/`: `brief.md`, `answer.md`, `report.md`, `review.md`, `events.jsonl` (with the thread ID), `stderr.log` and `review.log`.

Create any other record only when it has real content. After a restart, read `PROJECT.md`, `PLAN.md` and the reports of open tasks before starting new work.
