"""Read-only evidence checks for the four registered sessions."""
import base64
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import re
import uuid

from sessions import (ROOT, RUNTIME, REGISTRY, arguments, launch_state, permission_mode,
                      read_json, receipt, settings_file, validate, verify_window)

# Only complete native envelopes qualify. Forwarded, quoted and plugin messages
# cannot establish a direct exchange between the two registered processes.
INCOMING = re.compile(
    r'<cross-session-message(?: from="[A-Za-z0-9%:_/.\-]+")?'
    r' from-session="([^"]+)" from-name="([^"]+)"(?: from-mode="(?:bypass|prompting)")?>'
    r'\n([^\n]+)\n</cross-session-message>'
)


class Missing(Exception):
    pass


def require(condition, message):
    if not condition:
        raise VerificationError(message)


class VerificationError(Exception):
    pass


def command(pid):
    return (Path("/proc") / str(pid) / "cmdline").read_bytes().rstrip(b"\0").decode().split("\0")


def process(session, binding, lease):
    lines = lease.read_text().splitlines()
    require(len(lines) in (2, 4) and lines[1].isdigit() and int(lines[1]) > 0, "Invalid writer PID.")
    proc = Path("/proc") / lines[1]
    parent = (proc / "stat").read_text().rsplit(")", 1)[1].split()[1]
    wrapper = command(parent)
    require(len(wrapper) == 4 and wrapper[1] == "-B" and
            (Path("/proc") / parent / "cwd" / wrapper[2]).resolve() == ROOT / ".claude/role.py",
            "Wrong wrapper.")
    data = json.loads(base64.urlsafe_b64decode(wrapper[3]))
    require(data.get("token") == binding["token"] and data.get("name") == session["name"] and
            data.get("root") == str(ROOT), "Wrapper identity mismatch.")
    if binding.get("source") not in ("startup", "resume") or binding.get("offset") is None:
        raise Missing("Missing launch boundary.")
    require(data.get("transcript") == (binding["transcript"] if binding["source"] == "resume" else None),
            "Wrapper transcript mismatch.")
    require(data.get("offset") == binding.get("offset") and data.get("profile") ==
            str(Path(binding["transcript"]).parents[2]), "Launch boundary or profile mismatch.")
    if not data.get("prefix"):
        raise Missing("Missing transcript prefix digest.")
    binding["prefix"] = data["prefix"]
    args = arguments(session, binding.get("source") == "startup")
    child = command(lines[1])
    require(data["arguments"] == args and child[-len(args):] == args,
            "Process identity or launch settings mismatch.")
    prefix = child[:-len(args)]
    if prefix != [data["claude"]]:
        require(len(prefix) == 2 and prefix[1] == data["claude"] and
                Path(prefix[0]).name in ("node", "python3"), "Unexpected Claude executable.")
    require((proc / "cwd").resolve(strict=True) == ROOT, "Process cwd mismatch.")
    if len(lines) == 4:
        owner = (Path("/proc") / parent / "stat").read_text().rsplit(")", 1)[1].split()[1]
        require(lines[3] == owner and data.get("ghostty") == lines[2], "Window owner mismatch.")
        return lines[2], int(owner)
    return None


def text(message):
    content = message.get("content")
    if isinstance(content, str):
        return content
    if isinstance(content, list):
        blocks = [block for block in content if block.get("type") not in ("thinking", "redacted_thinking")]
        if len(blocks) == 1 and blocks[0].get("type") == "text":
            return blocks[0].get("text")
    return None


def incoming(row, body, challenge, now):
    if not challenge or not isinstance(body, str):
        return
    match = INCOMING.fullmatch(body)
    if not match or row.get("origin") != {"kind": "cross-session"} or not row.get("uuid"):
        return
    sid, name, payload = match.groups()
    if challenge not in payload:
        return
    try:
        stamp = datetime.fromisoformat(row.get("timestamp", "").replace("Z", "+00:00"))
    except (ValueError, AttributeError):
        return
    if stamp.tzinfo and 0 <= (now - stamp).total_seconds() <= 600:
        return sid, name, payload, stamp


def evidence(session, binding, challenge, now):
    offset = binding.get("offset")
    require(type(offset) is int and offset >= 0, "Invalid launch boundary.")
    prompt = arguments(session, True)[-1]
    first = True
    waiting = ready = False
    parent = None
    mode = title = None
    messages = []
    prefix = hashlib.sha256()
    with Path(binding["transcript"]).open("rb") as stream:
        size = stream.seek(0, 2)
        require(offset <= size, "Transcript truncated.")
        stream.seek(0)
        while stream.tell() < size:
            current = stream.tell() >= offset
            raw = stream.readline(size - stream.tell())
            if not current:
                require(stream.tell() <= offset, "Invalid launch boundary.")
                prefix.update(raw)
            if not raw.endswith(b"\n"):
                raise Missing("Incomplete transcript.")
            row = json.loads(raw)
            if row.get("isSidechain") or row.get("isCompactSummary"):
                continue
            kind = row.get("type")
            if kind == "custom-title":
                if row.get("sessionId") == session["id"]:
                    title = row.get("customTitle")
                continue
            if kind not in ("user", "assistant", "system"):
                continue
            require(row.get("sessionId") == session["id"] and row.get("cwd") == str(ROOT),
                    "Transcript identity or cwd mismatch.")
            if current and "permissionMode" in row:
                mode = row["permissionMode"]
            message = row.get("message", {})
            if kind == "system" or message.get("role") != kind:
                continue
            if waiting and (not parent or row.get("parentUuid") != parent):
                waiting = False
            parent = row.get("uuid")
            body = text(message)
            if kind == "user":
                if current:
                    event = incoming(row, body, challenge, now)
                    if event:
                        messages.append(event)
                # Tool results can intervene between the initial prompt and reply.
                content = message.get("content")
                if isinstance(content, list) and content and all(
                        block.get("type") == "tool_result" for block in content):
                    continue
                if row.get("isMeta") or row.get("origin"):
                    waiting = False
                    continue
                waiting = first and body == prompt and bool(parent)
                first = False
            elif waiting and body is not None:
                ready = bool(parent) and body == "ready" and not row.get("isMeta") and not row.get("origin")
                waiting = False
    require(prefix.hexdigest() == binding["prefix"], "Transcript history changed.")
    require(title in (None, session["name"]), "Session name mismatch.")
    if title is None:
        raise Missing("Missing session name.")
    return ready, mode, messages


