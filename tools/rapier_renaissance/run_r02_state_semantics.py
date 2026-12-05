#!/usr/bin/env python3
"""RAPIER-RENAISSANCE-R02 save/restore and continuation runner.

This runner does not modify CyberSand saves or dependency locks. It launches the
opt-in Godot fixture in fresh processes and compares exact body-state bit traces
with numerical deltas.

Typical:
  python tools/rapier_renaissance/run_r02_state_semantics.py \
      --godot C:/Godot_v4.7-stable_win64_console.exe \
      --suite --out artifacts/rapier-r02/current

Run the same command with a source-matched prospective v0.36.1 build into a
separate output directory, then retain both directories as qualification evidence.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import subprocess
import sys
from typing import Any

SCENARIO_DEFAULTS = {
    "rest": (240, 180),
    "moving": (15, 180),
    "dense": (35, 180),
    "geometry": (30, 180),
    "articulated": (75, 240),
    "separation-ray": (120, 60),
}
FORMATS = ("RustBincode", "Json", "GodotBase64")


def parse_args() -> argparse.Namespace:
    repo = Path(__file__).resolve().parents[2]
    parser = argparse.ArgumentParser()
    parser.add_argument("--godot", required=True, help="Godot console/headless executable")
    parser.add_argument("--project", default=str(repo / "godot"))
    parser.add_argument("--out", required=True)
    parser.add_argument("--suite", action="store_true")
    parser.add_argument("--scenarios", default=",".join(SCENARIO_DEFAULTS))
    parser.add_argument("--formats", default=",".join(FORMATS))
    parser.add_argument("--rapier-threads", type=int, default=0,
                        help="Sets GODOT_RAPIER_NUM_THREADS. Upstream v0.36.1 honors this; v0.35.2 does not.")
    parser.add_argument("--keep-going", action="store_true")
    return parser.parse_args()


def run_fixture(
    args: argparse.Namespace,
    scenario: str,
    operation: str,
    warmup: int,
    horizon: int,
    fmt: str = "RustBincode",
    input_path: str = "",
) -> subprocess.CompletedProcess[str]:
    out = Path(args.out).resolve()
    out.mkdir(parents=True, exist_ok=True)
    cmd = [
        str(Path(args.godot)),
        "--headless",
        "--path", str(Path(args.project).resolve()),
        "--script", "res://tools/rapier_renaissance/state_semantics_fixture.gd",
        "--",
        str(out),
        scenario,
        operation,
        str(warmup),
        str(horizon),
        fmt,
        input_path,
    ]
    env = os.environ.copy()
    if args.rapier_threads > 0:
        env["GODOT_RAPIER_NUM_THREADS"] = str(args.rapier_threads)
    print("+", " ".join(cmd), flush=True)
    return subprocess.run(cmd, env=env, text=True, capture_output=True)


def load_json(path: Path) -> dict[str, Any]:
    with path.open("r", encoding="utf-8") as handle:
        return json.load(handle)


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def compare_traces(left: list[dict[str, Any]], right: list[dict[str, Any]]) -> dict[str, Any]:
    count = min(len(left), len(right))
    first_bit_mismatch: int | None = None
    first_value_mismatch: int | None = None
    max_abs = 0.0
    max_abs_step = -1
    max_abs_index = -1
    compared_values = 0

    for step in range(count):
        if first_bit_mismatch is None and left[step].get("bits") != right[step].get("bits"):
            first_bit_mismatch = step
        lv = left[step].get("values", [])
        rv = right[step].get("values", [])
        for index in range(min(len(lv), len(rv))):
            a = float(lv[index])
            b = float(rv[index])
            if math.isnan(a) or math.isnan(b):
                delta = math.inf if not (math.isnan(a) and math.isnan(b)) else 0.0
            else:
                delta = abs(a - b)
            compared_values += 1
            if delta != 0.0 and first_value_mismatch is None:
                first_value_mismatch = step
            if delta > max_abs:
                max_abs = delta
                max_abs_step = step
                max_abs_index = index

    return {
        "left_steps": len(left),
        "right_steps": len(right),
        "compared_steps": count,
        "exact": len(left) == len(right) and first_bit_mismatch is None,
        "first_bit_mismatch_step": first_bit_mismatch,
        "first_value_mismatch_step": first_value_mismatch,
        "max_abs_delta": max_abs,
        "max_abs_delta_step": max_abs_step,
        "max_abs_delta_value_index": max_abs_index,
        "compared_values": compared_values,
    }


def report_failure(proc: subprocess.CompletedProcess[str], label: str) -> None:
    print(f"FAILED {label} rc={proc.returncode}", file=sys.stderr)
    if proc.stdout:
        print(proc.stdout, file=sys.stderr)
    if proc.stderr:
        print(proc.stderr, file=sys.stderr)


def main() -> int:
    args = parse_args()
    scenarios = [s.strip() for s in args.scenarios.split(",") if s.strip()]
    formats = [s.strip() for s in args.formats.split(",") if s.strip()]
    unknown = sorted(set(scenarios) - set(SCENARIO_DEFAULTS))
    if unknown:
        raise SystemExit(f"unknown scenarios: {unknown}")
    unknown_formats = sorted(set(formats) - set(FORMATS))
    if unknown_formats:
        raise SystemExit(f"unknown formats: {unknown_formats}")

    out = Path(args.out).resolve()
    out.mkdir(parents=True, exist_ok=True)
    summary: dict[str, Any] = {
        "registration": "RAPIER-RENAISSANCE-R02",
        "godot": str(Path(args.godot).resolve()),
        "project": str(Path(args.project).resolve()),
        "rapier_threads_requested": args.rapier_threads,
        "scenarios": {},
    }
    had_failure = False

    for scenario in scenarios:
        warmup, horizon = SCENARIO_DEFAULTS[scenario]
        scenario_summary: dict[str, Any] = {}
        summary["scenarios"][scenario] = scenario_summary

        same = run_fixture(args, scenario, "same-process", warmup, horizon, "RustBincode")
        if same.returncode != 0:
            report_failure(same, f"{scenario} same-process")
            had_failure = True
            if not args.keep_going:
                break
            continue

        same_path = out / f"{scenario}-same-process-rustbincode.json"
        same_report = load_json(same_path)
        scenario_summary["same_process_restore"] = compare_traces(
            same_report["baseline"], same_report["restored"]
        )
        scenario_summary["projection_same_process"] = compare_traces(
            same_report["baseline"], same_report["projection"]
        )
        scenario_summary["repeated_restores"] = [
            compare_traces(same_report["baseline"], entry["trace"])
            for entry in same_report.get("repeated", [])
        ]

        capture = run_fixture(args, scenario, "capture-only", warmup, horizon)
        if capture.returncode != 0:
            report_failure(capture, f"{scenario} capture")
            had_failure = True
            if not args.keep_going:
                break
            continue

        capture_path = out / f"{scenario}-capture.json"
        captured = load_json(capture_path)
        baseline = captured["baseline"]
        scenario_summary["capture_checkpoint_bits"] = captured["checkpoint_bits"]
        scenario_summary["snapshot_files"] = {}

        for fmt in formats:
            snap = Path(captured["snapshots"][fmt]["path"])
            if not snap.exists():
                scenario_summary["snapshot_files"][fmt] = {"exists": False}
                continue
            scenario_summary["snapshot_files"][fmt] = {
                "exists": True,
                "size": snap.stat().st_size,
                "sha256": sha256(snap),
            }
            resumed = run_fixture(
                args, scenario, "resume-snapshot", 0, horizon, fmt, str(snap)
            )
            if resumed.returncode != 0:
                report_failure(resumed, f"{scenario} fresh {fmt}")
                scenario_summary[f"fresh_{fmt}"] = {"process_failed": True}
                had_failure = True
                if not args.keep_going:
                    break
                continue
            resumed_path = out / f"{scenario}-resume-{fmt.lower()}.json"
            restored = load_json(resumed_path)
            scenario_summary[f"fresh_{fmt}"] = {
                "checkpoint_exact": restored.get("checkpoint_bits") == captured.get("checkpoint_bits"),
                "trace": compare_traces(baseline, restored["trace"]),
                "provenance": {
                    key: restored.get(key)
                    for key in ("platform", "engine", "rapier_plugin", "physics_engine")
                },
            }

        projection_path = Path(captured["projection_path"])
        resumed_projection = run_fixture(
            args, scenario, "resume-projection", 0, horizon, "RustBincode", str(projection_path)
        )
        if resumed_projection.returncode != 0:
            report_failure(resumed_projection, f"{scenario} fresh projection")
            scenario_summary["fresh_projection"] = {"process_failed": True}
            had_failure = True
            if not args.keep_going:
                break
        else:
            projection_report = load_json(out / f"{scenario}-resume-projection.json")
            scenario_summary["fresh_projection"] = {
                "checkpoint_exact": projection_report.get("checkpoint_bits") == captured.get("checkpoint_bits"),
                "trace": compare_traces(baseline, projection_report["trace"]),
            }

    summary_path = out / "r02-suite-summary.json"
    summary_path.write_text(json.dumps(summary, indent=2, sort_keys=True), encoding="utf-8")
    print(f"R02 summary: {summary_path}")

    if had_failure:
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
