#!/usr/bin/env python3
"""Create or resume the registered Claude sessions from their project root."""
import argparse
import base64
import fcntl
import json
import os
from pathlib import Path
import re
import shlex
import shutil
import subprocess
import sys
import tempfile
import time
import uuid

ROOT = Path(__file__).resolve().parent.parent
RUNTIME = ROOT / ".runtime"
REGISTRY = RUNTIME / "sessions.json"
ROLES = ("Director", "Orchestrator", "Reviewer", "Planner")


def require(condition, message):
    if not condition:
        raise ValueError(message)


def atomic_write(path, data):
    temp = tempfile.NamedTemporaryFile(dir=RUNTIME, mode="w", encoding="utf-8", delete=False)
    try:
        with temp:
            json.dump(data, temp, ensure_ascii=False, indent=2)
            temp.write("\n")
        os.replace(temp.name, path)
    finally:
        Path(temp.name).unlink(missing_ok=True)


def read_json(path):
    require(not path.is_symlink() and path.is_file(), f"Expected a regular file: {path}")
    value = json.loads(path.read_text(encoding="utf-8-sig"))
    require(isinstance(value, dict), f"Expected a JSON object: {path}")
    return value


def validate(record, create):
    sessions = record.get("sessions")
    require(isinstance(sessions, list) and len(sessions) == 4, "Expected four sessions.")
    roles, ids, slug = set(), set(), None
    for s in sessions:
        require(isinstance(s, dict) and all(isinstance(s.get(k), str) for k in
                ("role", "name", "model", "effort", "permissionMode")), "Invalid session fields.")
        role = s["role"]
        require(role in ROLES and role not in roles, "Unexpected or repeated role.")
        roles.add(role)
        match = re.fullmatch(r"([a-z0-9]+(?:-[a-z0-9]+)*)-" + role.lower(), s["name"])
        require(match and slug in (None, match[1]), f"Invalid or inconsistent name for {role}.")
        slug = match[1]
        require(s["model"] in ("sonnet", "opus", "haiku", "fable") and
                s["effort"] in ("low", "medium", "high", "xhigh", "max"), "Invalid model or effort.")
        modes = {"default", "bypassPermissions"}
        if role == "Planner":
            modes = {"plan"}
        if role == "Reviewer":
            modes.add("plan")  # Force legacy choices back to plan when launching.
        require(s["permissionMode"] in modes, f"Invalid permission mode for {role}.")
        for key in ("isolatedBypass", "unattendedMessaging", "remoteControl"):
            require(key not in s or isinstance(s[key], bool), f"Invalid {key}.")
        require(s.get("advisor", "opus") == "opus", "Invalid legacy advisor.")
        if create and "id" not in s:
            continue
        value = s.get("id")
        require(isinstance(value, str), f"Missing or invalid ID for {role}.")
        uid = uuid.UUID(value)
        require(uid.int and str(uid) == value.lower() and uid not in ids, "Invalid or repeated ID.")
        ids.add(uid)
    return sessions


def profile():
    return Path(os.environ.get("CLAUDE_CONFIG_DIR") or Path.home() / ".claude").resolve()


def transcript_ok(path, sid):
    if not isinstance(path, str):
        return False
    file = Path(path)
    return (file.is_absolute() and str(file.resolve()) == path and file.name == sid + ".jsonl"
            and file.parent.parent == profile() / "projects" and file.is_file() and file.stat().st_size > 0)


def receipt(s):
    path = RUNTIME / (s["id"] + ".ready.json")
    if not path.exists() and not path.is_symlink():
        return {}
    data = read_json(path)
    if (data.get("token") and data.get("root") == str(ROOT) and data.get("name") == s["name"] and
            transcript_ok(data.get("transcript"), s["id"])):
        return data
    return {}


def launch_state(path, token):
    """Only a matching receipt plus the wrapper's lock proves a live start."""
    if not path.exists() and not path.is_symlink():
        return "absent"
    require(path.is_file() and not path.is_symlink(), f"Invalid reservation: {path}")
    with path.open() as stream:
        try:
            fcntl.flock(stream, fcntl.LOCK_EX | fcntl.LOCK_NB)
            locked = False
        except BlockingIOError:
            locked = True
        lines = stream.read().splitlines()
        if not token or not lines or token != lines[0]:
            return "pending"
        if locked:
            return "live"
        # A terminal can kill the wrapper before its child. Check only that child.
        if len(lines) == 2 and lines[1].isdigit() and 0 < int(lines[1]) < 2**31:
            try:
                os.kill(int(lines[1]), 0)
            except ProcessLookupError:
                return "closed"
        return "pending"


def settings_file(s):
    return "unattended-no-advisor.json" if s.get("unattendedMessaging") else "no-advisor.json"


