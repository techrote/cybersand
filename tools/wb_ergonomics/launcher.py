#!/usr/bin/env python3
"""Portable, source-verified owner entry point; no developer installation needed."""
from __future__ import annotations
import argparse
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import subprocess
import sys
import threading
import time
import uuid
import common as c
import evaluator

MAX_LOG = 4 * 1024**2


def run_child(argv, *, folder, env, log, timeout=None):
    started = time.monotonic()
    process = subprocess.Popen([str(a) for a in argv], cwd=folder, env=env,
                               stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    state = {"observed_bytes": 0, "saved_bytes": 0}
    errors = []

    def consume():
        try:
            with log.open("xb") as target:
                while chunk := process.stdout.read1(65536):
                    state["observed_bytes"] += len(chunk)
                    remaining = max(0, MAX_LOG - state["saved_bytes"])
                    if remaining:
                        target.write(chunk[:remaining])
                        target.flush()
                        state["saved_bytes"] += min(remaining, len(chunk))
                    sys.stdout.buffer.write(chunk)
                    sys.stdout.buffer.flush()
        except BaseException as error:
            errors.append(str(error))

    reader = threading.Thread(target=consume, name="workbench-startup-log", daemon=True)
    reader.start()
    timed_out = False
    try:
        code = process.wait(timeout=timeout)
    except subprocess.TimeoutExpired:
        timed_out = True
        subprocess.run(["taskkill", "/PID", str(process.pid), "/T", "/F"], capture_output=True,
                       timeout=20, check=False)
        code = process.wait(20)
    finally:
        reader.join(20)
    c.need(not reader.is_alive() and not errors, "Startup log reader failed: " + "; ".join(errors))
    return {"argv": [str(a) for a in argv], "pid": process.pid, "exit_code": code,
            "timed_out": timed_out, "seconds": time.monotonic() - started,
            "log_sha256": c.digest(log), "truncated": state["observed_bytes"] > state["saved_bytes"], **state}


def open_workbench(args):
    c.need(os.name == "nt", "The portable evaluator runs on Windows")
    folder = args.package.resolve(strict=True)
    print("Verifying source, native runtime, engine and portable authoring tools...", flush=True)
    record = evaluator.verify(folder, pristine=False, execute_tools=True)
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ") + "-" + uuid.uuid4().hex[:8]
    location = folder / "diagnostics" / stamp
    location.mkdir(parents=True, exist_ok=False)
    source = folder / "source"
    profile = folder / "userdata"
    portable = evaluator.lab.dependency_environment(folder)
    env = c.environment(source, profile, source_identity=record, base_environment=portable)
    env.update(CYBERSAND_WB_SCENE=args.scene, CYBERSAND_WB_READY_RECEIPT=str(location / "owner-ready.json"))
    if args.hosted_smoke:
        env["CYBERSAND_WB_SMOKE"] = "1"
    engine = folder / evaluator.engine_package.CONSOLE
    flags = [str(engine), "--path", str(source / "godot"), "--render-thread", "safe"]
    importer = run_child([*flags, "--headless", "--audio-driver", "Dummy", "--editor", "--quit"],
                         folder=folder, env=env, log=location / "import.log", timeout=300)
    launch = {"schema": "wb-ergonomics-owner-launch-v1", "source_commit": record["source_commit"],
              "source_tree": record["source_tree"], "scene": args.scene, "render_thread": "safe",
              "manifest_sha256": c.digest(folder / evaluator.MANIFEST), "import": importer,
              "physical_owner_evaluated": False, "per_frame_recording": False}
    c.write_json(location / "launch.json", launch)
    c.need(importer["exit_code"] == 0 and not importer["timed_out"], "Import failed; see " + str(location))
    for key in ("audio_driver", "rendering_method", "rendering_driver"):
        value = getattr(args, key)
        if value is not None:
            flags += ["--" + key.replace("_", "-"), value]
    if args.scene == "persistent":
        argv = [*flags, "--", "--persistent-areas"]
    else:
        argv = [*flags, "--script", str(source / "tools/wb_ergonomics/owner_start.gd"), "--", "--workbench"]
    print("Opening CyberSand. F12 toggles netgraph; Ctrl+F1 collapses the tools. Evaluation remains HOLD.", flush=True)
    process = run_child(argv, folder=folder, env=env, log=location / "workbench.log",
                        timeout=300 if args.hosted_smoke else None)
    launch["application"] = process
    if (location / "owner-ready.json").is_file():
        launch["owner_ready_sha256"] = c.digest(location / "owner-ready.json")
    launch["status"] = "clean-exit" if process["exit_code"] == 0 and not process["timed_out"] else "failed"
    c.write_json(location / "launch.json", launch)
    print("WB_ERGONOMICS_LAUNCH_RESULT " + json.dumps({"path": str(location), "status": launch["status"]}), flush=True)
    return int(launch["status"] != "clean-exit")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("open", "verify"))
    parser.add_argument("--package", type=Path, required=True)
    parser.add_argument("--scene", choices=tuple(evaluator.COMMANDS.values()), default="ordinary")
    parser.add_argument("--hosted-smoke", action="store_true")
    parser.add_argument("--audio-driver")
    parser.add_argument("--rendering-method")
    parser.add_argument("--rendering-driver")
    args = parser.parse_args()
    if args.action == "open":
        return open_workbench(args)
    record = evaluator.verify(args.package, pristine=False, execute_tools=True)
    print("WB_ERGONOMICS_VERIFIED " + record["source_commit"], flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
