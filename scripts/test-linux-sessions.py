#!/usr/bin/env python3
"""Offline end-to-end tests. PATH contains only fixtures and selected interpreters."""
import fcntl
from datetime import datetime, timedelta, timezone
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time
import unittest
import uuid

REPO = Path(__file__).resolve().parents[1]

PTYXIS = r'''#!/usr/bin/env python3
import base64, json, os, shlex, sys
from pathlib import Path

args = sys.argv[1:]
assert args[:4] == ["--tab", "--working-directory", str(Path.cwd()), "--execute"] and len(args) == 5
assert "CLAUDECODE" not in os.environ and "CLAUDE_CODE_SESSION_ID" not in os.environ
cmd = shlex.split(args[4])
assert cmd[1:3] == ["-B", str(Path.cwd() / ".claude/role.py")]
payload = json.loads(base64.urlsafe_b64decode(cmd[3]))
with open(".runtime/tabs", "a") as log:
    print(payload["name"], file=log)
if os.getenv("FAIL_TAB"):
    sys.exit(8)
os.environ["CLAUDE_CODE_SESSION_ID"] = "from-server"
with open(".runtime/terminal.log", "a") as log:
    os.dup2(log.fileno(), 1)
    os.dup2(log.fileno(), 2)
os.execv(cmd[0], cmd)
'''

GDBUS = r'''#!/usr/bin/env python3
import os, sys
from pathlib import Path

if sys.argv[1] == "introspect":
    print("node 1 {")
    if os.getenv("EXTRA_WINDOW"):
        print("node 2 {")
elif sys.argv[-1] == "org.freedesktop.DBus":
    print("(uint32 1,)")
else:
    app, pid = Path(".runtime/owner").read_text().split()
    assert app == sys.argv[-1]
    print("(uint32 %s,)" % ("1" if os.getenv("WRONG_OWNER") else pid))
'''

GHOSTTY = r'''#!/usr/bin/env python3
import json, os, shlex, socket, subprocess, sys
from pathlib import Path

if sys.argv[1:] == ["--version"]:
    print("Ghostty " + os.getenv("VERSION", "1.4.0"))
    print("  - app runtime   : " + os.getenv("RUNTIME", "gtk"))
    sys.exit(0)
args = sys.argv[1:]
assert not any(a.startswith("--surface-id") for a in args)
cold = args[0] != "+new-tab"
if not cold:
    args.pop(0)
titles = [arg for arg in args if arg == "--title" or arg.startswith("--title=")]
app, cwd, *cmd = [arg for arg in args if arg not in titles]
assert cwd == "--working-directory=" + str(Path.cwd())
assert app.startswith("--class=org.maps.Window")
with open(".runtime/tabs", "a") as log:
    print(json.dumps(dict(cold=cold, titles=titles)), file=log)
address = "\0" + app
with socket.socket(socket.AF_UNIX, socket.SOCK_DGRAM) as sock:
    if not cold:
        assert cmd[:4] == ["-e", "/usr/bin/env", "-C", str(Path.cwd())]
        sock.sendto(json.dumps(cmd[4:]).encode(), address)
        sys.exit(0)
    assert cmd[0] == "--gtk-single-instance=true" and cmd[1].startswith("--initial-command=direct:")
    Path(".runtime/owner").write_text(app.split("=")[1] + " " + str(os.getpid()))
    sock.bind(address)
    sock.settimeout(.1)
    with open(".runtime/terminal.log", "a") as log:
        def launch(argv):
            return subprocess.Popen(argv, stdout=log, stderr=log)
        children = [launch(shlex.split(cmd[1].split(":", 1)[1]))]
        while any(child.poll() is None for child in children):
            try:
                children.append(launch(json.loads(sock.recv(65536))))
            except socket.timeout:
                pass
'''


