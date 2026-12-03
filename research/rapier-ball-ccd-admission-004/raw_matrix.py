#!/usr/bin/env python3
"""Execute retained raw CCD witnesses through each exact addon dependency graph."""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess

from admission import HERE, ROOT, production, require, sha, verify

FIXTURES = {
    "mirror": (ROOT / "research/rapier-backend-repair-001/ccd_core_probe.rs", 7),
    "translation": (ROOT / "research/rapier-backend-repair-001/ccd_translation_probe.rs", 758),
    "rotation": (HERE / "ccd_rotation_probe.rs", 252),
}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    for name in ("baseline-workspace", "baseline-manifest", "workspace", "manifest", "target-cache", "godot", "output"):
        p.add_argument("--" + name, type=Path, required=True)
    a = p.parse_args()
    for name in vars(a):
        setattr(a, name, getattr(a, name).resolve())
    candidate = verify(a.manifest, a.baseline_manifest, a.baseline_workspace, a.workspace, a.godot)
    baseline = production.verify_build(ROOT, a.baseline_manifest, candidate["backend_build_source"], a.godot)
    a.output.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.ball-ccd.raw-matrix.v1", "execution_ok": False, "rows": [],
              "source": candidate["backend_build_source"], "candidate_manifest_sha256": sha(a.manifest),
              "baseline_manifest_sha256": sha(a.baseline_manifest), "production_admission": False,
              "fixture_sha256": {key: sha(path) for key, (path, _) in FIXTURES.items()},
              "scope": "Unchanged retained raw fixtures; each arm uses the exact selected addon graph/features/compiler. No raw result is an actual Godot corpus result."}
    results = {}
    try:
        for variant, workspace, build in (("baseline", a.baseline_workspace, baseline), ("candidate", a.workspace, candidate)):
            m = build["manifest"]
            env = os.environ.copy()
            env.update(m["build_inputs"]["release_overrides"])
            env.update(CARGO_TARGET_DIR=str(a.target_cache), CARGO_BUILD_JOBS="2", GDRUST_GODOT_BIN=str(a.godot))
            compiler = "+" + m["build_inputs"]["rust_toolchain"]
            require(subprocess.check_output(["rustc", compiler, "-Vv"], text=True) == m["rustc"], "Compiler changed")
            for name, (fixture, count) in FIXTURES.items():
                example = "cybersand_ball_" + name
                source = workspace / "addon/examples" / (example + ".rs")
                source.write_bytes(fixture.read_bytes())
                key = variant + "-" + name
                command = ["cargo", compiler, "build", "--locked", "--offline", "--release", "--features",
                           ",".join(m["build_inputs"]["features"]), "--example", example]
                with (a.output / (key + "-build.log")).open("wb") as log:
                    code = subprocess.run(command, cwd=workspace / "addon", env=env, stdout=log,
                                          stderr=subprocess.STDOUT, timeout=900).returncode
                require(code == 0, "Raw matrix build failed: " + key)
                require(sha(workspace / "addon/Cargo.lock") == m["resolved_cargo_lock_sha256"], "Graph changed")
                executable = a.target_cache / "release/examples" / (example + (".exe" if os.name == "nt" else ""))
                saved = a.output / (key + (".exe" if os.name == "nt" else "-executable"))
                shutil.copy2(executable, saved)
                result = a.output / (key + ".json")
                with (a.output / (key + "-execution.log")).open("wb") as log:
                    code = subprocess.run([str(saved), str(result)], stdout=log, stderr=subprocess.STDOUT,
                                          timeout=90).returncode
                require(code == 0, "Raw matrix did not complete: " + key)
                raw = production.strict_json(result)
                require(len(raw["rows"]) == count, "Raw matrix census changed: " + key)
                if name != "mirror":
                    require(all(row["finite"] for row in raw["rows"]), "Nonfinite raw trajectory")
                results[key] = raw["rows"]
                report["rows"].append({"id": key, "count": count, "executable_sha256": sha(saved),
                                       "result_sha256": sha(result), "returncode": code,
                                       "cargo_lock_sha256": sha(workspace / "addon/Cargo.lock")})
        before, after = results["baseline-translation"], results["candidate-translation"]
        require([x["id"] for x in before] == [x["id"] for x in after], "Unmatched translation matrix")
        report["translation"] = {
            "baseline_required_pass": sum(x["required"] and x["physical_ok"] for x in before),
            "candidate_required_pass": sum(x["required"] and x["physical_ok"] for x in after),
            "regressions": [x["id"] for x, y in zip(before, after) if x["physical_ok"] and not y["physical_ok"]],
            "improvements": [x["id"] for x, y in zip(before, after) if not x["physical_ok"] and y["physical_ok"]],
            "remaining_required_failures": [x["id"] for x in after if x["required"] and not x["physical_ok"]],
            "changed_excluded_trajectories": [x["id"] for x, y in zip(before, after)
                if (x["shape"] != "ball" or x["mode"] != "static"
                    or x["treatment"] in ("tangent", "departing", "overlap_departing", "sensor", "grazing_miss"))
                and x["trajectory"] != y["trajectory"]],
        }
        before, after = results["baseline-rotation"], results["candidate-rotation"]
        require([x["id"] for x in before] == [x["id"] for x in after], "Unmatched rotational matrix")
        report["rotation_overlap"] = {
            "changed_trajectories": [x["id"] for x, y in zip(before, after) if x["trajectory"] != y["trajectory"]],
            "baseline_motion_failures": [x["id"] for x in before if x["required_motion"] and not x["motion_ok"]],
            "candidate_motion_failures": [x["id"] for x in after if x["required_motion"] and not x["motion_ok"]],
        }
        report["execution_ok"] = True
        report["no_new_regressions"] = not (report["translation"]["regressions"]
            or report["translation"]["changed_excluded_trajectories"] or report["rotation_overlap"]["changed_trajectories"])
    finally:
        report["files"] = {p.name: sha(p) for p in a.output.iterdir() if p.is_file()}
        (a.output / "receipt.json").write_text(json.dumps(report, indent=2) + "\n")
    return 0 if report["execution_ok"] and report["no_new_regressions"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
