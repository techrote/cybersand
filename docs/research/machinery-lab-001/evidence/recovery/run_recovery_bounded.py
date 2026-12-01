#!/usr/bin/env python3
"""Lane-B cloud runner: serialised externally; fixed timeout and sampled RSS cap."""
import json
import os
from pathlib import Path
import signal
import subprocess
import sys
import time

name, script, flag = sys.argv[1:]
out = Path(__file__).resolve().parent
repo = out.parent / "cybersand"
engine = "/workspace/scratch/pixelboats-toolchain/godot-4.7/Godot_v4.7-stable_linux.x86_64"
command = [engine, "--headless", "--path", str(repo / "godot"), "--script", script,
           "--", flag + str(out / (name + ".json"))]
(out / (name + ".json")).unlink(missing_ok=True)
limit_kib = 1200 * 1024
timeout = 240.0
peak_kib = 0
reason = None
started = time.monotonic()
with (out / (name + ".log")).open("w") as log:
    child = subprocess.Popen(command, cwd=repo, stdout=log, stderr=subprocess.STDOUT,
                             start_new_session=True)
    while child.poll() is None:
        try:
            status = Path(f"/proc/{child.pid}/status").read_text()
            rss = next((int(line.split()[1]) for line in status.splitlines()
                        if line.startswith("VmRSS:")), 0)
            peak_kib = max(peak_kib, rss)
        except FileNotFoundError:
            pass
        if peak_kib > limit_kib:
            reason = "sampled_rss_limit"
        elif time.monotonic() - started > timeout:
            reason = "wall_timeout"
        if reason:
            os.killpg(child.pid, signal.SIGTERM)
            try:
                child.wait(timeout=3)
            except subprocess.TimeoutExpired:
                os.killpg(child.pid, signal.SIGKILL)
            break
        time.sleep(0.2)
    returncode = child.wait()
receipt = {"command": command, "returncode": returncode, "termination_reason": reason,
           "elapsed_seconds": time.monotonic() - started, "sampled_peak_rss_kib": peak_kib,
           "rss_limit_kib": limit_kib, "rss_sample_seconds": 0.2,
           "timeout_seconds": timeout, "scope": "sampled process RSS; not a leak proof"}
(out / (name + "-process.json")).write_text(json.dumps(receipt, indent=2) + "\n")
print(json.dumps(receipt))
sys.exit(returncode if returncode >= 0 else 1)
