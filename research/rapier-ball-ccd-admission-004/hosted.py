#!/usr/bin/env python3
"""Paired isolated backend builds and unchanged mechanical populations; no publication."""
import argparse
from datetime import datetime, timezone
import json
from pathlib import Path
import shutil
import subprocess
import sys

from admission import HERE, ROOT, production, require, sha, source_inputs

BASE = ROOT / "research/rapier-backend-repair-001"
TOOLS = ROOT / "tools/rapier_production"


def main():
    p = argparse.ArgumentParser(description=__doc__)
    for name in ("godot", "workspace", "output", "native-build"):
        p.add_argument("--" + name, type=Path, required=True)
    a = p.parse_args()
    for name in vars(a):
        setattr(a, name, getattr(a, name).resolve())
    a.workspace.mkdir(parents=True, exist_ok=False)
    a.output.mkdir(parents=True, exist_ok=False)
    baseline, candidate = a.output / "baseline", a.output / "candidate"
    old, new, cache = (a.workspace / name for name in ("baseline", "candidate", "target"))
    source = production.git(ROOT, "rev-parse", "HEAD")
    protected = [BASE / "build.py", TOOLS / "runtime-selection.json", ROOT / "third_party/rapier-bvh-build.lock.json"]
    before = {p.relative_to(ROOT).as_posix(): sha(p) for p in protected}
    report = {"schema": "cybersand.ball-ccd.hosted.v1", "execution_complete": False,
              "source": source, "tree": production.git(ROOT, "rev-parse", "HEAD^{tree}"),
              "started_utc": datetime.now(timezone.utc).isoformat(), "steps": [],
              "production_adoption": False, "owner_physical_acceptance": False,
              "protected_inputs": before, "scope": "Separate fixed-target ball experiment. Original failing, degraded and control-invalid corpus verdicts remain authoritative; complete execution is not physical admission."}
    def save():
        (a.output / "hosted-experiment.json").write_text(json.dumps(report, indent=2) + "\n")
    def run(name, script, *arguments, timeout=1800, physical=False):
        command = [sys.executable, str(script), *map(str, arguments)]
        print("Starting", name, flush=True)
        log = a.output / (name + ".log")
        with log.open("wb") as stream:
            try:
                code = subprocess.run(command, cwd=ROOT, stdout=stream, stderr=subprocess.STDOUT, timeout=timeout).returncode
            except subprocess.TimeoutExpired:
                code = 124
        report["steps"].append({"id": name, "command": command, "returncode": code,
                                "original_physical_exit_preserved": physical, "log_sha256": sha(log)})
        save()
        print(name, "exit", code, flush=True)
        return code
    library = "libgodot_rapier.windows.x86_64-pc-windows-msvc.dll" if sys.platform == "win32" else "libgodot_rapier.linux.x86_64-unknown-linux-gnu.so"
    candidate_args = ["--baseline-workspace", old, "--baseline-manifest", baseline / "rapier-build.json",
                      "--workspace", new, "--manifest", candidate / "rapier-build.json", "--godot", a.godot]
    campaigns = []
    try:
        save()
        # Refuse altered checkout bytes before spending time on either build.
        report["experiment_source_inputs"] = source_inputs()
        save()
        require(run("baseline-build", BASE / "build.py", "--variant", "production-repair", "--workspace", old,
                    "--output", baseline, "--godot", a.godot, "--target-cache", cache, timeout=3600) == 0,
                "Baseline build did not qualify")
        require(run("candidate-build", HERE / "build.py", "--baseline-workspace", old,
                    "--baseline-manifest", baseline / "rapier-build.json", "--workspace", new, "--output", candidate,
                    "--godot", a.godot, "--target-cache", cache, timeout=3600) == 0, "Candidate build did not qualify")
        run("admission-controls", HERE / "check_admission.py", *candidate_args, "--output", a.output / "admission-controls.json")
        for variant, backend in (("baseline", baseline), ("candidate", candidate)):
            run(variant + "-original-162", BASE / "run.py", "--godot", a.godot, "--library", backend / library,
                "--output", a.output / (variant + "-original-162"), "--label", variant + "-ball-experiment",
                "--library-origin", "source-build", "--expect", "boundary-repair")
            # This selects the unchanged original required assertions, not the
            # experimental build identity (bound separately by exact SHA above).
            run(variant + "-supplement", BASE / "production_run.py", "--godot", a.godot,
                "--library", backend / library, "--output", a.output / (variant + "-supplement"),
                "--variant", "production-repair", "--workers", "1,4", "--repeat", "2")
            for adapter in ("direct", "owned"):
                label = variant + "-" + adapter
                campaign = a.output / label
                common = ["--native-build", a.native_build, "--adapter", adapter, "--suite", "corpus",
                          "--bodies", "32", "--repeat", "1", "--output", campaign]
                if variant == "baseline":
                    run(label, TOOLS / "run_candidate_adversarial.py", "--godot", a.godot,
                        "--rapier-build", baseline / "rapier-build.json", "--expected-build-source", source,
                        *common, timeout=2400, physical=True)
                else:
                    run(label, HERE / "admission.py", *candidate_args, *common, timeout=2400, physical=True)
                campaigns.append((variant, campaign))
        audit_args = []
        for variant, campaign in campaigns:
            audit_args += ["--selected" if variant == "baseline" else "--candidate", campaign]
        run("frozen-corpus-independent-audit", TOOLS / "audit_candidate_campaigns.py", *audit_args,
            "--output", a.output / "frozen-corpus-readback.json")
        run("frozen-numeric-trajectories", TOOLS / "trace_frozen_cases.py", "--godot", a.godot,
            *[item for _, campaign in campaigns for item in ("--campaign", campaign)],
            "--output", a.output / "frozen-numeric-trajectories")
        # Timing precedes further cargo work on this job. Full measured tails,
        # changed behavior and every adverse physical outcome remain visible.
        run("contact-cost", HERE / "contact_cost.py", *candidate_args, "--output", a.output / "contact-cost")
        run("raw-matrix", HERE / "raw_matrix.py", *candidate_args, "--target-cache", cache,
            "--output", a.output / "raw-matrix", timeout=1800)
        run("final-admission-controls", HERE / "check_admission.py", *candidate_args,
            "--output", a.output / "final-admission-controls.json")
        report["execution_complete"] = len(report["steps"]) == 16 and all(
            row["returncode"] in (0, 1) if row["original_physical_exit_preserved"] else row["returncode"] == 0
            for row in report["steps"])
        # Raw requests, receipts, all samples and equal numeric captures survive;
        # reconstructible stages repeat library bytes already in the two builds.
        if report["execution_complete"]:
            for _, campaign in campaigns:
                shutil.rmtree(campaign / "project")
    finally:
        report["protected_inputs_unchanged"] = all(sha(ROOT / path) == value for path, value in before.items())
        report["experiment_source_inputs_unchanged"] = (
            "experiment_source_inputs" in report
            and all(sha(ROOT / path) == value for path, value in report["experiment_source_inputs"].items()))
        report["finished_utc"] = datetime.now(timezone.utc).isoformat()
        report["execution_complete"] = (report["execution_complete"] and report["protected_inputs_unchanged"]
                                        and report["experiment_source_inputs_unchanged"])
        save()
    return 0 if report["execution_complete"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