def arguments(s, new):
    role = s["role"]
    mode = "plan"
    if role in ("Director", "Orchestrator"):
        mode = s["permissionMode"] if s.get("isolatedBypass") else "default"
    args = ["--session-id" if new else "--resume", s["id"]]
    if new:
        args.extend(["-n", s["name"]])
    if role == "Director" and s.get("remoteControl"):
        args.extend(["--remote-control", s["name"]])
    args.extend(["--model", s["model"], "--effort", s["effort"], "--permission-mode", mode,
                 "--settings", ".claude/" + settings_file(s)])
    if new:
        args.append(f"You are the {role}. Read docs/roles/{role.lower()}.md, then reply with one word: ready.")
    return args


def clean_environment():
    if os.environ.get("CLAUDECODE"):
        for key in ("NO_COLOR", "GIT_TERMINAL_PROMPT"):
            os.environ.pop(key, None)
    for key in ("CLAUDECODE", "CLAUDE_PID", "CLAUDE_EFFORT", "STARTER_LAUNCH",
                "CLAUDE_CODE_ENTRYPOINT", "CLAUDE_CODE_EXECPATH", "CLAUDE_CODE_SESSION_ID",
                "CLAUDE_CODE_SESSION_ATTENDED", "CLAUDE_CODE_CHILD_SESSION", "CLAUDE_CODE_CHILD_NOTES_DIR",
                "CLAUDE_CODE_BRIDGE_SESSION_ID", "CLAUDE_CODE_MESSAGING_SOCKET",
                "CLAUDE_CODE_MESSAGING_TOKEN", "CLAUDE_CODE_STARTER_READS_FOLDER_SETTINGS"):
        os.environ.pop(key, None)


def probe(*args):
    try:
        result = subprocess.run(args, capture_output=True, text=True, timeout=5, check=True)
    except (OSError, subprocess.SubprocessError, UnicodeError):
        raise ValueError(f"{args[0]} command failed: {' '.join(args[1:3])}")
    return result.stdout


def herdr(*args):
    response = json.loads(probe("herdr", *args))
    require(isinstance(response, dict) and "error" not in response and
            isinstance(response.get("result"), dict), "Invalid Herdr response.")
    return response["result"]


class Herdr:
    """Use only the inherited server and IDs returned for newly created panes."""

    def __init__(self, layout):
        self.layout = layout
        self.workspace = os.getenv("HERDR_WORKSPACE_ID", "")
        self.caller = os.getenv("HERDR_PANE_ID")
        self.tab = os.getenv("HERDR_TAB_ID")
        self.panes = []
        require(shutil.which("herdr") and os.getenv("HERDR_ENV") == "1" and
                os.path.isabs(os.getenv("HERDR_SOCKET_PATH", "")) and
                re.fullmatch(r"w[0-9]+", self.workspace) and
                re.fullmatch(self.workspace + r":p[0-9]+", self.caller or "") and
                re.fullmatch(self.workspace + r":t[0-9]+", self.tab or ""),
                "Run inside a Herdr pane with its inherited session context.")
        current = herdr("pane", "current", "--current").get("pane")
        require(isinstance(current, dict) and current.get("workspace_id") == self.workspace and
                current.get("tab_id") == self.tab and current.get("pane_id") == self.caller,
                "Herdr caller mismatch.")

    def prepare(self, name):
        if not self.panes:
            label = name.rsplit("-", 1)[0] if self.layout == "grid" else name
            result = herdr("tab", "create", "--workspace", self.workspace, "--cwd", str(ROOT),
                           "--label", label, "--no-focus")
            tab = result.get("tab")
            require(isinstance(tab, dict) and tab.get("workspace_id") == self.workspace and
                    tab.get("label") == label and tab.get("pane_count") == 1 and
                    re.fullmatch(self.workspace + r":t[0-9]+", str(tab.get("tab_id"))) and
                    tab["tab_id"] != self.tab, "Invalid new Herdr tab.")
            self.tab = tab["tab_id"]
            self.add_pane(result.get("root_pane"))
        elif self.layout == "grid":
            # Top left, top right, bottom left, bottom right.
            index, direction = ((0, "right"), (0, "down"), (1, "down"))[len(self.panes) - 1]
            result = herdr("pane", "split", "--pane", self.panes[index], "--direction", direction,
                           "--cwd", str(ROOT), "--no-focus")
            self.add_pane(result.get("pane"))
        pane = self.panes[-1]
        herdr("pane", "rename", pane, name)
        if self.layout == "tabs":
            self.panes.clear()
        return pane

    def add_pane(self, pane):
        require(isinstance(pane, dict) and pane.get("workspace_id") == self.workspace and
                pane.get("tab_id") == self.tab and pane.get("cwd") == str(ROOT) and
                re.fullmatch(self.workspace + r":p[0-9]+", str(pane.get("pane_id"))) and
                pane["pane_id"] != self.caller and pane["pane_id"] not in self.panes,
                "Invalid new Herdr pane.")
        self.panes.append(pane["pane_id"])


