#!/usr/bin/env bash
# Run the documented worker commands against a synthetic executable on Windows.
set -eu -o pipefail
unset CDPATH
case $(uname -s) in
    MINGW*|MSYS*) ;;
    *) echo 'SKIP worker examples (requires native Windows)'; exit 0 ;;
esac
powershell -NoProfile -NonInteractive -Command 'if ($PSVersionTable.PSVersion.Major -ne 5 -or $PSVersionTable.PSVersion.Minor -ne 1) { exit 1 }'
pwsh -NoProfile -NonInteractive -Command 'if ($PSVersionTable.PSVersion.Major -ne 7) { exit 1 }'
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
        // Expand 8.3 names such as RUNNER~1, as the argument paths below are.
        string root = Path.GetFullPath(Environment.GetEnvironmentVariable("MOCK_WORKDIR"));
        string report = Path.GetFullPath(Environment.GetEnvironmentVariable("MOCK_REPORT"));
        string stage = Environment.GetEnvironmentVariable("MOCK_STAGE");
        string release = Environment.GetEnvironmentVariable("MOCK_RELEASE");
        bool resume = stage == "resume" || stage == "failed";
        bool review = stage == "review";
        string thread = "11111111-1111-1111-1111-111111111111";
        string label = "claude:22222222-2222-2222-2222-222222222222:TASK-001 worker: scanner tick";
        string flags = review ? "read-only" : "workspace-write";
        string[] expected = review
            ? new[] {"exec", "--skip-git-repo-check", "--thread-source", label, "-s", flags, "-c", "approval_policy=never", "-C", root, "review", "--uncommitted", "-m", "synthetic", "--effort", "low", "-o", report}
            : resume
            ? new[] {"exec", "--skip-git-repo-check", "-s", flags, "-c", "approval_policy=never", "-C", root, "resume", "-m", "synthetic", "--effort", "low", thread, "--json", "-o", report, "-"}
            : new[] {"exec", "--skip-git-repo-check", "--thread-source", label, "-s", flags, "-c", "approval_policy=never", "-m", "synthetic", "--effort", "low", "-C", root, "--json", "-o", report, "-"};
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
            if (stage == "live") {
                // Stop before the final event once the test has seen the live process.
                for (int i = 0; i < 600 && !File.Exists(release); i++) System.Threading.Thread.Sleep(50);
                return 1;
            }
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

# Extract the actual fenced start, resume, review and process check examples, including wrappers.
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
        if (block ~ /Win32_Process/) print block > (out "/probe.ps1")
        shell=""
        next
    }
    shell { sub(/^   /, ""); block=block $0 "\n" }
' "$repo/template_windows_cli/docs/WORKFLOW.md"

# The mock expects this session ID in the start and review labels, and no label on resume.
export CLAUDE_CODE_SESSION_ID=22222222-2222-2222-2222-222222222222
export MOCK_WORKDIR=$(cygpath -w "$scratch/work directory")
for shell in bash pwsh powershell; do
    block_shell=${shell/pwsh/powershell}
    probe_shell=${shell/bash/powershell}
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
            -e "s|= 'WORKDIR'|= '$workdir'|g" -e 's/WORKER_FLAGS/-s workspace-write -c approval_policy=never/g' \
            -e 's/NAME/TASK-001 worker: scanner tick/g' -e 's/MODEL/synthetic/g' -e 's/EFFORT/low/g' \
            -e 's/THREAD_ID/11111111-1111-1111-1111-111111111111/g' \
            "$scratch/$block_shell-$block" > "$scratch/run"
        if [[ $stage == failed ]]; then
            sed -i 's/attempt-002/attempt-003/g' "$scratch/run"
        fi
        result=0
        if [[ $shell == bash ]]; then
            (cd -- "$session" && bash "$scratch/run") || result=$?
        else
            cp -- "$scratch/run" "$scratch/run.ps1"
            (cd -- "$session" && "$shell" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$(cygpath -w "$scratch/run.ps1")") || result=$?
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

    # Recover without a task handle or exit record. The unusual attempt number avoids real workers.
    attempt="$task/attempt-987"
    mkdir -- "$attempt"
    sed "s|attempt-001|attempt-987|g" "$scratch/probe.ps1" > "$scratch/probe-run.ps1"
    probe() { "$probe_shell" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$(cygpath -w "$scratch/probe-run.ps1")" | tr -d '\r'; }
    export MOCK_STAGE=live MOCK_RELEASE="$(cygpath -w "$scratch")\\release-$shell" MOCK_REPORT="$(cygpath -w "$attempt")\\report.md"
    sed -e "s|WORKDIR\"|$workdir\"|g" -e "s|= 'WORKDIR'|= '$workdir'|g" -e 's/WORKER_FLAGS/-s workspace-write -c approval_policy=never/g' \
        -e 's/NAME/TASK-001 worker: scanner tick/g' -e 's/MODEL/synthetic/g' -e 's/EFFORT/low/g' -e 's/attempt-001/attempt-987/g' "$scratch/$block_shell-1" > "$scratch/run.ps1"
    if [[ $shell == bash ]]; then
        (cd -- "$session" && bash "$scratch/run.ps1") &
    else
        (cd -- "$session" && "$shell" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$(cygpath -w "$scratch/run.ps1")") &
    fi
    worker=$!
    for ((i = 0; i < 100; i++)); do [[ -s "$attempt/events.jsonl" ]] && break; sleep 0.1; done
    live=$(probe)
    [[ ! -e "$attempt/exit.txt" && $live == *codex.exe* && $live == *ProcessId* ]] || { echo "FAIL $shell live worker: $live"; exit 1; }
    touch -- "$scratch/release-$shell"
    result=0
    wait "$worker" || result=$?
    ended=$(probe)
    [[ $result == 1 && $ended == 'No worker process' ]] || { echo "FAIL $shell ended worker: exit $result, $ended"; exit 1; }
    printf 'ok %s: process check after restart\n' "$shell"
done
