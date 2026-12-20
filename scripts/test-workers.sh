#!/usr/bin/env bash
# Run the documented worker commands against a synthetic executable on Windows.
set -eu -o pipefail
unset CDPATH
case $(uname -s) in
    MINGW*|MSYS*) ;;
    *) echo 'SKIP worker examples (requires Git Bash and Windows PowerShell 5.1)'; exit 0 ;;
esac
powershell -NoProfile -NonInteractive -Command 'if ($PSVersionTable.PSVersion.Major -ne 5 -or $PSVersionTable.PSVersion.Minor -ne 1) { exit 1 }'
repo=$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
scratch=$(mktemp -d "${TMPDIR:-/tmp}/starter workers.XXXXXX")
trap 'rm -rf -- "$scratch"' EXIT
mkdir -- "$scratch/mock" "$scratch/work directory"

# Validate arguments and echo stdin bytes into the report. Simulate the provider's
# first and final events, including a failed resume that creates no report.
cat > "$scratch/mock.cs" <<'CS'
using System;
using System.IO;
using System.Linq;
using System.Text;

class Mock {
    static int Main(string[] args) {
        string root = Environment.GetEnvironmentVariable("MOCK_WORKDIR");
        string report = Environment.GetEnvironmentVariable("MOCK_REPORT");
        string stage = Environment.GetEnvironmentVariable("MOCK_STAGE");
        bool resume = stage == "resume" || stage == "failed";
        bool review = stage == "review";
        string thread = "11111111-1111-1111-1111-111111111111";
        string flags = review ? "read-only" : "workspace-write";
        string[] expected = review
            ? new[] {"exec", "--skip-git-repo-check", "-s", flags, "-C", root, "review", "--uncommitted", "-m", "synthetic", "-c", "model_reasoning_effort=low", "-o", report}
            : resume
            ? new[] {"exec", "--skip-git-repo-check", "-s", flags, "-C", root, "resume", "-m", "synthetic", "-c", "model_reasoning_effort=low", thread, "--json", "-o", report, "-"}
            : new[] {"exec", "--skip-git-repo-check", "-s", flags, "-m", "synthetic", "-c", "model_reasoning_effort=low", "-C", root, "--json", "-o", report, "-"};
        for (int i = 0; i < args.Length - 1; i++) {
            if (args[i] == "-C" || args[i] == "-o")
                args[i+1] = Path.GetFullPath(args[i+1]);
        }
        if (!args.SequenceEqual(expected)) {
            Console.Error.WriteLine("Unexpected arguments: " + String.Join("|", args));
            return 99;
        }
        if (!review) {
            Emit(Console.OpenStandardOutput(), "{\"type\":\"thread.started\",\"thread_id\":\"" + thread + "\"}\n");
            using (var input = new MemoryStream()) {
                Console.OpenStandardInput().CopyTo(input);
                if (stage != "failed") File.WriteAllBytes(report, input.ToArray());
            }
            Emit(Console.OpenStandardOutput(), stage == "failed" ? "{\"type\":\"turn.failed\"}\n" : "{\"type\":\"turn.completed\",\"message\":\"caf\u00e9\"}\n");
        } else {
            File.WriteAllText(report, "review\n");
            Emit(Console.OpenStandardOutput(), "review stdout\n");
        }
        Emit(Console.OpenStandardError(), "caf\u00e9\n");
        return stage == "failed" ? 17 : 0;
    }
    static void Emit(Stream stream, string text) {
        byte[] bytes = Encoding.UTF8.GetBytes(text);
        stream.Write(bytes, 0, bytes.Length);
        stream.Flush();
    }
}
CS
MOCK_SOURCE=$(cygpath -w "$scratch/mock.cs") MOCK_EXE=$(cygpath -w "$scratch/mock")\\codex.exe \
    powershell -NoProfile -NonInteractive -Command '$ErrorActionPreference = "Stop"; Add-Type -Path $env:MOCK_SOURCE -OutputAssembly $env:MOCK_EXE -OutputType ConsoleApplication'
export PATH="$scratch/mock:$PATH"
[[ $(command -v codex) == "$scratch/mock/codex" || $(command -v codex) == "$scratch/mock/codex.exe" ]]

