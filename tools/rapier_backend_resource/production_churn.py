#!/usr/bin/env python3
"""Run the unchanged #856 World-churn witness against exact production inputs.

This is external resource characterization, not a coupled throughput benchmark
and not an assertion that retained allocator pages are leaked allocations.
"""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import tempfile

import monitor

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
REPAIR = ROOT / "research/rapier-backend-repair-001"
BASELINE = {
    "linux": "0ef754be0cc5f59033254fc0a988b4709bd4cab090472f63cffb1b4128e5d54a",
    "windows": "80f668dc810c3a718ea1736eb7def0645f8ad6fef66bce949e328009e25a6ccc",
}
ORDER = ("boundary-repair", "production-repair", "production-repair", "boundary-repair")


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def verified_inputs(args):
    system = "windows" if os.name == "nt" else "linux"
    binary = ("libgodot_rapier.windows.x86_64-pc-windows-msvc.dll" if os.name == "nt"
              else "libgodot_rapier.linux.x86_64-unknown-linux-gnu.so")
    manifest = json.loads((args.candidate / "rapier-build.json").read_text())
    library = args.candidate / binary
    if (sha(args.baseline) != BASELINE[system] or
        manifest["variant"] != "production-repair" or
        manifest["source_sha"] != args.expected_build_source or
        manifest["platform"] != system or
        manifest["join_regression_exit"] != 0 or manifest["core_probe_exit"] != 0 or
        not manifest["production_patches_applied"] or
        manifest["artifacts"][binary] != sha(library) or
        manifest["godot_sha256"] != sha(args.godot) or
        manifest["build_inputs"]["crate_version"] != "0.35.1" or
        manifest["build_inputs"]["addon_tag"] != "v0.35.2"):
        raise ValueError("Runtime custody or selected-line build receipt mismatch")
    version = subprocess.check_output([str(args.godot), "--version"], text=True, timeout=30).strip()
    if version != "4.7.stable.official.5b4e0cb0f":
        raise ValueError("Pinned Godot 4.7 is required")
    tree = subprocess.check_output(
        ["git", "rev-parse", args.expected_build_source + "^{tree}"], cwd=ROOT, text=True).strip()
    lock = json.loads((ROOT / "third_party/rapier-bvh-build.lock.json").read_text())
    if manifest["source_tree"] != tree or manifest["build_inputs"] != lock:
        raise ValueError("Build tree or selected lock mismatch")
    paths = set(json.loads((REPAIR / "reference-builds.json").read_text())["input_blobs"])
    paths.add("research/rapier-backend-repair-001/production-applicability.json")
    paths.update("research/rapier-backend-repair-001/patches/" + name
                 for name in manifest["production_patch_sha256"])
    for path in paths:
        built = subprocess.check_output(["git", "show", args.expected_build_source + ":" + path], cwd=ROOT)
        if hashlib.sha256(built).hexdigest() != sha(ROOT / path):
            raise ValueError("Current build input differs from built source: " + path)
    for name, expected in manifest["artifacts"].items():
        if Path(name).name != name or sha(args.candidate / name) != expected:
            raise ValueError("Original candidate artifact hash mismatch: " + name)
    return {"boundary-repair": args.baseline, "production-repair": library}, manifest


