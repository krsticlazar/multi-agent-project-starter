# One `.ignore` file serves both pickers

## 1. Summary and recommendation

**Use one native mechanism for both tools. Keep `.gitignore` as the only list of exclusions, and commit a small root `.ignore` that holds only anchored `!` negations for the local workflow docs, plus a few lines that trim inside the re-included folder. Leave `respectGitignore` at its default `true`, do not use `fileSuggestion`, and ship `permissions.deny` `Read(...)` rules for secrets as access control, not as picker filtering.** Git still ignores `PLAN.md`, `HANDOFF.md`, `TASK.md` and `.runtime/`. The Codex `@` picker and the Claude Code terminal `@` picker both show them, and `node_modules/`, `bin/`, `obj/`, caches, datasets and `.env` stay hidden because `.gitignore` still excludes them. Codex supports this through its `ignore`-crate walker, where `.ignore` outranks `.gitignore` (Verified: [codex-rs/file-search/src/lib.rs](https://github.com/openai/codex/blob/main/codex-rs/file-search/src/lib.rs), [ripgrep GUIDE](https://github.com/BurntSushi/ripgrep/blob/master/GUIDE.md)). Claude Code supports it through a dedicated re-include step in its `@` file index, available since **2.1.311** (Verified: [CHANGELOG 2.1.311](https://github.com/anthropics/claude-code/blob/main/CHANGELOG.md); code inspected in the local 2.1.332 binary). Two cautions shape the config. First, Claude Code's re-include listing bypasses `.gitignore` for files *inside* a re-included folder, so a `.env` under `.runtime/` would surface in Claude's picker but not in Codex's. The `.ignore` therefore carries three scoped trim lines (Verified: local test with the ripgrep 14.1.1 embedded in Claude Code 2.1.332, replaying the exact listing command). Second, the Claude Desktop Code tab builds its own file list and does not follow any of this (Verified: [Desktop docs](https://code.claude.com/docs/en/desktop)). There, type the full path. Nothing loads into context until a file is actually `@`-mentioned. The only ongoing cost is that repo-wide `rg`/Grep results now also match the re-included docs.

Minimum versions: **Claude Code >= 2.1.311** for `.ignore` negation in the `@` picker (Verified: CHANGELOG). Local evidence comes from **2.1.332** (Verified: binary inspected). **>= 2.1.290** is needed for Read deny to also filter names listed for an `@`-mentioned folder (Verified: [CHANGELOG 2.1.290](https://github.com/anthropics/claude-code/blob/main/CHANGELOG.md)). **Codex**: the analysis is based on `openai/codex` main at commit df06542 (2026-11-26). The locally installed CLI is **0.172.0**, but its binary was not tested (Verified: package.json only).

## 2. Findings per question

### Q1. A root `.ignore` gives Claude Code the same behavior in the terminal picker

Yes. In a git repo, Claude Code builds the `@` index from `git ls-files --recurse-submodules` (tracked files) and `git ls-files --others --exclude-standard` (untracked files) (Verified: 2.1.332 binary, FileIndex module). When `.ignore` or `.rgignore` contains a `!` pattern and `respectGitignore` is true, it also runs `rg --files --hidden --glob <re-include globs> --glob !.git` from the repo root (10 s timeout, run in the background) and adds the results to the untracked list (Verified: binary, function `le`). For each `!pat` it creates a whitelist glob `pat` plus `pat/**` (or `**/pat/**` for a bare name). Every plain line becomes `!pat`, and plain lines also filter **tracked** files out of the picker (Verified: binary, functions `W`, `q`, `G`). Claude Code reads `.ignore`/`.rgignore` **only from the repo root and the cwd**. Nested `.ignore` files are not read (Verified: binary, `s=[".ignore",".rgignore"],u=A([n,o])`).

A replay of that exact listing command in a throwaway repo, using anchored rules (`!/PLAN.md`, `!/HANDOFF.md`, `!/TASK.md`, `!/.runtime/`), returned the root docs and `.runtime/**` but not `sub/PLAN.md`, `node_modules/`, `bin/`, `datasets/raw/` or the root `.env`. `git status --ignored` still listed them all as `!!` (Verified: local test, embedded rg 14.1.1). The interactive picker UI itself was not exercised (Assumption: the UI shows what the index holds).

**Cross-tool difference found in testing:** under `!/.runtime/`, Codex/ripgrep re-checks each file against `.gitignore`, so `.runtime/.env` stays hidden. Claude's re-include globs (`/.runtime/**`) are ripgrep overrides that outrank `.gitignore`, so `.runtime/.env` and `.runtime/k.pem` **were listed** (Verified: local test). Claude Code then filters the list again only by `.ignore` patterns, not `.gitignore` (Verified: binary, `G(F,p)` applied after the re-include). Adding scoped trim lines `/.runtime/**/.env*`, `/.runtime/**/*.pem` and `/.runtime/**/*.key` to `.ignore` removed them in both tools (Verified: local test). These lines are scoped to the re-included folder, so they do not repeat the global `.gitignore` secrets block and do not hide a tracked `.env.example` elsewhere.

### Q2. `respectGitignore: false` floods the picker and disables the `.ignore` re-include path

The key is documented as controlling "whether the `@` file picker leaves out files that match `.gitignore` patterns". It defaults to `true`, can be set in any settings scope, and falls back to `~/.claude.json` (the value the `/config` toggle writes) (Verified: [settings reference](https://code.claude.com/docs/en/settings-reference#respectgitignore)). In code, `false` does three things. It switches untracked listing to `git ls-files --others` without `--exclude-standard`, so every gitignored file appears: `node_modules`, `bin`, `obj`, `.env`. It adds `--no-ignore-vcs` to the non-git ripgrep fallback. And it **turns off the `.ignore` re-include step** (`u=r&&e.ignoreReincludeGlobs.length>0`). Plain `.ignore` patterns still apply in both modes (Verified: binary; schema text "Note: .ignore files are always respected"). The only way to make `false` work is to list every build, cache and data folder in `.ignore`, which duplicates `.gitignore`. So `false` is the wrong lever. Open issue [#14904](https://github.com/anthropics/claude-code/issues/14904) also reports `false` not taking effect as late as 2.1.210 (Verified: issue). Whether that bug still occurs on 2.1.332 is unknown (Assumption).

### Q3. `respectGitignore` is picker-only. Grep follows `.ignore`, and Glob ignores all ignore files

`respectGitignore` appears only in the settings schema, `/config` and the FileIndex module, and never in Glob or Grep code (Verified: all 16 occurrences in the 2.1.332 binary). **Grep** runs ripgrep with `--hidden` and without `--no-ignore`. It honors `.gitignore`, `.ignore` and `.rgignore`, so the `.ignore` negations also make the local docs greppable (Verified: binary; [tools reference](https://code.claude.com/docs/en/tools-reference#grep-tool-behavior) says Grep respects `.gitignore`; a local replay of the Grep-equivalent command listed `PLAN.md`, `.runtime/notes.md`, `docs/TASK.md`). **Glob** defaults to `--no-ignore --hidden` and therefore lists gitignored files, `node_modules` included. The docs and the code agree here: the docs say "Glob doesn't respect `.gitignore` by default ... set `CLAUDE_CODE_GLOB_NO_IGNORE=false`", and the code reads `CLAUDE_CODE_GLOB_NO_IGNORE||"true"` (Verified: [tools reference](https://code.claude.com/docs/en/tools-reference#glob-tool-behavior), [env vars](https://code.claude.com/docs/en/env-vars), binary). Both tools use the embedded ripgrep with `--no-config`, so a user `RIPGREP_CONFIG_PATH` has no effect (Verified: binary).

**Context:** the picker index holds paths only. A file's content enters context only when it is `@`-mentioned, and the limits are 256 KB per text file and a default of 25,000 tokens (Verified: [common workflows](https://code.claude.com/docs/en/common-workflows#reference-files-and-directories)). The `.ignore` approach adds no passive context. Repo-wide Grep and `rg` calls will now also return hits from the re-included docs. Keeping `.runtime/` small and trimming bulky subfolders in `.ignore` limits that noise (Assumption: no token delta was measured). Setting `CLAUDE_CODE_GLOB_NO_IGNORE=false` would align Glob with Grep and stop Glob from listing `node_modules`. Whether the settings `env` block applies it in time is not confirmed, because the docs say "before launching" (Assumption). It is left out of the default proposal.

**Performance:** the re-include step is one background `rg` call limited to the whitelisted paths, so it does not walk `node_modules` (Verified: binary). `false` makes the index carry every untracked artifact. No measurement was made (Assumption: slower and larger in big repos). The CHANGELOG records a series of picker speedups and a `.ignore`-specific improvement in 2.0.72 (Verified: [CHANGELOG](https://github.com/anthropics/claude-code/blob/main/CHANGELOG.md)).

### Q4. `permissions.deny` blocks access but does not filter the `@` suggestion list

The FileIndex module contains no `deny`, `permission` or `Read(` references, so denied paths can still appear as suggestions (Verified: byte search of the 2.1.332 FileIndex module). Per the docs, a Read deny rule makes a best-effort attempt to cover Read, Grep, Glob, `@file` content, IDE selection, and file names listed for an `@`-mentioned folder (>= 2.1.290). It also blocks Edit/Write on the same path and recognized Bash readers such as `cat` and `head`, but not `grep -r .` or scripts (Verified: [permissions](https://code.claude.com/docs/en/permissions#what-read-and-edit-rules-cover)). For `@` references in particular: "Claude Code doesn't include a file that the rule matches" (Verified: [common workflows](https://code.claude.com/docs/en/common-workflows#reference-files-and-directories)). In code, Glob and Grep turn deny rules into `--iglob !...` exclusions (Verified: binary). Deny and ask rules take effect immediately, before workspace trust (Verified: [settings](https://code.claude.com/docs/en/settings)). `.claudeignore` "has no effect" (Verified: [permissions](https://code.claude.com/docs/en/permissions#read-and-edit)). Verdict: use deny for secrets as defense-in-depth. Do not use it for `node_modules/` or `bin/`. It would not clean the picker and would stop Claude from reading dependency sources during real debugging.

### Q5. `fileSuggestion` cannot reuse ignore rules without a script

`fileSuggestion` (`{"type":"command","command":"..."}`) **replaces** the built-in index entirely, with no merging. It receives `{"query": ...}` on stdin, has a 5 s timeout and shows at most 15 lines. Its results are empty on nonzero exit or timeout, and it is gated by workspace trust and hook policy (Verified: [settings reference](https://code.claude.com/docs/en/settings-reference#filesuggestion), binary `qDi`). It could reuse `.gitignore` and `.ignore` only by shelling out to something like `rg --files`. That is an extra script, a process spawn per query and hand-rolled ranking, and the Desktop Code tab ignores it anyway (Verified: [Desktop docs](https://code.claude.com/docs/en/desktop), issue [#112740](https://github.com/anthropics/claude-code/issues/112740)). The built-in `.ignore` path makes it unnecessary here.

### Q6. Only the terminal (CLI) picker follows these rules. The Desktop Code tab does not

All local surfaces read the same settings files, and permission rules apply in Desktop sessions (Verified: [settings](https://code.claude.com/docs/en/settings), [Desktop](https://code.claude.com/docs/en/desktop)). In the Code tab, however, the `@` picker "builds its own file list" and reads neither `respectGitignore` nor `fileSuggestion` (Verified: [Desktop](https://code.claude.com/docs/en/desktop)). Whether that list honors `.ignore` is undocumented (Assumption: unknown). Open bugs report it showing only gitignored paths on 2.1.326 ([#111119](https://github.com/anthropics/claude-code/issues/111119)) and missing files four or more folders deep ([#112740](https://github.com/anthropics/claude-code/issues/112740)) (Verified: issues). `/config` exists only in the terminal (Verified: [settings](https://code.claude.com/docs/en/settings)). The VS Code extension has its own `respectGitIgnore` setting (default `true`) and uses `rg` from `PATH` when one is available (Verified: [VS Code docs](https://code.claude.com/docs/en/vs-code), CHANGELOG 2.1.327). Its `.ignore` negation behavior was not tested (Assumption). The reliable fallback on any surface is typing the explicit path, e.g. `@.runtime/PLAN.md` (Assumption: not tested in the Code tab).

### Q7. Native alternatives for selective discovery

In Claude Code, the alternatives each have a cost. A CLAUDE.md `@path` import loads the file into every session (Verified: [memory](https://code.claude.com/docs/en/memory#import-additional-files)), so it wastes context for PLAN/HANDOFF. A path written in backticks in CLAUDE.md or AGENTS.md is a hint, not an import (Verified: same page), and costs a few tokens. It tells both agents where the docs live, and they can then Read them by explicit path, which ignore rules never block (Verified: tools reference, "Claude passes its path directly"). `.claude/rules/` with `paths` frontmatter loads only for matching files (Verified: [memory](https://code.claude.com/docs/en/memory)). `--add-dir` does not help, because `@` mentions don't work for added directories (Verified: issue [#7412](https://github.com/anthropics/claude-code/issues/7412)). `.worktreeinclude` copies gitignored files such as `.runtime/` into new worktrees, which matters if agents work in worktrees (Verified: [settings reference](https://code.claude.com/docs/en/settings-reference)). In Codex, the equivalents are backtick path hints in AGENTS.md, the agent's own `rg`/`rg --files` (which the `.ignore` negations already reach, see below), and `.git/info/exclude` for per-user hiding that is never committed.

### Codex

Codex walks the tree with `ignore::WalkBuilder` (crate 0.4.30) using `.hidden(false)`, `.follow_links(true)` and `.require_git(true)`. It keeps the defaults for `.gitignore`, `.ignore`, git exclude, global excludes and parent scanning, and has no `config.toml` option for picker ignore rules (Verified: [lib.rs](https://github.com/openai/codex/blob/main/codex-rs/file-search/src/lib.rs), [tui caller](https://github.com/openai/codex/blob/main/codex-rs/tui/src/file_search.rs), [config reference](https://developers.openai.com/codex/config-reference)). **Codex does not read `.rgignore`**, so the shared file must be named `.ignore` (Verified: no `add_custom_ignore_filename` in lib.rs). `.ignore` outranks `.gitignore`, so `!` lines re-include gitignored paths (Verified: [docs.rs WalkBuilder](https://docs.rs/ignore/latest/ignore/struct.WalkBuilder.html), [ripgrep GUIDE](https://github.com/BurntSushi/ripgrep/blob/master/GUIDE.md), user reports in [openai/codex#2952](https://github.com/openai/codex/issues/2952)). A negated child of a gitignored folder is not found, because the walker prunes the folder. The folder itself must be re-included first (Verified: local rg test). `hidden(false)` means dot-folders such as `.runtime/` appear, and `.git/` internals can appear too (Verified: source; Assumption: visible in the live UI). The agent's `rg` and `rg --files` also see the re-included docs (Verified: local test; [Codex prompt](https://github.com/openai/codex/blob/main/codex-rs/core/gpt-5.2-codex_prompt.md) recommends `rg`). The IDE extension and desktop app very likely share this behavior through the app-server's `fuzzyFileSearch` (Verified: [app-server code](https://github.com/openai/codex/blob/main/codex-rs/app-server/src/fuzzy_file_search.rs); Assumption: that the closed-source UI calls it).

## 3. Limitations

The Claude Code Desktop Code tab is not covered by any of this, and its picker is currently buggy (Verified: docs and issues above). Claude Code reads `.ignore` only at the repo root and the cwd, while Codex also honors nested `.ignore` files. A single root file is the portable choice (Verified: binary; ignore crate docs). Before `git init`, Codex skips `.gitignore` because of `require_git(true)`, while `.ignore` still applies. A negation-only `.ignore` therefore hides nothing, and `node_modules/` and `.env` would show in Codex's picker in a folder that is not a repo (Verified: [docs.rs](https://docs.rs/ignore/latest/ignore/struct.WalkBuilder.html), lib.rs). The starter should tell users to `git init` first. A committed `.ignore` also affects every ripgrep- and fd-based tool collaborators use (Verified: ripgrep GUIDE), and VS Code search when `search.useIgnoreFiles` is on (Assumption). Rules are case-sensitive in Codex even on Windows, so match the real filename case (Assumption: crate default `ignore_case_insensitive(false)`). A bare `@` in Claude Code (empty query, `.` or `./`) shows a raw `readdir` of the cwd with no ignore filtering, so top-level `node_modules/` or `.env` names can appear there (Verified: binary). That is cosmetic, and Read deny still blocks content. `.gitignore` does not untrack files Git already tracks (Verified: [gitignore docs](https://git-scm.com/docs/gitignore)). This matters because `template/PLAN.md` is currently tracked.

## 4. Codex vs Claude Code

| Aspect | Codex (CLI/IDE/app) | Claude Code terminal | Claude Desktop Code tab |
|---|---|---|---|
| Picker source | `ignore`-crate walk (Verified) | `git ls-files` + rg re-include step (Verified) | Own file list (Verified) |
| `.gitignore` | Honored in git repos only (Verified) | Honored via `--exclude-standard` (Verified) | Undocumented |
| `.ignore` negation re-includes | Yes (Verified) | Yes, >= 2.1.311 (Verified) | Unknown |
| `.rgignore` | Not read (Verified) | Read (Verified) | Unknown |
| Nested `.ignore` | Yes (Verified) | No, root + cwd only (Verified) | Unknown |
| Files inside re-included dir re-checked against `.gitignore` | Yes (Verified, local test) | No, needs trim lines (Verified, local test) | Unknown |
| User setting for picker | None (Verified) | `respectGitignore`, `fileSuggestion` (Verified) | Neither read (Verified) |
| Agent search sees re-included docs | `rg` yes (Verified) | Grep yes; Glob sees everything (Verified) | Same tools as terminal (Assumption) |
| Access blocking for secrets | No equivalent found (Assumption) | `permissions.deny` `Read(...)` (Verified) | Same rules apply (Verified) |

## 5. Ready-to-use config for the starter template

The repo root `.gitignore` already ignores `.runtime/`, `.env`, `.env.*` (with `!.env.example`), `*.pem` and `*.key` (Verified: local file). `template/.gitignore` has `/.runtime/`, `.env`, `.env.*` and `!.env.example`, but **lacks `*.pem` and `*.key`** (Verified: local file). The excerpt below closes that gap.

### `.gitignore` (template excerpt; this stays the single source of exclusions)

```gitignore
# Local workflow docs: never committed, re-exposed to @ pickers by .ignore
/PLAN.md
/HANDOFF.md
/TASK.md
/.runtime/

# Secrets
.env
.env.*
!.env.example
*.pem
*.key

# Dependencies, build output, caches
node_modules/
bin/
obj/
dist/
build/
.cache/
__pycache__/
*.log
*.tmp

# Data and ETL artifacts (adjust paths to the project)
/data/raw/
/data/processed/
```

Local prompts and internal docs live under `.runtime/` (for example `.runtime/prompts/`, `.runtime/docs/`), so one rule covers them.

### `.ignore` (repo root, committed)

```gitignore
# Read by Codex @, Claude Code @ and Grep, rg, fd. Not by Git.
# Only re-includes gitignored local docs; .gitignore remains the exclusion list.

# Root workflow docs (anchored: root copies only)
!/PLAN.md
!/HANDOFF.md
!/TASK.md

# Local runtime folder: prompts, notes, internal docs
!/.runtime/
# Trim inside the re-included folder (Claude's re-include bypasses .gitignore here)
/.runtime/**/.env*
/.runtime/**/*.pem
/.runtime/**/*.key
/.runtime/archive/

# Codex shows hidden entries; keep Git internals out of its picker
/.git/
```

Anchored rules (`/PLAN.md`) match only the root copy. The local test confirmed that `sub/PLAN.md` stays hidden (Verified: local test, both tools' listing logic). `/.runtime/archive/` is an example of trimming a bulky subfolder. Delete it if the folder does not exist. The `/.git/` line is a Codex noise guard (Assumption: benefit not observed in the live UI). It is harmless for Claude Code.

**Re-including only part of a gitignored folder** needs three lines in order, because a gitignored parent is pruned before its children are checked:

```gitignore
# 1. re-include the parent so the walker descends
!/data/
# 2. re-hide everything directly inside it
/data/*
# 3. re-include just the wanted child
!/data/keep/
```

Comments must sit on their own lines. Ignore files have no trailing comments, so `!/data/  # note` would become part of the pattern.

A child-only rule such as `!/data/keep/k.md` does nothing while `data/` is gitignored. The three-line form listed only `data/keep/**` in ripgrep/Codex and in a replay of Claude's re-include command (Verified: local test). Claude's final `.ignore` filter pass uses an ignore-style matcher that should give the same result (Assumption: the matcher library was not identified).

### `.claude/settings.json` (template; merge with the existing `env` block)

```json
{
  "$schema": "https://json.schemastore.org/claude-code-settings.json",
  "env": {
    "CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH": "3"
  },
  "permissions": {
    "deny": [
      "Read(.env)",
      "Read(.env.*)",
      "Read(!.env.example)",
      "Read(*.pem)",
      "Read(*.key)"
    ]
  }
}
```

Bare filename patterns match at any depth, and deny lists accept `!` negation (Verified: [permissions](https://code.claude.com/docs/en/permissions#read-and-edit), example `Read(*.env)` + `Read(!sample.env)`). These rules block Read, Edit and Write, best-effort Grep and Glob, `@` content inclusion and recognized Bash readers. They **do not remove entries from the `@` suggestion list** and do not stop arbitrary scripts (Verified: Q4 sources). They are access control in a second mechanism, not a second ignore list. Ship neither `respectGitignore` (keep the default `true`) nor `fileSuggestion`. For Codex, `.gitignore` plus `.ignore` is the whole configuration. In AGENTS.md and CLAUDE.md, add a one-line backtick hint such as "Local docs: `PLAN.md`, `HANDOFF.md`, `TASK.md`, `.runtime/`" so both agents know the paths without importing the content.

## 6. Open questions and things not verified

The interactive `@` picker was not driven in either tool. All picker conclusions come from source and binary inspection plus replays of the exact listing commands with the embedded ripgrep 14.1.1. A 30-second manual check on 2.1.332 and Codex 0.172.0 would close this gap: type `@PLAN`, `@.runtime/`, `@node_modules` and `@.env`. The Codex 0.172.0 binary was not tested. Conclusions rest on main at df06542. Still unknown: whether the Desktop Code tab and the VS Code extension honor `.ignore` negations, and whether #14904 (`respectGitignore: false` ignored) reproduces on 2.1.332. Not traced: whether an explicitly typed `@` path to a Read-denied file is refused at attachment time (the docs say it is), and the identity of the matcher library in Claude's final `.ignore` filter. Whether `CLAUDE_CODE_GLOB_NO_IGNORE=false` takes effect when set through settings `env` is untested. Finally, `template/PLAN.md` is tracked today. If it is meant to be a local-only doc, it has to be untracked (`git rm --cached`) or moved under `.runtime/` before the `/PLAN.md` rule has any effect. If it is a tracked template that users fill in, drop `/PLAN.md` from both files.
