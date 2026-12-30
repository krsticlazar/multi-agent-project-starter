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

for folder in template_windows_cli template_linux; do
    for section in layout preferences project; do
        sync_section template_windows_desktop/ASK_ME.md "$folder"/ASK_ME.md "<!-- shared:$section -->" "<!-- /shared:$section -->"
    done
    sync_section template_windows_desktop/AGENTS.md "$folder"/AGENTS.md '<!-- shared:engineering -->' '<!-- /shared:engineering -->'
    sync_section template_windows_desktop/docs/PLUGINS.md "$folder"/docs/PLUGINS.md '<!-- shared:catalog -->' '<!-- /shared:catalog -->'
    sync_section template_windows_desktop/docs/COMMUNICATION.md "$folder"/docs/WORKFLOW.md '<!-- shared:names -->' '<!-- /shared:names -->'
done

for path in AGENTS.md CLAUDE.md docs/PLUGINS.md docs/roles/{director,orchestrator,planner,reviewer}.md \
    .claude/{no-advisor,unattended-no-advisor}.json; do
    if ! cmp -s -- "template_windows_cli/$path" "template_linux/$path"; then
        if [[ $mode == --write ]]; then
            cp -- "template_windows_cli/$path" "template_linux/$path"
        else
            echo "Out of sync: template_linux/$path. Run bash scripts/sync-shared.sh --write" >&2
            status=1
        fi
    fi
done

skill=skills/project-checkpoint/SKILL.md
sync_section "template_windows_desktop/.agents/$skill" "template_windows_desktop/.claude/$skill" --- ---
sync_section .ignore template_windows_desktop/.ignore '# shared:discovery' '# /shared:discovery'

# Claude's simple frontmatter and Markdown body are the source for Codex.
for source in template_windows_desktop/.claude/agents/*.md; do
    name=${source##*/}
    target=template_windows_desktop/.codex/agents/${name%.md}.toml
    # Reject unfamiliar TOML layouts before writing, including provider-only fields.
    LC_ALL=C awk '
        /[[:cntrl:]]/ { exit 1 }
        NR == 1 && /^name = "([^"\\]|\\.)*"$/ { next }
        NR == 2 && /^description = "([^"\\]|\\.)*"$/ { next }
        NR == 3 && /^developer_instructions = "([^"\\]|\\.)*"$/ { next }
        { exit 1 }
        END { if (NR != 3) exit 1 }
    ' "$target" || {
        echo "Unsupported adapter layout in $target; reconcile provider-specific content first" >&2
        exit 1
    }
    LC_ALL=C awk '
        function implicit_scalar(value) {
            return tolower(value) ~ /^(null|true|false|yes|no|on|off|y|n)$/
        }
        function quote(value,    i, c, result) {
            for (i = 1; i <= length(value); i++) {
                c = substr(value, i, 1)
                if (c == "\\" || c == "\"") result = result "\\" c
                else if (c == "\n") result = result "\\n"
                else if (c == "\t") result = result "\\t"
                else result = result c
            }
            return "\"" result "\""
        }
        NR == 1 && $0 == "---" { next }
        NR == 2 && /^name: [a-zA-Z][a-zA-Z0-9_-]*$/ { name = substr($0, 7); next }
        NR == 3 && /^description: [a-zA-Z][a-zA-Z0-9 .,_()!?\/-]*$/ && $0 !~ / $/ {
            description = substr($0, 14)
            next
        }
        NR == 4 && $0 == "---" { next }
        NR == 5 && $0 == "" { next }
        NR <= 5 { exit 1 }
        {
            line = $0
            gsub(/\t/, "", line)
            if (line ~ /[[:cntrl:]]/) exit 1
            body = body (NR == 6 ? "" : "\n") $0
        }
        END {
            if (NR < 6 || !name || !description || !body || implicit_scalar(name) || implicit_scalar(description)) exit 1
            print "name = " quote(name)
            print "description = " quote(description)
            print "developer_instructions = " quote(body)
        }
    ' "$source" > "$tmp" || {
        echo "Unsupported adapter layout in $source" >&2
        exit 1
    }
    if ! cmp -s -- "$tmp" "$target"; then
        if [[ $mode == --write ]]; then
            cp -- "$tmp" "$target"
        else
            echo "Out of sync: $target. Run bash scripts/sync-shared.sh --write" >&2
            status=1
        fi
    fi
done
for target in template_windows_desktop/.codex/agents/*.toml; do
    name=${target##*/}
    if [[ ! -f template_windows_desktop/.claude/agents/${name%.toml}.md ]]; then
        echo "Missing Claude adapter for $target" >&2
        status=1
    fi
done
exit "$status"
