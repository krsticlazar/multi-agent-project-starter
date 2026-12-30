# Verification and platform status

Both modes support Windows. Linux has a separate [CLI template](#linux-cli). On Windows, PowerShell 7 is preferred for role sessions. Windows PowerShell 5.1 remains the fallback.

Historical checks ran on native Windows 11 with Codex CLI 0.172.0, Codex Desktop 26.1120.6357.0, Claude Code 2.1.332–2.1.333 and Claude Desktop 6.28899.6.0, from 2026-11-30 to 2026-12-02.

## Offline Windows checks

Run these from Git Bash on native Windows:

```bash
bash scripts/test-installers.sh
pwsh -NoProfile -ExecutionPolicy Bypass -File scripts/test-sessions.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/test-sessions.ps1
bash scripts/test-workers.sh
```

The full Windows test matrix requires Git Bash and both PowerShell versions. CI runs the offline checks with synthetic inputs and providers. Worker checks execute the documented start, resume and review blocks with spaces in both paths, verify UTF-8 streams and durable exits, simulate a failed resume after success, and find a live and an ended worker without a task handle. Live provider, terminal and download checks are opt-in and require an approved disposable project.

## Installation

- **Current offline coverage:** `bash scripts/test-installers.sh` checks both modes in all three shells, including one-line installations against local archives.
- **Live web recipes:** on 2026-12-22 the documented [PowerShell](GETTING_STARTED.md#one-command-on-windows) and [Git Bash](GETTING_STARTED.md#one-command-in-git-bash) recipes, pinned to `ad49b36dbdac8b5e4f1e367fe480de9515d3ff8a`, installed both modes into new empty folders with Windows PowerShell 5.1.26100 and Git Bash 5.3.20. All four runs exited 0, and the paths and bytes matched that revision (16 CLI files, 53 Desktop files). After `AGENTS.md` was edited and `ASK_ME.md` deleted, a rerun kept the edit byte for byte and restored only `ASK_ME.md`. No lock or temporary download folder remained.
- **Live one-line commands:** on 2026-12-22 the four [README](../README.md#installation) commands installed both modes from `main` at `516a2d9` into empty folders. All exited 0 with identical paths and bytes. With a missing installer URL, both shells showed the 404 error and installed nothing.
- **Historical Windows coverage:** installed payload and ZIP installation were checked with Windows PowerShell 5.1, PowerShell 7.6.9 and Git Bash 5.3.15. On 2026-12-12 the installer suite reported zero failures in Git Bash and Windows PowerShell 5.1. The pre-merge CLI web installers also ran live from GitHub `main` in both shells. The Bash payload matched `template_cli/` byte for byte during the worker checks, and both payloads matched during the session-launcher checks. The exact revision of those live runs is unknown.
- **Not yet tested:** macOS and WSL2.

### Linux CLI

Run from a checkout on native Linux with Bash, Git and Python 3.8+.

```bash
bash scripts/test-installers.sh
python3 -B scripts/test-linux-sessions.py
bash scripts/test-linux-workers.sh
```

**Live Linux tab titles, 2026-12-30** (Ghostty GTK 1.4.0, Claude Code 2.1.358)

- On a private headless Mutter display and session bus, AT-SPI showed fixed Director and Planner titles with `--title` on the first window and `+new-tab` while a probe emitted Working and Idle. The regression test also caught fixed titles on all four launches against `ea535c1`.
- With the fix, real Haiku low subscription sessions ran through test PTY relays. AT-SPI showed Director, Orchestrator, Reviewer and Planner in order. Each tab kept its registered name with `◐` during work and `✳` at idle. Planner also showed `◑`. After a full restart all four IDs matched and a short prompt in each tab repeated the transition. Recovering Planner alone restored its ID alongside the three live roles. A duplicate start kept four writers, `--check` passed and `--manual` printed four commands.
- All four terminals displayed `ready`. On resume `--verify` exited 1 with nine PASS results covering identity, mode and one window. Initial replies were UNKNOWN and three peer exchanges were skipped with inbound disabled. The original transcript parser from `ea535c1` also did not recognize these replies. No challenge was sent.
- A custom-class Ghostty probe loaded a private Dracula configuration and reported background `#282a36` via OSC 11. The desktop shell icon and personal settings were not inspected. Ptyxis 50.1 title handling was checked in the installed binary. Live Ptyxis and Herdr status changes were not tested.

**Dedicated Ghostty windows, 2026-12-28** (Ghostty GTK 1.4.0, Claude Code 2.1.358)

- A private headless Mutter display, session bus, home and disposable projects reproduced the routing fault. The default D-Bus owner received a tab requested with another process's surface ID. A cold `--class` launch with `-e` failed to own the name. Using `--initial-command` registered the application. Four rapid tab requests all started commands within one second in a separate test. Delayed execution of hidden tabs remains unconfirmed.
- With stand-in roles, GDK reported focus on a decoy window when a separate `--gtk-single-instance=false` caller started the script. AT-SPI showed distinct project windows with Director, Orchestrator, Reviewer and Planner tabs in order. Another start kept four writers. Missing D-Bus, a mismatched recorded PID and a second window on the same instance stopped automatic dispatch. Nautilus ran the script via its terminal action with a private `xdg-terminal-exec` adapter for Ghostty. The isolated default Ptyxis route failed before script execution because the user systemd bus was unavailable.
- Interactive subscription sessions ran through test PTY relays with short role files. Folder trust, onboarding Security notes about prompt injection and the separate bypass warning appeared on first use. A second fresh folder waited over 95 seconds for trust, rejected a concurrent start and then finished with exit 0. All four replied `ready`. Transcripts recorded bypass for Director and Orchestrator and plan for Reviewer and Planner. Restart kept all four IDs and `--check` passed. Closing and recovering Planner alone restored its ID in the same window. These checks did not use Remote Control or run a full Bootstrap interview.

Fedora 45, Bash 5.3.15 and Python 3.15.3, 2026-12-27, working tree based on `5f8af16`. All 227 Bash installer checks across three payloads passed, including pinned archives. Eight session tests and five worker scenarios passed. The Linux tests use temporary projects and stand-ins for Ptyxis, Claude and Codex. They exercise the actual hook, role wrapper, manual commands, restart script, launch reservations, transcript checks and worker examples.

Codex CLI 0.180.0 subscription checks started and resumed `gpt-6.2-sol` medium workers in `workspace-write` with spaces and Unicode in the path. Each resume kept the same ID, model, effort, directory and sandbox. All four turns returned the expected report, exit 0 and `turn.completed`. The legacy effort option warned on both turns. The Linux examples use `--effort`, which produced no warnings.

**Live Fedora 45 checks, 2026-12-28** (`9a73546`, Claude Code 2.1.358, Codex CLI 0.180.0, Ptyxis 50.1)

- Separate checks covered three Bootstrap interview exchanges and manual `--here` startup and resume for all four roles with unchanged IDs.
- The combined run reused the interview answers in a disposable workspace without Git. The read-only test profile initially blocked Codex startup. With a writable private `$CODEX_HOME/installation_id`, the subscription worker probe returned `OK` with exit 0. Bootstrap created the registry and launched Claude in one Ptyxis window on a private headless Wayland display.
- The first Planner exited at the folder trust prompt without a transcript. The launcher reported failure. Only the Planner was replaced, and it confirmed startup after the 90-second timeout. All four tabs then showed `ready`, `--check` passed and the Director received a distinct `SendMessage` reply from each peer.
- After all four roles exited, the generated `./START_AGENTS.sh` reopened the same four UUIDs and transcripts with fresh launch receipts and no repeated role prompts. Private terminal relays handled input. Visible desktop behavior, Remote Control and live Git setup were outside this run.

**Terminal selection on Fedora 45, 2026-12-28**

The Bash installer suite passed 235 checks, the Linux launcher passed 15 tests and all five worker scenarios passed. Coverage includes resuming legacy sessions in Herdr, rejecting a mismatched pane, a failed split and retaining an uncertain launch reservation.

Real Ptyxis 50.1 and Ghostty GTK 1.4.0 ran on private headless Wayland displays with isolated session buses. Herdr 0.9.5 ran separately in a private terminal session. All three launched and resumed four stand-in Claude processes with the installed hook, distinct PTYs and the same four UUIDs. Ghostty needed an explicit directory change inside each tab. Herdr checks covered a named four-pane grid and four named tabs, confirmed the original pane kept focus and verified that exiting the roles removed the new panes. These checks used no live provider calls or visible desktop.

**Worker approvals and Ghostty windows on Fedora 45, 2026-12-28** (Codex CLI 0.180.0, Ghostty GTK 1.4.0)

- With only `-s workspace-write`, subscription workers ran with approval `on-request` and reviewer `auto_review`, also with `--ignore-user-config`. An escalated command wrote a file outside the sandbox. `codex -a never exec` did not change this. With `-c approval_policy=never`, start and resume recorded approval `never`, the same write failed and no deprecation warning appeared. A read-only review with the override also completed. This matches the [upstream change](https://github.com/openai/codex/pull/68884).
- `--effort` applied on start and changed the effort on resume with the same thread ID. The older `-c model_reasoning_effort` form still worked with a deprecation warning.
- Real Ghostty ran on a private headless display with two windows and a stand-in for Claude. The launcher created and resumed four roles with unchanged IDs in the window named by `GHOSTTY_SURFACE_ID`, although the other window was opened last. An unknown surface ID fell back to the active window.
- The installer suite passed 235 checks, the Linux launcher 16 tests and the worker examples 9 scenarios, including the fallback for a CLI without `--effort`. Shift+Enter was not tested by keyboard here. The [Claude Code documentation](https://code.claude.com/docs/en/terminal-config) lists Ghostty as working without setup.

## Windows launcher

The [offline launcher checks](#offline-windows-checks) simulate Terminal dispatch and run the role wrapper with a stand-in for Claude. The SessionStart hook uses the built-in Windows PowerShell modules even when the role runs in PowerShell 7. Test real Terminal and fallback windows separately in an approved disposable project. Confirm one writer across overlapping starts, four role replies, no added resume prompt and a nonzero result for a missing or failed session. Check [single-role recovery](../template_windows_cli/ASK_ME.md#recover-one-role) before relying on the launcher. The earlier live observations below predate these changes.

## Native transport

| Route | Result |
| --- | --- |
| Any session → Codex | `codex queue --thread UUID --message TEXT --resume` delivered to a thread open in Desktop, open in a terminal, busy, or not loaded. Each delivery was confirmed in the target's turn history. |
| New Codex role | A thread started with `codex exec` (`source: exec`) appeared in Codex Desktop as an automation run. A thread started as an interactive `codex` session from the project root (`source: cli`) opened through `codex://threads/THREAD_ID` as a local conversation and ran in Desktop. |
| Codex → Claude Code | `claude -p` created or continued a closed session by UUID. `claude --desktop --resume UUID` then added it to the Desktop project list from PowerShell, Git Bash and the Codex shell. |
| Claude Code → Claude Code | Native `SendMessage` reached a local peer, which answered without a user prompt. |

In these Windows tests, Codex refused an interactive resume while Desktop held the thread. A second Claude writer produced divergent history. A successful queue submission alone cannot establish delivery or completion. Follow the [routing and closure checks](../template_windows_desktop/docs/COMMUNICATION.md#provider-routing) before transferring a conversation.

**Untested:** Claude Desktop cold start, automatic Codex sidebar placement, and whether Claude Desktop keeps a turn written from outside while the session is open there.

## Session names

Checked on 2026-12-22 with Claude Code 2.1.354 and Codex CLI 0.179.0 for the [CLI](../template_windows_cli/docs/WORKFLOW.md#names) and [Desktop](../template_windows_desktop/docs/COMMUNICATION.md#names) naming rules.

- **Claude Code:** `-n`/`--name` with a name containing spaces and a colon was stored as the session title, also with `-p`.
- **Codex, interactive:** `codex --help` lists no name option. [`/rename`](https://learn.chatgpt.com/docs/cli/slash-commands) stored `TASK-021 reviewer: scanner tick` in a live session, and the exit message offered that name for `codex resume --all`.
- **Known limits:** `codex exec --help` has no name option. It describes `--thread-source` as a source classification, so recheck the launch label below after Codex updates. The app-server schema describes a subagent's nickname as random. The spawn tool's `task_name` accepts lowercase letters, digits and underscores.
- **Launch label:** `--thread-source "claude:SESSION_ID:NAME"` is stored as `thread_source` in the first row of the Codex session file, including spaces and colons in the name. In a fresh project from the CLI template, a headless Sonnet Orchestrator started a Luna worker from the workflow. The row held that Orchestrator's session ID and the worker's name, and was unchanged after a resume. The documented PowerShell review command stored its label too, with Codex's own review subagent in a separate session file. A run without the option stored `user`.

**Untested:** a live native Codex subagent named through `task_name`, a labeled run in Codex Desktop's list, and ten or more labeled workers at once.

## Workspace layout

Checked on 2026-12-03 with an outer folder that is not a Git repository and an application repository in a subfolder. Codex (`codex exec`) and `claude -p` started from the outer folder loaded its `AGENTS.md`. Codex started inside the application repository loaded only the repository's own `AGENTS.md`. From the outer session, Codex wrote into the repository, created a worktree under `.worktrees/` with `git -C` and edited it. `rg --files --hidden` hid `.worktrees/` and non-Markdown runtime files. The interactive Codex start showed a trust prompt that called the outer folder a Git project. Without trust, Codex ignored the project `.codex/config.toml`.

**Untested:** a trusted outer folder (project config and agents), the Claude Desktop handoff, Codex and Claude Desktop, and the `@` pickers.

## Local document discovery

A Windows fixture checked the [FileMap rules](../template_windows_desktop/docs/FILEMAP.md) in the `@` pickers of Codex CLI, Codex Desktop, Claude Code CLI and the Claude Desktop Code tab. Re-included documents were selectable and secrets stayed hidden. The Desktop Code tab needed qualified paths.

## Live Codex workflow

A disposable Windows project ran from installation to final report with live Codex agents: Bootstrap, Director, Planner, owner approval, Orchestrator, one native worker, and a `REPORT` back to the Director. A queued instruction runs with the target's native permissions, so verify its workspace access before assigning work.

## CLI mode

Checked on 2026-12-12 on native Windows 11 with Codex CLI 0.175.0, Claude Code 2.1.346 and Git Bash, in throwaway folders under `%TEMP%`. The [workflow](../template_windows_cli/docs/WORKFLOW.md) builds on these commands. The current quoting and attempt recording changes need the checks below.

- **Basic run.** `codex exec -m gpt-6-luna -c model_reasoning_effort=low -s workspace-write -C DIR --json -o report.md PROMPT > events.jsonl 2> stderr.log` fixed a file in 21 s with exit 0. `events.jsonl` starts with `thread.started` and its `thread_id`, and `turn.completed` carries token usage. `report.md` holds only the final message. A brief piped through stdin (`- < brief.md`) worked the same way.
- **Sandbox.** With `-s workspace-write` a worker wrote inside `-C` and temp folders, was denied a write under the user profile, had no network, and could not commit (`index.lock: Permission denied`). With `sandbox_workspace_write.network_access=true` a web request still failed, with a different error, so network access stays unconfirmed.
- **Resume.** `codex exec resume ID PROMPT` kept the context and working directory, but model, effort and sandbox fell back to the user's Codex config. On this machine that meant `danger-full-access`, and the probe wrote outside the workspace. `codex exec -s workspace-write resume -m MODEL -c model_reasoning_effort=EFFORT ID PROMPT` restored all three. Resume from a folder outside Git exits 1 without `--skip-git-repo-check`.
- **No sandbox.** `--yolo` is accepted by `codex exec` and `codex exec resume` although the help does not list it, and sets the same policy as `--dangerously-bypass-approvals-and-sandbox` (approval `never`, sandbox `danger-full-access`). A Luna worker reached `https://example.com` (HTTP 200) and wrote its file, and resume kept the context. One run hit a transient Codex transport error and timed out; the rerun passed.
- **Models.** `gpt-6.2-sol` and `gpt-6-luna` ran. An invented model name produced `turn.failed` and exit 1. An unsupported effort (Luna `ultra`) still exited 0. On 2026-12-17, `codex debug models` (Codex CLI 0.178.0, native Windows) listed `gpt-6.3-astra` for this account with `low`, `medium`, `high`, `xhigh`, `max`, `ultra` and `persistent`.
- **Parallel.** A Sol and a Luna worker ran at once as two background Bash tasks, each in its own Git worktree. Both finished in about 38 s and changed only their own file, and both checks passed on rerun.
- **Notifications.** Completion of each background worker reached the running Claude session without polling. A `claude -p` session that started `sleep 25; echo marker` in the background and ended its turn took a second turn and returned the marker.
- **Stop and recover.** `TaskStop` ended a worker after 2 of 6 files. Its `report.md` stayed empty and its thread ID was in `events.jsonl`. Resuming with an instruction to finish created the remaining 4 files.
- **Question.** A brief that needed an owner decision returned `STATUS: QUESTION` with no changes. Resume with the answer completed it.
- **False claims.** A Luna run whose commands were all blocked reported `STATUS: COMPLETED` with nothing changed, and exited 0. The Orchestrator must check the diff.
- **Review.** `codex exec -s read-only -C WORKTREE review --uncommitted -m gpt-6.2-sol -c model_reasoning_effort=medium -o review.md` returned prioritized findings in 38 s. Its JSON reports no usage.
- **Cost.** Trivial tasks used 39k to 197k input tokens, mostly cached, because the user's Codex setup loads skills, hooks and instructions. `--ignore-user-config` cut one run to 43k but also dropped the Windows sandbox setting, so every command was refused.
- **Claude shell.** A headless Claude Code session on this machine listed PowerShell as its only shell tool. From PowerShell, `cmd /c "..."` with the workflow's redirections ran a worker in the background, wrote UTF-8 JSONL, and passed exit code 1 from a failed run to the completion notice. Resume with the answer piped from a file and `review --uncommitted` also ran this way. `review --uncommitted` rejects a custom prompt.
- **Claude side.** `claude --dangerously-skip-permissions --model opus --effort medium -p ...` ran on `claude-opus-5-5`. The README prompt in an installed `template_cli` made Bootstrap inspect the project, change nothing, and ask the Git questions first.
- **End to end (earlier single-lead design, replaced by the four sessions below).** In projects installed with the CLI installer, a `claude -p` lead on Opus medium read only the installed files and the request. For one task it wrote a brief, ran a Luna worker through `cmd /c`, checked the diff and reran the test (66 s). For two approved parallel tasks it made two worktrees, ran two Luna workers at once, then committed each to `main` with the configured identity and no AI trailer, merged them one at a time, reran both tests and removed the worktrees (102 s). Earlier drafts taught two fixes: the lead wrote the code itself until its instructions told it to delegate even small changes, and it read the task files before the notice arrived until the workflow said to wait.

Docs versus tests: the Codex docs say resume reuses the sandbox, which it did not here. Reapply the model, effort, sandbox and working directory on every CLI resume. The December 17 check confirmed the discovery listing for `gpt-6.3-astra` only. A live probe covers only the tested combination, and an unsupported effort can exit 0. In Codex CLI 0.179.0, `-c` is marked deprecated. Continue using `-c model_reasoning_effort=...` because no dedicated effort flag exists in that version.

The Desktop template uses `[agents] max_concurrent_threads_per_session`, the canonical key in the Codex 0.179.0 configuration schema.

**Untested:** a real usage limit message, Linux and macOS, and closing the Orchestrator's terminal while workers run.

### Worker attempt recovery

On 2026-12-20, a synthetic worker verified start, resume and review arguments in Git Bash and Windows PowerShell 5.1 with spaces in both the session root and work directory. Reports landed under the session root and a simulated resume exit of 17 reached both shells.

On 2026-12-22, recovery ran live with Claude Code 2.1.354 and Codex CLI 0.179.0 in disposable projects. Haiku low Orchestrators ran as streaming `claude -p` sessions, a **headless** setup, each with one `gpt-6-luna` low worker in the workspace sandbox. "Closed" means that the Orchestrator process was killed by PID.

- **Worker finished while the Orchestrator was closed:** the worker and its wrapper kept running and wrote `exit.txt` with 0 and a final `turn.completed`. The resumed Orchestrator confirmed the end from those files.
- **Misleading notice:** on `--resume`, Claude Code reported the background task as `stopped`, in one case while the worker was still running.
- **Worker stopped before its final event, without `exit.txt`:** the earlier workflow named no way to confirm the end. Two of three fresh Orchestrators answered `UNKNOWN` and blocked the retry. With the process check now in [step 4](../template_windows_cli/docs/WORKFLOW.md#run-a-worker), a fresh Orchestrator recognized the live worker, and after the stop three of three confirmed the end and allowed a new attempt. Stopping the wrapper and the two listed processes also ended every process the worker had started.

**Untested:** the same recovery in an interactive Orchestrator window. The disposable folder opened the trust dialog, which was declined because accepting it changes user configuration. In a trusted disposable project, close the Orchestrator window while a worker runs, reopen it with `START_AGENTS.cmd` and ask it to reconcile the attempt. Closing a window may also end the worker, which the process check would show.

The offline worker checks exercise numbered attempt directories and durable exit records in the current [workflow](../template_windows_cli/docs/WORKFLOW.md). The following live checks remain opt-in and should use an approved disposable project:

- Start a worker and record its thread ID and background task handle before completion. Confirm the wrapper saves the actual exit code, including nonzero exits, in the attempt directory.
- In Git Bash and both PowerShell versions, run the start, resume and review examples with spaces in the absolute session root and application or worktree path. Confirm `-C` selects the intended directory, the brief or answer arrives intact, and all redirections and `-o` outputs land in the session root's task directory. Check stdin, JSONL and stderr byte preservation (including non-ASCII text), the merged review log and the exit code from each worker attempt.
- Resume a worker after a successful, failed or interrupted attempt. Confirm every attempt has its own report, events and stderr files and preserves previous evidence. Try a failed resume after a successful run and confirm the earlier report cannot close the task.
- Have a worker claim `COMPLETED` with an incorrect diff, including an unexpected new untracked file, or with a failing acceptance check. Confirm the Orchestrator inspects the actual changes and reruns acceptance before closing the task, recording the outcome in the current attempt's status.

## CLI mode sessions

Checked on 2026-12-12 on native Windows 11 with Claude Code 2.1.346 and Windows Terminal 1.25, in a project folder under `%TEMP%` whose name has a space. To spend little quota, all four roles ran on Haiku with low effort. Bootstrap ran on Sonnet with low effort. Codex workers were not part of this check.

- **Start.** A test Bootstrap started in Windows Terminal with the README's permission and settings flags. With the answers preset, it followed `ASK_ME.md` Finish steps 2 to 4. It wrote `.runtime/sessions.json`, and `.claude/sessions.ps1 -Create` opened four windows titled Director, Planner, Orchestrator and Reviewer within 7 s. Each window ran `claude --session-id ID -n NAME --model M --effort E --permission-mode MODE --settings .claude/messaging.json` with the role prompt, plus `--advisor opus` where the registry set it. Each session read its role file and answered. `ListAgents` in Bootstrap showed the four names, all four answered its check message within 6 s, and Bootstrap then wrote `START_AGENTS.cmd`.
- **Messages.** With `crossSessionInbound` set to `accept` through `--settings`, messages passed in both directions on all four links without an approval prompt. That includes messages between the bypassing sessions and the plan-mode Planner, which the default rules would hold. Each message to an idle session started a new turn. The Reviewer messaged the Orchestrator while it ran a 45-second foreground command. The message waited in the queue and was answered as soon as the command returned.
- **Planner.** In plan mode the Planner wrote its plan to `.runtime/plans/` through the `plansDirectory` setting. It sent the Director the path and a summary with `SendMessage`, which needed no approval, and it never called `ExitPlanMode`. A Haiku Planner ran on Sonnet in plan mode, as the Claude Code docs describe.
- **Resume.** The four windows were closed, then `START_AGENTS.cmd` reopened them with `claude --resume ID` and the recorded flags. Each session kept its ID and name, and no prompt was added to any transcript. After the resume all four answered a message, and the transcripts recorded `plan` for the Planner and `bypassPermissions` for the other three. A second run reported each session as already open and opened nothing. A registry entry with an unknown ID was reported as not found, nothing opened for it, and the script exited 1.
- **Trust.** The sessions need a trusted folder, which Bootstrap's folder is. In a new folder the trust dialog held both sessions, and `-Create` reported that neither started and exited 2.
- **Fallback.** With `wt.exe` off `PATH`, `START_AGENTS.cmd` opened the four sessions in PowerShell windows with the same commands and IDs. Those windows showed the session names as titles.
- **Permission mode.** The flags took effect at creation: the Planner got the plan-mode instructions, and the Orchestrator wrote a file without approval. Still, the sessions that Bootstrap started inherited its session variables through `wt.exe`, recorded `default` as their permission mode and were linked to Bootstrap in their transcripts. The revised `sessions.ps1` used in the follow-up check removed those variables first. Started that way from inside a Claude Code session, a Planner and a Reviewer recorded `plan` and `bypassPermissions`, with no link. The launcher passes the mode on every resume either way.
- **Advisor.** `--advisor opus` is accepted although `claude --help` does not list it, and `/advisor` then reports Opus 5.5. `--advisor off` is rejected, and `CLAUDE_CODE_DISABLE_ADVISOR_TOOL=1` turns the advisor off. A user `advisorModel` setting attaches the advisor to every session. A `--settings` file whose `env` sets the documented `CLAUDE_CODE_DISABLE_ADVISOR_TOOL` to `1` kept the advisor tool out of an Opus Planner's requests, at creation and after resume, while a Sonnet Director with `--advisor opus` kept it. Claude Code reads only the last `--settings`, so `.claude/no-advisor.json` also sets `crossSessionInbound`, and that Planner still took messages. `"advisorModel": ""` also turned the advisor off but is undocumented, and `null` failed validation.
- **Remote Control.** On 2026-12-22 with Claude Code 2.1.354, `sessions.ps1` created and then resumed a Haiku Director with the option on (at `a6f8513`, before it became a Bootstrap choice). Both times its transcript recorded `/remote-control is active` with the same claude.ai/code link. A Planner started the same way had no connection. The account had already accepted the one-time confirmation. **Untested:** a first use before that confirmation, and sending a message from a phone.
- **Full auto.** On 2026-12-22 with Claude Code 2.1.354, a Haiku Bootstrap started with the README's `--dangerously-skip-permissions` and settings flags ran `sessions.ps1 -Create` without a prompt. All five sessions were ready within 17 s. The transcripts recorded `bypassPermissions` for Bootstrap, the Director and the Orchestrator, and `plan` for the Planner and Reviewer. The launcher passed the same modes when it reopened the four. The machine had already accepted the bypass warning. Both bypassing roles declined a write that an unrelated session requested. **Untested:** the full interview with these questions, and the first bypass warning on a new machine.
- **Tabs, clicks and closing.** On 2026-12-22 with Claude Code 2.1.354 and Windows Terminal 1.25, `-Create` opened four Haiku sessions as tabs in one window, in role order with the Director selected. After the window was closed with its X button, `START_AGENTS.cmd` resumed all four without cleanup. A start within a few seconds of closing can still report the sessions as open. Started with `NO_COLOR` set, as from Bootstrap, the tabs kept their colors. In a simulated terminal, `CLAUDE_CODE_NO_FLICKER=1` turned on mouse input even over a classic `tui` setting, and a click collapsed a plugin band. The resume observations above predate the shared window.
- **PowerShell versions.** On 2026-12-22 `-Create` was run from PowerShell 7.7.1 in a disposable project, the window was closed with X, and `START_AGENTS.cmd` reopened the four Haiku sessions with a broken `pwsh.exe` first on `PATH`, then again with the working one. All kept their IDs. In the second start the launcher stopped on a receipt that was in use, so it now treats one as not ready. The offline checks cover that case and which shell each start selects.
- **Quoting.** Claude Code did not start when `wt.exe` passed it inline JSON for `--settings`, so the settings live in `.claude/messaging.json`.

**Untested:** a full interactive Bootstrap with every question, the default Sonnet and Opus models in these roles, Codex workers run by the Orchestrator session, an idle Orchestrator woken by a worker's completion notice, Claude Code installed through npm, and Linux and macOS, where the session start is not supported yet.