# Extract the actual fenced start, resume and review examples, including wrappers.
awk -v out="$scratch" '
    { sub(/\r$/, "") }
    /^[ ]*```(bash|powershell)$/ { shell=$0; sub(/^.*```/, "", shell); block=""; next }
    /^[ ]*```$/ && shell {
        if (block ~ /codex exec --skip-git-repo-check/) {
            count[shell]++
            file=out "/" shell "-" count[shell]
            print block > file
            close(file)
        }
        shell=""
        next
    }
    shell { sub(/^   /, ""); block=block $0 "\n" }
' "$repo/template_cli/docs/WORKFLOW.md"

export MOCK_WORKDIR=$(cygpath -w "$scratch/work directory")
for shell in bash powershell; do
    session="$scratch/$shell session"
    task="$session/.runtime/tasks/TASK-001"
    mkdir -p -- "$task"/attempt-{001,002,003}
    printf 'STATUS: COMPLETED\ncaf\303\251\n' > "$task/brief.md"
    printf 'STATUS: COMPLETED\nresume caf\303\251\n' > "$task/attempt-002/answer.md"
    cp -- "$task/attempt-002/answer.md" "$task/attempt-003/answer.md"
    for stage in start resume failed review; do
        case $stage in
            start) block=1; attempt="$task/attempt-001"; expected=0; input="$task/brief.md" ;;
            resume) block=2; attempt="$task/attempt-002"; expected=0; input="$attempt/answer.md" ;;
            failed) block=2; attempt="$task/attempt-003"; expected=17; input="$attempt/answer.md" ;;
            review) block=3; attempt="$task"; expected=0 ;;
        esac
        export MOCK_STAGE=$stage
        if [[ $stage == review ]]; then
            export MOCK_REPORT="$(cygpath -w "$attempt")\\review.md"
        else
            export MOCK_REPORT="$(cygpath -w "$attempt")\\report.md"
        fi
        workdir=$(cygpath -m "$scratch/work directory")
        sed -e "s|WORKDIR\"|$workdir\"|g" -e "s|='WORKDIR'|='$workdir'|g" \
            -e "s|= 'WORKDIR'|= '$workdir'|g" -e 's/WORKER_FLAGS/-s workspace-write/g' \
            -e 's/MODEL/synthetic/g' -e 's/EFFORT/low/g' \
            -e 's/THREAD_ID/11111111-1111-1111-1111-111111111111/g' \
            "$scratch/$shell-$block" > "$scratch/run"
        if [[ $stage == failed ]]; then
            sed -i 's/attempt-002/attempt-003/g' "$scratch/run"
        fi
        result=0
        if [[ $shell == bash ]]; then
            (cd -- "$session" && bash "$scratch/run") || result=$?
        else
            cp -- "$scratch/run" "$scratch/run.ps1"
            (cd -- "$session" && powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$(cygpath -w "$scratch/run.ps1")") || result=$?
        fi
        [[ $result == "$expected" ]] || { echo "FAIL $shell $stage: exit $result, expected $expected"; exit 1; }
        if [[ $stage == review ]]; then
            cmp -- "$attempt/review.md" <(printf 'review\n')
            cmp -- "$attempt/review.log" <(printf 'review stdout\ncaf\303\251\n')
        else
            [[ $(tr -d '\r' < "$attempt/exit.txt") == "$expected" ]]
            cmp -- "$attempt/stderr.log" <(printf 'caf\303\251\n')
            if [[ $stage == failed ]]; then
                [[ ! -e "$attempt/report.md" ]]
                cmp -- "$attempt/events.jsonl" <(printf '{"type":"thread.started","thread_id":"11111111-1111-1111-1111-111111111111"}\n{"type":"turn.failed"}\n')
                cmp -- "$task/attempt-001/report.md" "$task/brief.md"
                cmp -- "$task/attempt-002/report.md" "$task/attempt-002/answer.md"
            else
                cmp -- "$attempt/report.md" "$input"
                cmp -- "$attempt/events.jsonl" <(printf '{"type":"thread.started","thread_id":"11111111-1111-1111-1111-111111111111"}\n{"type":"turn.completed","message":"caf\303\251"}\n')
            fi
        fi
        printf 'ok %s: %s\n' "$shell" "$stage"
    done
done
