#!/usr/bin/env python3
"""Alternate explicitly listed runtime arms through a bounded Godot experiment plan."""
from __future__ import annotations
import argparse
from datetime import datetime, timezone
import json
from pathlib import Path
import subprocess
import sys

from run_godot_lab import HERE, identity, sha256


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--plan", type=Path, required=True)
    parser.add_argument("--variants", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--scratch", type=Path)
    parser.add_argument("--repeats", type=int, default=3)
    parser.add_argument("--timeout", type=float, default=180)
    args = parser.parse_args()
    plan = json.loads(args.plan.read_text())
    variants = json.loads(args.variants.read_text())
    args.output.mkdir(parents=True, exist_ok=True)
    arms = []
    for variant in variants["variants"]:
        library = Path(variant["library"]).resolve()
        engine = Path(variant["godot"]).resolve()
        if sha256(library) != variant["library_sha256"]:
            raise ValueError(f"Unexpected library bytes for {variant['id']}")
        if sha256(engine) != variant["godot_sha256"]:
            raise ValueError(f"Unexpected Godot bytes for {variant['id']}")
        for threads in variant["threads"]:
            arms.append((variant, str(threads)))
    manifest = {"schema_version": 1, "experiment": "RAPIER-RENAISSANCE-001", "status": "Draft/HOLD",
                "started_utc": datetime.now(timezone.utc).isoformat(), "plan": identity(args.plan),
                "variants": identity(args.variants), "runner": identity(Path(__file__)),
                "repeats": args.repeats, "watchdog_seconds": args.timeout,
                "ordering": "Cases in registered order; arm order reversed on odd repetitions; no concurrent timed physics processes.",
                "attempts": []}
    failed = 0
    for case in plan["cases"]:
        parameter_file = args.output / (case["id"] + "-parameters.json")
        parameter_file.write_text(json.dumps(case["parameters"], indent=2) + "\n")
        for repeat in range(args.repeats):
            ordered = arms if repeat % 2 == 0 else list(reversed(arms))
            for variant, threads in ordered:
                run_id = f"{case['id']}-{variant['id']}-t{threads}-r{repeat}"
                output = args.output / (run_id + ".json")
                command = [sys.executable, str(HERE / "run_godot_lab.py"),
                           "--godot", variant["godot"], "--addon-library", variant["library"],
                           "--variant", variant["id"], "--threads", threads,
                           "--parameters", str(parameter_file), "--timeout", str(args.timeout),
                           "--output", str(output)]
                if args.scratch: command.extend(["--scratch", str(args.scratch)])
                result = subprocess.run(command, check=False)
                failed += result.returncode != 0
                manifest["attempts"].append({"id": run_id, "case": case["id"], "variant": variant["id"],
                                             "threads": threads, "repeat": repeat,
                                             "runner_exit": result.returncode,
                                             "receipt": identity(output) if output.exists() else None})
                (args.output / "campaign.json").write_text(json.dumps(manifest, indent=2) + "\n")
    manifest["finished_utc"] = datetime.now(timezone.utc).isoformat()
    manifest["measurement_failures"] = failed
    (args.output / "campaign.json").write_text(json.dumps(manifest, indent=2) + "\n")
    return int(failed > 0)


if __name__ == "__main__":
    raise SystemExit(main())
