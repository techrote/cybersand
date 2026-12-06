#!/usr/bin/env python3
"""Independent four-process ABBA evidence for experimental Megaflora direction elision.

Control and candidate are compiled from the exact native source; this script
compares every non-timing native tick row, all snapshots, events, seed recipes
and stored semantic summaries. It never assigns production-admission PASS.
"""
from __future__ import annotations

import argparse
import csv
import hashlib
import json
import math
from pathlib import Path
import subprocess
import sys

ORDER = ("control", "candidate", "candidate", "control")
LITERAL = ("seed-recipe.rects", "snapshots.jsonl", "events.jsonl")
VOLATILE_SUMMARY = ("seconds", "nanoseconds", "wall", "memory", "_ms", "per_second")
VOLATILE_FIELDS = {"native_ns", "observed_workers"}


def require(ok: bool, message: str) -> None:
    if not ok:
        raise ValueError(message)


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def semantic_tick_rows(path: Path) -> tuple[int, str]:
    h = hashlib.sha256()
    n = 0
    with path.open(newline="", encoding="utf-8") as src:
        reader = csv.DictReader(src)
        require(reader.fieldnames is not None, "missing native tick header")
        keys = [key for key in reader.fieldnames if key not in VOLATILE_FIELDS]
        require("tick" in keys and "visited_cells" in keys and "moved_cells" in keys,
                "incomplete semantic native tick ledger")
        for row in reader:
            require(row["tick"] == str(n+1), "out-of-order or absent native update")
            h.update(json.dumps([row[k] for k in keys], separators=(",", ":")).encode())
            h.update(b"\n")
            n += 1
    return n, h.hexdigest()


def arm_name(i: int, role: str, candidate_label: str) -> str:
    return f"{i}-{'control' if role == 'control' else candidate_label}"


def inspect(root: Path, case: str, workers: int, candidate_label: str) -> dict:
    paths = [root / arm_name(i, role, candidate_label) / case
             for i, role in enumerate(ORDER)]
    require(all(p.is_dir() for p in paths), "missing process directory")
    summaries = [json.loads((p/"summary.json").read_text()) for p in paths]
    literal = {name:[digest(p/name) for p in paths] for name in LITERAL}
    for name, hashes in literal.items():
        require(len(set(hashes)) == 1, "different semantic literal: "+name)
    ticks = [semantic_tick_rows(p/"ticks.csv") for p in paths]
    require(len(set(ticks)) == 1, "per-tick work or scheduler semantics differed")
    ignored = {k for k in summaries[0] if any(t in k for t in VOLATILE_SUMMARY)}
    ignored.add("source_label")
    checked = [k for k in summaries[0] if k not in ignored]
    for summary in summaries[1:]:
        require(all(summary.get(k) == summaries[0][k] for k in checked),
                "semantic summary differs from original control")
    durations = [s["active_native_seconds"] for s in summaries]
    require(all(isinstance(x, (int,float)) and x > 0 and math.isfinite(x)
                for x in durations), "invalid active duration")
    ratio = math.sqrt(durations[0]*durations[3]/(durations[1]*durations[2]))
    return {
        "schema": "cybersand.megaflora-007.direction-elision-abba-research.v1",
        "status": "EXACT_LOCAL_RESEARCH_ONLY_NOT_ADMITTED",
        "case": case, "workers": workers, "order": list(ORDER),
        "control_active_seconds": [durations[0],durations[3]],
        "candidate_active_seconds": [durations[1],durations[2]],
        "candidate_over_control_active_throughput": ratio,
        "improvement_percent": 100*(ratio-1),
        "complete_tick_rows": ticks[0][0],
        "semantic_work_ledger_sha256": ticks[0][1],
        "literal_sha256": {k:v[0] for k,v in literal.items()},
        "semantic_summary_fields_checked": checked,
        "historical_failure_unchanged": True,
        "qualified_for_production": False,
        "limitations": [
            "No multi-host timing generalization",
            "No original ordinary-material p99 gate",
            "No source-pinned MSVC qualification",
            "No Windows graphical or portable evaluator claim",
        ],
    }


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--control", type=Path, required=True)
    p.add_argument("--candidate", type=Path, required=True)
    p.add_argument("--case", required=True)
    p.add_argument("--workers", type=int, choices=(1,4), required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--seconds", type=int, default=600)
    p.add_argument("--reuse", action="store_true")
    p.add_argument("--candidate-label", default="candidate",
                   choices=("candidate", "direction"))
    a = p.parse_args()
    require(a.seconds in range(1,601), "invalid bench seconds")
    if not a.reuse:
        require(not a.output.exists(), "output must be new")
        a.output.mkdir(parents=True)
        for i, role in enumerate(ORDER):
            binary = (a.control if role == "control" else a.candidate).resolve(strict=True)
            dest = a.output / arm_name(i,role,a.candidate_label)
            command = [str(binary),str(dest),"--case",a.case,"--workers",str(a.workers),
                       "--seconds",str(a.seconds),"--source-label",role,"--no-captures"]
            process = subprocess.run(command, capture_output=True, text=True, check=False)
            (a.output/(arm_name(i,role,a.candidate_label)+".log")).write_text(
                process.stdout+process.stderr)
            require(process.returncode == 0, "native process failed: "+role)
    report = inspect(a.output,a.case,a.workers,a.candidate_label)
    (a.output/"direction-elision-review.json").write_text(
        json.dumps(report,indent=2)+"\n")
    print(json.dumps({k:report[k] for k in
                      ("status","case","workers","improvement_percent")}))


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError) as error:
        print("RESEARCH_REJECTED: "+str(error),file=sys.stderr)
        raise SystemExit(1)