def exchange(received, sender, payload):
    return [stamp for sid, name, body, stamp in received
            if (sid, name, body) == (sender["id"], sender["name"], payload)]


def verify(challenge):
    try:
        if challenge is not None:
            parsed = uuid.UUID(challenge)
            require(parsed.version == 4 and str(parsed) == challenge, "Expected a fresh canonical UUIDv4.")
        require(RUNTIME.is_dir() and not RUNTIME.is_symlink(), "Invalid runtime directory.")
        record = read_json(REGISTRY)
        sessions = validate(record, False)
    except (ValueError, OSError, VerificationError):
        print("FAIL invalid registry, runtime directory or challenge")
        return 2
    now = datetime.now(timezone.utc)
    windows, messages = [], {}
    status = 0

    def report(label, result, detail):
        nonlocal status
        status = max(status, {"PASS": 0, "UNKNOWN": 1, "FAIL": 2}[result])
        print(f"{result} {label}: {detail}")

    for session in sessions:
        role = session["role"]
        try:
            binding = receipt(session)
            lease = RUNTIME / (session["id"] + ".launch")
            if not binding or launch_state(lease, binding["token"]) != "live":
                raise Missing("No confirmed live writer.")
            window = process(session, binding, lease)
            ready, mode, received = evidence(session, binding, challenge, now)
            require(launch_state(lease, binding["token"]) == "live", "Writer changed during verification.")
            windows.append(window)
            messages[role] = received
            report(role, "PASS", "identity, live writer and cwd")
            expected = permission_mode(session)
            inbound = "accept" if session.get("unattendedMessaging") else "refuse"
            settings = read_json(ROOT / ".claude" / settings_file(session))
            if settings.get("crossSessionInbound") != inbound or (mode is not None and mode != expected):
                report(role, "FAIL", "permission or inbound policy mismatch")
            elif mode is None:
                report(role, "UNKNOWN", "no current-launch permission record")
            else:
                report(role, "PASS", f"last recorded mode {expected}, configured inbound {inbound}")
            report(role, "PASS" if ready else "UNKNOWN", "initial ready reply")
        except Missing as error:
            report(role, "UNKNOWN", str(error))
        except OSError:
            report(role, "UNKNOWN", "evidence unavailable")
        except VerificationError as error:
            report(role, "FAIL", str(error))
        except (ValueError, KeyError, TypeError, AttributeError, IndexError):
            report(role, "FAIL", "invalid evidence")

    if len(windows) != 4 or None in windows:
        report("window", "UNKNOWN", "requires four verified Ghostty writers")
    elif len(set(windows)) != 1:
        report("window", "FAIL", "different Ghostty owners")
    else:
        try:
            verify_window(*windows[0])
            report("window", "PASS", "one Ghostty window")
        except ValueError as error:
            if str(error).startswith("gdbus command failed"):
                report("window", "UNKNOWN", "D-Bus unavailable")
            else:
                report("window", "FAIL", "cannot verify Ghostty owner and window")
        except (OSError, TypeError):
            report("window", "FAIL", "cannot verify Ghostty owner and window")

    director = next(s for s in sessions if s["role"] == "Director")
    for peer in sessions:
        role = peer["role"]
        if peer is director:
            continue
        label = f"Director <-> {role}"
        if not director.get("unattendedMessaging") and not peer.get("unattendedMessaging"):
            report(label, "UNKNOWN", "SKIP inbound disabled")
            continue
        if not challenge:
            report(label, "UNKNOWN", "no challenge supplied")
            continue
        tag = f"{challenge} {peer['name']}"
        requests = exchange(messages.get(role, []), director, "verify request " + tag)
        replies = exchange(messages.get("Director", []), peer, "verify reply " + tag)
        if len(requests) > 1 or len(replies) > 1 or (requests and replies and requests[0] >= replies[0]):
            report(label, "FAIL", "duplicate or out-of-order evidence")
        elif not requests or not replies or not all(s.get("unattendedMessaging") for s in (director, peer)):
            report(label, "UNKNOWN", "missing directed exchange or inbound disabled")
        else:
            report(label, "PASS", "fresh directed request and reply")
    return status
