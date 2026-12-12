# Lead workflow

The lead is the Claude Code session the owner talks to. Codex workers are `codex exec` processes that the lead starts, checks and resumes. There are no other long-lived sessions and no messages between sessions.

The commands below use only redirections that Bash and `cmd` share. In Bash, run them as written. In PowerShell, wrap each one as `cmd /c "COMMAND"` instead of translating it: Windows PowerShell 5.1 has no `<` redirection and can change the encoding of redirected files.

## Models

| Role | Default | Use for |
| --- | --- | --- |
| Lead | Claude Code `opus`, effort `medium` | Owner conversation, plans, briefs, checks, review and Git |
| Worker | Codex `gpt-6.2-sol`, effort `medium` | Features, debugging, refactoring, research and anything that needs judgment |
| Light worker | Codex `gpt-6-luna`, effort `medium` | Mechanical edits, boilerplate, search, simple tests and docs with a check the lead can rerun |

`PROJECT.md` records the owner's choices, which override these defaults. When Luna and Sol both seem possible and the brief has a deterministic check, choose Luna. `codex debug models` lists the models and efforts the account accepts. Use Astra only when the owner asks for it. Native Claude subagents (Sonnet for legwork) can research or give a second opinion inside the lead's session. Leave execution to Codex.

## Plan

For work larger than one task, propose numbered phases (`Phase 0`, `Phase 1`) with numbered steps (`1.1`, `1.2`), each with an observable check. Mark critical steps: security, authentication, secrets, sensitive data, migrations, deletions, public contracts, payments and deployment. After the owner approves, create or update `PLAN.md` with the approved plan, each step's task ID and status, decisions, and one-line review lessons.

## Run a worker

1. Take the next task ID, such as `TASK-001`, and write `.runtime/tasks/TASK-001/brief.md`:
   - the goal and an acceptance check the lead can rerun
   - the files or areas the worker may change, and what it must not touch
   - the context to read (paths, decisions, constraints), without transcripts
   - the worker rules: follow `AGENTS.md` at the session root, and if scope or a needed decision is unclear, change nothing and ask
   - the reply format: `STATUS:` (`COMPLETED`, `PARTIAL`, `BLOCKED`, `QUESTION` or `FAILED`), `SUMMARY:`, `CHANGED:` files, `CHECKS:` each command and its result, and `QUESTION:` when needed
2. Choose the working directory: the application repository, or a worktree for parallel code changes.
3. Start the worker from the session root as a background command (`run_in_background: true`). The brief goes in through stdin:

   ```text
   codex exec --skip-git-repo-check --yolo -m gpt-6.2-sol -c model_reasoning_effort=medium -C WORKDIR --json -o .runtime/tasks/TASK-001/report.md - < .runtime/tasks/TASK-001/brief.md > .runtime/tasks/TASK-001/events.jsonl 2> .runtime/tasks/TASK-001/stderr.log
   ```

   Add one line for the worker to `.runtime/workers.md`: task ID, area, model, effort and working directory. Add its thread ID from the first line of `events.jsonl` after the completion notification. Send later work on the same area to the same worker through resume.

   Then continue with other work or end the turn. The completion notification starts the next turn. Until it arrives, do not read the task's files or start the task again: the files are still being written, and a second run would collide with the first. Never run a worker in the foreground: the shell tool stops foreground commands after 2 minutes.
4. When it finishes:
   - A nonzero exit code in the notification, or a `turn.failed` event in `events.jsonl`, means the run failed. Its message says why, and the end of `stderr.log` has more. An empty `report.md` means the run was interrupted.
   - Otherwise read `report.md`. Exit code 0 does not mean success: read the status.
   - Treat `COMPLETED` as a claim. Check `git -C WORKDIR status --short` and the diff stat, and rerun the acceptance check.
5. To answer a question, correct the work or finish an interrupted run, write the message to `.runtime/tasks/TASK-001/answer.md` and resume the same thread in the background. `THREAD_ID` is in `.runtime/workers.md`:

   ```text
   codex exec --skip-git-repo-check --yolo resume -m gpt-6.2-sol -c model_reasoning_effort=medium THREAD_ID --json -o .runtime/tasks/TASK-001/report.md - < .runtime/tasks/TASK-001/answer.md >> .runtime/tasks/TASK-001/events.jsonl 2>> .runtime/tasks/TASK-001/stderr.log
   ```

   Take the thread ID, model, effort and working directory from the worker's line in `.runtime/workers.md` and repeat them with `--yolo` on every resume, or the thread falls back to the user's Codex defaults. Resume keeps the thread's working directory and context. Start a new thread only when the old context would mislead.

## Worker limits

- Workers run with `--yolo`: no sandbox and no approval prompts, so they have network access and can install dependencies. Each brief still names the files the worker may change, and workers never commit or push (`AGENTS.md` rule 3).
- Run at most 3 workers at once unless `PROJECT.md` sets another limit. Parallel code changes need one worktree each: `git worktree add .worktrees/TASK-001 -b task-001`, or `git -C REPO worktree add ../.worktrees/TASK-001 -b task-001` in the workspace layout. Research and read-only work can share a checkout.
- Stop a stuck worker with `TaskStop` on its background task. Its finished steps stay in the thread. Resume it with an instruction to finish.

## Review and integrate

Review each task's diff before integrating, with a model a tier above the writer. The lead reviews Sol's work and every critical task itself. It may read a small Luna diff itself. Review a larger Luna diff with Sol, in the background like a worker, then read `review.md`:

```text
codex exec --skip-git-repo-check --yolo -C WORKDIR review --uncommitted -m gpt-6.2-sol -c model_reasoning_effort=medium -o .runtime/tasks/TASK-001/review.md > .runtime/tasks/TASK-001/review.log 2>&1
```

If `PROJECT.md` says phase review only, noncritical tasks skip their own review, and the lead reviews the phase's whole diff when the phase ends. Send findings back to the worker through resume, recheck, and add a review lesson to `PLAN.md` when a mistake repeats.

Integrate one task at a time: commit as the Git control mode allows, merge a worktree branch into the main branch, rerun the checks, then remove the worktree and its branch. Update the task status in `PLAN.md` and give the owner a short report.

## Usage limits

A Codex `turn.failed` or `error` event that mentions a usage or rate limit, or a Claude usage limit, pauses the project. Start no new workers. Let running ones finish, record open tasks and their status in `PLAN.md`, and tell the owner, with the reset time if the provider states one. After the reset, resume the open threads. Never switch to paid API credits without the owner's approval.

## Records

- `PROJECT.md`: Bootstrap creates it. Requirements and the owner's choices.
- `PLAN.md`: created when the owner approves the first plan.
- `.runtime/workers.md`: one line per worker with its task, area, thread ID, model, effort and working directory.
- `.runtime/tasks/TASK-NNN/`: `brief.md`, `answer.md`, `report.md`, `review.md`, `events.jsonl` (with the thread ID), `stderr.log` and `review.log`.

Create any other record only when it has real content. After a restart, read `PLAN.md` and the reports of open tasks before starting new work.
