#!/usr/bin/env python3
"""Run bounded private world replacement against an unchanged sealed Web export.

This captures capacity and tracked-allocation observations, not a leak verdict.
The server supplies the existing cross-origin headers required by both profiles.
An outer deadline terminates only this invocation's browser process group.
"""
from __future__ import annotations

import argparse
from functools import partial
import hashlib
from http.server import ThreadingHTTPServer
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import threading
import time

TOOLS = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(TOOLS))
from package_web import verify_export
from serve_web import WebHandler
from run_performance_lab import stop_owned_process_group


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--directory", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--browser", choices=("chromium", "firefox"), default="chromium")
    parser.add_argument("--executable", type=Path)
    parser.add_argument("--headed", action="store_true")
    parser.add_argument("--timeout-seconds", type=int, default=900)
    parser.add_argument("--scheduling-probe", action="store_true",
                        help="Also observe bounded RAF/timer gaps; off by default to limit observer work")
    args = parser.parse_args()
    if not 30 <= args.timeout_seconds <= 900:
        parser.error("The outer deadline must be 30–900 seconds")
    directory, output = args.directory.resolve(), args.output.resolve()
    if output.exists() and any(output.iterdir()):
        parser.error("Use an absent or empty evidence directory")
    if output == directory or directory in output.parents:
        parser.error("Evidence output must be outside the sealed export")
    identity = verify_export(directory)
    application_source = json.loads((directory / "web-application-source.json").read_text(encoding="utf-8"))
    if not application_source.get("inputs", {}).get("scripts/web_memory_replacement_probe.gd"):
        parser.error("Sealed export predates the replacement probe; build its source before running this lab")
    output.mkdir(parents=True, exist_ok=True)
    wrapper = {
        "schema": "cybersand-memory-replacement-process-v1", "status": "preparing",
        "source_commit": identity["source_commit"], "profile": identity["profile"],
        "original_directory": str(directory), "deadline_seconds": args.timeout_seconds,
        "wrapper_sha256": hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
        "process_group_helper_sha256": hashlib.sha256((TOOLS / "web/run_performance_lab.py").read_bytes()).hexdigest(),
        "snapshot_verified": False,
        "scope": "Private world replacement inside the exact sealed application. Capacity is not live use, physical committed/resident bytes or browser process RSS. Cloud evidence only.",
    }
    receipt = output / "runner-wrapper.json"

    def save() -> None:
        receipt.write_text(json.dumps(wrapper, indent=2) + "\n", encoding="utf-8")

    save()
    with tempfile.TemporaryDirectory(prefix="cybersand-web-memory-") as temporary:
        served = Path(temporary) / "export"
        shutil.copytree(directory, served)
        if verify_export(served) != identity:
            raise ValueError("Evaluator changed while copying its measurement snapshot")
        wrapper["snapshot_verified"] = True
        with (output / "http.log").open("w", encoding="utf-8") as access:
            class Handler(WebHandler):
                def log_message(self, message: str, *values: object) -> None:
                    access.write(f"{self.log_date_time_string()} {message % values}\n")
                    access.flush()

            server = ThreadingHTTPServer(("127.0.0.1", 0), partial(Handler, directory=str(served)))
            server_thread = threading.Thread(target=server.serve_forever, daemon=True)
            server_thread.start()
            command = [shutil.which("node") or "node", str(TOOLS / "web/run_memory_replacement_lab.mjs"),
                       "--url", f"http://127.0.0.1:{server.server_port}/", "--output", str(output),
                       "--browser", args.browser, "--timeout-ms", str(args.timeout_seconds * 1000),
                       "--scheduling-probe", str(args.scheduling_probe).lower()]
            if args.executable:
                command.extend(("--executable", str(args.executable.resolve())))
            if args.headed:
                command.extend(("--headed", "true"))
            wrapper["command"] = command
            wrapper["status"] = "running"
            save()
            process = None
            started = time.monotonic()
            try:
                with (output / "process.log").open("w", encoding="utf-8") as log:
                    group = {"creationflags": subprocess.CREATE_NEW_PROCESS_GROUP} if os.name == "nt" else {"start_new_session": True}
                    process = subprocess.Popen(command, stdout=log, stderr=subprocess.STDOUT, **group)
                    try:
                        code = process.wait(timeout=args.timeout_seconds)
                        wrapper["status"] = "completed" if code == 0 else "failed"
                    except subprocess.TimeoutExpired:
                        wrapper["status"] = "timeout"
                        stop_owned_process_group(process)
                        code = 124
                    except KeyboardInterrupt:
                        wrapper["status"] = "interrupted"
                        stop_owned_process_group(process)
                        code = 130
                report_path = output / "report.json"
                if report_path.is_file():
                    report = json.loads(report_path.read_text(encoding="utf-8"))
                    wrapper["measured_application_identity_matches_verified_export"] = report.get("build_info") == identity
                    wrapper["persisted_sample_count"] = len(report.get("sample_files", []))
                    if report.get("build_info") != identity:
                        wrapper["status"] = "identity-mismatch"
                        code = 1
                else:
                    wrapper["report_missing"] = True
                    if code == 0:
                        wrapper["status"] = "missing-report"
                        code = 1
                wrapper["return_code"] = code
                return code
            finally:
                if process is not None:
                    stop_owned_process_group(process)
                server.shutdown()
                server.server_close()
                server_thread.join(timeout=5)
                wrapper["wall_seconds"] = time.monotonic() - started
                save()
                print(json.dumps({key: value for key, value in wrapper.items() if key != "command"}))


if __name__ == "__main__":
    raise SystemExit(main())
