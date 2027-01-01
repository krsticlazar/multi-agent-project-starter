#!/usr/bin/env bash
# Checks all templates offline. Windows checks require Git Bash and both PowerShell versions.
# Usage: bash scripts/test-installers.sh
set -eu -o pipefail
unset CDPATH
shopt -s dotglob nullglob inherit_errexit

repo=$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
scratch_root=$(mktemp -d "${TMPDIR:-/tmp}/starter test.XXXXXX") || exit 1
trap 'rm -rf -- "$scratch_root"' EXIT
failures=0
checks=0

check() { # check <description> <command...>
    checks=$((checks + 1))
    if "${@:2}"; then
        printf 'ok   %s\n' "$1"
    else
        printf 'FAIL %s\n' "$1"
        failures=$((failures + 1))
    fi
}
fails() { ! "$@" > /dev/null 2>&1; }
missing() { [[ ! -e $1 && ! -L $1 ]]; }
empty() { local contents; [[ -d $1 ]] && contents=$(ls -A -- "$1") && [[ -z $contents ]]; }
contains() { [[ $1 == *"$2"* ]]; }
bytes() { cmp -s -- "$1" <(printf "$2"); }
payload_matches() {
    local source=$1 target=$2 inventory=$3 relative expected actual
    expected=$(printf '%s\n' "$inventory" | LC_ALL=C sort) || return 1
    actual=$(cd -- "$target" && find . -type f | sed 's#^\./##' | LC_ALL=C sort) || return 1
    diff -u <(printf '%s\n' "$expected") <(printf '%s\n' "$actual") || return 1
    while IFS= read -r relative; do
        cmp -s -- "$source/$relative" "$target/$relative" || return 1
    done <<< "$inventory"
}
check 'standalone template sections match their shared sources' "$BASH" "$repo/scripts/sync-shared.sh" --check
canonical=$(tr -d '\r' < "$repo/scripts/payload.txt")
if [[ -d $repo/.git || -f $repo/.git ]]; then
    tracked=$(git -C "$repo" ls-files template_windows_cli template_windows_desktop template_linux | LC_ALL=C sort)
    check 'payload inventory matches tracked template paths' diff -u <(printf '%s\n' "$canonical" | LC_ALL=C sort) <(printf '%s\n' "$tracked")
fi
# Windows programs need Windows paths; elsewhere paths pass through.
native() {
    if ! command -v cygpath > /dev/null; then
        printf '%s' "$1"
    elif [[ -e $1 || -L $1 ]]; then
        cygpath -w -- "$1"
    else
        # cygpath resolves junctions when the leaf is missing; preserve the fixture's path.
        printf '%s\\%s' "$(cygpath -w -- "$(dirname -- "$1")")" "$(basename -- "$1")"
    fi
}

link_directory() { # link_directory <target> <link>
    if command -v cygpath > /dev/null; then
        TARGET=$(native "$1") LINK=$(native "$2") powershell -NoProfile -NonInteractive -Command \
            '$ErrorActionPreference = "Stop"; New-Item -ItemType Junction -Path $env:LINK -Target $env:TARGET | Out-Null'
    else
        ln -s -- "$1" "$2"
    fi
}

shells=(bash)
case $(uname -s) in
    MINGW*|MSYS*)
        command -v cygpath > /dev/null || { echo 'FAIL: Git Bash is required on Windows' >&2; exit 1; }
        powershell -NoProfile -NonInteractive -Command 'if ($PSVersionTable.PSVersion.Major -ne 5 -or $PSVersionTable.PSVersion.Minor -ne 1) { exit 1 }' ||
            { echo 'FAIL: Windows PowerShell 5.1 is required' >&2; exit 1; }
        pwsh -NoProfile -NonInteractive -Command 'if ($PSVersionTable.PSVersion.Major -ne 7) { exit 1 }' ||
            { echo 'FAIL: PowerShell 7 is required for the Windows tests' >&2; exit 1; }
        shells+=(pwsh powershell)
        ;;
    *)
        printf 'SKIP Windows PowerShell 5.1 (requires Windows)\n'
        ;;
