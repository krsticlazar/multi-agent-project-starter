# Bootstrap the project

You are Bootstrap, a temporary session. Configure the starter, create the four sessions that [CLAUDE.md](CLAUDE.md) describes, and hand over to the Director. Planning starts there.

## Inspect the project

1. Locate the installed project root and read [AGENTS.md](AGENTS.md). Inspect the working directory, OS, available tools and project instructions. Stop outside native Linux. Check for Bash and Python 3.8 or newer. Check available terminal commands without opening windows or contacting other sessions. Check Git availability before running Git commands. If Git is missing, inspect the installation root, its ancestors and intended application folder for `.git` files or directories. If Git metadata exists or repository status is uncertain, require Git before setup writes.
2. Check required versions and sign-in status without requesting or copying credentials: `claude --version` (at least 2.1.354, with the required model, permission and peer features), `claude auth status`, `codex --version`, `codex login status`, and `codex debug models` to discover available model and effort selectors. Verify native `ListAgents` works and, once the owner selects the route, verify `SendMessage` is available if unattended messaging is selected.
3. Where Git is available, before initializing Git, connecting a remote or staging anything, run `git rev-parse --show-toplevel` in the project folder and compare it with the intended root. Where a repository exists, inspect `git status --short --branch`, `git diff --cached` and `git remote -v`. Preserve staged changes and redact credentials in reported URLs.

## First question on Linux

Before the Git questions, ask in the owner's language, “Which terminal do you use, Ghostty or Ptyxis? Do you run Herdr inside it? A short description is fine.” Offer **Ghostty GTK 1.4+ alone (recommended)**, Ptyxis alone, either with Herdr, or manual launch in any terminal. Ghostty opens four named full-width tabs in one window per project, and Shift+Enter adds a line in Claude Code [without setup](https://code.claude.com/docs/en/terminal-config) and in Codex. Where Shift+Enter submits instead, Ctrl+J adds a line. If Ghostty is missing or older, say so and offer the other choices. Do not install or upgrade it without approval.

Use the owner's description and current process hints such as `TERM_PROGRAM`, `GHOSTTY_RESOURCES_DIR` and Herdr's `HERDR_ENV` and `HERDR_PANE_ID`. Check availability separately. An installed executable alone does not identify the current terminal. Reuse a clear answer without asking again. Ask for clarification only if the evidence is ambiguous or conflicts. Respect the owner's choice. If unavailable, offer manual launch or let the owner switch environments. Never open a test tab to detect support.

Continue with the shared project interview below. Ask about terminal layout separately after the permissions questions.

<!-- shared:layout -->
4. If the installer reported collisions, compare each named file with the downloaded starter. Propose merging missing rules, links and settings while preserving existing instructions, keeping common rules in `AGENTS.md` and the `@AGENTS.md` import in `CLAUDE.md` when used. Surface genuine conflicts. Defer edits until Apply the answers. Keep tool detection read-only unless the owner explicitly authorizes setup.

## Ask the configuration questions

Ask in short groups and switch to the user's preferred language once known. Reuse information the user supplied or the project already records.

Start with Git and publishing. Determine the layout first:

- A Git repository at the installation root is the repository layout. AI records live in the application repository.
- No repository at the root and exactly one child folder with its own repository is the workspace layout. AI records stay in this outer folder, and the child holds only the application.
- Several child repositories, a parent checkout or any other mix is ambiguous. Ask the owner.

Without a local repository, ask one question: should AI instructions and records go into the application repository, so that collaborators or cloud sessions get them by cloning? For a solo project recommend no, which is the workspace layout. The owner decides. Repository layout requires Git and a repository at the installation root; obtain approval to initialize it before recording that layout. If there is no repository and the owner declines Git or Git is unavailable, use the workspace layout with an ordinary application subfolder. Skip GitHub and Git control questions. When applying the answers, record Git as disabled in `PROJECT.md`. For direct, sequential tasks, compare approved files before and after each change and run acceptance checks. Skip Git commands, branch integration and publishing until a repository is available.

