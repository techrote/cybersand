#!/usr/bin/env python3
"""Recover numeric trajectories and require equality to every frozen sample.

This supplemental observer runs the original fixture/context with original
requests, settings and step count. Original campaign verdicts are untouched.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/ci"))
from package_rapier_adversarial import inspect_campaign


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--campaign", type=Path, action="append", required=True)
    p.add_argument("--godot", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    args = p.parse_args()
    require(not args.output.exists(), "Preserve prior trace output")
    args.output.mkdir(parents=True)
    observer = Path(__file__).with_name("trace_frozen_case.gd")
    rows = []
    for campaign in args.campaign:
        campaign = campaign.resolve()
        inspection = inspect_campaign(campaign)
        require(not inspection["errors"], "Original campaign custody: " + str(inspection["errors"]))
        identity = json.loads((campaign / "identity.json").read_text())
        original = json.loads((campaign / "campaign.json").read_text())
        require(original["completed"] and not original["source_drift"], "Original campaign incomplete or changed")
        require(sha(args.godot) == identity["godot_sha256"], "Different engine")
        project = campaign / "project"
        for relative, expected in identity["project_inputs"].items():
            path = ROOT / relative.removeprefix("external:") if relative.startswith("external:") else project / relative
            require(sha(path) == expected, "Changed original stage/input: " + relative)
        for relative, expected in identity["lab_files"].items():
            path = project / relative.removeprefix("godot/") if relative.startswith("godot/") else ROOT / relative
            require(sha(path) == expected, "Changed frozen fixture: " + relative)
        for relative, expected in identity["runtimes"].items():
            require(sha(project / relative) == expected["sha256"], "Changed runtime: " + relative)
        for result in original["results"]:
            if result["case"] not in ("thin_wall_ccd_fast", "thin_wall_no_ccd_control", "thin_wall_missing_barrier_control"):
                continue
            case = campaign / "cases" / result["label"]
            output = args.output / (campaign.name + "--" + result["case"])
            output.mkdir()
            capture = output / "trace.json"
            command = [str(args.godot.resolve()), "--headless", "--path", str(project),
                       "--script", str(observer), "--", "--request=" + str(case / "request.json"),
                       "--output=" + str(capture.resolve())]
            with (output / "stdout.log").open("x") as stdout, (output / "stderr.log").open("x") as stderr:
                process = subprocess.run(command, stdout=stdout, stderr=stderr, text=True, timeout=30)
            text = (output / "stdout.log").read_text() + (output / "stderr.log").read_text()
            require(process.returncode == 0 and capture.is_file(), "Trace capture failed: " + str(output))
            require("ERROR:" not in text, "Engine diagnostic during capture")
            current = json.loads(capture.read_text())
            require(current["capture_complete"] and current["retired"], "Incomplete capture/retirement")
            require(current["request_sha256"] == sha(case / "request.json")
                    and current["observer_sha256"] == sha(observer), "Capture input attribution")
            samples = [json.loads(line) for line in (case / "samples.jsonl").read_text().splitlines()]
            require(len(current["frames"]) == len(samples), "Frozen frame count changed")
            for frame, previous in zip(current["frames"], samples):
                require(all(frame[k] == previous[k] for k in ("step", "state_digest", "trace_digest")), "Observer changed a frozen trajectory")
                require(hashlib.sha256(frame["frozen_rows_serialized"].encode()).hexdigest() == frame["state_digest"], "Captured numeric rows do not bind frozen digest")
            row = {"campaign": str(campaign), "identity_sha256": sha(campaign / "identity.json"),
                   "original_case": result["label"], "original_disposition": result["disposition"],
                   "request_sha256": sha(case / "request.json"), "frames": len(samples),
                   "all_frozen_frames_exact": True, "capture_sha256": sha(capture),
                   "capture": str(capture), "command": command, "exit": process.returncode}
            (output / "receipt.json").write_text(json.dumps(row, indent=2, sort_keys=True) + "\n")
            rows.append(row)
            print(campaign.name, result["case"], "exact", len(samples), flush=True)
    report = {"schema": "cybersand.rapier-production.frozen-numeric-capture.v1",
              "ok": True, "owner_physical_acceptance": False, "historical_verdicts_changed": False,
              "observer_sha256": sha(observer), "runner_sha256": sha(__file__), "rows": rows}
    (args.output / "summary.json").write_text(json.dumps(report, indent=2, sort_keys=True) + "\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
