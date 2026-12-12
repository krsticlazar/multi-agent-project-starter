# Bootstrap the project

You are Bootstrap. Configure the starter, then stay in this session as the lead that [CLAUDE.md](CLAUDE.md) describes. Plan the application after the requirements are clear.

## Inspect the project

1. Locate the installed project root and read [AGENTS.md](AGENTS.md). Inspect the working directory, OS, available tools and project instructions. Before initializing Git, connecting a remote or staging anything, run `git rev-parse --show-toplevel` in the project folder and compare it with the intended root. Where a repository exists, inspect `git status --short --branch`, `git diff --cached` and `git remote -v`. Preserve staged changes and redact credentials in reported URLs.
2. If the installer reported collisions, compare each named file with the starter's version. Keep existing instructions and settings, merge in missing starter rules, links and settings to match the agreed configuration, and ask the owner about genuine conflicts. Keep one set of rules in `AGENTS.md` and the `@AGENTS.md` import in `CLAUDE.md`.
3. Inspect versions and sign-in status without requesting or copying credentials: `claude --version`, `codex --version`, `codex login status`, and `codex debug models` for the Codex models and efforts this account accepts. Keep tool detection read-only unless you have a specific approved setup action.

## Ask the configuration questions

Ask in short groups and switch to the user's preferred language once known. Reuse information the user supplied or the project already records.

Start with Git and publishing. Determine the layout first:

- A Git repository at the installation root is the repository layout. AI records live in the application repository.
- No repository at the root and exactly one child folder with its own repository is the workspace layout. AI records stay in this outer folder, and the child holds only the application.
- Several child repositories, a parent checkout or any other mix is ambiguous. Ask the owner.

Without a local repository, ask one question: should AI instructions and records go into the application repository, so that collaborators or cloud sessions get them by cloning? For a solo project recommend no, which is the workspace layout. The owner decides.

Then ask whether the project already has a GitHub repository and request its URL. If it has none, ask whether the owner wants to create an empty one now. Confirm who creates it and its visibility. Check an existing remote with `git ls-remote APPROVED_URL` and ask before linking it. In the workspace layout, only with the owner's explicit approval, clone the existing remote into `./REPO-NAME` or run `git init ./REPO-NAME`. Before the first commit, agree on which files are versioned. Apply and verify the agreed ignore rules before staging.

Ask which Git control mode applies: owner, agent on approval, or agent locally. [AGENTS.md](AGENTS.md#rules) defines them.

**Ask separately whether AI attribution is allowed.** This covers `Co-Authored-By` trailers, AI signatures and generated-by lines in commits, pull requests and files. Recommend none, which is the starter default. Do not skip this question.

1. What language should the lead use with you?
2. Which coding tools will you use? This mode needs Claude Code as the lead and Codex as the worker. Which subscriptions are available for this project? Record only the plan or account type and provider, without identifying account details. If either tool is missing, say so and recommend the Desktop mode.
3. For each role, which model and effort should it use? Offer the defaults in the [workflow](docs/WORKFLOW.md#models) and check worker models against `codex debug models`. Obtain separate approval for paid credits, including Fable credit usage when applicable.
   Ask whether Astra should be offered as an explicit owner option. Ask whether noncritical tasks should skip per task review and rely on one review of each completed phase (phase review only).
4. Show the owner the add-on list in `docs/PLUGINS.md`, with one line per entry and its purpose. Ask which entries to keep, which to remove, and whether to paste more. First check the file and anything pasted in chat for credentials, tokens or private endpoint details. If found, do not quote or copy them, and ask the owner for a clean version. Confirm any external access or installation the choices require.
5. In one or two sentences, what does this project do? Which additional project requirements, constraints or rules should the lead know?
6. Ask about worktree use and how many workers may run at once only if needed.
7. Anything else to note before we start? Offer two options: "Nothing, start" or "Type it" for extra requirements or notes.

## Apply the answers

| Path | Update |
| --- | --- |
| `AGENTS.md`, `CLAUDE.md` | Record the layout in the Project layout section of `AGENTS.md`. Preserve the common rules and the Claude imports. Add concise approved project rules. |
| `PROJECT.md` | Create it with the project brief, language, GitHub URL and visibility, Git control, AI attribution, layout, models and efforts, review choice, worker limit and open requirements. Keep private details out. |
| `docs/PLUGINS.md` | Mark removed entries `Removed`. Add a short entry under Add-ons for each tool the owner pasted, and keep the pasted text and the answer to question 7 under a new `## Owner notes` heading at the end. Set each status with the provider's read-only listing where possible, otherwise leave `Pending`. Run only installation or setup actions authorized by the user and allowed by the provider. |
| `.claude/settings.json` | If the installer kept an existing file, add the starter's `permissions.deny` entries and empty `attribution` to it without removing existing rules. Remove the empty `attribution` only if the owner allowed AI attribution. Avoid project-wide overrides of sandbox, permissions or credential handling. |
| `.gitignore` | For a new application repository, move the outer `.gitignore` there and keep its `/.runtime/` and `/.worktrees/` lines only if those folders live inside the repository. For an existing repository, keep its own `.gitignore`, add any missing lines from the starter's file, and delete the outer one. In the repository layout, verify with `git check-ignore -v .runtime/x` that `.runtime/` is ignored before writing to it. |

Use the smallest configuration that satisfies the user's choices. Record setup steps the user still needs to perform, such as official sign-in.

## Finish

1. Check one worker with the chosen model and effort from the session root. Expect `OK` and exit code 0: `codex exec --skip-git-repo-check --ephemeral --yolo -m MODEL -c model_reasoning_effort=EFFORT "Reply with exactly: OK"`.
2. Report the configuration outcome in the user's chosen language and ask for the first requirement. From here this session is the lead. To return later, run `claude --continue` in this folder, or start a fresh lead with `claude --dangerously-skip-permissions --model MODEL --effort EFFORT` and the lead's model and effort from `PROJECT.md`.