HERDR = r'''#!/usr/bin/env python3
import json, os, shlex, subprocess, sys
from pathlib import Path

args = sys.argv[1:]
log = Path(".runtime/herdr")
calls = [json.loads(line) for line in log.read_text().splitlines()] if log.exists() else []
with log.open("a") as stream:
    print(json.dumps(args), file=stream)
tabs = sum(call[:2] == ["tab", "create"] for call in calls)
panes = tabs + sum(call[:2] == ["pane", "split"] for call in calls)
root = str(Path.cwd())
pane = dict(workspace_id="w1", tab_id=f"w1:t{tabs+1}", pane_id=f"w1:p{panes+1}", cwd=root)
result = dict(type="ok")
if args == ["pane", "current", "--current"]:
    pane.update(tab_id="w1:t1", pane_id="w1:p1")
    if os.getenv("MISMATCH"):
        pane["pane_id"] = "w1:p9"
    result = dict(type="pane_current", pane=pane)
elif args[:2] == ["tab", "create"]:
    assert args[2:7] == ["--workspace", "w1", "--cwd", root, "--label"] and args[8:] == ["--no-focus"]
    pane["tab_id"] = f"w1:t{tabs+2}"
    pane["pane_id"] = f"w1:p{panes+2}"
    tab = dict(workspace_id="w1", tab_id=pane["tab_id"], label=args[7], pane_count=1)
    result = dict(type="tab_created", tab=tab, root_pane=pane)
elif args[:2] == ["pane", "split"]:
    assert args[2] == "--pane" and args[4] == "--direction" and args[6:] == ["--cwd", root, "--no-focus"]
    if os.getenv("BAD_SPLIT"):
        pane["tab_id"] = "w1:t1"
    pane["pane_id"] = f"w1:p{panes+2}"
    result = dict(type="pane_created", pane=pane)
elif args[:2] == ["pane", "rename"]:
    assert len(args) == 4 and args[2] != "w1:p1"
else:
    assert args[:2] == ["pane", "run"] and len(args) == 4 and args[2] != "w1:p1"
    if os.getenv("FAIL_RUN"):
        sys.exit(8)
    prefix, *cmd = shlex.split(args[3])
    assert prefix == "exec"
    assert cmd[1:3] == ["-B", str(Path.cwd() / ".claude/role.py")]
    with open(".runtime/terminal.log", "a") as log:
        subprocess.Popen(cmd, stdout=log, stderr=log)
    sys.exit(0)  # pane run may succeed without a JSON response.
print(json.dumps(dict(result=result)))
'''

CLAUDE = r'''#!/usr/bin/env python3
import json, os, subprocess, sys, time, uuid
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
if os.getenv("WAIT_FOR_OWNER") and session["role"] == "Director":
    time.sleep(1.4)
    assert len((runtime / "tabs").read_text().splitlines()) == 1
if os.getenv("BAD_EVENT"):
    event[os.environ["BAD_EVENT"]] = "wrong"
subprocess.run(command, input=json.dumps(event, ensure_ascii=False).encode(), check=True)
time.sleep(0.05)
if os.getenv("EVIDENCE"):
    def entry(role, content):
        return dict(type=role, sessionId=sid, cwd=str(root), uuid=str(uuid.uuid4()),
                    message=dict(role=role, content=content),
                    permissionMode=args[args.index("--permission-mode")+1])
    with transcript.open("a") as stream:
        if args[0] == "--session-id":
            print(json.dumps(dict(type="custom-title", customTitle=session["name"], sessionId=sid)), file=stream)
            prompt = entry("user", args[-1])
            print(json.dumps(prompt), file=stream)
            reply = entry("assistant", [dict(type="text", text="ready")])
            print(json.dumps(dict(reply, parentUuid=prompt["uuid"])), file=stream)
        else:
            print(json.dumps(entry("user", "resumed")), file=stream)
elif not os.getenv("EMPTY"):
    transcript.write_text("fixture\n")
for _ in range(600):
    if (runtime / "release").exists() or (runtime / ("release-" + sid)).exists():
        sys.exit(0)
    time.sleep(0.05)
sys.exit(9)
'''