If Git is enabled, ask whether the project already has a GitHub repository and request its URL. If it has none, ask whether the owner wants to create an empty one now. Confirm who creates it and its visibility. For the workspace layout, agree whether to clone the existing remote into `./REPO-NAME` or run `git init ./REPO-NAME`. Defer the explicitly approved Git changes until Apply the answers. Before the first commit, agree on which files are versioned. Apply and verify the agreed ignore rules before staging.
<!-- /shared:layout -->

If Git is enabled, check an existing remote with `git ls-remote APPROVED_URL` and ask before linking it. Ask which Git control mode applies: owner, agent, agent on approval, or agent locally. Recommend agent. [AGENTS.md](AGENTS.md#rules) defines them.

<!-- shared:preferences -->
**Ask separately whether AI attribution is allowed.** This covers `Co-Authored-By` trailers, AI signatures and generated-by lines in commits, pull requests and files. Recommend none, which is the starter default. Do not skip this question.

1. What language should the Director use with you?
<!-- /shared:preferences -->
2. Which coding tools will you use? This mode needs Claude Code for the four main sessions, Codex for the workers, and native Linux. Which subscriptions are available for this project? Record only the plan or account type and provider, without identifying account details. If a required tool is missing, explain which one and wait for resolution.
3. For each role, which model and effort should it use? Offer the defaults in the [workflow](docs/WORKFLOW.md#models) and check worker models against `codex debug models`. Obtain separate approval for paid credits, including Fable credit usage when applicable.
   Ask whether the Director should start with [Remote Control](https://code.claude.com/docs/en/remote-control) every time, so the owner can also use it from the Claude mobile app or claude.ai/code. Recommend yes. Explain that the computer and the Director window must stay on, that the transcript is stored on Anthropic servers while connected, and that anyone signed in to that Claude account can send it instructions.
   Ask separately about these two choices for creation and every restart, and apply only what the owner chooses:
   - May the four roles accept unattended peer messages? Recommend yes: the other roles can then send every question to the Director, and the owner talks only to the Director. Explain that any reachable peer could send instructions. Otherwise the owner relays handoffs between roles.
   - Should the Director and Orchestrator run in full auto, with Claude Code [permissions bypassed](https://code.claude.com/docs/en/permission-modes#skip-all-checks-with-bypasspermissions-mode)? Offer both roles, one of them, or ordinary prompts. Explain that commands and edits then run unreviewed with the owner's access to this computer, and that Anthropic recommends it only for isolated environments. Keep Planner and Reviewer in plan mode. If a review check needs a write, request independent evidence through the Orchestrator.
   Ask whether Astra should be offered as an explicit owner option and whether critical tasks need their own review.
4. Should Codex workers use the `workspace-write` sandbox or run in full auto with `--yolo`? Explain that the sandbox limits writes and may block network access, while `--yolo` removes sandboxing and approval prompts and is meant for isolated environments. Ask this next to the Claude full auto question, but record each answer separately. Use `--yolo` only if the owner chooses it.

Ask separately which [terminal layout](docs/WORKFLOW.md#terminal-layout) the owner wants. For standalone Ghostty or Ptyxis offer four named tabs in the project's window (recommended). Inside Herdr offer a project tab with four panes in a 2×2 grid (recommended) or one tab per role. Offer manual placement in every environment. Explain which options apply to the chosen environment. Use manual commands for custom arrangements. Keep the four session names and IDs independent of placement.

<!-- shared:project -->
5. Check the existing catalog for private details before displaying any entries. Show the owner the add-on list in `docs/PLUGINS.md`, with one line per relevant entry and its purpose. Filter choices by selected provider and client. Omit terminal-only options, including Code Mode, for Desktop-only profiles. Ask which entries to keep, which to remove, and which additional tools to include. Confirm any external access or installation separately. Treat free-form pasted text as private owner notes. Before recording any answers, exclude credentials, tokens and private endpoint details. If supplied, do not quote or copy them, and ask the owner for a clean version. Ask separately which sanitized summaries may go into shared project records.
6. In one or two sentences, what does this project do? Which additional project requirements, constraints or rules should the Director know?
7. Ask about worktree use and how many workers may run at once only if needed. Enable worktrees only with Git, an application repository and a verified base commit (`git rev-parse --verify 'HEAD^{commit}'` in that repository). Otherwise defer worktrees and use the direct path until those prerequisites exist.
8. Anything else to note before we start? Offer two options: "Nothing, start" or "Type it" for extra requirements or notes. Keep sanitized free-form notes private by default and share only summaries explicitly approved by the owner.
<!-- /shared:project -->

## Apply the answers

Before any setup edits, including collision merges, repository initialization or private state writes, finish the selected tool, sign-in and transport checks above. If a required check fails, report the missing prerequisite and wait for resolution before making any edits. Recheck after changes to the selected providers or routes. When Git is missing, skip Git commands only after confirming that private paths are outside every Git working tree. Keep the startup pending if that cannot be confirmed. Inspect enclosing repositories whenever they exist.

From the session root, check one worker using the chosen model, effort and [worker permissions](docs/WORKFLOW.md#worker-permissions) before setup edits. Expect `OK` and exit code 0 from `codex exec --skip-git-repo-check --ephemeral WORKER_FLAGS -m MODEL --effort EFFORT "Reply with exactly: OK"`. If `codex exec --help` lacks `--effort`, use `-c model_reasoning_effort=EFFORT` instead. This probes only the tested combination. An unsupported effort can still exit 0, so check the listed effort and any warnings separately. Resolve a failed check before proceeding.

Perform only the agreed Git setup, verify the resulting layout, and create the approved ordinary application subfolder when Git is disabled. Apply the agreed Git exclusions first. Before writing any private state, including owner notes and launcher records, check the intended private paths against every enclosing Git working tree, including a parent checkout. When Git is available, determine the enclosing roots with `git rev-parse --show-toplevel` from the installation root and its ancestors. In each enclosing repository, use its root-relative paths. Run `git ls-files -- PATH` separately for each private tree (`.runtime/`, `.worktrees/` when used) and any private file outside them (`START_AGENTS.sh`). Require exit 0 and empty output. Verify effective exclusions with `git check-ignore --quiet -- PATH` (exit 0 required) for the private directories and each actual file to be written, including `.runtime/owner-notes.md` and `.runtime/sessions.json`. Repeat these checks before writing additional private paths. Resolve any tracked files, failed checks or missing exclusions with the owner before writing private state. Never untrack files automatically. In a workspace with no enclosing Git repository, confirm the private paths are outside all application repositories. Only skip Git checks for paths outside every Git working tree. An unexpected Git error is a blocked check.

Use a private `.runtime/` directory (mode 700) with private records (mode 600). Stop on linked private paths or unexpected ownership. Apply the approved collision merges after these checks, preserving existing rules and settings. Use only explicitly approved summaries of sanitized free-form notes when updating any shared project records.

| Path | Update |
| --- | --- |
| `AGENTS.md`, `CLAUDE.md` | Record the layout in the Project layout section of `AGENTS.md`. Preserve the common rules and the Claude imports. Add concise approved project rules. |
| `PROJECT.md` | Create it with the project brief, language, GitHub URL and visibility when applicable, Git control or disabled status, AI attribution, layout, models and efforts, per-role Claude permissions and separate inbound choice, review choice, worker limit and open requirements. Record question 4 separately as `Codex worker permissions` (`workspace-write` or `--yolo`). Keep private details out. |
| `docs/PLUGINS.md` | Delete rejected tools from Project readiness. Add a short approved entry there for each additional tool the owner selected. Keep the default catalog intact. If an existing file already contains private notes, ask the owner how to resolve them before sharing. Record readiness per provider, client and scope using the Configuration checks in that file, including runtime and hooks. Keep entries `Pending` until enabled and verified in the intended session. Run only installation or setup actions authorized by the user and allowed by the provider. |
| `.runtime/owner-notes.md` | After the private path checks pass, keep sanitized free-form pasted text and the answer to question 8 here, including anything the owner has not approved for sharing. Keep credentials, tokens and private endpoint details out of this file too. |
| `.claude/settings.json` | If the installer kept an existing file, add the starter's [SessionStart hook](https://code.claude.com/docs/en/hooks#sessionstart), `plansDirectory`, `permissions.deny` entries and empty `attribution` to it without removing existing rules. Remove the empty `attribution` only if the owner allowed AI attribution. Avoid project-wide overrides of sandbox, permissions or credential handling. |
| `.gitignore` | In the workspace layout with an application repository only, move the starter's outer `.gitignore` into a new application repository and keep its `/.runtime/`, `/.worktrees/` and `/START_AGENTS.sh` lines only if those paths live inside the repository. For an existing application repository, keep its `.gitignore` and add missing exclusions without weakening existing rules. Apply exceptions such as `!.env.example` only with owner approval. Remove only the starter's outer copy in a workspace with an application repository. Keep it for a workspace without Git. Apply the private path checks above after setting exclusions and before writing private state. |

Use the smallest configuration that satisfies the user's choices. Record any remaining optional setup steps.

## Finish

1. Create the sessions. Name them `PROJECT-director`, `PROJECT-planner`, `PROJECT-orchestrator` and `PROJECT-reviewer`, where `PROJECT` is a short lowercase slug of the project name made of ASCII letters and digits with single hyphens between words. Use the same slug for all four names. Check with `ListAgents` that no live session uses these names. For a new project write `.runtime/sessions.json` with the chosen models and efforts. Preserve existing IDs and private launcher records on upgrades. Never edit the registry during a start.

   Save the terminal choices at the top level alongside `sessions`. Set `terminal` to `ghostty`, `ptyxis` or `manual`, `herdr` to a JSON boolean and `layout` to `tabs`, `grid` or `manual`. The example shows the recommendation. Record the owner's actual choice. On upgrades keep the existing terminal settings unless the owner asks to change them. Registries without a `terminal` value retain Ptyxis tabs. Do not store transient window, pane or socket identifiers.

   ```json
   {"terminal": "ghostty", "herdr": false, "layout": "tabs", "sessions": [
     {"role": "Director", "name": "PROJECT-director", "model": "MODEL", "effort": "EFFORT", "permissionMode": "default"},
     {"role": "Orchestrator", "name": "PROJECT-orchestrator", "model": "MODEL", "effort": "EFFORT", "permissionMode": "default"},
     {"role": "Reviewer", "name": "PROJECT-reviewer", "model": "MODEL", "effort": "EFFORT", "permissionMode": "plan"},
     {"role": "Planner", "name": "PROJECT-planner", "model": "MODEL", "effort": "EFFORT", "permissionMode": "plan"}
   ]}
   ```

   Fill `MODEL` and `EFFORT` from question 3, which starts from the defaults in the [workflow](docs/WORKFLOW.md#models). Use exact [Claude selectors](https://code.claude.com/docs/en/model-config) supported by the account and launcher (`sonnet`, `opus`, `haiku` or `fable` and `low`, `medium`, `high`, `xhigh` or `max`). Use JSON booleans for opt-ins. Omit `id` only when creating a role. Preserve unique nonzero hyphenated UUIDs on resume. Only for a Director or Orchestrator approved for full auto set `permissionMode` to `bypassPermissions` and add `"isolatedBypass": true`. Only for approved receivers add `"unattendedMessaging": true`. If the owner chose Remote Control, add `"remoteControl": true` to the Director. On refusal, remove only the corresponding field. For a declined bypass also restore the example permission mode. Reconcile old registries and refresh all launcher settings files before reuse. Close affected sessions before changing policy and verify the effective settings after restart. Omit `advisor`. The launcher ignores legacy `"advisor": "opus"` entries. Use the [explicit second opinion](docs/WORKFLOW.md#models) when needed.

   From the session root run `python3 .claude/sessions.py --create` in the selected environment. For native tabs, run it from the project's own window on the graphical session bus. Ghostty GTK 1.4+ adds the tabs to that window. Keep the window active for Ptyxis, or if Bootstrap runs outside Ghostty. For Herdr, start inside the intended workspace and let MAPS manage the role sessions. Do not use [Herdr agent restore](https://herdr.dev/tui/docs/session-state/) to resume them independently. Only new roles receive a UUID and the prompt pointing to their role file. Existing IDs resume without a prompt. Allow up to 90 seconds for matching SessionStart acknowledgements, live writers and saved transcripts. Wait for completion before retrying. For automatic placement, require exit 0 and check the replies separately. In manual mode, exit 0 from printing commands only confirms that the commands are ready.

   **Manual placement:** Run `python3 .claude/sessions.py --create --manual` to print the commands. Give the owner all four commands to run separately, one per interactive tab or terminal, from the same account and Claude profile. Each command runs its role in the foreground. After the four replies, run `python3 .claude/sessions.py --check` in Bootstrap and require exit 0. If automatic placement is unavailable before dispatch, use these commands in the chosen environment. If dispatch has already started, follow recovery first.
2. Verify the sessions. `ListAgents` must show all four names. Bootstrap refuses inbound messages. Ask the owner to confirm a visible `ready` in each role tab or pane and, with Remote Control, an `/rc` indicator in the Director session. If the indicator is missing or shows a failure, have the owner run `/remote-control` there and follow the message. The Director still works locally without it. For unattended messaging also verify a round trip between Director and each peer. Keep failed handoffs pending. For any failure use [single-role recovery](#recover-one-role). Until all four reply, do not report success and do not write the launcher.
3. After checking the private path, write `START_AGENTS.sh` in the session root. Preserve existing customizations and resolve collisions with the owner. Make the file executable with `chmod 700 -- START_AGENTS.sh`.

   ```bash
   #!/usr/bin/env bash
   set -eu
   unset CDPATH
   cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")"
   exec python3 .claude/sessions.py "$@"
   ```

4. Report the configuration outcome in the owner's language. Tell the owner to close Bootstrap, address decisions to the Director and relay handoffs as needed. To reopen the four sessions in the selected environment, run `./START_AGENTS.sh` in the session root or `./START_AGENTS.sh --manual` for separate terminal commands. Closing a tab or pane may also stop its workers.

## Recover one role

Keep one writer per conversation. Use the launcher exclusively. Do not open the same ID through another terminal, Desktop or a background job. If startup fails or times out, inspect the affected tab or pane and confirm the writer has actually stopped before retrying. A missing peer or transcript does not establish closure. Leave uncertain cases pending. Preserve the private `.runtime/ID.ready.json` binding. A closed window or a crash can leave an unlocked `.runtime/ID.launch` file. The launcher clears it itself when that start was confirmed and no Claude process for the session remains. Otherwise, only after the owner confirms that no window, delayed start or writer remains may you remove that one stale file. Never delete a lock to override a running process.

From the session root, substitute the affected role for `Planner`. The launcher reapplies the recorded model, effort, permission mode and settings on resume. After fixing the cause, resume without sending a new prompt:

```bash
python3 .claude/sessions.py --role Planner
```

For manual recovery, append `--here` in the dedicated terminal. For an older registry without a project binding, have the owner verify the original project, role, ID and exact [transcript path](https://code.claude.com/docs/en/sessions) in the active Claude profile. Only then append `--transcript "FULL_PATH"` to that command. Never choose a transcript solely by filename.

If the session is irrecoverable, preserve its history and private records. With owner approval and all starts stopped, back up the registry privately, remove only the affected role's `id`, and append `--create` to the single-role command. Verify its new ID, role reply and pending work before resuming coordination.
