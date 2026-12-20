#!/usr/bin/env bash
# Installs template_cli/ (default) or template_desktop/ into a project directory.
# Local: bash scripts/install.sh {cli|desktop} <project-directory>
# Web, from the project directory: curl -fsSL <raw url of this file> | bash [-s -- [cli|desktop] [<project-directory> [main|full commit hash]]]
set -eu
shopt -s dotglob nullglob

install_tree() {
    local source_dir=$1 target_dir=$2 prefix=$3 entry name relative destination
    for entry in "$source_dir"/*; do
        name=${entry##*/}
        relative=$prefix$name
        case "$name" in
            .git|.runtime|.env|.env.*|*.key|*.pem) continue ;;
        esac
        if [[ $relative == .claude/settings.local.json ]]; then
            continue
        fi
        destination=$target_dir/$name
        if [[ -L $entry ]]; then
            printf 'Skipped source link %s\n' "$relative"
        elif [[ -L $destination || ( -e $destination && ! -d $destination ) ]]; then
            printf 'Kept existing %s\n' "$relative"
        elif [[ -d $entry ]]; then
            mkdir -p -- "$destination"
            install_tree "$entry" "$destination" "$relative/"
        elif [[ -e $destination ]]; then
            printf 'Kept existing %s\n' "$relative"
        elif [[ -f $entry ]]; then
            (set -o noclobber; cat -- "$entry" > "$destination")
            printf 'Installed %s\n' "$relative"
        else
            printf 'Skipped non-regular source file %s\n' "$relative"
        fi
    done
}

# The whole script is one function call, so a truncated download runs nothing.
install_starter() {
    local script=${BASH_SOURCE[1]-} repository=multi-agent-project-starter ref pattern='^(main|[0-9a-f]{40})$'
    local source_path source_root target_root target_parent roots template=cli template_folder
    if [[ $# -gt 0 ]]; then
        template=$1
        shift
    fi
    if [[ $template != cli && $template != desktop ]]; then
        printf 'Unknown template "%s". Use cli or desktop.\n' "$template" >&2
        exit 2
    fi
    template_folder=template_$template
    # File invocation always stays offline, including incomplete extractions.
    if [[ -n $script ]]; then
        if [[ $# != 1 || -z $1 ]]; then
            printf 'Usage: bash scripts/install.sh {cli|desktop} <project-directory>\n' >&2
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
            printf 'Usage: install.sh [cli|desktop] [project-directory] [main|full lowercase commit hash]\n' >&2
            exit 2
        fi
        scratch=$(mktemp -d "${TMPDIR:-/tmp}/$repository.XXXXXX")
        trap 'rm -rf -- "$scratch"' EXIT
        curl -fsSL -o "$scratch/starter.tar.gz" "https://github.com/krsticlazar/$repository/archive/$ref.tar.gz"
        # Relative names keep GNU tar from reading a drive letter as a remote host on Windows.
        (cd -- "$scratch" && mkdir source && tar -xzf starter.tar.gz -C source)
        # GitHub names the single archive root after the requested ref.
        roots=("$scratch"/source/*)
        source_path=$scratch/source/$repository-$ref/$template_folder
        if [[ ${#roots[@]} != 1 || ${roots[0]##*/} != "$repository-$ref" || ! -d $source_path ]]; then
            printf 'Unexpected starter archive layout for ref %s.\n' "$ref" >&2
            exit 1
        fi
    fi

    if [[ -L $source_path ]]; then
        printf 'Extract the template into a real directory before installing.\n' >&2
        exit 2
    fi
    source_root=$(cd -P -- "$source_path" && pwd -P)
    while [[ $target_root != / && $target_root == */ ]]; do
        target_root=${target_root%/}
    done

    if [[ -L $target_root || ( -e $target_root && ! -d $target_root ) ]]; then
        printf 'Destination must be a directory, without a link at its root: %s\n' "$target_root" >&2
        exit 2
    fi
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
        mkdir -- "$target_root"
    fi

    install_tree "$source_root" "$target_root" ''
    printf 'Installation finished in %s. Review any kept paths before running ASK_ME.md.\n' "$target_root"
}

install_starter "$@"
