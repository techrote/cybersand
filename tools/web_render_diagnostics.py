#!/usr/bin/env python3
"""Measure presentation controls against a sealed application; never a smoke pass."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import signal
import subprocess
import tempfile

from package_web import verify_export
from web_browser_smoke import serve_snapshot

ROOT = Path(__file__).resolve().parents[1]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--directory", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--expected-commit", required=True)
    parser.add_argument("--expected-tree", required=True)
    parser.add_argument("--driver", choices=("swiftshader", "mesa-gl"), required=True)
    parser.add_argument("--presentation", choices=("reference", "desktop-angle-experimental"), default="reference")
    parser.add_argument("--headed", action="store_true")
    parser.add_argument("--effects", choices=("none", "auto", "required"), default="auto")
    parser.add_argument("--timeout-seconds", type=int, default=480)
    args = parser.parse_args()
    if not 120 <= args.timeout_seconds <= 900:
        parser.error("Diagnostic process budget must be between 120 and 900 seconds")
    directory, output = args.directory.resolve(), args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    identity = verify_export(directory)
    if (identity["source_commit"] != args.expected_commit
            or identity["source_tree"] != args.expected_tree
            or identity.get("has_local_changes") is not False):
        raise ValueError("The sealed application does not match the requested clean source identity")
    (output / "served-build-info.json").write_text(json.dumps(identity, indent=2) + "\n", encoding="utf-8")
    module = ROOT / "tools/web/render_diagnostic.mjs"
    harness = {str(path.relative_to(ROOT)): hashlib.sha256(path.read_bytes()).hexdigest()
               for path in (Path(__file__).resolve(), module, ROOT / "tools/web/presentation_selection.mjs", ROOT / "tools/web/workbench_navigation.mjs", ROOT / "tools/web_browser_smoke.py")}
    (output / "harness-identity.json").write_text(json.dumps({
        "application_source": {"commit": args.expected_commit, "tree": args.expected_tree},
        "harness_sources": harness,
        "scope": "Independent diagnostic harness. Application identity is not relabelled to the harness revision."
    }, indent=2) + "\n", encoding="utf-8")
    with tempfile.TemporaryDirectory(prefix="cybersand-render-diagnostic-") as temporary:
        served = Path(temporary) / "export"
        shutil.copytree(directory, served)
        if verify_export(served) != identity:
            raise ValueError("Application bytes changed while creating the immutable serving copy")
        shutil.copy2(served / "SHA256SUMS", output / "served-SHA256SUMS")
        with serve_snapshot(served, output, False, False) as (url, transport):
            command = [shutil.which("node") or "node", str(module), "--url", url,
                       "--output", str(output), "--driver", args.driver,
                       "--presentation", args.presentation,
                       "--headed", str(args.headed).lower(), "--effects", args.effects,
                       "--timeout-ms", str(args.timeout_seconds * 1000)]
            (output / "process.json").write_text(json.dumps({
                "command": command, "preview_transport": transport,
                "scope": "Presentation diagnosis only; original smoke predicates and captures remain separate."
            }, indent=2) + "\n", encoding="utf-8")
            environment = os.environ.copy()
            if args.driver == "mesa-gl":
                environment["LIBGL_ALWAYS_SOFTWARE"] = "1"
            with (output / "process.log").open("w", encoding="utf-8") as log:
                process = subprocess.Popen(command, stdout=log, stderr=subprocess.STDOUT,
                                           env=environment, start_new_session=os.name != "nt")
                try:
                    code = process.wait(timeout=args.timeout_seconds + 30)
                except subprocess.TimeoutExpired:
                    if os.name != "nt":
                        os.killpg(process.pid, signal.SIGTERM)
                    else:
                        process.terminate()
                    try:
                        process.wait(timeout=10)
                    except subprocess.TimeoutExpired:
                        if os.name != "nt":
                            os.killpg(process.pid, signal.SIGKILL)
                        else:
                            process.kill()
                        process.wait(timeout=5)
                    code = 124
            report_path = output / "report.json"
            report = json.loads(report_path.read_text(encoding="utf-8")) if report_path.exists() else {}
            receipt = {"process_exit_code": code,
                       "identity_matches": report.get("build_info") == identity,
                       "status": report.get("status", "no-report"),
                       "source_commit": args.expected_commit, "source_tree": args.expected_tree,
                       "driver": args.driver, "headed": args.headed,
                       "presentation_requested": args.presentation,
                       "report_sha256": hashlib.sha256(report_path.read_bytes()).hexdigest() if report_path.exists() else None,
                       "qualification_pass": False}
            (output / "completion.json").write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
            print("WEB_RENDER_DIAGNOSTIC " + json.dumps(receipt), flush=True)
            print((output / "process.log").read_text(encoding="utf-8", errors="replace")[-12000:], flush=True)
            return code if code else (0 if receipt["identity_matches"] else 1)


if __name__ == "__main__":
    raise SystemExit(main())
