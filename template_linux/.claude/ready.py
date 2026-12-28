"""Acknowledge only the SessionStart event belonging to the live launch."""
import base64
import json
import os
from pathlib import Path
import sys

from sessions import ROOT, RUNTIME, atomic_write, launch_state, profile


def acknowledge(encoded, event):
    launch = json.loads(base64.urlsafe_b64decode(encoded))
    flag, sid = launch["arguments"][:2]
    source = "resume" if flag == "--resume" else "startup"
    if (event.get("hook_event_name") != "SessionStart" or event.get("source") != source
            or event.get("session_id") != sid or launch["root"] != str(ROOT)
            or not event.get("cwd") or Path(event["cwd"]).resolve() != ROOT
            or launch["profile"] != str(profile()) or not event.get("transcript_path")):
        return
    path = Path(event["transcript_path"])
    # The hook can run before the first transcript write. The launcher waits for bytes.
    if (not path.is_absolute() or path.resolve() != path or path.name != sid + ".jsonl"
            or path.parent.parent != profile() / "projects"
            or launch["transcript"] not in (None, str(path))
            or launch_state(RUNTIME / (sid + ".launch"), launch["token"]) != "live"):
        return
    atomic_write(RUNTIME / (sid + ".ready.json"),
                 dict(root=str(ROOT), name=launch["name"], token=launch["token"], transcript=str(path),
                      offset=launch.get("offset"), source=source))


if __name__ == "__main__" and os.environ.get("STARTER_LAUNCH"):
    acknowledge(os.environ["STARTER_LAUNCH"], json.load(sys.stdin.buffer))