def backend(record):
    # Registries from before terminal selection used Ptyxis. Keep their behavior.
    terminal = record.get("terminal", "ptyxis")
    enabled = record.get("herdr", False)
    layout = record.get("layout", "grid" if enabled else "tabs")
    require(terminal in ("ptyxis", "ghostty", "manual") and isinstance(enabled, bool) and
            layout in ("tabs", "grid", "manual"), "Invalid terminal, herdr or layout.")
    if terminal == "manual" or layout == "manual":
        return None
    if enabled:
        return Herdr(layout)
    require(layout == "tabs", "Grid layout requires Herdr.")
    require(shutil.which(terminal) and (os.getenv("DISPLAY") or os.getenv("WAYLAND_DISPLAY")),
            f"{terminal} or graphical display unavailable.")
    if terminal == "ghostty":
        version = probe("ghostty", "--version")
        match = re.search(r"(?m)^Ghostty (\d+)\.(\d+)\.\d+\b", version)
        require(match and tuple(map(int, match.groups())) >= (1, 4) and
                re.search(r"(?im)^\s*-?\s*app runtime\s*:\s*\.?gtk\s*$", version),
                "Ghostty tabs require GTK and Ghostty 1.4 or newer.")
    return terminal


def open_tab(terminal, name, command, path, token, timeout):
    # Ptyxis accepts a single shell-quoted command with --execute. Its '--'
    # command form may start a standalone instance instead of using the active window.
    if terminal == "ghostty":
        # A running Ghostty surface can override --working-directory.
        args = ["ghostty", "+new-tab", "--title=" + name, "--working-directory=" + str(ROOT)]
        # Stay in the caller's window if focus moves. Ghostty falls back to the
        # focused window for an unknown ID but rejects a malformed one.
        surface = os.getenv("GHOSTTY_SURFACE_ID", "")
        if re.fullmatch(r"0x[0-9a-fA-F]{1,16}", surface):
            args.append("--surface-id=" + surface)
        args += ["-e", "/usr/bin/env", "-C", str(ROOT), *command]
    else:
        args = ["ptyxis", "--tab", "--title", name, "--working-directory", str(ROOT),
                "--execute", shlex.join(command)]
    process = subprocess.Popen(args, cwd=ROOT)
    # Give each tab time to claim its reservation before requesting the next.
    deadline = time.monotonic() + min(timeout, 5)
    while time.monotonic() < deadline and not process.poll():
        if launch_state(path, token) in ("live", "absent"):
            break
        time.sleep(0.05)
    return process


def manual_commands(options, sessions):
    for s in sessions:
        command = ["python3", ".claude/sessions.py", "--here", "--role", s["role"]]
        if options.create:
            command.append("--create")
        if options.transcript:
            command += ["--transcript", options.transcript]
        print(f"cd -- {shlex.quote(str(ROOT))} && {shlex.join(command)}")


def start(s, new, options, terminal, record):
    sid = s["id"]
    path = RUNTIME / (sid + ".launch")
    previous = receipt(s)
    state = launch_state(path, previous.get("token"))
    if state == "live":
        print(s["role"], "is already open.")
        return None
    require(not options.check, f"{s['role']} is not confirmed live.")
    require(state != "pending", f"Unresolved launch. Check the terminal and {path} before recovery.")
    history = previous.get("transcript")
    if not new:
        binding = RUNTIME / (sid + ".ready.json")
        if options.transcript and not binding.exists():
            history = options.transcript
        require(transcript_ok(history, sid) and options.transcript in (None, history),
                f"No verified transcript for {s['role']}. See ASK_ME.md.")
    if state == "closed":
        path.unlink()
    token = str(uuid.uuid4())
    data = dict(root=str(ROOT), name=s["name"], token=token, transcript=history,
                profile=str(profile()), claude=str(Path(shutil.which("claude")).absolute()),
                arguments=arguments(s, new))
    encoded = base64.urlsafe_b64encode(json.dumps(data).encode()).decode()
    command = [sys.executable, "-B", str(ROOT / ".claude/role.py"), encoded]
    if isinstance(terminal, Herdr):
        require(not any(ord(c) < 32 or ord(c) == 127 for c in shlex.join(command)),
                "Unsafe control character in Herdr command.")
        pane = terminal.prepare(s["name"])
        # Persist only roles whose panes are ready for dispatch. A failed split
        # leaves the remaining roles eligible for --create.
        if new:
            atomic_write(REGISTRY, record)
    # Reserve before dispatch, including when a terminal appears after the deadline.
    with os.fdopen(os.open(path, os.O_CREAT | os.O_EXCL | os.O_WRONLY, 0o600), "w") as stream:
        stream.write(token + "\n")
    if options.here:
        process = subprocess.Popen(command, cwd=ROOT)
    elif isinstance(terminal, Herdr):
        # pane run need not return JSON. Replace only the new pane's shell
        # so that closing the role also retires its pane.
        probe("herdr", "pane", "run", pane, "exec " + shlex.join(command))
        process = None
    else:
        process = open_tab(terminal, s["name"], command, path, token, options.timeout)
    return process, token


