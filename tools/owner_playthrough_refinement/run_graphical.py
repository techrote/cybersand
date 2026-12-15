#!/usr/bin/env python3
"""Run an actual graphical process with an owned, finite Xvfb lifetime.

The X server and consumer share a command namespace. This is a local graphical
correctness route; software-renderer timings are not owner GPU measurements.
"""
from __future__ import annotations

import argparse
import os
from pathlib import Path
import shutil
import socket
import subprocess
import time


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--xvfb", default=shutil.which("Xvfb"))
    parser.add_argument("--library-path", default="")
    parser.add_argument("--display", type=int, default=172)
    parser.add_argument("--timeout", type=int, default=300)
    parser.add_argument("--server-log", type=Path, required=True)
    parser.add_argument("command", nargs=argparse.REMAINDER)
    args = parser.parse_args()
    command = args.command[1:] if args.command[:1] == ["--"] else args.command
    if not args.xvfb or not command:
        parser.error("Xvfb and a graphical command are required")
    args.server_log.parent.mkdir(parents=True, exist_ok=True)
    server_env = dict(os.environ)
    server_env["XKB_BINDIR"] = str(Path(args.xvfb).parent)
    server_env["PATH"] = str(Path(args.xvfb).parent) + os.pathsep + server_env.get("PATH", "")
    if args.library_path:
        server_env["LD_LIBRARY_PATH"] = args.library_path
    with args.server_log.open("w") as server_log:
        server = subprocess.Popen([args.xvfb, f":{args.display}", "-screen", "0",
            "1920x1080x24", "-nolisten", "unix", "-nolisten", "local",
            "-listen", "tcp", "-ac"], env=server_env, stdout=server_log, stderr=subprocess.STDOUT)
        try:
            deadline = time.monotonic() + 10
            ready = False
            while time.monotonic() < deadline and server.poll() is None:
                try:
                    with socket.create_connection(("127.0.0.1", 6000 + args.display), timeout=0.2):
                        ready = True
                    break
                except OSError:
                    time.sleep(0.05)
            if not ready:
                raise RuntimeError(f"Xvfb did not become ready; see {args.server_log}")
            consumer_env = dict(os.environ)
            consumer_env["DISPLAY"] = f"127.0.0.1:{args.display}"
            return subprocess.run(command, env=consumer_env, timeout=args.timeout).returncode
        finally:
            if server.poll() is None:
                server.terminate()
                try:
                    server.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    server.kill()
                    server.wait()


if __name__ == "__main__":
    raise SystemExit(main())
