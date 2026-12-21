#!/usr/bin/env bash
# Check the standalone copies by default. Only --write updates the source checkout.
set -eu -o pipefail
unset CDPATH
cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
mode=${1:---check}
case $mode in
    --check|--write) ;;
    *) echo 'Usage: bash scripts/sync-shared.sh [--check|--write]' >&2; exit 2 ;;
esac
tmp=$(mktemp)
trap 'rm -f -- "$tmp"' EXIT
status=0

sync_section() {
    local source=$1 target=$2 start=$3 end=$4
    # Require one complete section in each file before replacing anything.
    LC_ALL=C awk -v start="$start" -v stop="$end" '
        start == "---" {
            if (FNR == 1 && $0 != start) exit 1
            if ($0 == start) fences[FILENAME]++
            if (fences[FILENAME] == 1 && /^description:/) {
                if (NF < 2 || ++starts[FILENAME] != 1) exit 1
                if (FILENAME == ARGV[1]) shared = $0
                else $0 = shared
            }
            if (FILENAME == ARGV[2]) print
            next
        }
        $0 == start && !inside {
            if (++starts[FILENAME] != 1) exit 1
            inside = 1
            if (FILENAME == ARGV[2]) print start "\n" shared stop
            next
        }
        $0 == stop {
            if (!inside || !lines[FILENAME]) exit 1
            inside = 0
            next
        }
        inside {
            if ($0 == start || $0 ~ /^<!-- \/?shared:/) exit 1
            if (NF) lines[FILENAME]++
            if (FILENAME == ARGV[1]) shared = shared $0 "\n"
            next
        }
        FILENAME == ARGV[2] { print }
        END {
            for (i = 1; i <= 2; i++)
                if (inside || !starts[ARGV[i]] || (start == "---" && fences[ARGV[i]] < 2)) exit 1
        }
    ' "$source" "$target" > "$tmp" || {
        echo "Invalid section $start in $source or $target" >&2
        exit 1
    }
    if ! cmp -s -- "$tmp" "$target"; then
        if [[ $mode == --write ]]; then
            cp -- "$tmp" "$target"
        else
            echo "Out of sync: $target ($start). Run bash scripts/sync-shared.sh --write" >&2
            status=1
        fi
    fi
}

for section in layout preferences project; do
    sync_section template_desktop/ASK_ME.md template_cli/ASK_ME.md "<!-- shared:$section -->" "<!-- /shared:$section -->"
done
sync_section template_desktop/AGENTS.md template_cli/AGENTS.md '<!-- shared:engineering -->' '<!-- /shared:engineering -->'
sync_section template_desktop/docs/PLUGINS.md template_cli/docs/PLUGINS.md '<!-- shared:catalog -->' '<!-- /shared:catalog -->'
skill=skills/project-checkpoint/SKILL.md
sync_section "template_desktop/.agents/$skill" "template_desktop/.claude/$skill" --- ---
exit "$status"