def launch(options):
    require(RUNTIME.is_dir() and not RUNTIME.is_symlink(), "Expected a private .runtime directory.")
    os.chdir(ROOT)
    clean_environment()
    pending = {}
    started = None
    failed = 0
    lock_path = RUNTIME / "sessions.lock"
    with os.fdopen(os.open(lock_path, os.O_CREAT | os.O_RDWR | os.O_NOFOLLOW, 0o600), "r+") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            raise ValueError("Another session start is in progress.")
        record = read_json(REGISTRY)
        sessions = validate(record, options.create)
        selected = [s for s in sessions if not options.role or s["role"] == options.role]
        if options.manual:
            manual_commands(options, selected)
            return 0
        terminal = None
        if not options.check:
            require(shutil.which("claude"), "Claude Code is missing from PATH.")
            if not options.here:
                try:
                    terminal = backend(record)
                except ValueError as error:
                    print(f"{error} Run each command in its own terminal:", file=sys.stderr)
                    manual_commands(options, selected)
                    return 1
                if terminal is None:
                    manual_commands(options, selected)
                    return 0
            for s in selected:
                settings = settings_file(s)
                policy = read_json(ROOT / ".claude" / settings)
                inbound = "accept" if s.get("unattendedMessaging") else "refuse"
                require(policy.get("crossSessionInbound") == inbound and
                        isinstance(policy.get("env"), dict) and
                        policy["env"].get("CLAUDE_CODE_DISABLE_ADVISOR_TOOL") == "1",
                        f"Check inbound and Advisor settings in {settings} before launching.")
        new = [s for s in selected if "id" not in s]
        if new and not isinstance(terminal, Herdr):
            for s in new:
                s["id"] = str(uuid.uuid4())
            atomic_write(REGISTRY, record)
        for s in selected:
            try:
                if s in new and isinstance(terminal, Herdr):
                    s["id"] = str(uuid.uuid4())
                started = start(s, s in new, options, terminal, record)
                if started:
                    pending[s["role"]] = (s, *started)
            except (ValueError, OSError) as error:
                print(f"{s['role']}: {error}", file=sys.stderr)
                failed += 1
                if isinstance(terminal, Herdr):
                    break
    # Release the registry lock before waiting, so manual roles can start independently.
    deadline = time.monotonic() + options.timeout
    while pending:
        for role, (s, process, token) in list(pending.items()):
            path = RUNTIME / (s["id"] + ".launch")
            code = process.poll() if process else None
            if (receipt(s).get("token") == token and launch_state(path, token) == "live"):
                print(f"{role} started as {s['name']}, session {s['id']}.", flush=True)
            elif (time.monotonic() >= deadline or not path.exists() or code
                  or (options.here and code is not None)):
                print(f"{role} did not confirm startup. Check its terminal before recovery.", file=sys.stderr)
                failed += 1
            else:
                continue
            del pending[role]
        if pending:
            time.sleep(0.1)
    if options.here and started:
        # A manual terminal belongs to its interactive role until that role exits.
        return started[0].wait() or failed
    return failed


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--create", action="store_true", help="allocate missing IDs during Bootstrap")
    parser.add_argument("--role", choices=ROLES)
    parser.add_argument("--transcript", help="verified full transcript path for one legacy role")
    parser.add_argument("--timeout", type=int, default=90, help="startup timeout in seconds (1-300)")
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--here", action="store_true", help="run one role in this terminal")
    group.add_argument("--manual", action="store_true", help="print separate terminal commands")
    group.add_argument("--check", action="store_true", help="verify live writers without launching")
    options = parser.parse_args()
    require(not options.here or options.role, "--here requires --role.")
    require(not options.check or not options.create, "--check cannot create sessions.")
    require(1 <= options.timeout <= 300, "Timeout must be 1 to 300 seconds.")
    require(not options.transcript or (options.role and not options.create and not options.check),
            "--transcript requires a single role to resume.")
    return launch(options)


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (ValueError, OSError) as error:
        sys.exit(f"Session launcher: {error}")
