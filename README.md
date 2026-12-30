[![MIT License][license-shield]][license-url]

<div align="center">

# Multi-Agent Project Starter

<img src="assets/gif.gif" alt="Multi-Agent Project Starter" width="100%" />

  <p align="center">
    A lightweight, provider-agnostic starter template for multi-agent AI development.
    <br />
    by <a href="https://github.com/krsticlazar">Lazar Krstic</a>
    <br />
    <br />
    <a href="guides/GETTING_STARTED.md"><strong>Getting started »</strong></a>
    <br />
    <br />
    <a href="https://github.com/krsticlazar/multi-agent-project-starter/issues/new?labels=bug">Report Bug</a>
    &middot;
    <a href="https://github.com/krsticlazar/multi-agent-project-starter/issues/new?labels=enhancement">Request Feature</a>
  </p>
</div>

<details>
  <summary>Table of Contents</summary>
  <ol>
    <li>
      <a href="#about-the-project">About The Project</a>
      <ul>
        <li><a href="#built-with">Built With</a></li>
      </ul>
    </li>
    <li>
      <a href="#getting-started">Getting Started</a>
      <ul>
        <li><a href="#prerequisites">Prerequisites</a></li>
        <li><a href="#installation">Installation</a></li>
        <li><a href="#existing-projects">Existing projects</a></li>
        <li><a href="#two-layouts">Two layouts</a></li>
      </ul>
    </li>
    <li>
      <a href="#usage">Usage</a>
      <ul>
        <li><a href="#workflow">Workflow</a></li>
        <li><a href="#project-files">Project files</a></li>
        <li><a href="#guides">Guides</a></li>
      </ul>
    </li>
    <li><a href="#contributing">Contributing</a></li>
    <li><a href="#license">License</a></li>
    <li><a href="#acknowledgments">Acknowledgments</a></li>
  </ol>
</details>

## About The Project

<p align="center">
  <img src="assets/workflow-map.png" alt="Workflow map: the first session runs Bootstrap and hands off to the Director, the Director sends authorized tasks to the Orchestrator, and the Orchestrator delegates scoped subtasks to workers" width="100%" />
</p>

When several coding agents share a project, requirements, decisions, and handoffs can get buried in their chats. This starter keeps that knowledge in the project, and agents load only the rules and files needed for their own assignment.

Use OpenAI Codex, Claude Code, or both with your existing subscription access. A mixed setup can use Codex for daily development and Claude for architecture and complex consultations. Desktop mode works with one provider. CLI mode needs both.

Key points:

* **One owner per shared document.** Requirements, memory, plans, and tasks live in the project, not in chats.
* **Safe installation.** The installer keeps existing files and Git configuration and reports each collision.
* **Optional parallel work.** Small tasks take a direct path, and larger phases can delegate through specialist roles and Git worktrees.
* **No hidden services.** The starter stores no provider credentials and collects no telemetry.

### Built With

* Markdown rules, roles, and native agent definitions for Codex and Claude Code
* PowerShell and Bash installers

## Getting Started

### Prerequisites

