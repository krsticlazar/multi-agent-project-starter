# Getting started

## Choose your environment

Both modes support native Windows. [Linux CLI](../README.md#linux-cli) uses Bash and Python 3.8+ with Ghostty (recommended) or Ptyxis tabs, Herdr panes or tabs, or manual terminal commands. CLI mode requires both Claude Code and Codex CLI signed in. Desktop mode requires at least one signed-in client. For Codex CLI, use `codex --version` and `codex login status`. To sign in with a ChatGPT subscription, run `codex login`. For Claude Code, use `claude --version` and `claude auth status`. To sign in with a Claude subscription, use `claude auth login` or `/login` inside Claude Code. Account availability and organization policy determine which models and features are offered. [Codex authentication](https://learn.chatgpt.com/docs/auth) · [Claude Code CLI](https://code.claude.com/docs/en/cli-reference) · [Claude Code terms](https://code.claude.com/docs/en/legal-and-compliance)

Keep the project and its sessions in the same operating system and account. Git is optional for a local workspace without a repository. Repository layout, repository inspection, cloning and publishing require Git. Worktrees require an application repository with a valid base commit. Without Git, initialize an ordinary application subfolder and use direct tasks and sequential handoffs.

CLI mode also requires Claude Code 2.1.354 or later for Opus 5.6, Sonnet 5.6 and native peer messaging. In Desktop mode, check only the selected providers and handoff routes. Moving a Claude CLI session to Desktop requires Claude Code 2.1.285 or later (2.1.334 or later on Windows ARM64) and Claude Desktop. See [session communication](../template_windows_desktop/docs/COMMUNICATION.md) for transport requirements. Complete required tool and sign-in checks before Bootstrap changes project files.

## Download and install

### Manual installation

1. On GitHub, open the commit you want to install and copy its full 40-character lowercase commit hash. Download and extract the archive at `https://github.com/krsticlazar/multi-agent-project-starter/archive/<full-commit-hash>.zip`, replacing the placeholder with that hash. Review the installer and template files before running the installer. [GitHub download instructions](https://docs.github.com/en/repositories/working-with-files/using-files/downloading-source-code-archives)
2. Open a shell in the extracted directory that contains `scripts/`, `template_windows_cli/`, `template_linux/` and `template_windows_desktop/`. Local scripts require an explicit destination and stay offline. If the selected template is missing, extract the complete reviewed archive again.
3. Run `./scripts/install.ps1 -Destination 'C:\Projects\my-app'` in PowerShell or `bash scripts/install.sh cli "$HOME/projects/my-app"` in Git Bash. On Linux, use `bash scripts/install.sh linux "$HOME/projects/my-app"`. Add `-Template desktop` or use `desktop` in place of `cli` for Desktop mode. Use your actual project path. The final directory can be created if its parent exists.
4. For an existing project, review lines beginning `Kept existing` as described in [Troubleshooting](TROUBLESHOOTING.md#the-installer-kept-an-existing-path) before starting an agent.

The installer copies the template's files and hidden directories. It skips local runtime state and does not initialize Git. macOS and WSL remain untested. For the scope of testing, see [Verification](VERIFICATION.md).

Both installers acquire the same `.starter-install-lock` directory in the destination before copying files. Each file is staged there and published only after the copy succeeds. If an installation fails or is interrupted, retry it with the same template and destination. Existing files and completed copies are preserved, and missing files are installed. The Bash installer requires a destination filesystem that supports hard links.

If the installer reports that it cannot acquire the lock, wait for the other installation to finish. Confirm that all installers have stopped and the lock belongs to the interrupted run. Remove only its `pending` file if present, then remove the empty lock directory and retry. Leave links, unexpected contents and uncertain ownership for the project owner to resolve. An interrupted PowerShell run can also leave an empty `.starter-install-lock.<GUID>` candidate directory, which can be removed after the same checks. Review any files from installations made with older installer versions, which may have left incomplete copies.

The [README](../README.md#installation) has one-line commands that install the current `main`. The optional web installation recipes below pin a version instead. They use the same reviewed commit hash for the installer and the template archive. For commits before the Windows template folder rename, use the installer from that commit. The archive root check validates the expected directory layout only. Review the contents at the chosen commit before executing the installer.

### One command on Windows

Open PowerShell 7 (preferred) or Windows PowerShell 5.1 (fallback) in your project directory, for example with `cd C:\Projects\my-app`. Replace the placeholder with the full lowercase commit hash and set the mode to `cli` or `desktop`. To install elsewhere, pass `-Destination` to the script block with an existing directory or a new one whose parent exists.

```powershell
& {
    $ref = '<full lowercase commit hash>'
    $mode = 'cli'
    if ($ref -cnotmatch '\A[0-9a-f]{40}\z') { throw 'Use a full lowercase commit hash.' }
    $installer = Invoke-WebRequest -UseBasicParsing -ErrorAction Stop -Uri "https://raw.githubusercontent.com/krsticlazar/multi-agent-project-starter/$ref/scripts/install.ps1"
    & ([scriptblock]::Create($installer.Content)) -Template $mode -Ref $ref
}
```

After the script download succeeds, [`scripts/install.ps1`](../scripts/install.ps1) downloads and extracts the pinned archive in a temporary directory, copies the selected template as in the manual steps, and removes the temporary directory. It needs no Git or ZIP tool. It runs as a script block, so the execution policy for script files does not apply.

### One command in Git Bash

Open Git Bash in your project directory, for example with `cd /c/Projects/my-app`. Replace the placeholder with the full lowercase commit hash and set the mode to `cli` or `desktop`. On native Linux use Bash and set `mode=linux`. To install elsewhere, replace `.` with a quoted project directory.

```bash
(
    set -e
    ref='<full lowercase commit hash>'
    mode=cli
    [[ $ref =~ ^[0-9a-f]{40}$ ]] || { echo 'Use a full lowercase commit hash.' >&2; exit 2; }
    installer=$(mktemp)
    trap 'rm -f -- "$installer"' EXIT
    curl -fsSL -o "$installer" "https://raw.githubusercontent.com/krsticlazar/multi-agent-project-starter/$ref/scripts/install.sh" || exit $?
    bash -s -- "$mode" . "$ref" < "$installer"
)
```

The wrapper waits for a successful script download before invoking Bash. [`scripts/install.sh`](../scripts/install.sh) then works like the PowerShell script with the `.tar.gz` archive. It needs Bash, curl and tar.

Review any `Kept existing` lines and continue to [Bootstrap](#start-bootstrap).

## Start Bootstrap

For Linux, follow [Linux CLI](../README.md#linux-cli). For Windows CLI mode, follow the [Claude Code launch instructions](../README.md#cli-mode-recommended) from the destination. Once the four sessions answer, talk to the Director and follow the [CLI workflow](../template_windows_cli/docs/WORKFLOW.md).

For Desktop mode, follow the [launch instructions and Bootstrap prompt](../README.md#desktop-mode) from the destination. See the [model guide](../template_windows_desktop/docs/MODELS.md) for model and effort choices.

Install the starter into the folder you will start sessions from. For the workspace layout this is the outer folder, and Bootstrap clones or creates the application repository inside it, or uses an ordinary application subfolder for local work without Git. See [two layouts](../README.md#two-layouts).

Answer the configuration interview and review provider configuration changes before trusting project-local settings. Desktop mode supports one provider or mixed providers. See the [communication workflow](../template_windows_desktop/docs/COMMUNICATION.md) for handoffs.

## Run one small project task

In Desktop mode, tell Director what you want and how you will know it works. Follow the [workflow](../template_windows_desktop/docs/WORKFLOW.md) for planning, approval and review, and the [communication procedures](../template_windows_desktop/docs/COMMUNICATION.md#provider-routing) for manual and authorized automated handoffs.

## Upgrade a customized installation

Download the new version into a separate directory. Install into a scratch project, compare it with your working installation, and apply the changes you want. Running the installer again can add missing files, and preserves any existing files it encounters. Keep your current plan, task records, memory, and local runtime. [Changelog](../CHANGELOG.md)
