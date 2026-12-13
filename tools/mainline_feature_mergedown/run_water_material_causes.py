#!/usr/bin/env python3
"""Execute the unchanged river and zero-growth Plant control on all selected Water profiles.

This is a material-cause diagnostic, not a solver benchmark or physical-owner
acceptance. Every tick must close against the named Plant sink in the native
executable; independent sampled stored-cell census is checked there as well.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/water_dynamics"))
from run_comparison import PROFILES, REFERENCE_PROFILES  # retained eleven, no extra experimental points


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def records(output: str, prefix: str) -> list[dict]:
    return [json.loads(line[len(prefix):]) for line in output.splitlines() if line.startswith(prefix)]


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--binary", required=True, type=Path)
    p.add_argument("--output", required=True, type=Path)
    p.add_argument("--workers", type=int, nargs="+", default=[1, 4])
    p.add_argument("--ticks", type=int, default=120)
    p.add_argument("--timeout", type=float, default=300)
    args = p.parse_args()
    if (not 120 <= args.ticks <= 1200 or args.timeout <= 0 or not args.workers
            or len(set(args.workers)) != len(args.workers) or any(not 1 <= w <= 32 for w in args.workers)):
        p.error("requires 120..1200 ticks, positive deadline and distinct workers in 1..32")
    binary = args.binary.resolve(strict=True)
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    scene = ROOT / "native/bench/data/water_dynamics/river-006-canvas.txt"
    source, tree = subprocess.check_output(
        ["git", "-C", str(ROOT), "rev-parse", "HEAD", "HEAD^{tree}"], text=True).splitlines()
    paths = subprocess.check_output(["git", "-C", str(ROOT), "ls-files", "native"], text=True).splitlines()
    inputs = {name: digest(ROOT / name) for name in paths if (ROOT / name).is_file()}
    for name in ("tools/water_dynamics/run_comparison.py",
                 "tools/mainline_feature_mergedown/water_material_causes.cpp",
                 "tools/mainline_feature_mergedown/run_water_material_causes.py"):
        inputs[name] = digest(ROOT / name)
    identity = {"schema": "mainline-feature-water-causes-v1", "source": source, "tree": tree,
                "dirty_paths": subprocess.check_output(
                    ["git", "-C", str(ROOT), "status", "--porcelain=v1", "--untracked-files=no"], text=True).splitlines(),
                "binary_sha256": digest(binary), "river_sha256": digest(scene), "inputs": inputs,
                "profiles": REFERENCE_PROFILES, "workers": args.workers, "ticks": args.ticks,
                "scope": "Native material-cause diagnostic; no graphical, performance or owner acceptance"}
    (output / "identity.json").write_text(json.dumps(identity, indent=2) + "\n", encoding="utf-8")
    expected_samples = [0, *range(30, args.ticks + 1, 30)]
    if expected_samples[-1] != args.ticks:
        expected_samples.append(args.ticks)
    rows = []
    for workers in args.workers:
        for profile in REFERENCE_PROFILES:
            pair = []
            for control in ("authored_plant", "zero_energy_plant"):
                name = f"{profile}-{workers}w-{control}"
                command = [str(binary), str(scene), profile, control, f"workers={workers}",
                           f"ticks={args.ticks}", "gas=0", *PROFILES[profile]]
                row = {"name": name, "profile": profile, "workers": workers, "control": control,
                       "command": command, "status": "FAIL"}
                try:
                    run = subprocess.run(command, capture_output=True, text=True, timeout=args.timeout)
                    (output / f"{name}.stdout").write_text(run.stdout, encoding="utf-8")
                    (output / f"{name}.stderr").write_text(run.stderr, encoding="utf-8")
                    samples = records(run.stdout, "RIVER_CAUSE ")
                    final = records(run.stdout, "RIVER_CAUSE_RESULT ")
                    row.update(exit_code=run.returncode, samples=samples, completion=final)
                    valid = (run.returncode == 0 and len(final) == 1 and final[0] == {"completed": True, "ticks": args.ticks}
                             and [s["tick"] for s in samples] == expected_samples)
                    for sample in samples:
                        valid = valid and (sample["profile"] == profile and sample["control"] == control
                            and sample["workers_requested"] == workers and sample["initial_water"] == 62875350
                            and sample["initial_plant_cells"] == 3600
                            and sample["water"] == sample["visible"] + sample["overfill"] + sample["ballistic"]
                            and sample["water"] + sample["plant_consumed"] == sample["initial_water"]
                            and sample["kernel_rule"] == "int.kernel.plant.growth.v1"
                            and sample["unexplained_water_loss"] == 0)
                    if valid:
                        last = samples[-1]
                        valid = (last["plant_consumed"] > 0 and last["plant_cells"] > 3600) if control == "authored_plant" else (
                            last["plant_consumed"] == 0 and last["plant_cells"] == 3600)
                    if valid:
                        row["status"] = "PASS"
                except (OSError, ValueError, KeyError, TypeError, subprocess.TimeoutExpired) as error:
                    row["error"] = repr(error)
                rows.append(row)
                pair.append(row)
                (output / "register.json").write_text(json.dumps(rows, indent=2) + "\n", encoding="utf-8")
                print(f'{name}: {row["status"]}', flush=True)
            # Both arms must retain the same actual initial material populations.
            if all(r["status"] == "PASS" for r in pair):
                if pair[0]["samples"][0]["material_cells"] != pair[1]["samples"][0]["material_cells"]:
                    pair[1]["status"] = "FAIL"
                    pair[1]["error"] = "Plant control changed initial material geometry"
    required = len(args.workers) * len(REFERENCE_PROFILES) * 2
    passed = sum(r["status"] == "PASS" for r in rows)
    summary = {"source": source, "tree": tree, "required": required, "passed": passed,
               "result": "PASS" if len(rows) == required and passed == required else "FAIL"}
    (output / "register.json").write_text(json.dumps(rows, indent=2) + "\n", encoding="utf-8")
    (output / "summary.json").write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(summary), flush=True)
    return int(summary["result"] != "PASS")


if __name__ == "__main__":
    raise SystemExit(main())
