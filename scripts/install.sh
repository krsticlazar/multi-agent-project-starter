#!/usr/bin/env bash
# Installs template_windows_cli/ (default), template_windows_desktop/ or template_linux/ into a project directory.
# Local: bash scripts/install.sh {cli|desktop} <project-directory>
#        bash scripts/install.sh linux [project-directory] (defaults to the caller's current directory)
# Web: download this script successfully before invoking bash -s -- [cli|desktop|linux] [<project-directory> [full commit hash]] with the downloaded script on stdin. See guides/GETTING_STARTED.md.
set -eu
unset CDPATH
shopt -s dotglob nullglob
shopt -u nocasematch

lock=
scratch=
cleanup() {
    if [[ -n ${lock-} ]]; then
        rm -f -- "$lock/pending"
        rmdir -- "$lock"
    fi
    if [[ -n ${scratch-} ]]; then
        rm -rf -- "$scratch"
    fi
}

trap cleanup EXIT

assert_unlinked_directories() {
    local path=$1 parent
    if [[ $path != /* && $path != [a-zA-Z]:* ]]; then
        path=$PWD/$path
    fi
    while :; do
        if [[ -L $path ]]; then
            printf 'Use the real directory path instead of a linked directory: %s\n' "$path" >&2
            exit 2
        fi
        parent=$(dirname -- "$path")
        if [[ $parent == "$path" ]]; then
            break
        fi
        path=$parent
    done
}

install_tree() {
    local source_dir=$1 target_dir=$2 prefix=$3 entry name relative destination
    for entry in "$source_dir"/*; do
        name=${entry##*/}
        relative=$prefix$name
        # The inventory uses one path per line.
        if [[ $relative == *$'\n'* ]]; then
            continue
        fi
        if [[ $payload != *$'\n'"$relative"$'\n'* && $payload != *$'\n'"$relative/"* ]]; then
            continue
        fi
        destination=$target_dir/$name
        if [[ -L $entry ]]; then
            printf 'Skipped source link %s\n' "$relative"
        elif [[ -L $destination || ( -e $destination && ! -d $destination ) ]]; then
            printf 'Kept existing %s\n' "$relative"
        elif [[ -d $entry && $payload == *$'\n'"$relative/"* ]]; then
            mkdir -p -- "$destination"
            install_tree "$entry" "$destination" "$relative/"
        elif [[ -e $destination ]]; then
            printf 'Kept existing %s\n' "$relative"
        elif [[ -f $entry && $payload == *$'\n'"$relative"$'\n'* ]]; then
            cat -- "$entry" > "$lock/pending"
            if [[ $template == linux && $relative == .claude/sessions.py ]]; then
                chmod 755 -- "$lock/pending"
            fi
            ln -T -- "$lock/pending" "$destination"
            rm -- "$lock/pending"
            printf 'Installed %s\n' "$relative"
        else
            printf 'Skipped non-regular source file %s\n' "$relative"
        fi
    done
}

install_starter() {
    local script=${BASH_SOURCE[1]-} repository=multi-agent-project-starter ref pattern='^(main|[0-9a-f]{40})$'
    local source_path source_root target_root target_parent roots template=cli template_folder payload=$'\n' path manifest
    if [[ $# -gt 0 ]]; then
        template=$1
        shift
    fi
    case "$template" in
        cli) template_folder=template_windows_cli ;;
        desktop) template_folder=template_windows_desktop ;;
        linux) template_folder=template_linux ;;
        *)
            printf 'Unknown template "%s". Use cli, desktop or linux.\n' "$template" >&2
            exit 2
            ;;
    esac
    # File invocation always stays offline, including incomplete extractions.
    if [[ -n $script ]]; then
        if [[ $template == linux && $# == 0 ]]; then
            set -- .
        fi
        if [[ $# != 1 || -z $1 ]]; then
            printf 'Usage: bash scripts/install.sh {cli|desktop} <project-directory>\n' >&2
            printf '       bash scripts/install.sh linux [project-directory] (default: current directory)\n' >&2
            exit 2
        fi
        source_path=$(dirname -- "$script")/../$template_folder
        if [[ ! -d $source_path ]]; then
            printf 'Missing local template: %s\n' "$template_folder" >&2
            exit 2
        fi
        target_root=$1
    else
        target_root=${1-.}
        ref=${2:-main}
        if [[ $# -gt 2 || -z $target_root || ! $ref =~ $pattern ]]; then
            printf 'Usage: install.sh [cli|desktop|linux] [project-directory] [main|full lowercase commit hash]\n' >&2
            exit 2
        fi
        scratch=$(mktemp -d "${TMPDIR:-/tmp}/$repository.XXXXXX")
        curl -fsSL -o "$scratch/starter.tar.gz" "https://github.com/krsticlazar/$repository/archive/$ref.tar.gz"
        # Relative names keep GNU tar from reading a drive letter as a remote host on Windows.
        (cd -- "$scratch" && mkdir source && tar -xzf starter.tar.gz -C source)
        # Check the expected archive directory layout.
        roots=("$scratch"/source/*)
        source_path=$scratch/source/$repository-$ref/$template_folder
        if [[ ${#roots[@]} != 1 || ${roots[0]##*/} != "$repository-$ref" || ! -d $source_path ]]; then
            printf 'Unexpected starter archive layout for ref %s.\n' "$ref" >&2
            exit 1
        fi
    fi

    assert_unlinked_directories "$source_path"
    source_root=$(cd -P -- "$source_path" && pwd -P)
    manifest=$source_root/../scripts/payload.txt
    if [[ ! -f $manifest || -L $manifest ]]; then
        printf 'Missing or linked payload inventory.\n' >&2
        exit 2
    fi
    while IFS= read -r path || [[ -n $path ]]; do
        path=${path%$'\r'}
        if [[ $path == "$template_folder/"* ]]; then
            payload+="${path#*/}"$'\n'
        fi
    done < "$manifest"
    if [[ $payload == $'\n' ]]; then
        printf 'Empty payload inventory for %s.\n' "$template_folder" >&2
        exit 2
    fi
    if [[ $OSTYPE == msys || $OSTYPE == cygwin ]]; then
        target_root=${target_root//\\//}
    fi
    while [[ $target_root != / && $target_root != [a-zA-Z]:/ && $target_root == */ ]]; do
        target_root=${target_root%/}
    done

    if [[ -L $target_root || ( -e $target_root && ! -d $target_root ) ]]; then
        printf 'Destination must be a directory, without a link at its root: %s\n' "$target_root" >&2
        exit 2
    fi
    assert_unlinked_directories "$target_root"
    if [[ -d $target_root ]]; then
        target_root=$(cd -P -- "$target_root" && pwd -P)
    else
        target_parent=$(cd -P -- "$(dirname -- "$target_root")" && pwd -P)
        target_root=${target_parent%/}/$(basename -- "$target_root")
    fi
    case "$target_root/" in
        "$source_root/"*) printf 'Choose a destination outside the template directory.\n' >&2; exit 2 ;;
    esac
    if [[ ! -d $target_root ]]; then
        mkdir -- "$target_root" || [[ -d $target_root && ! -L $target_root ]]
    fi

    if ! mkdir -- "$target_root/.starter-install-lock"; then
        printf 'Cannot acquire installation lock: %s/.starter-install-lock\n' "$target_root" >&2
        exit 1
    fi
    lock=$target_root/.starter-install-lock
    install_tree "$source_root" "$target_root" ''
    printf 'Installation finished in %s. Review any kept paths before running ASK_ME.md.\n' "$target_root"
}

install_starter "$@"
