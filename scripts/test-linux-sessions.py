#!/usr/bin/env python3
"""Offline end-to-end tests. PATH contains only fixtures and selected interpreters."""
import fcntl
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import textwrap
import time
import unittest
import uuid

REPO = Path(__file__).resolve().parents[1]

PTYXIS = r'''#!/usr/bin/env python3
import json, os, shlex, sys
from pathlib import Path

args = sys.argv[1:]
assert args[:2] == ["--tab", "--title"] and args[3:5] == ["--working-directory", str(Path.cwd())]
assert args[5] == "--execute" and len(args) == 7
assert "CLAUDECODE" not in os.environ and "CLAUDE_CODE_SESSION_ID" not in os.environ
cmd = shlex.split(args[6])
assert cmd[1:3] == ["-B", str(Path.cwd() / ".claude/role.py")]
with open(".runtime/tabs", "a") as log:
    print(args[2], file=log)
if os.getenv("FAIL_TAB"):
    sys.exit(8)
os.environ["CLAUDE_CODE_SESSION_ID"] = "from-server"
with open(".runtime/terminal.log", "a") as log:
    os.dup2(log.fileno(), 1)
    os.dup2(log.fileno(), 2)
os.execv(cmd[0], cmd)
'''

CLAUDE = r'''#!/usr/bin/env python3
import json, os, subprocess, sys, time
from pathlib import Path

root = Path.cwd()
runtime = root / ".runtime"
args = sys.argv[1:]
sid = args[1]
profile = Path(os.environ["CLAUDE_CONFIG_DIR"])
record = json.loads((runtime / "sessions.json").read_text())
session, = [s for s in record["sessions"] if s.get("id") == sid]
assert "CLAUDE_CODE_SESSION_ID" not in os.environ
assert "CLAUDECODE" not in os.environ and "NO_COLOR" not in os.environ
assert os.environ["CLAUDE_CODE_NO_FLICKER"] == os.environ.get("EXPECT_FLICKER", "1")
with (runtime / "calls").open("a") as log:
    print(json.dumps(args), file=log)
hook = json.loads(Path(".claude/settings.json").read_text())["hooks"]["SessionStart"][0]
assert hook["matcher"] == "^(startup|resume)$"
hook, = hook["hooks"]
command = [hook["command"], *(s.replace("${CLAUDE_PROJECT_DIR}", str(root)) for s in hook["args"])]
transcript = profile / "projects" / "project ž" / (sid + ".jsonl")
transcript.parent.mkdir(parents=True, exist_ok=True)
event = dict(session_id=sid, source="startup" if args[0] == "--session-id" else "resume",
             hook_event_name="SessionStart", cwd=str(root), transcript_path=str(transcript))
if os.getenv("BAD_EVENT"):
    event[os.environ["BAD_EVENT"]] = "wrong"
subprocess.run(command, input=json.dumps(event, ensure_ascii=False).encode(), check=True)
time.sleep(0.05)
if not os.getenv("EMPTY"):
    transcript.write_text("fixture\n")
for _ in range(600):
    if (runtime / "release").exists():
        sys.exit(0)
    time.sleep(0.05)
sys.exit(9)
'''


def wait_for(predicate):
    for _ in range(150):
        if predicate():
            return
        time.sleep(0.03)
    raise AssertionError("Timed out waiting for fixture")