def execute(args, library, destination, count):
    destination.mkdir()
    phase, output = destination / "phase.json", destination / "result.json"
    config = {"count": count, "cycles": args.cycles, "expect_refresh": True,
              "phase_path": str(phase), "output": str(output)}
    monitor.write(destination / "config.json", config)
    with tempfile.TemporaryDirectory(prefix="rapier-production-resource-") as td:
        project = Path(td)
        for name in ("project.godot", "backend.gdextension"):
            shutil.copy2(REPAIR / name, project / name)
        shutil.copy2(HERE / "churn.gd", project / "churn.gd")
        shutil.copy2(library, project / ("godot_rapier.dll" if os.name == "nt" else "libgodot_rapier.so"))
        (project / ".godot").mkdir()
        (project / ".godot/extension_list.cfg").write_text("res://backend.gdextension\n")
        command = [str(args.godot), "--headless", "--audio-driver", "Dummy", "--path", str(project),
                   "--script", "res://churn.gd", "--", str(destination / "config.json")]
        with (destination / "stdout.txt").open("wb") as out, (destination / "stderr.txt").open("wb") as err:
            done = monitor.run(command, cwd=project, stdout=out, stderr=err, timeout=240,
                               receipt=destination / "resource-samples.json", phase_path=phase,
                               sample_seconds=args.sample_seconds)
    log = (destination / "stdout.txt").read_text(errors="replace") + (destination / "stderr.txt").read_text(errors="replace")
    raw = json.loads(output.read_text())
    samples = json.loads((destination / "resource-samples.json").read_text())
    if (done.returncode != 0 or not raw["ok"] or not samples["ok"] or
        any(x in log for x in ("SCRIPT ERROR:", "Parse Error:", "ERROR:", "FATAL:", "panicked at")) or
        log.count("RAPIER_RESOURCE_CHURN ") != 1 or raw["count"] != count or
        raw["cycles"] != args.cycles or len(raw["rows"]) != args.cycles or
        any(row["cycle"] != i or row["admitted"] != count or row["retired"] != count or
            len(row["step_us"]) != 8 or not row["immediate"] or not row["refreshed"]
            for i, row in enumerate(raw["rows"]))):
        raise ValueError("Churn fixture failed: " + str(destination))
    return {"cycles": args.cycles, "count": count, "runtime_sha256": sha(library),
            "resource_receipt_sha256": sha(destination / "resource-samples.json"),
            "result_sha256": sha(output), "process_samples": samples["summary"],
            **monitor.phase_summary(samples, args.cycles)}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--godot", type=Path, required=True)
    p.add_argument("--baseline", type=Path, required=True)
    p.add_argument("--candidate", type=Path, required=True)
    p.add_argument("--expected-build-source", required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--workers", type=int, default=4,
                   help="Retained request label; selected addon pool sizing is automatic")
    p.add_argument("--counts", default="256,1024")
    p.add_argument("--cycles", type=int, default=24)
    p.add_argument("--sample-seconds", type=float, default=0.05,
                   help="External monitor cadence; every phase still requires two real process samples")
    args = p.parse_args()
    args.godot, args.baseline, args.candidate, args.output = (
        x.resolve() for x in (args.godot, args.baseline, args.candidate, args.output))
    counts = [int(n) for n in args.counts.split(",")]
    if (args.workers < 1 or args.cycles < 8 or not counts or min(counts) < 1 or
        len(counts) != len(set(counts)) or not 0.02 <= args.sample_seconds <= 0.5):
        p.error("Positive workers/unique populations, at least eight World cycles and a 0.02–0.5 second monitor cadence required")
    args.output.mkdir(parents=True, exist_ok=False)
    report = {"schema": "rapier-production-resource/v1", "ok": False,
              "started_utc": datetime.now(timezone.utc).isoformat(), "host": platform.platform(),
              "apparatus_source": subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip(),
              "apparatus_sha256": {name: sha(HERE / name) for name in ("production_churn.py", "churn.gd", "monitor.py")},
              "project_sha256": {name: sha(REPAIR / name) for name in ("project.godot", "backend.gdextension")},
              "workers": args.workers, "counts": counts, "cycles": args.cycles, "order": ORDER, "rows": [],
              "sample_seconds": args.sample_seconds,
              "rapier_worker_policy": "Selected addon 0.35.2 ignores GODOT_RAPIER_NUM_THREADS and chooses its pool from performance-core count. Requested labels are not controlled solver thread counts.",
              "scope": "Original #856 physical churn and external monitor unchanged. Separate instrumented resource evidence; no throughput or universal leak verdict."}
    try:
        for name, expected in report["apparatus_sha256"].items():
            relative = str((HERE / name).relative_to(ROOT)).replace(os.sep, "/")
            committed = subprocess.check_output(["git", "show", "HEAD:" + relative], cwd=ROOT)
            if hashlib.sha256(committed).hexdigest() != expected:
                raise ValueError("Uncommitted resource apparatus: " + name)
        report["apparatus_committed"] = True
        libraries, manifest = verified_inputs(args)
        report.update(engine_sha256=sha(args.godot), build_source=manifest["source_sha"],
                      build_tree=manifest["source_tree"], build_manifest_sha256=sha(args.candidate / "rapier-build.json"))
        os.environ["GODOT_RAPIER_NUM_THREADS"] = str(args.workers)
        for count in counts:
            for block, variant in enumerate(ORDER):
                row = execute(args, libraries[variant], args.output / f"churn-{count}-{block}-{variant}", count)
                report["rows"].append({"variant": variant, "block": block, **row})
                monitor.write(args.output / "summary.json", report)
                print(json.dumps({"count": count, "block": block, "variant": variant, "ok": True}), flush=True)
        report["world_lifetimes"] = sum(r["cycles"] for r in report["rows"])
        report["body_lifetimes"] = sum(r["cycles"] * r["count"] for r in report["rows"])
        report["ok"] = len(report["rows"]) == len(counts) * len(ORDER)
    except (Exception, SystemExit) as error:
        report["error"] = f"{type(error).__name__}: {error}"
        print(report["error"], flush=True)
    finally:
        report["finished_utc"] = datetime.now(timezone.utc).isoformat()
        monitor.write(args.output / "summary.json", report)
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
