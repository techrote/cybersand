#!/usr/bin/env python3
"""RAPIER-RENAISSANCE-R02 cross-version StateManager compatibility probe.

Loads snapshots captured by one runtime into a different target runtime. A target
process can log a StateManager deserialization error without returning an error
code because StateManager.import_state is void, so classification is based on
both logs and the lossless body checkpoint bits recorded by the R02 fixture.

This tool is research-only and never edits CyberSand saves.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
from typing import Any

SCENARIOS = ("rest", "moving", "dense", "geometry", "articulated", "separation-ray")
FORMATS = {
    "RustBincode": ("bincode", "rustbincode"),
    "Json": ("json", "json"),
    "GodotBase64": ("base64", "godotbase64"),
}
ERROR_MARKERS = (
    "Failed to deserialize state from binary",
    "Failed to deserialize state from JSON",
    "Failed to load state",
    "SCRIPT ERROR",
    "Parse Error",
)


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def load_json(path: Path) -> dict[str, Any]:
    with path.open("r", encoding="utf-8") as handle:
        return json.load(handle)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-dir", required=True, type=Path)
    parser.add_argument("--target-godot", required=True, type=Path)
    parser.add_argument("--target-project", required=True, type=Path)
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--target-rapier-threads", type=int, default=0)
    parser.add_argument("--horizon", type=int, default=30)
    parser.add_argument("--label", default="")
    args = parser.parse_args()

    source_dir = args.source_dir.resolve()
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    if args.horizon < 1 or args.horizon > 1000:
        raise SystemExit("invalid horizon")

    result: dict[str, Any] = {
        "registration": "RAPIER-RENAISSANCE-R02-CROSS-VERSION",
        "label": args.label,
        "source_dir": str(source_dir),
        "target_godot": str(args.target_godot.resolve()),
        "target_project": str(args.target_project.resolve()),
        "target_rapier_threads_requested": args.target_rapier_threads,
        "horizon": args.horizon,
        "cases": [],
    }

    for scenario in SCENARIOS:
        capture_path = source_dir / f"{scenario}-capture.json"
        if not capture_path.exists():
            result["cases"].append({
                "scenario": scenario,
                "classification": "source_capture_missing",
                "path": str(capture_path),
            })
            continue
        capture = load_json(capture_path)
        expected_bits = capture.get("checkpoint_bits", "")
        source_plugin = capture.get("rapier_plugin", "unknown")

        for fmt, (suffix, report_suffix) in FORMATS.items():
            snapshot = source_dir / f"{scenario}-state.{suffix}"
            case_dir = out / scenario / suffix
            case_dir.mkdir(parents=True, exist_ok=True)
            log_path = case_dir / "process.log"
            row: dict[str, Any] = {
                "scenario": scenario,
                "format": fmt,
                "source_plugin": source_plugin,
                "source_checkpoint_bits": expected_bits,
                "snapshot": str(snapshot),
                "snapshot_exists": snapshot.exists(),
            }
            if not snapshot.exists():
                row["classification"] = "source_snapshot_missing"
                result["cases"].append(row)
                continue

            row["snapshot_sha256"] = sha256(snapshot)
            row["snapshot_bytes"] = snapshot.stat().st_size
            cmd = [
                str(args.target_godot.resolve()),
                "--headless",
                "--path", str(args.target_project.resolve()),
                "--script", "res://tools/rapier_renaissance/state_semantics_fixture.gd",
                "--",
                str(case_dir),
                scenario,
                "resume-snapshot",
                "0",
                str(args.horizon),
                fmt,
                str(snapshot),
            ]
            env = os.environ.copy()
            if args.target_rapier_threads > 0:
                env["GODOT_RAPIER_NUM_THREADS"] = str(args.target_rapier_threads)
            proc = subprocess.run(
                cmd,
                env=env,
                text=True,
                stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT,
                timeout=300,
            )
            log_path.write_text(proc.stdout, encoding="utf-8")
            row["command"] = cmd
            row["returncode"] = proc.returncode
            row["log_sha256"] = sha256(log_path)
            row["log_markers"] = [marker for marker in ERROR_MARKERS if marker in proc.stdout]

            report_path = case_dir / f"{scenario}-resume-{report_suffix}.json"
            row["report"] = str(report_path)
            row["report_exists"] = report_path.exists()
            if proc.returncode != 0:
                row["classification"] = "target_process_failed"
            elif not report_path.exists():
                row["classification"] = "target_report_missing"
            else:
                report = load_json(report_path)
                actual_bits = report.get("checkpoint_bits", "")
                row["target_plugin"] = report.get("rapier_plugin", "unknown")
                row["target_platform"] = report.get("platform", "")
                row["target_engine"] = report.get("engine", "")
                row["target_checkpoint_bits"] = actual_bits
                row["checkpoint_equal"] = bool(expected_bits) and actual_bits == expected_bits
                if row["checkpoint_equal"] and not row["log_markers"]:
                    row["classification"] = "imported_checkpoint_exact"
                elif row["checkpoint_equal"]:
                    row["classification"] = "checkpoint_equal_with_import_warning"
                elif row["log_markers"]:
                    row["classification"] = "refused_or_deserialization_failed"
                else:
                    row["classification"] = "import_not_equivalent_or_unproven"
            result["cases"].append(row)

    counts: dict[str, int] = {}
    for row in result["cases"]:
        key = str(row.get("classification", "unclassified"))
        counts[key] = counts.get(key, 0) + 1
    result["counts"] = counts
    output = out / "cross-version-summary.json"
    output.write_text(json.dumps(result, indent=2, sort_keys=True), encoding="utf-8")
    print(output)
    print(json.dumps(counts, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
