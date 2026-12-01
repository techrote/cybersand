#!/usr/bin/env python3
"""Source-bound real-host CYSD1 reconstruction controls.

The comparison records trajectory differences; CYSD1 remains a reconstructable
level, not exact continuation. Process failures and timeouts remain failures.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import signal
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
FIXTURE = "res://tests/test_rapier_synthesis_reconstruction.gd"
PREFIX = "RAPIER_SYNTHESIS_RECONSTRUCTION "


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def git(*args: str) -> str:
    return subprocess.check_output(["git", "-C", str(ROOT), *args], text=True).strip()


def provenance(godot: Path) -> dict:
    paths = [
        "godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so",
        "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll",
        "godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so",
        "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll",
        "godot/tests/test_rapier_synthesis_reconstruction.gd",
        "godot/scripts/rapier_physics_bridge.gd",
        "godot/scripts/web_demo_controller.gd",
        "godot/scripts/demo_save_codec.gd",
        "tools/rapier_synthesis/run_reconstruction.py",
    ]
    return {
        "source_commit": git("rev-parse", "HEAD"),
        "tracked_diff_sha256": hashlib.sha256(git("diff", "HEAD", "--").encode()).hexdigest(),
        "working_tree_status": git("status", "--porcelain"),
        "platform": platform.platform(),
        "godot": str(godot),
        "godot_sha256": digest(godot),
        "file_sha256": {path: digest(ROOT / path) for path in paths if (ROOT / path).is_file()},
    }


def run_case(args: argparse.Namespace, output: Path, case: str, mode: str,
             checkpoint: int, workers: int, source_save: Path | None = None) -> dict:
    name = f"{case}-w{workers}-{mode}"
    report = output / f"{name}.json"
    save = source_save or output / f"{name}.cys"
    command = [str(args.godot), "--headless", "--audio-driver", "Dummy", "--path", str(ROOT / "godot"),
               "--script", FIXTURE, "--", f"--mode={mode}", f"--case={case}",
               f"--checkpoint={checkpoint}", f"--after={args.horizon}", f"--workers={workers}",
               f"--out={report}", f"--save={save}"]
    if source_save is not None:
        command.append(f"--save-sha={digest(source_save)}")
    started = time.monotonic()
    with (output / f"{name}.log").open("w", encoding="utf-8") as log:
        process = subprocess.Popen(command, stdout=log, stderr=subprocess.STDOUT,
                                   start_new_session=os.name != "nt")
        timed_out = False
        try:
            code = process.wait(timeout=args.timeout)
        except subprocess.TimeoutExpired:
            timed_out = True
            if os.name == "nt":
                process.kill()
            else:
                os.killpg(process.pid, signal.SIGKILL)
            code = process.wait()
    text = (output / f"{name}.log").read_text(errors="replace")
    data = json.loads(report.read_text()) if report.exists() else {}
    marker = [line for line in text.splitlines() if line.startswith(PREFIX)]
    fatal_markers = [line for line in text.splitlines()
                     if re.match(r"\s*(SCRIPT ERROR:|ERROR:|FATAL:)", line)
                     or "Parse Error:" in line]
    ok = code == 0 and not timed_out and data.get("ok") is True and bool(marker) and not fatal_markers
    return {"name": name, "case": case, "mode": mode, "workers": workers,
            "command": command, "returncode": code, "timeout": timed_out,
            "elapsed_seconds": time.monotonic() - started, "ok": ok,
            "report": report.name if report.exists() else None,
            "report_sha256": digest(report) if report.exists() else None,
            "save": save.name if save.exists() else None,
            "log": f"{name}.log", "runtime_script_errors": fatal_markers,
            "data": data}


def compare(left: dict, right: dict) -> dict:
    a, b = left["data"].get("rows", []), right["data"].get("rows", [])
    if not a or not b or len(a) != len(b):
        return {"available": False, "reason": "missing or unequal trace lengths"}
    deltas = [0.0] * 9
    bits_equal = True
    sleeps_equal = True
    native_equal = True
    for x, y in zip(a, b):
        bits_equal &= x["body_bits"] == y["body_bits"]
        sleeps_equal &= x["sleep"] == y["sleep"]
        native_equal &= x["native_hash"] == y["native_hash"]
        if len(x["body_values"]) != len(y["body_values"]):
            return {"available": False, "reason": "body count changed"}
        for body_a, body_b in zip(x["body_values"], y["body_values"]):
            for i, (va, vb) in enumerate(zip(body_a, body_b)):
                deltas[i] = max(deltas[i], abs(va - vb))
    return {"available": True, "body_bits_equal": bits_equal,
            "sleep_equal": sleeps_equal, "native_physical_hash_equal": native_equal,
            "native_hash_equal_after_mask_rebuild": all(
                x["native_hash"] == y["native_hash"] for x, y in zip(a[1:], b[1:])),
            "max_body_component_delta": dict(zip(
                ["basis_xx", "basis_xy", "basis_yx", "basis_yy", "x", "y", "vx", "vy", "omega"], deltas)),
            "interpretation": "CYSD1 does not promise identical post-restore trajectory or native clock"}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True, type=Path)
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--cases", nargs="+", choices=["moving", "rest", "geometry"],
                        default=["moving", "rest", "geometry"])
    parser.add_argument("--workers", nargs="+", type=int, default=[1, 4])
    parser.add_argument("--horizon", type=int, default=120)
    parser.add_argument("--timeout", type=float, default=300)
    parser.add_argument("--quick", action="store_true", help="Moving + adversarial, one worker, 30-step horizon")
    args = parser.parse_args()
    args.godot = args.godot.resolve(strict=True)
    output = args.out.resolve()
    if output.exists() and any(output.iterdir()):
        parser.error("--out must be a new or empty directory")
    if not 1 <= args.horizon <= 3600 or not all(1 <= n <= 16 for n in args.workers) or args.timeout <= 0:
        parser.error("invalid bounded horizon, workers or timeout")
    output.mkdir(parents=True, exist_ok=True)
    if args.quick:
        args.cases, args.workers, args.horizon = ["moving"], [1], 30
    summary = {"schema": "rapier-synthesis-reconstruction-campaign-v1",
               "provenance": provenance(args.godot), "runs": [], "comparisons": [],
               "contract": "Mechanical reconstruction; no new durable format or exact solver continuation",
               "ok": True}
    checkpoints = {"moving": 20, "rest": 600, "geometry": 60}
    for workers in args.workers:
        for case in args.cases:
            runs = {}
            modes = ["control", "capture", "restore", "repeat", "fresh"]
            if case == "rest":
                modes.insert(2, "capture_twice")
            for mode in modes:
                source = output / f"{case}-w{workers}-capture.cys" if mode == "fresh" else None
                if source is not None and not source.exists():
                    summary["ok"] = False
                    continue
                result = run_case(args, output, case, mode, checkpoints[case], workers, source)
                runs[mode] = result
                summary["runs"].append({k: v for k, v in result.items() if k != "data"})
                summary["ok"] &= result["ok"]
                print(json.dumps({"run": result["name"], "ok": result["ok"], "returncode": result["returncode"]}), flush=True)
                (output / "summary.json").write_text(json.dumps(summary, indent=2) + "\n")
            for pair in [("control", "capture"), ("control", "restore"),
                         ("restore", "repeat"), ("restore", "fresh"),
                         ("control", "capture_twice"), ("capture", "capture_twice")]:
                if all(item in runs for item in pair):
                    comparison = {"case": case, "workers": workers,
                        "left": pair[0], "right": pair[1], **compare(runs[pair[0]], runs[pair[1]])}
                    if pair[0] == "control" and pair[1] in ["capture", "capture_twice"]:
                        # Capture preserves the completed cellular response.
                        # Offset zero omits masks; the next step rebuilds them.
                        transparent = (comparison.get("available") is True
                            and comparison.get("body_bits_equal") is True
                            and comparison.get("sleep_equal") is True
                            and comparison.get("native_hash_equal_after_mask_rebuild") is True)
                        comparison["capture_transparency_qualified"] = transparent
                        summary["ok"] &= transparent
                    summary["comparisons"].append(comparison)
        result = run_case(args, output, "moving", "adversarial", 20, workers)
        summary["runs"].append({k: v for k, v in result.items() if k != "data"})
        summary["ok"] &= result["ok"]
        print(json.dumps({"run": result["name"], "ok": result["ok"], "returncode": result["returncode"]}), flush=True)
    (output / "summary.json").write_text(json.dumps(summary, indent=2) + "\n")
    print(json.dumps({"ok": summary["ok"], "summary": str(output / "summary.json")}), flush=True)
    return 0 if summary["ok"] else 1


if __name__ == "__main__":
    sys.exit(main())
