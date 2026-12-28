#!/usr/bin/env bash
# Exercise the Linux workflow examples using only a temporary fake Codex.
set -eu -o pipefail
unset CDPATH
if [[ $(uname -s) != Linux ]]; then
    echo 'SKIP worker examples (requires Linux)'
    exit 0
fi
repo=$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
python3 -E - "$repo/template_linux/docs/WORKFLOW.md" <<'PY'
import os
import re
import shlex
import shutil
import subprocess
import sys
import tempfile
import textwrap
import time
from pathlib import Path

workflow = Path(sys.argv[1]).read_text()
blocks = [textwrap.dedent(block) for block in re.findall(
    r"^ *```bash\n(.*?)^ *```$", workflow, re.M | re.S
)]
start, resume, review = [block for block in blocks if "codex exec" in block]
probe, = [block for block in blocks if "/proc" in block]
thread = "11111111-1111-1111-1111-111111111111"
session_id = "22222222-2222-2222-2222-222222222222"
name = "TASK-001 worker: scanner tick"

with tempfile.TemporaryDirectory(prefix="workers café ") as scratch:
    root = Path(scratch).resolve()
    session = root / "session $one"
    work = root / "work dir's $two"
    work.mkdir()
    task = session / ".runtime/tasks/TASK-001"
    for number in (1, 2, 3, 4):
        (task / f"attempt-{number:03}").mkdir(parents=True)
    brief = task / "brief.md"
    brief.write_bytes(f"{name}\ncafé\r\n".encode())
    for number in (2, 3):
        (task / f"attempt-{number:03}/answer.md").write_bytes("réponse\n".encode())

    # Isolate PATH so a missing fake cannot fall through to a real provider.
    tools = root / "bin"
    tools.mkdir()
    for program in ("bash", "python3"):
        (tools / program).symlink_to(shutil.which(program))
    fake = tools / "codex"
    fake.write_text(r'''#!/usr/bin/env python3
import os
import sys
import time
from pathlib import Path

assert sys.argv[1:] == os.environ["EXPECTED_ARGS"].split("\n")
report = Path(os.environ["REPORT"])
stage = os.environ["STAGE"]
if stage == "review":
    report.write_bytes(b"review\n")
    print("review stdout", flush=True)
else:
    print('{"type":"thread.started","thread_id":"11111111-1111-1111-1111-111111111111"}', flush=True)
    if stage == "live":
        Path("pid").write_text(str(os.getpid()))
        for _ in range(200):
            if Path("release").exists():
                sys.exit(1)
            time.sleep(0.05)
        sys.exit(99)
    data = sys.stdin.buffer.read()
    if stage == "failed":
        print('{"type":"turn.failed"}')
    else:
        report.write_bytes(data)
        print('{"type":"turn.completed","message":"café"}')
print("café", file=sys.stderr)
sys.exit(17 if stage == "failed" else 0)
''')
    fake.chmod(0o700)
    env = {"PATH": str(tools), "HOME": str(root), "CLAUDE_CODE_SESSION_ID": session_id,
           "PYTHONUTF8": "1"}
    shell = [str(tools / "bash"), "--noprofile", "--norc", "-c"]
    label = ["--thread-source", f"claude:{session_id}:{name}"]
    never = ["-c", "approval_policy=never"]
    native, legacy = "--effort EFFORT", "-c model_reasoning_effort=EFFORT"
    sandbox, = re.findall(r"Use `([^`]+)` for `workspace-write` or a missing choice", workflow)
    assert sandbox.split() == ["-s", "workspace-write"] + never
    assert f"replace `{native}` with `{legacy}`" in workflow
    def check_process(example):
        return subprocess.check_output(shell + [example], cwd=session, env=env, text=True)

    stages = (("start", start, 1), ("resume", resume, 2), ("failed", resume, 3),
              ("review", review, 0), ("live", start, 4))
    # Repeat the finished stages with the fallback for a CLI without --effort.
    for effort, (stage, block, number) in ([(native, s) for s in stages[:4]] +
                                           [(legacy, s) for s in stages]):
        model = ["-m", "synthetic"] + effort.replace("EFFORT", "low").split()
        if stage == "failed":
            (task / "attempt-003/report.md").unlink(missing_ok=True)
        attempt = task / f"attempt-{number:03}"
        report = task / "review.md" if stage == "review" else attempt / "report.md"
        flags = ["--yolo"] if stage == "live" else sandbox.split()
        args = ["exec", "--skip-git-repo-check"]
        if stage in ("start", "live", "review"):
            args += label
        if stage == "review":
            args += ["-s", "read-only"] + never + ["-C", str(work), "review", "--uncommitted"]
            args += model + ["-o", str(report)]
        else:
            args += flags
            if block == start:
                args += model + ["-C", str(work)]
            else:
                args += ["-C", str(work), "resume"] + model + [thread]
            args += ["--json", "-o", str(report), "-"]
        assert block.count(native) == 1
        command = (block.replace(native, effort).replace("WORKER_FLAGS", " ".join(flags)).replace("NAME", name)
                   .replace("MODEL", "synthetic").replace("EFFORT", "low")
                   .replace("THREAD_ID", thread).replace("'WORKDIR'", shlex.quote(str(work))))
        if stage == "failed":
            command = command.replace("attempt-002", "attempt-003")
        if stage == "live":
            command = command.replace("attempt-001", "attempt-004")
        run_env = dict(env, STAGE=stage, REPORT=str(report), EXPECTED_ARGS="\n".join(args))
        if stage == "live":
            check = probe.replace("attempt-001", "attempt-004")
            with subprocess.Popen(shell + [command], cwd=session, env=run_env) as worker:
                try:
                    for _ in range(100):
                        if (session / "pid").exists() or worker.poll() is not None:
                            break
                        time.sleep(0.05)
                    assert not (attempt / "exit.txt").exists()
                    pid = (session / "pid").read_text()
                    assert check_process(check) == f"Worker PID {pid}\n"
                    assert check_process(probe) == "No worker process\n"
                finally:
                    (session / "release").touch()
                assert worker.wait(timeout=10) == 1
            assert check_process(check) == "No worker process\n"
        else:
            result = subprocess.run(shell + [command], cwd=session, env=run_env, timeout=10)
            expected = 17 if stage == "failed" else 0
            assert result.returncode == expected, (stage, result.returncode)
            if stage == "review":
                assert report.read_bytes() == b"review\n"
                assert (task / "review.log").read_bytes() == "review stdout\ncafé\n".encode()
            else:
                assert (attempt / "exit.txt").read_bytes() == f"{expected}\n".encode()
                assert (attempt / "stderr.log").read_bytes() == "café\n".encode()
                first = f'{{"type":"thread.started","thread_id":"{thread}"}}\n'
                if stage == "failed":
                    assert not report.exists()
                    assert (task / "attempt-001/report.md").read_bytes() == brief.read_bytes()
                    assert (task / "attempt-002/report.md").read_bytes() == (task / "attempt-002/answer.md").read_bytes()
                    last = '{"type":"turn.failed"}\n'
                else:
                    source = brief if stage == "start" else attempt / "answer.md"
                    assert report.read_bytes() == source.read_bytes()
                    last = '{"type":"turn.completed","message":"café"}\n'
                assert (attempt / "events.jsonl").read_bytes() == (first + last).encode()
        print(f"ok Linux worker: {stage} ({effort.split()[0]})")
PY
