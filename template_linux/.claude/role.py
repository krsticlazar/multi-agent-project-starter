"""Hold the writer lease for one interactive Claude process."""
import base64
import fcntl
import json
import os
from pathlib import Path
import subprocess
import sys

from sessions import ROOT, RUNTIME, clean_environment, require, verify_window


def run(encoded):
    data = json.loads(base64.urlsafe_b64decode(encoded))
    require(str(ROOT) == data["root"] and Path.cwd() == ROOT, "Wrong project terminal.")
    args = data["arguments"]
    path = RUNTIME / (args[1] + ".launch")
    with os.fdopen(os.open(path, os.O_RDWR | os.O_NOFOLLOW), "r+") as lease:
        # The launcher may briefly hold the lock to inspect a new reservation.
        fcntl.flock(lease, fcntl.LOCK_EX)
        require(os.path.samestat(path.stat(), os.fstat(lease.fileno())) and
                lease.read() == data["token"] + "\n", "Expired role launch.")
        # A running terminal server may pass its own environment to this tab.
        clean_environment()
        os.environ["STARTER_LAUNCH"] = encoded
        os.environ["CLAUDE_CONFIG_DIR"] = data["profile"]
        os.environ.setdefault("CLAUDE_CODE_NO_FLICKER", "1")
        window = ""
        if "ghostty" in data:
            pid = os.getppid()
            verify_window(data["ghostty"], pid)
            window = f"{data['ghostty']}\n{pid}\n"
        child = subprocess.Popen([data["claude"], *args])
        lease.write(f"{child.pid}\n{window}")
        lease.flush()
        status = child.wait()
        if not status and path.exists() and os.path.samestat(path.stat(), os.fstat(lease.fileno())):
            path.unlink()
        return status


if __name__ == "__main__":
    try:
        sys.exit(run(sys.argv[1]))
    except (ValueError, OSError) as error:
        sys.exit(f"Role launch: {error}")
