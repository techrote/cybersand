#!/usr/bin/env python3
"""Matched ABBA measurement of fresh and unchanged explicit query refreshes.

Correctness is gated; timing distributions are descriptive without a hard
speedup threshold. Zero microseconds means below the fixture timer resolution.
"""
import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import statistics
import subprocess
import sys

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
BASELINE_HASH = {
    "linux": "0ef754be0cc5f59033254fc0a988b4709bd4cab090472f63cffb1b4128e5d54a",
    "windows": "80f668dc810c3a718ea1736eb7def0645f8ad6fef66bce949e328009e25a6ccc",
}
ORDER = ("boundary-repair", "production-repair", "production-repair", "boundary-repair")


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def distribution(values):
    values = sorted(values)
    def percentile(fraction):
        return values[max(0, math.ceil(len(values) * fraction) - 1)]
    return {"samples": len(values), "min_us": values[0], "p50_us": statistics.median(values),
            "p95_us": percentile(.95), "p99_us": percentile(.99), "max_us": values[-1],
            "sum_us": sum(values), "zero_resolution_samples": values.count(0)}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--godot", type=Path, required=True)
    p.add_argument("--baseline", type=Path, required=True)
    p.add_argument("--candidate", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    args = p.parse_args()
    godot, baseline, candidate, output = (x.resolve() for x in (args.godot, args.baseline, args.candidate, args.output))
    output.mkdir(parents=True, exist_ok=False)
    system = "windows" if os.name == "nt" else "linux"
    binary = ("libgodot_rapier.windows.x86_64-pc-windows-msvc.dll" if os.name == "nt"
              else "libgodot_rapier.linux.x86_64-unknown-linux-gnu.so")
    manifest = json.loads((candidate / "rapier-build.json").read_text())
    libraries = {"boundary-repair": baseline, "production-repair": candidate / binary}
    report = {"schema": "rapier-query-reuse-abba/v1", "ok": False, "order": ORDER,
              "apparatus_source": subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip(),
              "runner_sha256": sha(Path(__file__)), "backend_build_source": manifest["source_sha"],
              "library_sha256": {variant: sha(path) for variant, path in libraries.items()},
              "engine_sha256": sha(godot), "rows": [], "distributions": {},
              "scope": "Isolated explicit query refresh cost under matched fixed collider populations. Not coupled application throughput. Microsecond resolution; automatic selected-addon pool sizing."}
    try:
        if (sha(baseline) != BASELINE_HASH[system] or sha(candidate / binary) != manifest["artifacts"][binary]
                or sha(godot) != manifest["godot_sha256"] or manifest["variant"] != "production-repair"):
            raise ValueError("Exact runtime admission failed")
        relative = str(Path(__file__).resolve().relative_to(ROOT)).replace(os.sep, "/")
        committed = subprocess.check_output(["git", "show", "HEAD:" + relative], cwd=ROOT)
        if hashlib.sha256(committed).hexdigest() != report["runner_sha256"]:
            raise ValueError("Query comparison runner is not committed")
        source_identity = None
        for count in (32, 256, 1024):
            for block, variant in enumerate(ORDER):
                destination = output / f"query-{count}-b{block}-{variant}"
                command = [sys.executable, str(HERE / "production_run.py"), "--godot", str(godot),
                           "--library", str(libraries[variant]), "--output", str(destination),
                           "--variant", variant, "--workers", "1", "--repeat", "2", "--only", f"query-reuse-{count}"]
                with (output / f"query-{count}-b{block}.log").open("wb") as log:
                    done = subprocess.run(command, stdout=log, stderr=subprocess.STDOUT, timeout=120)
                raw = json.loads((destination / "campaign.json").read_text())
                if done.returncode != 0 or not raw["apparatus_ok"] or not raw["required_boundaries_ok"] or len(raw["rows"]) != 2:
                    raise ValueError("Matched query correctness or process census failed")
                if raw["library_sha256"] != report["library_sha256"][variant] or raw["engine_sha256"] != report["engine_sha256"]:
                    raise ValueError("Executed runtime changed")
                if source_identity is None:
                    source_identity = raw["source_sha256"]
                elif raw["source_sha256"] != source_identity:
                    raise ValueError("Matched query apparatus changed")
                for process in raw["rows"]:
                    first = [row["first_us"] for row in process["result"]["rows"]]
                    repeated = [value for row in process["result"]["rows"] for value in row["repeat_us"]]
                    report["rows"].append({"population": count, "block": block, "variant": variant,
                        "process_id": process["id"], "first_refresh_us": first, "unchanged_refresh_us": repeated,
                        "first_refresh": distribution(first), "unchanged_refresh": distribution(repeated),
                        "campaign_sha256": sha(destination / "campaign.json")})
                (output / "summary.json").write_text(json.dumps(report, indent=2) + "\n")
                print(json.dumps({"population": count, "block": block, "variant": variant, "ok": True}), flush=True)
        for count in (32, 256, 1024):
            report["distributions"][str(count)] = {}
            for variant in libraries:
                rows = [r for r in report["rows"] if r["population"] == count and r["variant"] == variant]
                if len(rows) != 4:
                    raise ValueError("Incomplete ABBA pairing")
                report["distributions"][str(count)][variant] = {
                    "processes": len(rows),
                    "first_refresh": distribution([x for r in rows for x in r["first_refresh_us"]]),
                    "unchanged_refresh": distribution([x for r in rows for x in r["unchanged_refresh_us"]])}
        report.update(ok=len(report["rows"]) == 24, fixture_source_sha256=source_identity)
    except (Exception, SystemExit) as error:
        report["error"] = f"{type(error).__name__}: {error}"
        print(report["error"], flush=True)
    finally:
        (output / "summary.json").write_text(json.dumps(report, indent=2) + "\n")
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