* CLI mode requires signed-in Claude Code and Codex CLI on native Windows or [Linux](#linux-cli). Windows Terminal is preferred on Windows.
* Desktop mode on Windows requires one signed-in AI coding client, OpenAI Codex or Claude Code
* Git is optional for a local workspace without a repository. Repository layout and Git operations require Git. Worktrees also require a valid base commit.
* CLI mode requires Claude Code 2.1.354 or later. The `opus` and `sonnet` defaults need it to run Opus 5.6 and Sonnet 5.6, and it includes native peer discovery and messaging.
* Desktop mode: each selected provider must support the agreed handoff route. For automatic mixed-provider handoffs to Claude, install [session-peer](https://pypi.org/project/session-peer/) with `uv tool install session-peer`. Keep user settings unchanged. Relay messages manually unless the owner explicitly authorizes delivery for a specific receiving session.
* Moving a Claude CLI session to Desktop requires Claude Code 2.1.285 or later (2.1.334 or later on Windows ARM64) and Claude Desktop. See the [handoff procedure](template_windows_desktop/docs/COMMUNICATION.md#launch-claude-code-from-codex).

On Windows, install from PowerShell 7, Windows PowerShell 5.1 or Git Bash. On native Linux, use Bash with the explicit `linux` template. macOS and WSL are untested. See [Getting started](guides/GETTING_STARTED.md) for platform details and [verification results](guides/VERIFICATION.md) for what is checked and what is still pending.

### Installation

For [Linux CLI](#linux-cli), open Bash in your project folder or the outer folder of your workspace. On Windows, open a terminal in an empty or existing project directory to install the current `main`. To review the files first or install an exact version, use the [manual steps](guides/GETTING_STARTED.md#manual-installation) or the commit-pinned commands for [PowerShell](guides/GETTING_STARTED.md#one-command-on-windows) and [Git Bash](guides/GETTING_STARTED.md#one-command-in-git-bash).

#### CLI mode (recommended)

Four Claude Code sessions run the project: the Director you talk to, a Planner, an Orchestrator that runs Codex workers through `codex exec`, and a Reviewer. Relay handoffs between roles by default. You can opt into native messaging during setup. For Linux, see [Linux CLI](#linux-cli). On Windows, Windows Terminal is preferred, and PowerShell windows are the fallback. Sessions open in PowerShell 7 by default (checked with 7.7.1), or in Windows PowerShell 5.1 when it is not installed.

1. Run the command for your shell. It installs `template_windows_cli/`.

   **PowerShell**

   ```powershell
   & ([scriptblock]::Create((irm https://raw.githubusercontent.com/krsticlazar/multi-agent-project-starter/main/scripts/install.ps1)))
   ```

   **Git Bash**

   ```bash
   s=$(curl -fsSL https://raw.githubusercontent.com/krsticlazar/multi-agent-project-starter/main/scripts/install.sh) && bash -s <<< "$s"
   ```

2. Review any `Kept existing` lines in the output.
3. Start Claude Code from the destination.

   ```bash
   claude --name "Bootstrap: project setup" --dangerously-skip-permissions --settings .claude/no-advisor.json --model opus --effort medium "Read ASK_ME.md and follow its instructions to initialize and configure this project."
   ```

   Before launch, verify that `.claude/no-advisor.json` sets `crossSessionInbound` to `refuse`, especially after a collision. Bootstrap then declines [peer messages](https://code.claude.com/docs/en/cross-session-messaging).

   `--dangerously-skip-permissions` lets Bootstrap set up the project and open the four sessions without a prompt for each command. It [skips most safety checks](https://code.claude.com/docs/en/permission-modes#skip-all-checks-with-bypasspermissions-mode), so use it only in a folder whose contents you trust. The first use on a machine asks you to accept this. To approve commands yourself, replace the flag with `--permission-mode default`. Either way, Bootstrap asks whether the Director, the Orchestrator and the Codex workers should run in full auto. The Planner and Reviewer stay in plan mode.

Bootstrap asks about Git, models, permissions and project requirements, records your choices in `PROJECT.md` and checks one Codex worker. It then opens one window with Director, Orchestrator, Reviewer and Planner tabs, asks you to confirm four visible ready replies, and writes `START_AGENTS.cmd`. Close Bootstrap and direct project decisions to the Director. To reopen the same four sessions later, run `START_AGENTS.cmd`. The [workflow](template_windows_cli/docs/WORKFLOW.md) and the [roles](template_windows_cli/docs/roles/) have the details.

**Use it from your phone.** Bootstrap asks whether the Director should start with [Remote Control](https://code.claude.com/docs/en/remote-control), which is recommended. If you accept, open the Code tab in the Claude mobile app, or claude.ai/code, signed in to the same account, and pick `PROJECT-director`. Keep the computer on and the Director window open. It requires a claude.ai subscription, and on Team and Enterprise plans an Owner must enable it. While connected, the Director's transcript is stored on Anthropic servers. Run `/remote-control` in its window to disconnect.

Tip: a long context makes every turn cost more. After a phase ends, run `/compact` in the Director, with optional focus instructions, for example: `/compact Keep the current phase, open tasks with IDs and status, pending owner decisions and my latest instructions.` No separate "get ready" prompt is needed: the records on disk (`PLAN.md`, `.runtime/workers.md`, `.runtime/sessions.json`) and the reread-your-role rule in `CLAUDE.md` restore the state. Auto-compact covers the sessions you do not type into.

#### Linux CLI

Use Python 3.8+ and sign in to both Claude Code and Codex CLI. Open Bash in your project folder or the outer folder of your workspace. Run this command to install `template_linux/` from GitHub into the current directory.

```bash
s=$(curl -fsSL https://raw.githubusercontent.com/krsticlazar/multi-agent-project-starter/main/scripts/install.sh) && bash -s -- linux <<< "$s"
```

If you already have a local copy of the starter, you can instead run its installer from the same directory. Replace the example path with your local path.

```bash
bash "/path/to/multi-agent-project-starter/scripts/install.sh" linux
```

Review any kept files and verify that `.claude/no-advisor.json` sets `crossSessionInbound` to `refuse`. Start Bootstrap in that folder.

```bash
claude --name "Bootstrap: project setup" --permission-mode default --settings .claude/no-advisor.json --model opus --effort medium "Read ASK_ME.md and follow its instructions to initialize and configure this project."
```

Bootstrap prompts for command approvals by default. In a trusted isolated environment you can explicitly replace `--permission-mode default` with `--dangerously-skip-permissions` for Bootstrap alone. Choose Director and Orchestrator permissions separately. Planner and Reviewer use plan mode. Codex workers use `workspace-write` unless you separately approve `--yolo`.

Bootstrap asks which terminal you use and whether you run Herdr, then asks about layout. We recommend Ghostty GTK 1.4+ with one window per project and four named tabs, where Shift+Enter adds a line in both Claude Code and Codex. Bootstrap previews the effective permissions for one approval and writes `START_AGENTS.sh` before launch. Ghostty opens a dedicated window from any terminal on the graphical bus with `gdbus`. Claude Code updates each role tab with its session name and live status glyph. Review any trust and security prompts in the first tab. Ptyxis also supports tabs. Existing projects keep their recorded terminal. Inside Herdr, choose a project tab with four panes (default) or a tab per role. For manual placement in any terminal, use `python3 .claude/sessions.py --create --manual` once Bootstrap prepares the registry and run each printed command in a separate terminal. Confirm four visible `ready` replies. Run `./START_AGENTS.sh --verify` for local evidence and follow the Linux workflow for a fresh peer exchange. Reopen with `./START_AGENTS.sh` or print the resume commands with `./START_AGENTS.sh --manual`. See the [Linux workflow](template_linux/docs/WORKFLOW.md) and [recovery steps](template_linux/ASK_ME.md#recover-one-role).

#### Desktop mode

1. Run the command for your shell. It installs `template_windows_desktop/`.

   **PowerShell**

   ```powershell
   & ([scriptblock]::Create((irm https://raw.githubusercontent.com/krsticlazar/multi-agent-project-starter/main/scripts/install.ps1))) -Template desktop
   ```

   **Git Bash**

   ```bash
   s=$(curl -fsSL https://raw.githubusercontent.com/krsticlazar/multi-agent-project-starter/main/scripts/install.sh) && bash -s -- desktop <<< "$s"
   ```

2. Review any `Kept existing` lines in the output.
3. Open a new Codex or Claude Code session from the destination. Select a model appropriate for setup, such as GPT-6.2 Sol with medium reasoning or Sonnet with medium effort, if available to your account. Send this prompt.

   ```text
   Read ASK_ME.md and follow its instructions to initialize and configure this project.
   ```

Bootstrap records your language, project scope, provider, models, and optional tools. It prepares a Director handoff and either opens a Director through an available supported mechanism or gives you a prompt to open a new session yourself. Use the real session ID or link when the client exposes one.

### Monitoring with MAX (optional)

[MAX (Multi-Agent Explorer)](https://github.com/krsticlazar/multi-agent-explorer) is a separate open-source desktop app that shows every Claude Code and Codex session of your project in one window. For each session it shows the role, model, reasoning effort, session or thread ID with one-click copy, status (Running, Idle, Completed, Interrupted, Rate Limited and more), current task, duration and token usage. A Family Tree shows who started whom, next to a project overview.

Download the single portable executable for Windows, Linux or macOS from the [MAX releases](https://github.com/krsticlazar/multi-agent-explorer/releases). There is nothing to install: no Rust, Node or Python. Put the executable (`max.exe` on Windows) in the project folder and run it, or run `max <project-folder>`. It finds the project's sessions on its own.

MAX reads the starter's `.runtime/` records (`sessions.json`, `workers.md`, `tasks/`) together with the local Claude (`~/.claude`) and Codex (`~/.codex`) session data. It also works without the starter, but shows less. It is read-only and local: it never starts, stops, resumes or messages agents, never writes to the project, makes no network calls and ignores secrets. The starter works the same without it.

The Orchestrator labels every Codex run with its own session ID and the worker's name. MAX 0.1.6 and later uses the label to show workers by name under the Orchestrator. Older versions ignore it and list them as separate sessions.

### Existing projects

The installer copies files from `template_windows_cli/`, `template_linux/` or `template_windows_desktop/`, including hidden provider directories. It preserves existing files and Git configuration, reports collisions as `Kept existing`, and leaves installation sources outside the target. Review each collision before Bootstrap, as described in [Troubleshooting](guides/TROUBLESHOOTING.md#the-installer-kept-an-existing-path). Bootstrap protects the local runtime before writing state even when an existing `.gitignore` is preserved.

### Two layouts

Bootstrap asks where the AI records belong and records the answer in `AGENTS.md`. The trees below show Desktop mode. CLI mode has `AGENTS.md`, `CLAUDE.md`, `PROJECT.md`, `PLAN.md`, `docs/`, `.runtime/` and `.claude/`.

**Repository layout.** The starter and the application share one folder and one Git repository. Choose it when collaborators or cloud sessions should get the AI instructions and records by cloning.

```text
my-app/
├── .git/
├── AGENTS.md, CLAUDE.md, PROJECT.md, PLAN.md, MEMORY.md
├── docs/, tasks/, .runtime/, .codex/, .claude/, .agents/
└── src/, tests/, README.md
```

**Workspace layout.** The starter lives in an outer folder that is not a Git repository, and the application repository sits inside it. AI records never enter the application's Git history. Every session starts from the outer folder. Choose it for solo work with private AI records.

For local work without Git, use the workspace layout with an ordinary application subfolder. Direct tasks and sequential collaboration work in this layout. Skip Git publishing, branches and worktrees until Git and an application repository are available.

```text
my-app-workspace/
├── AGENTS.md, CLAUDE.md, PROJECT.md, PLAN.md, MEMORY.md
├── docs/, tasks/, .runtime/, .codex/, .claude/, .agents/
├── .worktrees/
└── my-app/
    ├── .git/
    └── src/, tests/, README.md
```

## Usage

The workflow and the project files below are Desktop mode. For CLI mode, see the [Windows workflow](template_windows_cli/docs/WORKFLOW.md), [Linux workflow](template_linux/docs/WORKFLOW.md) and [roles](template_windows_cli/docs/roles/).

### Workflow

1. **Director** clarifies requirements and brings decisions to you.
2. **Planner** proposes architecture, milestones and acceptance criteria.
3. **Orchestrator** coordinates approved implementation, reviews and verification.
4. **Supervisor** is available for scoped consultations.

The project documents carry progress across sessions. See the [workflow and role rules](template_windows_desktop/docs/WORKFLOW.md) and [manual and authorized automated handoffs](template_windows_desktop/docs/COMMUNICATION.md).

### Project files

| Path | Purpose |
| --- | --- |
| `ASK_ME.md`, `AGENTS.md`, `CLAUDE.md` | First-run setup and shared rules |
| `PROJECT.md`, `MEMORY.md`, `PLAN.md` | Requirements, current knowledge, and approved work |
| `docs/` | Architecture, decisions, workflow, code review, roles, models, and tools |
| `tasks/` | Task index, idea queue, and task records |
| `.codex/`, `.claude/`, `.agents/skills/` | Native configuration and skills |
| `.runtime/` | Private session notes, handoffs and project pause |
| `.ignore` | Keeps selected Git-ignored local documents discoverable through `@` in Codex and Claude Code ([details](template_windows_desktop/docs/FILEMAP.md)) |

Bootstrap records the project's [GitHub, visibility, publishing and layout choices](template_windows_desktop/docs/GIT_SETUP.md). Selected providers and third-party tools process data under their own terms.

### Guides

- [Getting started and upgrading](guides/GETTING_STARTED.md)
- [Choosing models and effort](template_windows_desktop/docs/MODELS.md)
- [Optional plugins, MCP servers, and skills](guides/PLUGINS.md)
- [Troubleshooting](guides/TROUBLESHOOTING.md)
- [Changelog](CHANGELOG.md)

## Contributing

Suggestions and fixes are welcome through issues and pull requests. See [Contributing and packaging](CONTRIBUTING.md) for how changes and versioned archives are handled.

## License

Distributed under the [MIT License](LICENSE).

## Acknowledgments

* The code review guide in `template_windows_desktop/docs/REVIEW.md` is adapted from [Google's engineering practices](https://google.github.io/eng-practices/review/) ([CC BY 3.0](https://creativecommons.org/licenses/by/3.0/)).

[license-shield]: https://img.shields.io/github/license/krsticlazar/multi-agent-project-starter.svg?style=for-the-badge
[license-url]: https://github.com/krsticlazar/multi-agent-project-starter/blob/main/LICENSE