esac

# Installs the template in $chosen, or in $mode when $chosen is unset. An empty $chosen passes no template.
installer() { # installer <shell> <scripts-directory> [destination]
    local shell=$1 directory=$2 arguments=() argument pick=${chosen-$mode}
    shift 2
    if [[ $shell == bash ]]; then
        "$BASH" "$directory/install.sh" ${pick:+"$pick"} "$@"
    else
        for argument in "$@"; do
            arguments+=("$(native "$argument")")
        done
        "$shell" -NoProfile -NonInteractive -File "$(native "$directory/install.ps1")" ${arguments[@]+"${arguments[@]}"} ${pick:+-Template "$pick"}
    fi
}

# Writes a template fixture and returns a Git tree for git archive.
fixture_tree() { # fixture_tree <repository> <relative=contents>...
    local repository=$1 pair
    shift
    git init --quiet -- "$repository"
    git -C "$repository" config core.autocrlf false
    for pair in "$@"; do
        mkdir -p -- "$(dirname -- "$repository/${pair%%=*}")"
        printf '%s\n' "${pair#*=}" > "$repository/${pair%%=*}"
    done
    # Exercise the shipped ignore rules independently of the user's global excludes.
    git -C "$repository" -c core.excludesFile= add .
    git -C "$repository" write-tree
}

# Each template choice copies its own template folder.
name=install
all_shells=("${shells[@]}")
variants=(cli:template_windows_cli desktop:template_windows_desktop)
if [[ $OSTYPE == linux* ]]; then
    variants+=(linux:template_linux)
