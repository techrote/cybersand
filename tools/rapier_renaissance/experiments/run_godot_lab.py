#!/usr/bin/env python3
"""Run an isolated Godot/Rapier experiment with exact binary and input receipts.

This never edits godot/project.godot or installs an addon into the production
project. Each execution receives a separate temporary project and process.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import shutil
import subprocess
import tempfile
import time
from datetime import datetime, timezone


HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
PREFIX = "RAPIER_RESEARCH_JSON "


def sha256(path: Path) -> str:
    with path.open("rb") as stream:
        digest = hashlib.file_digest(stream, "sha256")
    return digest.hexdigest()


def identity(path: Path) -> dict:
    return {"path": str(path.resolve()), "size": path.stat().st_size, "sha256": sha256(path)}


def command_output(command: list[str]) -> str:
    result = subprocess.run(command, text=True, capture_output=True, timeout=30, check=False)
    return (result.stdout + result.stderr).strip()


def host_identity() -> dict:
    cpu = None
    cpuinfo = Path("/proc/cpuinfo")
    if cpuinfo.exists():
        cpu = next((line.split(":", 1)[1].strip() for line in cpuinfo.read_text().splitlines()
                    if line.startswith("model name")), None)
    return {"platform": platform.platform(), "machine": platform.machine(),
            "processor": cpu or platform.processor(), "python": platform.python_version(),
            "logical_cpus": os.cpu_count(),
            "affinity": sorted(os.sched_getaffinity(0)) if hasattr(os, "sched_getaffinity") else None,
            "qualification": "hosted-or-local-measurement; owner-hardware-qualification-not-implied"}


def execute(args: argparse.Namespace, parameters: dict, trial: int) -> dict:
    stamp = datetime.now(timezone.utc).isoformat()
    with tempfile.TemporaryDirectory(prefix="rapier-renaissance-", dir=args.scratch) as temporary:
        project = Path(temporary)
        addon = project / "addons" / "rapier"
        addon.mkdir(parents=True)
        suffix = args.addon_library.suffix
        filename = "librapier" + suffix
        try:
            (addon / filename).symlink_to(args.addon_library)
        except OSError:
            shutil.copyfile(args.addon_library, addon / filename)
        descriptor = """[configuration]
