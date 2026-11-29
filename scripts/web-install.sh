#!/usr/bin/env bash
# Downloads a GitHub source archive of the starter and runs its scripts/install.sh.
# Usage, from the project directory: curl -fsSL <raw url of this file> | bash [-s -- <project-directory> [main|full commit hash]]
set -eu
shopt -s dotglob nullglob

# The whole script is one function call, so a truncated download runs nothing.
starter_web_install() {
    local repository=multi-agent-project-starter target=${1-.} ref=${2:-main} pattern='^(main|[0-9a-f]{40})$' roots installer
    if [[ $# -gt 2 || -z $target ]]; then
        printf 'Usage: bash web-install.sh [project-directory] [main|full commit hash]\n' >&2
        return 2
    fi
    if [[ ! $ref =~ $pattern ]]; then
        printf 'Use main or a full lowercase commit hash: %s\n' "$ref" >&2
        return 2
    fi
    scratch=$(mktemp -d "${TMPDIR:-/tmp}/$repository.XXXXXX")
    trap 'rm -rf -- "$scratch"' EXIT
    curl -fsSL -o "$scratch/starter.tar.gz" "https://github.com/krsticlazar/$repository/archive/$ref.tar.gz"
    # Relative names keep GNU tar from reading a drive letter as a remote host on Windows.
    (cd -- "$scratch" && mkdir source && tar -xzf starter.tar.gz -C source)
    # GitHub names the single archive root after the requested ref.
    roots=("$scratch"/source/*)
    installer=$scratch/source/$repository-$ref/scripts/install.sh
    if [[ ${#roots[@]} != 1 || ${roots[0]##*/} != "$repository-$ref" || ! -f $installer ]]; then
        printf 'Unexpected starter archive layout for ref %s.\n' "$ref" >&2
        return 1
    fi
    bash "$installer" "$target"
}

starter_web_install "$@"