fi
for variant in "${variants[@]}"; do
    mode=${variant%%:*}
    folder=${variant#*:}
    scratch=$scratch_root/$mode
    mkdir -- "$scratch"

    helpers=()
    if [[ $mode == linux ]]; then
        shells=(bash)
        helpers=(.claude/{sessions,role,ready}.py)
        printf '## %s.sh with %s\n' "$name" "$folder"
    else
        printf '## %s.sh and %s.ps1 with %s\n' "$name" "$name" "$folder"
    fi
    printf '# Source archive and safe installation\n'
    source="$scratch/source bundle"
    template=$source/$folder
    mkdir -p -- "$template"
    cp -R -- "$repo/scripts" "$source/scripts"
    cp -- "$repo/.gitignore" "$source/.gitignore"
    cp -- "$repo/$folder/.gitignore" "$template/.gitignore"
    fixture_payload=$(printf '%s\n' .gitignore ASK_ME.md AGENTS.md .claude/agents/director.md .codex/agents/director.toml .agents/skills/checkpoint/SKILL.md .env.example "${helpers[@]}")
    printf '%s\n' "$fixture_payload" | sed "s#^#$folder/#" > "$source/scripts/payload.txt"
    # Approved spelling deliberately differs from the only source entry.
    printf '%s/.claude/settings.json\n' "$folder" >> "$source/scripts/payload.txt"
    helper_files=()
    for helper in "${helpers[@]}"; do
        helper_files+=("$folder/$helper=Python helper fixture")
    done
    tree=$(fixture_tree "$source" \
        "${helper_files[@]}" \
        "$folder/ASK_ME.md=Bootstrap instructions" \
        "$folder/AGENTS.md=Shared instructions" \
        "$folder/.claude/agents/director.md=Claude agent" \
        "$folder/.codex/agents/director.toml=Codex agent" \
        "$folder/.agents/skills/checkpoint/SKILL.md=Shared skill" \
        "$folder/.runtime/STATE.md=local fixture" \
        "$folder/.claude/settings.local.json=local fixture" \
        "$folder/.env.local=local fixture" \
        "$folder/.env.example=synthetic approved example" \
        "$folder/.env.sample=unapproved example" \
        "$folder/config.example=unapproved example" \
        "$folder/debug.log=local fixture" \
        "$folder/notes.local=local fixture" \
        "$folder/.claude/SETTINGS.JSON=case variant")
    git -C "$source" archive --format=tar --prefix=bundle/ "$tree" > "$scratch/snapshot.tar"
    entries=$(tar -tf "$scratch/snapshot.tar")
    check 'archive keeps hidden template directories' contains "$entries" "bundle/$folder/.agents/skills/checkpoint/SKILL.md"
    check 'archive leaves out Git metadata and runtime state' fails grep -E '/\.git/|/\.runtime/' <<< "$entries"
    check 'archive leaves out local secrets and settings' fails grep -E "$folder/\.env\.local|settings\.local\.json" <<< "$entries"
    tar -xf "$scratch/snapshot.tar" -C "$scratch"

    # Inject a failure after writing part of the staged file.
    failed_source="$scratch/failed copy source"
    mkdir -- "$failed_source"
    cp -R -- "$source/scripts" "$template" "$failed_source/"
    sed -i 's/\[System.IO.File\]::Copy($entry.FullName, $pending, $false)/[System.IO.File]::WriteAllText($pending, "partial"); throw "Synthetic copy interruption"/' "$failed_source/scripts/install.ps1"
    interrupted_install() (
        if [[ $shell == bash ]]; then
            cat() { printf 'partial'; return 1; }
            export -f cat
        fi
        installer "$shell" "$failed_source/scripts" "$1"
    )

    index=0
    for shell in "${shells[@]}"; do
        index=$((index + 1))
        fresh="$scratch/fresh project $index"
        installer "$shell" "$scratch/bundle/scripts" "$fresh" > /dev/null
        check "$shell: fresh install has no Git directory" missing "$fresh/.git"
        check "$shell: fresh install copies the template .gitignore" cmp -s -- "$fresh/.gitignore" "$repo/$folder/.gitignore"
        check "$shell: fresh install copies hidden provider directories" test -f "$fresh/.codex/agents/director.toml" -a -f "$fresh/.claude/agents/director.md" -a -f "$fresh/.agents/skills/checkpoint/SKILL.md"
        check "$shell: archive payload paths and bytes match" payload_matches "$scratch/bundle/$folder" "$fresh" "$fixture_payload"

        # Use the unarchived fixture and a real .claude directory to exercise the file exclusion.
        local_fresh="$scratch/fresh local project $index"
        installer "$shell" "$source/scripts" "$local_fresh" > /dev/null
        check "$shell: local payload paths and bytes match despite extra files" payload_matches "$template" "$local_fresh" "$fixture_payload"
        interrupted="$scratch/interrupted project $index"
        check "$shell: interrupted staged copy fails" fails interrupted_install "$interrupted"
        check "$shell: interrupted copy publishes no partial file" test -z "$(find "$interrupted" -type f -print)"
        check "$shell: interrupted copy releases its lock" missing "$interrupted/.starter-install-lock"
        check "$shell: interrupted copy can be retried" installer "$shell" "$source/scripts" "$interrupted"
        check "$shell: retry restores all payload bytes" payload_matches "$template" "$interrupted" "$fixture_payload"

        busy="$scratch/busy project $index"
        mkdir -p -- "$busy/.starter-install-lock"
        printf 'partial' > "$busy/.starter-install-lock/pending"
        check "$shell: busy destination fails" fails installer "$shell" "$source/scripts" "$busy"
        check "$shell: busy installer keeps the other lock and staged file" bytes "$busy/.starter-install-lock/pending" 'partial'
        check "$shell: busy installer publishes no other files" test "$(find "$busy" -type f -print)" = "$busy/.starter-install-lock/pending"
        output=$(installer "$shell" "$source/scripts" "$fresh")
        check "$shell: visits the existing Claude directory" contains "$output" 'Kept existing .claude/agents/director.md'
        check "$shell: skips local Claude settings" missing "$fresh/.claude/settings.local.json"

        existing="$scratch/existing project $index"
        link_target="$scratch/other directory $index"
        mkdir -- "$link_target"
        git init --quiet -- "$existing"
        git -C "$existing" remote add origin https://example.invalid/project.git
        cp -- "$existing/.git/config" "$scratch/config $index"
        printf 'User instructions\r\n' > "$existing/AGENTS.md"
        printf 'private-project-file\r\n' > "$existing/.gitignore"
        printf 'Blocked directory' > "$existing/.codex"
        link_directory "$link_target" "$existing/.claude"

        output=$(installer "$shell" "$source/scripts" "$existing")
        check "$shell: reports kept AGENTS.md" contains "$output" 'Kept existing AGENTS.md'
        check "$shell: reports kept .gitignore" contains "$output" 'Kept existing .gitignore'
        check "$shell: keeps existing AGENTS.md bytes" bytes "$existing/AGENTS.md" 'User instructions\r\n'
        check "$shell: keeps existing .gitignore bytes" bytes "$existing/.gitignore" 'private-project-file\r\n'
        check "$shell: keeps a file where a template directory goes" bytes "$existing/.codex" 'Blocked directory'
        check "$shell: preserves Git config" cmp -s -- "$existing/.git/config" "$scratch/config $index"
        check "$shell: writes nothing through a linked directory" empty "$link_target"
        check "$shell: skips runtime state" missing "$existing/.runtime"
        check "$shell: skips local secrets" missing "$existing/.env.local"
        check "$shell: installs missing files" test -f "$existing/ASK_ME.md"
        output=$(installer "$shell" "$source/scripts" "$existing")
        check "$shell: rerun keeps installed files" contains "$output" 'Kept existing ASK_ME.md'
        check "$shell: rejects a destination inside the template" fails installer "$shell" "$source/scripts" "$template/bad destination"
        check "$shell: creates nothing inside the template" missing "$template/bad destination"
    done

    if [[ $mode == linux ]]; then
        failed_mode="$scratch/failed mode"
        interrupted_chmod() (
            chmod() { return 1; }
            export -f chmod
            installer bash "$source/scripts" "$failed_mode"
        )
        check 'linux: chmod failure aborts installation' fails interrupted_chmod
        check 'linux: chmod failure publishes no session script' missing "$failed_mode/.claude/sessions.py"
        check 'linux: chmod failure releases the installation lock' missing "$failed_mode/.starter-install-lock"

        session=$local_fresh/.claude/sessions.py
        check 'linux: source fixture lacks executable bits' fails test -x "$template/.claude/sessions.py"
        check 'linux: local session script has mode 755' test "$(stat -c %a -- "$session")" = 755
        check 'linux: role helper stays non-executable' fails test -x "$local_fresh/.claude/role.py"
        check 'linux: ready helper stays non-executable' fails test -x "$local_fresh/.claude/ready.py"
        check 'linux: verification helper stays non-executable' fails test -x "$local_fresh/.claude/verify.py"
        check 'linux: trust helper stays non-executable' fails test -x "$local_fresh/.claude/trust.py"
        printf 'User script\n' > "$session"
        chmod 600 -- "$session"
        installer bash "$source/scripts" "$local_fresh" > /dev/null
        check 'linux: rerun preserves session script contents' bytes "$session" 'User script\n'
        check 'linux: rerun preserves session script mode' test "$(stat -c %a -- "$session")" = 600
    fi

    printf '# Relative destination with caller CDPATH\n'
    mkdir -p -- "$scratch/work/relative" "$scratch/work/contested" "$scratch/competing/contested"
    relative_install() (
        cd -- "$scratch/work" || exit 1
        CDPATH=$1 installer bash "$source/scripts" "$2"
    )
    check 'bash: accepts a relative destination with CDPATH=.' relative_install . relative
    check 'bash: installs in the intended existing relative directory' payload_matches "$template" "$scratch/work/relative" "$fixture_payload"
    check 'bash: accepts an existing relative destination with a competing CDPATH' relative_install "$scratch/competing" contested
    check 'bash: installs in the intended existing directory despite competing CDPATH' payload_matches "$template" "$scratch/work/contested" "$fixture_payload"
    check 'bash: accepts a relative destination with a competing CDPATH' relative_install "$scratch/competing" contested/new
    check 'bash: installs in the intended new relative directory' payload_matches "$template" "$scratch/work/contested/new" "$fixture_payload"
    check 'bash: writes nothing in the competing directory' empty "$scratch/competing/contested"

    # A missing sibling must fail offline. Trap either downloader before running the file.
    incomplete="$scratch/incomplete"
    mkdir -p -- "$incomplete/scripts" "$incomplete/work" || exit 1
    cp -- "$repo/scripts/install.sh" "$repo/scripts/install.ps1" "$incomplete/scripts/" || exit 1
    if [[ $mode == cli ]]; then
        mkdir -- "$incomplete/template_windows_desktop" || exit 1
    else
        mkdir -- "$incomplete/template_windows_cli" || exit 1
    fi
    incomplete_install() (
        cd -- "$incomplete/work" || exit 1
        if [[ $shell == bash ]]; then
            curl() { touch called; return 1; }
            export -f curl
            "$BASH" ../scripts/install.sh "$mode" "$@"
        else
            MODE=$mode DEST=${1-} "$shell" -NoProfile -NonInteractive -Command '
                function Invoke-WebRequest { Set-Content called yes; throw "Network attempted" }
                $named = @{ Template = $env:MODE }
                if ($env:DEST) { $named.Destination = $env:DEST }
                & ../scripts/install.ps1 @named'
        fi
    )
    for shell in "${shells[@]}"; do
        check "$shell: incomplete local source fails" fails incomplete_install destination
        check "$shell: no download or destination for missing template" empty "$incomplete/work"
        check "$shell: incomplete local source without destination fails" fails incomplete_install
        check "$shell: no download or writes without destination" empty "$incomplete/work"
    done

    printf '# Linked template overlap\n'
    linked=$scratch/linked
    mkdir -p -- "$linked/source/$folder"
    cp -R -- "$repo/scripts" "$linked/source/scripts"
    link_directory "$linked/source/$folder" "$linked/template alias"
    mkdir -- "$linked/linked source"
    cp -R -- "$repo/scripts" "$linked/linked source/scripts"
    link_directory "$linked/source/$folder" "$linked/linked source/$folder"
    mkdir -p -- "$linked/real target/existing"
    link_directory "$linked/real target" "$linked/target alias"
    link_directory "$source" "$linked/source alias"
    for shell in "${shells[@]}"; do
        check "$shell: rejects a destination under a template alias" fails installer "$shell" "$linked/source/scripts" "$linked/template alias/new child"
        check "$shell: creates nothing under the alias" missing "$linked/template alias/new child"
        check "$shell: rejects a linked template" fails installer "$shell" "$linked/linked source/scripts" "$linked/new target"
        check "$shell: creates no target from a linked template" missing "$linked/new target"
        check "$shell: rejects a linked source ancestor" fails installer "$shell" "$linked/source alias/scripts" "$linked/new target"
        check "$shell: creates no target from a linked source ancestor" missing "$linked/new target"
        check "$shell: rejects an existing destination under a linked ancestor" fails installer "$shell" "$source/scripts" "$linked/target alias/existing"
        check "$shell: writes nothing under the existing linked destination" empty "$linked/real target/existing"
        check "$shell: rejects a new destination under a linked ancestor" fails installer "$shell" "$source/scripts" "$linked/target alias/new"
        check "$shell: creates nothing under the linked ancestor" missing "$linked/real target/new"
    done
    if command -v cygpath > /dev/null; then
        check 'bash: rejects a native linked root with a trailing separator' fails installer bash "$source/scripts" "$(native "$linked/target alias")\\"
        check 'bash: writes nothing under the native linked root' missing "$linked/real target/ASK_ME.md"
    fi

    printf '# One-line installation from an offline archive\n'
    web=$scratch/web
    web_payload=$(printf '%s\n' ASK_ME.md .claude/agents/director.md .env.example "${helpers[@]}")
    web_manifest=$(printf '%s\n' "$web_payload" | sed "s#^#$folder/#")
    web_tree=$(fixture_tree "$web/fixture" \
        "scripts/payload.txt=$web_manifest
$folder/.claude/settings.json" \
        "${helper_files[@]}" \
        "$folder/ASK_ME.md=Bootstrap instructions" \
        "$folder/.claude/agents/director.md=Claude agent" \
        "$folder/.env.example=synthetic approved example" \
        "$folder/.env.sample=unapproved sample" \
        "$folder/config.example=unapproved example" \
        "$folder/debug.log=local fixture" \
        "$folder/notes.local=local fixture" \
        "$folder/.claude/SETTINGS.JSON=case variant")
    uri=https://github.com/krsticlazar/multi-agent-project-starter/archive
    pinned_ref=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
    for ref in main "$pinned_ref"; do
        for format in zip tar.gz; do
            git -C "$web/fixture" archive --format="$format" --prefix="multi-agent-project-starter-$ref/" -o "$web/$ref.$format" "$web_tree" || exit 1
        done
    done

    for shell in "${shells[@]}"; do
        fixture_ref=main
        target="$web/$shell project"
        temp="$web/$shell temp"
        mkdir -p -- "$target" "$temp"
        if [[ $shell == bash ]]; then
            # Stands in for curl so the documented piped call runs offline.
            script="curl() { [ \"\$4\" = \"\$STARTER_URI\" ] || { echo \"Unexpected URI \$4\" >&2; return 1; }; cp -- \"\$STARTER_ARCHIVE\" \"\$3\"; }
    $(cat -- "$repo/scripts/install.sh")"
            one_line() { # one_line <directory> <archive name> [arguments after the template]
                local directory=$1 archive=$2
                shift 2
                (cd -- "$directory" && TMPDIR=$temp STARTER_URI=$uri/$archive STARTER_ARCHIVE=$web/$fixture_ref.tar.gz \
                    "$BASH" -s -- ${chosen-$mode} "$@" <<< "$script")
            }
            main=main.tar.gz
            pin_args=("$pinned_ref.tar.gz" . "$pinned_ref")
        else
            # Stands in for Invoke-WebRequest so the documented scriptblock call runs offline.
            one_line() { # one_line <directory> <archive name> [ref]
                STARTER_WORK=$(native "$1") STARTER_URI=$uri/$2 STARTER_REF=${3:-main} STARTER_TEMPLATE=${chosen-$mode} TEMP=$(native "$temp") TMP=$(native "$temp") \
                    STARTER_ARCHIVE=$(native "$web/$fixture_ref.zip") STARTER_SCRIPT=$(native "$repo/scripts/install.ps1") \
                    "$shell" -NoProfile -NonInteractive -Command '
                        function Invoke-WebRequest([string]$Uri, [string]$OutFile, [switch]$UseBasicParsing) {
                            if ($Uri -ne $env:STARTER_URI) { throw "Unexpected URI $Uri" }
                            Copy-Item -LiteralPath $env:STARTER_ARCHIVE -Destination $OutFile
                        }
                        Set-Location -LiteralPath $env:STARTER_WORK
                        $named = @{ Ref = $env:STARTER_REF }
                        if ($env:STARTER_TEMPLATE) { $named.Template = $env:STARTER_TEMPLATE }
                        & ([scriptblock]::Create((Get-Content -Raw -LiteralPath $env:STARTER_SCRIPT))) @named'
            }
            main=main.zip
            pin_args=("$pinned_ref.zip" "$pinned_ref")
        fi
        if [[ $mode == linux ]]; then
            one_line "$target" "$main" "../web override" > /dev/null
            check 'linux web: explicit target leaves the caller directory empty' empty "$target"
            check 'linux web: relative override receives the payload' payload_matches "$web/fixture/$folder" "$web/web override" "$web_payload"
        fi
        output=$(one_line "$target" "$main")
        if [[ $mode == linux ]]; then
            check 'linux web: no target installs the main launcher in the caller directory with mode 755' test "$(stat -c %a -- "$target/.claude/sessions.py")" = 755
        fi
        check "$shell one-line: installs into the current directory" contains "$output" 'Installed ASK_ME.md'
        check "$shell one-line: installs the archive template" bytes "$target/.claude/agents/director.md" 'Claude agent\n'
        check "$shell one-line: payload paths and bytes match despite extra files" payload_matches "$web/fixture/$folder" "$target" "$web_payload"
        printf 'User edit\n' > "$target/ASK_ME.md"
        output=$(one_line "$target" "$main")
        check "$shell one-line: rerun reports kept files" contains "$output" 'Kept existing ASK_ME.md'
        check "$shell one-line: rerun keeps user edits" bytes "$target/ASK_ME.md" 'User edit\n'
        check "$shell one-line: removes its temporary folder" empty "$temp"
        if [[ $mode == cli ]]; then
            mkdir -- "$web/$shell default"
            chosen= one_line "$web/$shell default" "$main" > /dev/null
            check "$shell one-line: installs the cli template when none is named" test -f "$web/$shell default/ASK_ME.md"
        fi
        pinned="$web/$shell pinned"
        mkdir -- "$pinned"
        check "$shell one-line: rejects an archive root that differs from the pinned ref" fails one_line "$pinned" "${pin_args[@]}"
        if [[ $shell == bash ]]; then
            check "$shell one-line: rejects a ref that is not main or a lowercase hash" fails one_line "$pinned" Main.tar.gz . Main
        fi
        check "$shell one-line: installs nothing after a rejected ref" empty "$pinned"
        check "$shell one-line: removes its temporary folder after a failure" empty "$temp"

        # Repeat the same pinned request with the matching archive root.
        fixture_ref=$pinned_ref
        check "$shell one-line: accepts the pinned archive" one_line "$pinned" "${pin_args[@]}"
        check "$shell one-line: installs the pinned template" bytes "$pinned/ASK_ME.md" 'Bootstrap instructions\n'
        if [[ $mode == linux ]]; then
            check 'linux: pinned archive session script has mode 755' test "$(stat -c %a -- "$pinned/.claude/sessions.py")" = 755
        fi
        check "$shell one-line: cleans up after a pinned install" empty "$temp"
    done

    printf '# Public template\n'
    public=$scratch/public
    mkdir -- "$public"
    public_payload=$(printf '%s\n' "$canonical" | sed -n "s#^$folder/##p")
    install_from_caller() (
        cd -- "$caller" || exit 1
        installer "$shell" "$repo/scripts" "$@"
    )
    index=0
    for shell in "${shells[@]}"; do
        index=$((index + 1))
        check "$shell: rejects an unknown template" fails eval 'chosen=server installer "$shell" "$repo/scripts" "$public/unknown $index"'
        check "$shell: an unknown template writes nothing" missing "$public/unknown $index"
        caller="$public/caller directory $index"
        mkdir -- "$caller"
        target="$public/project $index"
        install_from_caller "$target" > /dev/null
        check "$shell: an explicit local destination leaves the caller directory empty" empty "$caller"
        if [[ $mode == linux ]]; then
            check 'linux: an empty target is rejected' fails install_from_caller ''
            check 'linux: extra local arguments are rejected' fails install_from_caller . main
            check 'linux: invalid arguments leave the caller directory empty' empty "$caller"
            install_from_caller > /dev/null
            check 'linux: no target installs the payload in the caller directory with spaces' payload_matches "$repo/$folder" "$caller" "$public_payload"
            check 'linux: the launcher in the caller directory is executable' test -x "$caller/.claude/sessions.py"
        else
            check "$shell: a local run without a destination fails" fails install_from_caller
            check "$shell: a local run without a destination writes nothing" empty "$caller"
        fi
        check "$shell: installed payload paths and bytes match inventory" payload_matches "$repo/$folder" "$target" "$public_payload"
        check "$shell: installs no runtime state" missing "$target/.runtime"
    done
done

printf '%d checks, %d failed, shells: %s\n' "$checks" "$failures" "${all_shells[*]}"
[[ $failures == 0 ]]
