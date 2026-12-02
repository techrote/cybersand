#!/usr/bin/env python3
"""Execute retained CCD controls in each exact built addon's locked dependency graph."""
import argparse
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import shutil
import subprocess

from ccd_completion import HERE, ROOT, admit_pair, committed, git, require, sha

FIXTURES = {
    "relative": ("ccd_relative_translation_probe.rs", 535),
    "endpoint": ("ccd_relative_endpoint_probe.rs", 135),
    "translation": ("ccd_translation_continuity_probe.rs", 758),
    "rotation": ("ccd_rotation_continuity_probe.rs", 252),
}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("godot", "baseline", "candidate", "baseline-workspace", "candidate-workspace", "output", "target-cache"):
        parser.add_argument("--" + name, type=Path, required=True)
    parser.add_argument("--baseline-source", required=True)
    parser.add_argument("--candidate-source", required=True)
    a = parser.parse_args(); out = a.output.resolve(); out.mkdir(parents=True, exist_ok=False)
    report = {"schema": "rapier-ccd-completion-core/v1", "complete": False, "passed": False,
              "started_utc": datetime.now(timezone.utc).isoformat(), "runs": [], "comparisons": [],
              "scope": "Exact built core/compiler/locked addon dependency graph; distinct from actual Godot and physical owner qualification."}
    try:
        engine = a.godot.resolve()
        admitted = admit_pair(engine, a.baseline.resolve(), a.candidate.resolve(), a.baseline_source, a.candidate_source)
        source = git("rev-parse", "HEAD")
        inputs = [HERE / "ccd_completion_core.py", HERE / "ccd_completion.py"] + [HERE / x[0] for x in FIXTURES.values()]
        report.update(apparatus_source=source, apparatus_tree=git("rev-parse", "HEAD^{tree}"),
                      apparatus_sha256={str(p.relative_to(ROOT)): committed(p, source) for p in inputs})
        for path in inputs:
            shutil.copy2(path, out / path.name)
        results = {}
        for label, folder, workspace in (("baseline", a.baseline, a.baseline_workspace), ("candidate", a.candidate, a.candidate_workspace)):
            manifest = json.loads((folder / "rapier-build.json").read_text())
            lock = manifest["build_inputs"]
            addon = workspace.resolve() / "addon"; core = workspace.resolve() / "rapier2d"
            require(sha(addon / "Cargo.lock") == manifest["resolved_cargo_lock_sha256"], "Built dependency graph differs")
            require(subprocess.check_output(["rustc", "+" + lock["rust_toolchain"], "-Vv"], text=True) == manifest["rustc"], "Compiler differs")
            for mapping in ("production_addon_result_sha256", "boundary_addon_result_sha256"):
                require(all(sha(addon / path) == digest for path,digest in manifest[mapping].items()), "Built addon source differs")
            for path,digest in manifest["boundary_core_result_sha256"].items():
                require(sha(core / path) == digest, "Built core differs: " + path)
            require(sha(core / "src/pipeline/physics_pipeline/mod.rs") == manifest["join_source_sha256"], "Join source differs")
            declaration = json.loads((HERE / "relative-ccd-applicability.json").read_text())
            if label == "candidate":
                require(all(sha(core / path) == digest for path,digest in declaration["core_result_sha256"].items()), "Candidate core differs")
            else:
                for path,digest in declaration["core_sources"].items():
                    require(subprocess.check_output(["git", "hash-object", str(core / path)], text=True).strip() == digest, "Control core differs")
            env = os.environ.copy(); env.update(lock["release_overrides"])
            env.update(GDRUST_GODOT_BIN=str(engine), CARGO_BUILD_JOBS="2", CARGO_TARGET_DIR=str(a.target_cache.resolve()))
            for family,(fixture,count) in FIXTURES.items():
                key = label + "-" + family
                example_name = "cybersand_ccd_completion_" + family
                example = addon / "examples" / (example_name + ".rs"); example.parent.mkdir(exist_ok=True)
                # Fresh mtime is intentional: do not reuse a stale Cargo example.
                example.write_bytes((HERE / fixture).read_bytes())
                command = ["cargo", "+" + lock["rust_toolchain"], "run", "--locked", "--release", "--features", ",".join(lock["features"]),
                           "--example", example_name, "--", str(out / (key + ".json"))]
                with (out / (key + ".log")).open("wb") as stream:
                    run = subprocess.run(command, cwd=addon, env=env, stdout=stream, stderr=subprocess.STDOUT, timeout=600)
                require(run.returncode == 0, "Core execution failed: " + key)
                raw = json.loads((out / (key + ".json")).read_text()); rows = raw["rows"]
                require(len(rows) == count and len({r["id"] for r in rows}) == count, "Incomplete core census: " + key)
                executable = a.target_cache.resolve() / "release/examples" / (example_name + (".exe" if os.name == "nt" else ""))
                retained = out / (key + (".exe" if os.name == "nt" else "-executable")); shutil.copy2(executable, retained)
                require(sha(addon / "Cargo.lock") == manifest["resolved_cargo_lock_sha256"]
                        and sha(admitted[label]["library"]) == admitted[label]["runtime_sha256"], "Core witness changed dependency graph/runtime")
                results[(label, family)] = rows
                report["runs"].append({"id": key, "rows": len(rows), "build_source": manifest["source_sha"],
                    "manifest_sha256": sha(folder / "rapier-build.json"), "raw_sha256": sha(out / (key + ".json")),
                    "log_sha256": sha(out / (key + ".log")), "executable_sha256": sha(retained), "fixture_sha256": sha(HERE / fixture)})
                print(key, len(rows), "executed", flush=True)
                (out / "evidence.json").write_text(json.dumps(report, indent=2) + "\n")
        for family in FIXTURES:
            baseline = results[("baseline", family)]; candidate = results[("candidate", family)]
            require([r["id"] for r in baseline] == [r["id"] for r in candidate], "Paired core census differs")
            if family == "rotation":
                changes = [b["id"] for b,c in zip(baseline,candidate) if b["required_unchanged"] and b["trajectory"] != c["trajectory"]]
                failures = [r["id"] for r in candidate if r["required_motion"] and not r["motion_ok"]]
                comparison = {"unchanged_domain_changes": changes, "required_motion_failures": failures,
                              "unchanged_rows": sum(r["required_unchanged"] for r in candidate),
                              "required_motion_rows": sum(r["required_motion"] for r in candidate), "passed": not changes and not failures}
            else:
                regressions = [b["id"] for b,c in zip(baseline,candidate) if b["required"] and b["physical_ok"] and not c["physical_ok"]]
                changes = [b["id"] for b,c in zip(baseline,candidate) if b.get("preserve_selected") and b["trajectory"] != c["trajectory"]]
                failures = [r["id"] for r in candidate if r["required"] and not r["physical_ok"]]
                comparison = {"baseline_pass_regressions": regressions, "excluded_domain_changes": changes,
                    "candidate_required_failures": failures, "baseline_required_failures": [r["id"] for r in baseline if r["required"] and not r["physical_ok"]],
                    "corrected": [b["id"] for b,c in zip(baseline,candidate) if b["required"] and not b["physical_ok"] and c["physical_ok"]],
                    "passed": not regressions and not changes and (family == "translation" or not failures)}
            report["comparisons"].append({"family": family, **comparison})
        report.update(complete=True, passed=all(x["passed"] for x in report["comparisons"]))
    except Exception as error:
        report["error"] = f"{type(error).__name__}: {error}"
    report["finished_utc"] = datetime.now(timezone.utc).isoformat()
    (out / "evidence.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report, indent=2))
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
