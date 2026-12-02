#!/usr/bin/env python3
"""Hosted paired CCD qualification without changing production runtime selection."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import sys

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--godot", type=Path, required=True)
    p.add_argument("--workspace", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    args = p.parse_args()
    workspace, output, godot = (x.resolve() for x in (args.workspace, args.output, args.godot))
    workspace.mkdir(parents=True, exist_ok=False)
    output.mkdir(parents=True, exist_ok=False)
    baseline, experiment = output / "baseline", output / "experiment"
    cache = workspace / "addon-target"
    library = ("libgodot_rapier.windows.x86_64-pc-windows-msvc.dll" if sys.platform == "win32"
               else "libgodot_rapier.linux.x86_64-unknown-linux-gnu.so")
    protected = [HERE / "build.py", ROOT / "tools/rapier_production/runtime-selection.json"]
    before = {x.relative_to(ROOT).as_posix(): sha(x) for x in protected}
    report = {"schema": "rapier-isolated-ccd-hosted/v1", "ok": False,
              "source": subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip(),
              "source_tree": subprocess.check_output(["git", "rev-parse", "HEAD^{tree}"], cwd=ROOT, text=True).strip(),
              "production_adoption": False, "owner_physical_acceptance": False,
              "protected_production_inputs": before, "steps": [],
              "scope": "Fresh cumulative baseline and separate experimental backend, same hosted compiler/engine. Raw/frozen CCD failures remain visible; no runtime or LFS publication."}

    def save():
        (output / "hosted-experiment.json").write_text(json.dumps(report, indent=2) + "\n")

    def run(name, script, *arguments, timeout=1800):
        command = [sys.executable, str(HERE / script), *map(str, arguments)]
        log = output / (name + ".log")
        print("Starting", name, flush=True)
        with log.open("wb") as stream:
            try:
                code = subprocess.run(command, cwd=ROOT, stdout=stream, stderr=subprocess.STDOUT, timeout=timeout).returncode
            except subprocess.TimeoutExpired:
                code = 124
        report["steps"].append({"id": name, "command": command, "returncode": code, "log_sha256": sha(log)})
        save()
        print(name, "exit", code, flush=True)
        return code == 0

    def boundaries(name, backend, label):
        return run(name, "run.py", "--godot", godot, "--library", backend / library,
                   "--output", output / name, "--label", label, "--library-origin", "source-build", "--expect", "boundary-repair")

    def supplement(name, backend, variant):
        return run(name, "production_run.py", "--godot", godot, "--library", backend / library,
                   "--output", output / name, "--variant", variant, "--workers", "1,4", "--repeat", "2")

    try:
        save()
        built = run("baseline-build", "build.py", "--variant", "production-repair", "--workspace", workspace / "baseline",
                    "--output", baseline, "--godot", godot, "--target-cache", cache, timeout=3600)
        if not built:
            return 1
        good_boundaries = boundaries("baseline-original-162", baseline, "cumulative-baseline")
        good_supplement = supplement("baseline-supplement", baseline, "production-repair")
        run("baseline-flight", "ccd_parameter_study.py", "--godot", godot, "--backend", baseline,
            "--output", output / "baseline-flight", "--repeat", "2")
        if not (good_boundaries and good_supplement):
            return 1
        built = run("experimental-build", "build_experimental.py", "--variant", "experimental-translated-ccd",
                    "--baseline-manifest", baseline / "rapier-build.json", "--workspace", workspace / "experiment",
                    "--output", experiment, "--godot", godot, "--target-cache", cache, timeout=3600)
        if not built:
            return 1
        boundaries("experimental-original-162", experiment, "experimental-translated-ccd")
        supplement("experimental-supplement", experiment, "experimental-translated-ccd")
        run("experimental-flight", "ccd_parameter_study.py", "--godot", godot, "--backend", experiment,
            "--output", output / "experimental-flight", "--repeat", "2")
        run("admission-controls", "check_experimental_ccd_admission.py", "--backend-source-root", ROOT,
            "--target-root", ROOT, "--build-workspace", workspace / "experiment", "--baseline-workspace", workspace / "baseline",
            "--baseline-manifest", baseline / "rapier-build.json", "--rapier-build", experiment / "rapier-build.json",
            "--expected-build-source", report["source"], "--godot", godot, "--output", output / "admission-controls")
        run("experimental-core-lifetime", "core_lifetime.py", "--workspace", workspace / "experiment", "--backend", experiment,
            "--godot", godot, "--target-cache", cache, "--output", output / "experimental-core-lifetime")
        run("raw-core", "run_core_ccd.py", "--baseline-backend", baseline, "--baseline-workspace", workspace / "baseline",
            "--workspace", workspace / "raw-core", "--output", output / "raw-core", "--target-cache", workspace / "raw-target")
        report["ok"] = all(x["returncode"] == 0 for x in report["steps"])
        return 0 if report["ok"] else 1
    finally:
        report["protected_production_inputs_unchanged"] = all(sha(ROOT / path) == expected for path, expected in before.items())
        report["ok"] = report["ok"] and report["protected_production_inputs_unchanged"]
        save()
        if not report["protected_production_inputs_unchanged"]:
            raise RuntimeError("Experimental qualification changed a protected production input")


if __name__ == "__main__":
    raise SystemExit(main())
