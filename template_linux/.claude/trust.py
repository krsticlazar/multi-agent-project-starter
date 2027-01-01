#!/usr/bin/env python3
"""Mark this project folder as trusted in Codex after the owner agrees. --check only reads."""
import json
import os
from pathlib import Path
import subprocess
import sys
import threading

ROOT = Path(__file__).resolve().parents[1]


def main():
    if sys.argv[1:] not in ([], ["--check"]):
        sys.exit("Usage: python3 .claude/trust.py [--check]")
    if ROOT in (Path.home().resolve(), Path(ROOT.anchor)):
        sys.exit("Refusing to trust a home folder or filesystem root.")
    # Codex owns its configuration file. Its version check rejects a concurrent change.
    server = subprocess.Popen(["codex", "app-server"], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                              stderr=subprocess.DEVNULL, encoding="utf-8")
    timer = threading.Timer(30, server.kill)
    timer.start()

    def call(method, **params):
        print(json.dumps(dict(id=1, method=method, params=params)), file=server.stdin, flush=True)
        for line in server.stdout:
            reply = json.loads(line)
            if reply.get("id") == 1 and "method" not in reply:
                if "error" in reply:
                    raise RuntimeError(f"Codex rejected {method}.")
                return reply["result"]
        raise RuntimeError("Codex did not answer.")

    def state():
        layer, = [v for v in call("config/read", includeLayers=True)["layers"] if v["name"]["type"] == "user"]
        entry = (layer["config"].get("projects") or {}).get(str(ROOT)) or {}
        return entry.get("trust_level"), layer["version"]

    try:
        call("initialize", clientInfo=dict(name="maps-bootstrap", version="1"))
        print('{"method":"initialized"}', file=server.stdin, flush=True)
        level, version = state()
        if level is None and not sys.argv[1:]:
            # The key is a quoted TOML segment, so keep non-ASCII characters literal.
            key = "projects." + json.dumps(str(ROOT), ensure_ascii=False) + ".trust_level"
            call("config/value/write", keyPath=key, value="trusted", mergeStrategy="replace", expectedVersion=version)
            level, _ = state()
            if level != "trusted":
                raise RuntimeError("Codex did not keep the change.")
    finally:
        timer.cancel()
        try:
            server.stdin.close()
            server.wait(timeout=10)
        except (OSError, subprocess.TimeoutExpired):
            server.kill()
    print(f"Codex trust for {ROOT}: {level or 'not set'}")
    return 0 if level == "trusted" else 1


if __name__ == "__main__":
    os.umask(0o077)
    try:
        sys.exit(main())
    except (OSError, KeyError, ValueError, RuntimeError) as error:
        sys.exit(f"Codex trust is not confirmed: {error} Choose Trust when Codex or ChatGPT asks.")