class Sessions(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="MAPS Ž '$x' ")
        self.addCleanup(temp.cleanup)
        self.base = Path(temp.name).resolve()
        self.root = self.base / "project $one's `dir`"
        self.tools = self.base / "bin"
        self.tools.mkdir()
        for tool in ("bash", "python3", "dirname"):
            (self.tools / tool).symlink_to(shutil.which(tool))
        for name, source in (("claude", CLAUDE), ("ptyxis", PTYXIS)):
            executable = self.tools / name
            executable.write_text(source)
            executable.chmod(0o700)
        subprocess.run(["bash", "scripts/install.sh", "linux", self.root], cwd=REPO,
                       check=True, stdout=subprocess.DEVNULL)
        self.env = dict(PATH=str(self.tools), HOME=str(self.base), DISPLAY="fixture",
                        CLAUDE_CONFIG_DIR=str(self.base / "Claude's home"), PYTHONUTF8="1",
                        CLAUDECODE="1", CLAUDE_CODE_SESSION_ID="bootstrap", NO_COLOR="1")
        self.runtime = self.root / ".runtime"
        self.runtime.mkdir(mode=0o700)
        self.registry = self.runtime / "sessions.json"
        self.launcher = self.root / ".claude/sessions.py"
        instructions = (self.root / "ASK_ME.md").read_text()
        self.start = self.root / "START_AGENTS.sh"
        self.start.write_text(textwrap.dedent(re.search(r"```bash\n(   #!.*?)^   ```", instructions,
                                                           re.M | re.S)[1]))
        self.start.chmod(0o700)
        self.record = json.loads(re.search(r"```json\n(.*?)```", instructions, re.S)[1])
        self.record["note"] = "Ž 2026-01-01T00:00:00Z"
        self.roles = self.record["sessions"]
        for i, role in enumerate(self.roles):
            role.update(name=role["name"].replace("PROJECT", "demo-1"),
                        model="sonnet" if i < 2 else "opus", effort="medium" if i < 2 else "high")
        self.roles[0].update(permissionMode="bypassPermissions", isolatedBypass=True,
                             unattendedMessaging=True, remoteControl=True)
        self.roles[1].update(permissionMode="bypassPermissions", remoteControl=True)
        self.roles[2].update(permissionMode="bypassPermissions", isolatedBypass=True, advisor="opus")
        self.save()
        self.addCleanup(self.close)

    def save(self):
        self.registry.write_text(json.dumps(self.record))

    def close(self):
        release = self.runtime / "release"
        release.touch()
        wait_for(lambda: not list(self.runtime.glob("*.launch")))
        release.unlink()

    def run_cli(self, *args, success=True, script=None):
        result = subprocess.run([script or self.launcher, *args], cwd=self.base, env=self.env,
                                capture_output=True, text=True, timeout=10)
        log = self.runtime / "terminal.log"
        self.assertEqual(result.returncode == 0, success,
                         result.stdout + result.stderr + (log.read_text() if log.exists() else ""))
        return result.stdout

    def calls(self):
        return [json.loads(line) for line in (self.runtime / "calls").read_text().splitlines()]

    def test_create_duplicate_resume_and_recovery(self):
        self.run_cli("--create", "--timeout", "4")
        record = json.loads(self.registry.read_text())
        self.assertEqual(record["note"], self.record["note"])
        roles = record["sessions"]
        self.assertEqual(len({uuid.UUID(s["id"]) for s in roles}), 4)
        self.assertEqual(self.registry.stat().st_mode & 0o777, 0o600)
        self.assertEqual((self.runtime / "tabs").read_text().splitlines(), [s["name"] for s in roles])
        for path in self.runtime.glob("*.launch"):
            self.assertEqual(path.stat().st_mode & 0o777, 0o600)
        self.run_cli("--check")
        self.run_cli(script=self.start)
        self.assertEqual(len(self.calls()), 4)
        for role, mode in zip(roles, ("bypassPermissions", "default", "plan", "plan")):
            args, = [args for args in self.calls() if args[1] == role["id"]]
            self.assertEqual(args[:4], ["--session-id", role["id"], "-n", role["name"]])
            self.assertEqual(args[args.index("--model")+1], role["model"])
            self.assertEqual(args[args.index("--effort")+1], role["effort"])
            self.assertEqual(args[args.index("--permission-mode")+1], mode)
            self.assertEqual("--remote-control" in args, role["role"] == "Director")
            self.assertIn("docs/roles/" + role["role"].lower() + ".md", args[-1])
            settings = json.loads((self.root / args[args.index("--settings")+1]).read_text())
            self.assertEqual(settings["crossSessionInbound"], "accept" if role == roles[0] else "refuse")
            self.assertEqual(settings["env"]["CLAUDE_CODE_DISABLE_ADVISOR_TOOL"], "1")
        self.close()
        self.run_cli("--check", success=False)
        self.env.update(CLAUDE_CODE_NO_FLICKER="0", EXPECT_FLICKER="0")
        self.run_cli(script=self.start)
        self.assertEqual(len(self.calls()), 8)
        for args in self.calls()[4:]:
            self.assertEqual(args[0], "--resume")
            initial, = [a for a in self.calls()[:4] if a[1] == args[1]]
            self.assertEqual(args[2:], initial[4:-1])
        self.close()
        sid = roles[-1]["id"]
        binding = self.runtime / (sid + ".ready.json")
        data = json.loads(binding.read_text())
        self.assertEqual(data["root"], str(self.root))
        stale = self.runtime / (sid + ".launch")
        stale.write_text(data["token"] + f"\n{os.getpid()}\n")
        self.run_cli("--role", "Planner", success=False)
        self.assertTrue(stale.exists())
        stale.write_text(data["token"] + "\n99999999\n")
        self.run_cli("--role", "Planner")
        self.assertEqual(self.calls()[-1][1], sid)
        self.close()
        binding.unlink()
        self.run_cli("--role", "Planner", success=False)
        self.run_cli("--role", "Planner", "--transcript", data["transcript"])
        self.assertEqual(self.calls()[-1][1], sid)
        self.assertEqual(json.loads(self.registry.read_text()), record)
        self.assertFalse((self.root / ".claude/__pycache__").exists())

    def test_stale_acknowledgement_and_wrong_profile(self):
        self.run_cli("--create")
        self.close()
        config = self.env["CLAUDE_CONFIG_DIR"]
        self.env["CLAUDE_CONFIG_DIR"] = str(self.base / "other profile")
        self.run_cli("--role", "Director", success=False)
        self.assertEqual(len(self.calls()), 4)
        self.env.update(CLAUDE_CONFIG_DIR=config, BAD_EVENT="source")
        self.run_cli("--role", "Director", "--timeout", "1", success=False)
        self.run_cli("--role", "Director", success=False)
        self.assertEqual(len(self.calls()), 5)

    def test_missing_display_policy_collision_and_links(self):
        del self.env["DISPLAY"]
        self.assertEqual(len(self.run_cli("--create", success=False).splitlines()), 4)
        self.env["DISPLAY"] = "fixture"
        policy = self.root / ".claude/no-advisor.json"
        policy.write_text('{"crossSessionInbound": "accept"}')
        self.run_cli("--create", success=False)
        self.assertEqual(json.loads(self.registry.read_text()), self.record)
        self.assertFalse((self.runtime / "tabs").exists())
        saved = self.base / "saved"
        self.registry.rename(saved)
        self.registry.symlink_to(saved)
        self.run_cli("--manual", "--create", success=False)
        self.assertEqual(json.loads(saved.read_text()), self.record)

    def test_manual_and_missing_tools(self):
        (self.tools / "ptyxis").unlink()
        commands = self.run_cli("--create", success=False).splitlines()
        self.assertEqual(len(commands), 4)
        self.assertEqual(self.run_cli("--create", "--manual").splitlines(), commands)
        self.assertEqual(json.loads(self.registry.read_text()), self.record)
        self.run_cli("--here", success=False)
        processes = []
        try:
            for i, command in enumerate(commands, 1):
                processes.append(subprocess.Popen(["bash", "-c", command], env=self.env, cwd=self.base,
                                                  stdout=subprocess.DEVNULL))
                wait_for(lambda: len(list(self.runtime.glob("*.ready.json"))) == i)
            wait_for(lambda: len(list(self.base.rglob("*.jsonl"))) == 4)
            self.run_cli("--check")
            self.assertEqual(len(self.calls()), 4)
            self.assertFalse((self.runtime / "tabs").exists())
            self.assertNotIn("--create", self.run_cli("--manual", script=self.start))
        finally:
            (self.runtime / "release").touch()
            for process in processes:
                self.assertEqual(process.wait(timeout=5), 0)
        (self.tools / "claude").unlink()
        self.run_cli("--here", "--role", "Director", success=False)

    def test_validation_and_lock_before_allocation(self):
        self.run_cli(success=False)
        with (self.runtime / "sessions.lock").open("w") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            self.run_cli("--create", success=False)
        original = dict(self.roles[3])
        for field, value in (("role", "Director"), ("id", str(uuid.UUID(int=0))),
                             ("id", None), ("name", "wrong-planner"), ("effort", "invalid"),
                             ("model", "bad"), ("permissionMode", "default"),
                             ("unattendedMessaging", "false"), ("isolatedBypass", 1),
                             ("remoteControl", 1), ("advisor", "other")):
            with self.subTest(field=field, value=value):
                self.roles[3] = dict(original, **{field: value})
                self.save()
                self.run_cli("--create", success=False)
                self.assertEqual(json.loads(self.registry.read_text()), self.record)
        self.roles[3] = original
        self.roles[0]["id"] = self.roles[1]["id"] = str(uuid.uuid4())
        self.save()
        self.run_cli("--create", success=False)
        self.assertFalse((self.runtime / "tabs").exists())

    def test_reject_unbound_receipts_and_empty_transcripts(self):
        for role, field in zip(self.roles, ("cwd", "source", "session_id", "transcript_path")):
            self.env["BAD_EVENT"] = field
            self.run_cli("--create", "--role", role["role"], "--timeout", "1", success=False)
            self.run_cli("--create", "--role", role["role"], success=False)
        self.assertEqual(len(self.calls()), 4)
        self.assertFalse(list(self.runtime.glob("*.ready.json")))
        self.close()
        del self.env["BAD_EVENT"]
        self.env["EMPTY"] = "1"
        self.save()
        self.run_cli("--create", "--role", "Director", "--timeout", "1", success=False)
        self.assertEqual(len(list(self.runtime.glob("*.ready.json"))), 1)

    def test_failed_tab_stays_reserved(self):
        self.env["FAIL_TAB"] = "1"
        self.run_cli("--create", "--role", "Planner", success=False)
        path, = self.runtime.glob("*.launch")
        try:
            self.run_cli("--create", "--role", "Planner", success=False)
            self.assertEqual((self.runtime / "tabs").read_text().splitlines(), ["demo-1-planner"])
        finally:
            path.unlink()

    def test_git_layouts(self):
        def git(root, *args, expected=0):
            result = subprocess.run(["git", "-C", root, *args], capture_output=True,
                                    env=dict(HOME=str(self.base), GIT_CONFIG_NOSYSTEM="1"))
            self.assertEqual(result.returncode, expected, result.stderr)
            return result.stdout
        app = self.root / "app repo"
        app.mkdir()
        git(app, "init", "--quiet")
        git(self.root, "rev-parse", "--show-toplevel", expected=128)
        self.assertFalse(git(app, "status", "--porcelain"))
        git(self.root, "init", "--quiet")
        for path in (".runtime/", ".runtime/sessions.json", ".worktrees/", "START_AGENTS.sh"):
            self.assertFalse(git(self.root, "ls-files", "--", path))
            git(self.root, "check-ignore", "--quiet", "--", path)


if __name__ == "__main__":
    unittest.main(verbosity=2)
