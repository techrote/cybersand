#!/usr/bin/env python3
"""Run the bounded Taper preview recovery with retained source-matched runtimes.

Uses the existing engine, runtime, profile, process-custody and watchdog owners.
This is supplemental component qualification, not the complete PAINT campaign.
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/rapier_synthesis"))
import qualify
import check_art_runtime
import run_godot_regressions as runner

CASES = ("test_paint_taper_erase_preview", "test_paint_editor_shapes")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    engine = parser.add_mutually_exclusive_group(required=True)
    engine.add_argument("--godot", type=Path)
    engine.add_argument("--godot-archive", type=Path)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    result = {"scope": "Taper eraser preview component and original native shape control",
              "status": "failed", "results": [], "full_paint_qualification": False,
              "portable_or_physical_owner_acceptance": False, "disposition": "Draft/HOLD"}
    try:
        source = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
        if source != args.expected_source:
            raise ValueError("Checkout differs from requested source")
        result["source"] = source
        result["tree"] = subprocess.check_output(["git", "rev-parse", "HEAD^{tree}"], cwd=ROOT, text=True).strip()
        result["custody"] = qualify.source_custody(require_clean=True)
        platform = "windows" if os.name == "nt" else "linux"
        result["runtime"] = check_art_runtime.check(ROOT, platform)
        if args.godot_archive:
            binary, identity = qualify.prepare_engine(args.godot_archive.resolve())
        else:
            binary = args.godot.resolve()
            version = subprocess.check_output([str(binary), "--version"], cwd=ROOT, text=True).strip()
            lock = json.loads((ROOT / "third_party/godot-runtime.lock.json").read_text())
            if version != lock["godot_version"]:
                raise ValueError("Godot version differs from pinned runtime")
            identity = {"version": version, "binary_sha256": qualify.workloads.sha(binary)}
        result["engine"] = identity
        imported = qualify.execute("import", [str(binary), "--headless", "--path", "godot", "--editor", "--quit"],
                                   output, 1200)
        result["results"].append(imported)
        if imported["status"] != "pass":
            raise ValueError("Original exact-source import failed")
        registered = {case.name: case for case in runner.discover_cases()}
        for name in CASES:
            case = registered[name]
            marker = ("PAINT_TAPER_ERASE_PREVIEW checks=11 failures=0"
                      if name == CASES[0] else "PAINT_EDITOR_SHAPES ")
            row = qualify.execute(name, [str(binary), "--headless", "--path", "godot", *case.flags],
                                  output, case.timeout, marker)
            result["results"].append(row)
            if row["status"] != "pass":
                raise ValueError("Complete registered component failed: " + name)
            if name == CASES[1]:
                text = (output / (name + ".log")).read_text(encoding="utf-8")
                reports = [json.loads(line.removeprefix(marker)) for line in text.splitlines() if line.startswith(marker)]
                if (len(reports) != 1 or reports[0].get("checks") != 284 or reports[0].get("failures") != 0
                        or reports[0].get("actual_native_readback") is not True):
                    raise ValueError("Original native shape population was incomplete")
                result["native_shapes"] = reports[0]
        result["status"] = "passed"
    except (OSError, ValueError, KeyError, RuntimeError, subprocess.SubprocessError) as error:
        result["error"] = str(error)
        print(result["error"], file=sys.stderr)
    finally:
        (output / "qualification.json").write_text(json.dumps(result, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    return 0 if result["status"] == "passed" else 1


if __name__ == "__main__":
    raise SystemExit(main())