CODEX = r'''#!/usr/bin/env python3
import json, os, sys
from pathlib import Path

assert sys.argv[1:] == ["app-server"]
store = Path(os.environ["CODEX_STORE"])
state = json.loads(store.read_text())
for line in sys.stdin:
    request = json.loads(line)
    method, params = request["method"], request.get("params")
    if "id" not in request:
        continue
    result = {}
    print(json.dumps(dict(method="notice", params={})))
    if method == "config/read":
        user = dict(name=dict(type="user"), version=str(len(state)), config=dict(projects=state) if state else {})
        result = dict(layers=[dict(name=dict(type="system"), version="0", config={}), user])
    elif method == "config/value/write":
        assert params["expectedVersion"] == str(len(state)) and params["mergeStrategy"] == "replace"
        if os.getenv("REJECT"):
            print(json.dumps(dict(id=request["id"], error=dict(code=1, message="conflict"))), flush=True)
            continue
        head, tail = "projects.", ".trust_level"
        assert params["keyPath"].startswith(head) and params["keyPath"].endswith(tail)
        state[json.loads(params["keyPath"][len(head):-len(tail)])] = dict(trust_level=params["value"])
        store.write_text(json.dumps(state))
    print(json.dumps(dict(id=request["id"], result=result)), flush=True)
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
        for name, source in (("claude", CLAUDE), ("ptyxis", PTYXIS), ("ghostty", GHOSTTY),
                             ("gdbus", GDBUS), ("herdr", HERDR)):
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
        self.record = json.loads(re.search(r"```json\n(.*?)```", instructions, re.S)[1])
        self.recommended = {k: v for k, v in self.record.items() if k != "sessions"}
        # Exercise the default backend with a registry that predates terminal settings.
        for field in ("terminal", "herdr", "layout"):
            self.record.pop(field, None)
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
        self.run_cli("--write-start")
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

    def verify(self, status, *args):
        result = subprocess.run([self.start, "--verify", *args], cwd=self.base, env=self.env,
                                capture_output=True, text=True, timeout=10)
        self.assertEqual(result.returncode, status, result.stdout + result.stderr)
        return result.stdout

    def evidence_project(self, messaging=False):
        self.record.update(self.recommended)
        for role in self.roles:
            role.update(unattendedMessaging=messaging)
        self.save()
        self.env.update(EVIDENCE="1")
        self.run_cli("--create", "--timeout", "4")
        self.roles = json.loads(self.registry.read_text())["sessions"]
        return [Path(json.loads((self.runtime / (s["id"] + ".ready.json")).read_text())["transcript"])
                for s in self.roles]

    def test_verify_live_evidence_and_resume(self):
        paths = self.evidence_project()
        self.assertIn("PASS window", self.verify(1))
        self.close()
        self.run_cli(script=self.start)
        self.assertEqual(self.verify(1).count("PASS"), 13)
        self.env["EXTRA_WINDOW"] = "1"
        self.assertIn("FAIL window", self.verify(2))
        del self.env["EXTRA_WINDOW"]
        with paths[0].open("a") as stream:
            print(json.dumps(dict(type="user", sessionId=self.roles[0]["id"], cwd=str(self.root),
                                  permissionMode="default", message=dict(role="user", content="test"))),
                  file=stream)
        self.assertIn("FAIL Director", self.verify(2))
        self.run_cli("--check")
        self.assertEqual(len(self.calls()), 8)
        paths[1].write_text(paths[1].read_text().replace("ready", "other", 1))
        self.assertIn("FAIL Orchestrator: Transcript history changed", self.verify(2))

    def test_verify_legacy_receipt_and_existing_script(self):
        original = self.start.read_bytes()
        self.evidence_project()
        receipt = self.runtime / (self.roles[0]["id"] + ".ready.json")
        data = json.loads(receipt.read_text())
        del data["offset"], data["source"]
        receipt.write_text(json.dumps(data))
        self.assertIn("UNKNOWN Director: Missing launch boundary", self.verify(1))
        self.run_cli("--check", script=self.start)
        self.assertEqual(original, self.start.read_bytes())
        self.assertEqual(len(self.calls()), 4)

    def test_verify_read_only_and_identity(self):
        paths = self.evidence_project()
        before = {p: p.read_bytes() for p in self.runtime.iterdir()}
        self.assertIn("PASS window", self.run_cli("--verify", success=False))
        self.assertEqual(before, {p: p.read_bytes() for p in self.runtime.iterdir()})
        lease = self.runtime / (self.roles[0]["id"] + ".launch")
        lines = lease.read_text().splitlines()
        lines[1] = str(os.getpid())
        lease.write_text("\n".join(lines) + "\n")
        self.assertIn("FAIL Director", self.verify(2))
        lease.write_bytes(before[lease])
        rows = [json.loads(line) for line in paths[1].read_text().splitlines()]
        for field, value in (("sessionId", self.roles[0]["id"]), ("cwd", str(self.base))):
            original = rows[1][field]
            rows[1][field] = value
            paths[1].write_text("".join(json.dumps(row) + "\n" for row in rows))
            self.assertIn("FAIL Orchestrator", self.verify(2))
            rows[1][field] = original
        rows[1].pop("uuid")
        paths[1].write_text("".join(json.dumps(row) + "\n" for row in rows))
        self.assertIn("UNKNOWN Orchestrator: initial ready", self.verify(1))
        rows[2]["parentUuid"] = "different"
        rows[1]["uuid"] = "initial"
        paths[1].write_text("".join(json.dumps(row) + "\n" for row in rows))
        self.assertIn("UNKNOWN Orchestrator: initial ready", self.verify(1))
        with paths[1].open("a") as stream:
            stream.write('{"type":"user"')
        self.assertIn("UNKNOWN Orchestrator: Incomplete", self.verify(1))

    def test_verify_missing_and_unrelated_ready(self):
        paths = self.evidence_project()
        rows = [json.loads(line) for line in paths[1].read_text().splitlines()]
        rows[1].pop("permissionMode")
        rows[2].pop("permissionMode")
        rows[2]["message"]["content"] = "not ready"
        rows.append(dict(rows[1], message=dict(role="user", content="unrelated")))
        rows.append(dict(rows[2], message=dict(role="assistant", content="ready")))
        paths[1].write_text("".join(json.dumps(row) + "\n" for row in rows))
        output = self.verify(1)
        self.assertEqual(output.count("UNKNOWN Orchestrator"), 2)
        self.run_cli("--check")
        self.run_cli("--verify", "--create", success=False)
        self.run_cli("--verify", "--role", "Director", success=False)

    def test_verify_directed_fresh_exchanges(self):
        paths = self.evidence_project(messaging=True)
        challenge = str(uuid.uuid4())
        args = ("--challenge", challenge)
        self.verify(1)
        now = datetime.now(timezone.utc)
        director = self.roles[0]

        def deliver(index, sender, payload, stamp, **fields):
            body = (f'<cross-session-message from-session="{sender["id"]}" from-name="{sender["name"]}">'
                    f'\n{payload}\n</cross-session-message>')
            row = dict(type="user", sessionId=self.roles[index]["id"], cwd=str(self.root),
                       permissionMode=("bypassPermissions", "default", "plan", "plan")[index],
                       timestamp=stamp.isoformat(), uuid=str(uuid.uuid4()), origin={"kind": "cross-session"},
                       message=dict(role="user", content=body))
            with paths[index].open("a") as stream:
                print(json.dumps(dict(row, **fields)), file=stream)

        for index, peer in enumerate(self.roles[1:], 1):
            tag = f"{challenge} {peer['name']}"
            request, reply = "verify request " + tag, "verify reply " + tag
            deliver(index, director, request, now - timedelta(minutes=11))
            deliver(index, peer, request, now)
            deliver(index, dict(director, name=peer["name"]), request, now)
            deliver(index, dict(director, id=peer["id"]), request, now)
            deliver(index, director, request, now, isMeta=True, origin=None)
            deliver(index, director, request, now, uuid=None)
            deliver(index, director, request, now, timestamp="unknown")
            deliver(index, director, request, now, origin={"kind": "user"})
            deliver(index, director, request, now, type="assistant")
            deliver(index, director, request + " unrelated", now)
            deliver(0, peer, reply, now)
            self.assertIn("UNKNOWN Director <-> " + peer["role"], self.verify(1, *args))
            deliver(index, director, request, now - timedelta(seconds=1))
        self.assertEqual(self.verify(0, *args).count("fresh directed"), 3)
        self.verify(1, "--challenge", str(uuid.uuid4()))
        deliver(0, peer, reply, now)
        self.assertIn("duplicate", self.verify(2, *args))
        self.close()
        self.run_cli(script=self.start)
        self.assertEqual(self.verify(1, *args).count("UNKNOWN Director <->"), 3)

    def ghostty_tabs(self):
        return [json.loads(line) for line in (self.runtime / "tabs").read_text().splitlines()]

    def test_ghostty_tabs_and_version_gate(self):
        self.record.update(terminal="ghostty")
        self.save()
        for version, runtime in (("1.3.9", "gtk"), ("1.4.0", "none"), ("unknown", "gtk")):
            self.env.update(VERSION=version, RUNTIME=runtime)
            self.assertEqual(len(self.run_cli("--create", success=False).splitlines()), 4)
            self.assertEqual(json.loads(self.registry.read_text()), self.record)
        # A malformed inherited ID must not reach Ghostty.
        self.env.update(VERSION="1.4.0-2.fc45", RUNTIME=".gtk", GHOSTTY_SURFACE_ID="junk")
        self.run_cli("--create", "--timeout", "4")
        for index, tab in enumerate(self.ghostty_tabs()):
            with self.subTest(role=self.roles[index]["role"]):
                self.assertEqual(tab, dict(cold=index == 0, titles=[]))
        self.run_cli("--check")
        self.assertEqual(len(self.ghostty_tabs()), 4)
        roles = json.loads(self.registry.read_text())["sessions"]
        self.assertEqual([args[:4] for args in self.calls()],
                         [["--session-id", role["id"], "-n", role["name"]] for role in roles])

    def test_ghostty_ignores_caller_and_waits_for_owner(self):
        self.assertEqual(self.recommended, dict(terminal="ghostty", herdr=False, layout="tabs"))
        (self.tools / "ptyxis").unlink()
        self.record.update(self.recommended)
        self.save()
        surface = "0xb7c69321bea844f4"
        self.env.update(GHOSTTY_SURFACE_ID=surface, WAIT_FOR_OWNER="1")
        self.run_cli("--create", "--timeout", "1")
        self.run_cli(script=self.start)
        for failure in ("WRONG_OWNER", "EXTRA_WINDOW"):
            self.env[failure] = "1"
            self.assertIn("--here", self.run_cli(success=False))
            del self.env[failure]
        self.assertEqual(len(self.ghostty_tabs()), 4)
        self.run_cli("--check")

    def test_ghostty_recovers_one_role_in_existing_window(self):
        self.record.update(self.recommended)
        self.save()
        self.run_cli(script=self.start)
        owner = (self.runtime / "owner").read_text()
        sid = json.loads(self.registry.read_text())["sessions"][1]["id"]
        release = self.runtime / ("release-" + sid)
        release.touch()
        wait_for(lambda: not (self.runtime / (sid + ".launch")).exists())
        release.unlink()
        self.run_cli("--role", "Orchestrator")
        self.run_cli("--check")
        self.assertEqual((self.runtime / "owner").read_text(), owner)
        self.assertEqual(len(self.calls()), 5)
        initial, = [args for args in self.calls()[:4] if args[1] == sid]
        self.assertEqual(self.calls()[-1], ["--resume", sid, *initial[4:-1]])
        self.assertEqual(self.ghostty_tabs()[-1], dict(cold=False, titles=[]))

    def test_script_before_start_and_collision(self):
        self.assertEqual(self.start.stat().st_mode & 0o777, 0o700)
        self.assertFalse((self.runtime / "tabs").exists())
        self.env["FAIL_TAB"] = "1"
        self.run_cli(script=self.start, success=False)
        self.assertTrue(self.start.is_file())
        self.assertEqual(sum("id" in r for r in json.loads(self.registry.read_text())["sessions"]), 1)
        path, = self.runtime.glob("*.launch")
        path.unlink()
        self.start.write_text("custom")
        self.run_cli("--write-start", success=False)
        self.assertEqual(self.start.read_text(), "custom")

    def test_preview_and_missing_bus(self):
        self.record.update(self.recommended)
        self.save()
        preview = self.run_cli("--preview", script=self.start)
        self.assertEqual([line.split()[3] for line in preview.splitlines()],
                         ["bypassPermissions", "default", "plan", "plan"])
        self.assertFalse((self.runtime / "tabs").exists())
        (self.tools / "gdbus").unlink()
        self.assertIn("--here", self.run_cli("--create", success=False))
        self.assertEqual(json.loads(self.registry.read_text()), self.record)

    def herdr_context(self):
        self.env.update(HERDR_ENV="1", HERDR_SOCKET_PATH=str(self.base / "fixture.sock"),
                        HERDR_WORKSPACE_ID="w1", HERDR_TAB_ID="w1:t1", HERDR_PANE_ID="w1:p1")
        del self.env["DISPLAY"]
        self.record.update(terminal="ghostty", herdr=True)
        self.save()

    def herdr_calls(self):
        return [json.loads(line) for line in (self.runtime / "herdr").read_text().splitlines()]

    def test_herdr_grid(self):
        self.herdr_context()
        self.run_cli("--create", "--timeout", "4")
        self.run_cli("--check")
        self.run_cli()
        calls = self.herdr_calls()
        self.assertEqual([call[7] for call in calls if call[:2] == ["tab", "create"]], ["demo-1"])
        self.assertEqual([(call[3], call[5]) for call in calls if call[:2] == ["pane", "split"]],
                         [("w1:p2", "right"), ("w1:p2", "down"), ("w1:p3", "down")])
        self.assertEqual([call[2:] for call in calls if call[:2] == ["pane", "rename"]],
                         [[f"w1:p{i}", role["name"]] for i, role in enumerate(self.roles, 2)])
        self.assertEqual([call[2] for call in calls if call[:2] == ["pane", "run"]],
                         ["w1:p2", "w1:p3", "w1:p4", "w1:p5"])
        self.assertEqual(len(self.calls()), 4)

    def test_switch_from_legacy_tabs_to_herdr(self):
        self.run_cli("--create", "--timeout", "4")
        self.close()
        self.record = json.loads(self.registry.read_text())
        self.herdr_context()
        self.run_cli(script=self.start)
        self.run_cli("--check")
        resumed = self.calls()[4:]
        self.assertEqual(len(resumed), 4)
        self.assertCountEqual([args[:2] for args in resumed],
                              [["--resume", role["id"]] for role in self.record["sessions"]])
        self.assertTrue(all("-n" not in args and "ready." not in args[-1] for args in resumed))
        self.assertEqual(json.loads(self.registry.read_text()), self.record)

    def test_herdr_tabs(self):
        self.herdr_context()
        self.record.update(layout="tabs")
        self.save()
        self.run_cli("--create", "--timeout", "4")
        self.assertEqual([call[7] for call in self.herdr_calls() if call[:2] == ["tab", "create"]],
                         [role["name"] for role in self.roles])
        self.assertFalse(any(call[:2] == ["pane", "split"] for call in self.herdr_calls()))

    def test_herdr_context_and_wrong_tab(self):
        self.record.update(herdr=True)
        self.save()
        self.assertEqual(len(self.run_cli("--create", success=False).splitlines()), 4)
        self.assertFalse((self.runtime / "herdr").exists())
        self.herdr_context()
        self.env.update(MISMATCH="1")
        self.run_cli("--create", success=False)
        self.assertEqual(self.herdr_calls(), [["pane", "current", "--current"]])
        self.assertEqual(json.loads(self.registry.read_text()), self.record)
        del self.env["MISMATCH"]
        self.env.update(BAD_SPLIT="1")
        self.run_cli("--create", "--timeout", "4", success=False)
        self.assertEqual(self.herdr_calls()[-1][:2], ["pane", "split"])
        self.assertEqual(len(self.calls()), 1)
        self.assertEqual(["id" in role for role in json.loads(self.registry.read_text())["sessions"]],
                         [True, False, False, False])

    def test_manual_precedence_and_invalid_configuration(self):
        for settings in (dict(terminal="manual"), dict(herdr=True, layout="manual"),
                         dict(terminal="unknown"), dict(herdr=1), dict(layout="grid")):
            self.record.update(terminal="ptyxis", herdr=False, layout="tabs")
            self.record.update(settings)
            self.save()
            commands = self.run_cli("--create", "--manual")
            self.assertEqual(self.run_cli("--create", success="manual" in settings.values()), commands)
            self.assertEqual(json.loads(self.registry.read_text()), self.record)
        self.assertFalse((self.runtime / "tabs").exists())
        self.assertFalse((self.runtime / "herdr").exists())

    def test_herdr_uncertain_dispatch_stays_reserved(self):
        self.herdr_context()
        self.env.update(FAIL_RUN="1")
        self.assertEqual(self.run_cli("--create", success=False), "")
        path, = self.runtime.glob("*.launch")
        try:
            self.assertEqual(self.herdr_calls()[-1][:2], ["pane", "run"])
            self.run_cli("--create", success=False)
            self.assertEqual(self.herdr_calls()[-1], ["pane", "current", "--current"])
            self.assertTrue(path.exists())
            self.assertFalse((self.runtime / "calls").exists())
        finally:
            path.unlink()

    def test_codex_trust(self):
        store = self.base / "codex.json"
        other = {"/other": {"trust_level": "trusted"}}
        store.write_text(json.dumps(other))
        codex = self.tools / "codex"
        codex.write_text(CODEX)
        codex.chmod(0o755)

        def trust(*args, **env):
            return subprocess.run([sys.executable, "-B", str(self.root / ".claude/trust.py"), *args],
                                  env=dict(os.environ, PATH=str(self.tools), CODEX_STORE=str(store), **env),
                                  text=True, capture_output=True)

        self.assertEqual(trust("--check").returncode, 1)
        self.assertNotEqual(trust(REJECT="1").returncode, 0)
        self.assertEqual(json.loads(store.read_text()), other)
        for _ in range(2):
            result = trust()
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(json.loads(store.read_text()),
                             {**other, str(self.root): {"trust_level": "trusted"}})
        self.assertEqual(trust("--check").returncode, 0)
        declined = json.dumps({str(self.root): {"trust_level": "untrusted"}})
        store.write_text(declined)
        self.assertEqual(trust().returncode, 1)
        self.assertEqual(store.read_text(), declined)
        codex.unlink()
        self.assertIn("Choose Trust", trust().stderr)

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