entry_symbol = "rapier_2d_init"
compatibility_minimum = "4.7"
[libraries]
linux.debug.x86_64 = "librapier.so"
linux.release.x86_64 = "librapier.so"
windows.debug.x86_64 = "librapier.dll"
windows.release.x86_64 = "librapier.dll"
macos.debug = "librapier.dylib"
macos.release = "librapier.dylib"
"""
        (addon / "rapier.gdextension").write_text(descriptor, encoding="utf-8")
        (project / ".godot").mkdir()
        (project / ".godot" / "extension_list.cfg").write_text(
            "res://addons/rapier/rapier.gdextension\n", encoding="utf-8")
        settings = parameters.get("project_settings", {})
        lines = ["config_version=5", "[application]", 'config/name="Rapier Renaissance isolated research"',
                 "[rendering]", 'renderer/rendering_method="gl_compatibility"',
                 "[physics]", '2d/physics_engine="Rapier2D"', "2d/run_on_separate_thread=false"]
        for key, value in settings.items():
            if not key.startswith("physics/"):
                raise ValueError("Only physics project settings may be varied")
            lines.append(f"{key.removeprefix('physics/')}={json.dumps(value)}")
        (project / "project.godot").write_text("\n".join(lines) + "\n", encoding="utf-8")
        shutil.copyfile(args.script, project / "lab.gd")
        executed_script_sha256 = sha256(project / "lab.gd")
        config_file = project / "parameters.json"
        config_file.write_text(json.dumps(parameters, sort_keys=True), encoding="utf-8")
        command = [str(args.godot), "--headless", "--path", str(project),
                   "--script", "res://lab.gd", "--", str(config_file)]
        environment = os.environ.copy()
        # Keep an auto arm uncontaminated by a caller's previous experiment.
        environment.pop("GODOT_RAPIER_NUM_THREADS", None)
        if args.threads != "auto":
            environment["GODOT_RAPIER_NUM_THREADS"] = args.threads
        start = time.perf_counter()
        timed_out = False
        try:
            process = subprocess.run(command, env=environment, capture_output=True, text=True,
                                     timeout=args.timeout, check=False)
            returncode, stdout, stderr = process.returncode, process.stdout, process.stderr
        except subprocess.TimeoutExpired as error:
            timed_out, returncode = True, None
            stdout = (error.stdout or b"").decode(errors="replace") if isinstance(error.stdout, bytes) else (error.stdout or "")
            stderr = (error.stderr or b"").decode(errors="replace") if isinstance(error.stderr, bytes) else (error.stderr or "")
        records = [json.loads(line[len(PREFIX):]) for line in stdout.splitlines() if line.startswith(PREFIX)]
        runtime_errors = [line for line in (stdout + "\n" + stderr).splitlines()
                          if re.search(r"^(?:SCRIPT ERROR:|ERROR:|FATAL:)|panicked at", line)]
        return {"started_utc": stamp, "trial": trial, "variant": args.variant,
                "requested_threads": args.threads, "parameters": parameters,
                "watchdog_seconds": args.timeout, "timed_out": timed_out,
                "returncode": returncode, "wall_seconds": time.perf_counter() - start,
                "result_count": len(records), "results": records,
                "executed_script_sha256": executed_script_sha256,
                "runtime_error_lines": runtime_errors,
                "stdout": stdout, "stderr": stderr,
                "command_template": [str(args.godot), "--headless", "--path", "<isolated-project>",
                                     "--script", "res://lab.gd", "--", "<parameters.json>"]}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--addon-library", type=Path, required=True)
    parser.add_argument("--script", type=Path, default=HERE / "godot" / "lab.gd",
                        help="SceneTree experiment script; copied into each isolated project")
    parser.add_argument("--variant", required=True)
    parser.add_argument("--parameters", type=Path)
    parser.add_argument("--case", default="capabilities")
    parser.add_argument("--threads", choices=["auto", "1", "2", "3", "4", "6"], default="auto")
    parser.add_argument("--repeats", type=int, default=1)
    parser.add_argument("--timeout", type=float, default=180)
    parser.add_argument("--scratch", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    args.godot, args.addon_library = args.godot.resolve(), args.addon_library.resolve()
    args.script = args.script.resolve()
    parameters = json.loads(args.parameters.read_text()) if args.parameters else {"case": args.case}
    if args.scratch:
        args.scratch.mkdir(parents=True, exist_ok=True)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    receipt = {"schema_version": 1, "experiment": "RAPIER-RENAISSANCE-001", "status": "Draft/HOLD",
               "source_head": command_output(["git", "-C", str(ROOT), "rev-parse", "HEAD"]),
               "source_delta": command_output(["git", "-C", str(ROOT), "status", "--short", "--", str(HERE)]),
               "script": identity(args.script), "runner": identity(Path(__file__)),
               "godot": identity(args.godot), "godot_version": command_output([str(args.godot), "--version"]),
               "addon_library": identity(args.addon_library), "host": host_identity(), "runs": []}
    for trial in range(args.repeats):
        record = execute(args, parameters, trial)
        receipt["runs"].append(record)
        args.output.write_text(json.dumps(receipt, indent=2, allow_nan=False) + "\n", encoding="utf-8")
        print(json.dumps({"case": parameters.get("case"), "variant": args.variant, "trial": trial,
                          "returncode": record["returncode"], "timed_out": record["timed_out"],
                          "result_count": record["result_count"], "wall_seconds": record["wall_seconds"]}), flush=True)
    after = {"addon_library": identity(args.addon_library), "godot": identity(args.godot),
             "script": identity(args.script), "runner": identity(Path(__file__))}
    changes = [name for name, value in after.items() if value != receipt[name]]
    copied_script_matches = all(run["executed_script_sha256"] == receipt["script"]["sha256"]
                                for run in receipt["runs"])
    receipt["custody"] = {"after": after, "changed_inputs": changes,
                          "executed_script_matches_initial": copied_script_matches,
                          "valid": not changes and copied_script_matches}
    args.output.write_text(json.dumps(receipt, indent=2, allow_nan=False) + "\n", encoding="utf-8")
    return int(not receipt["custody"]["valid"] or
               any(run["returncode"] != 0 or run["result_count"] != 1 or run["runtime_error_lines"]
                   for run in receipt["runs"]))


if __name__ == "__main__":
    raise SystemExit(main())
