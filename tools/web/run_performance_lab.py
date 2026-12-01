#!/usr/bin/env python3
"""Verify/copy a Web evaluator and run the browser lab within one server lifetime.

The isolated copy prevents a concurrent export from changing the measured bytes.
The outer deadline terminates only this invocation's browser process group, so a
blocked browser callback cannot leave the measurement or its workers running.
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
import signal
import subprocess
import sys
import tempfile
import threading
import time

TOOLS = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(TOOLS))
from package_web import verify_export
from serve_web import WebHandler


def stop_owned_process_group(process: subprocess.Popen) -> None:
    if os.name == "nt":
        if process.poll() is not None:
            return
        subprocess.run(["taskkill", "/PID", str(process.pid), "/T", "/F"],
                       check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=15)
    else:
        try:
            os.killpg(process.pid, signal.SIGTERM)
        except ProcessLookupError:
            return
        try:
            process.wait(timeout=5)
        except subprocess.TimeoutExpired:
            try:
                os.killpg(process.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
    if process.poll() is None:
        process.wait(timeout=15)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--directory", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--browser", choices=("chromium", "firefox"), default="chromium")
    parser.add_argument("--executable", type=Path)
    parser.add_argument("--fixture", type=Path)
    parser.add_argument("--headed", action="store_true")
    parser.add_argument("--window-ms", type=int, default=8000)
    parser.add_argument("--timeout-seconds", type=int, default=600)
    parser.add_argument("--warmup-ticks", type=int, default=120)
    parser.add_argument("--entry", choices=("workbench",), default="workbench")
    parser.add_argument("--workload", choices=("default", "wave512"), default="default")
    parser.add_argument("--modes", default="paused,running")
    parser.add_argument("--viewports", default="1280x800,640x400,640x400,1280x800")
    parser.add_argument("--render-quality", choices=("efficient", "detailed"))
    parser.add_argument("--render-backend", choices=("software", "default"), default="software")
    parser.add_argument("--input-probe", action=argparse.BooleanOptionalAction, default=True)
    parser.add_argument("--actor-probe", action="store_true")
    parser.add_argument("--overhead", action="store_true")
    parser.add_argument("--overhead-window-ms", type=int, default=4000)
    args = parser.parse_args()
    if not 30 <= args.timeout_seconds <= 1800:
        parser.error("The outer deadline must be 30–1800 seconds")
    directory, output = args.directory.resolve(), args.output.resolve()
    if (output / "report.json").exists() or (output / "runner-wrapper.json").exists():
        parser.error("Use a fresh evidence directory")
    identity = verify_export(directory)
    output.mkdir(parents=True, exist_ok=True)
    wrapper = {
        "schema": "cybersand-web-performance-lab-process-v1", "status": "preparing",
        "source_commit": identity["source_commit"], "profile": identity["profile"],
        "original_directory": str(directory), "deadline_seconds": args.timeout_seconds,
        "wrapper_sha256": hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
        "snapshot_verified": False,
    }
    receipt = output / "runner-wrapper.json"

    def save() -> None:
        receipt.write_text(json.dumps(wrapper, indent=2) + "\n", encoding="utf-8")

    save()
    with tempfile.TemporaryDirectory(prefix="cybersand-web-performance-") as temporary:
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
            command = [shutil.which("node") or "node", str(TOOLS / "web/performance_lab_runner.mjs"),
                       "--url", f"http://127.0.0.1:{server.server_port}/", "--output", str(output),
                       "--browser", args.browser, "--window-ms", str(args.window_ms),
                       "--timeout-ms", str(args.timeout_seconds * 1000),
                       "--warmup-ticks", str(args.warmup_ticks), "--entry", args.entry,
                       "--workload", args.workload,
                       "--render-backend", args.render_backend,
                       "--modes", args.modes, "--viewports", args.viewports,
                       "--input-probe", str(args.input_probe).lower(),
                       "--actor-probe", str(args.actor_probe).lower(),
                       "--overhead", str(args.overhead).lower(),
                       "--overhead-window-ms", str(args.overhead_window_ms)]
            if args.executable:
                command.extend(("--executable", str(args.executable.resolve())))
            if args.fixture:
                command.extend(("--fixture", str(args.fixture.resolve())))
            if args.headed:
                command.extend(("--headed", "true"))
            if args.render_quality:
                command.extend(("--render-quality", args.render_quality))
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
                        code = process.wait(timeout=args.timeout_seconds + 30)
                        wrapper["status"] = "completed" if code == 0 else "failed"
                    except subprocess.TimeoutExpired:
                        wrapper["status"] = "timeout"
                        stop_owned_process_group(process)
                        code = 124
                    except KeyboardInterrupt:
                        wrapper["status"] = "interrupted"
                        stop_owned_process_group(process)
                        code = 130
                    wrapper["return_code"] = code
                report_path = output / "report.json"
                if report_path.is_file():
                    report = json.loads(report_path.read_text(encoding="utf-8"))
                    wrapper["measured_application_identity_matches_verified_export"] = report.get("build_info") == identity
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
