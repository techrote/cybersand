#!/usr/bin/env python3
"""Run frozen contact-observation diagnostics on an authenticated backend build.

The original diagnostic catalog, physical checks, negative controls and GDScript
remain unchanged. An additive identity describes the candidate library instead
of claiming it is the historically selected runtime. Each minimal project is
retired after its raw observations and logs have been retained.
"""
from __future__ import annotations

import argparse
import importlib.util
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import tempfile
import time

import run_candidate_adversarial as admission

ROOT = Path(__file__).resolve().parents[2]
READER = ROOT / "godot/qualification/rapier_adversarial/machinery_diagnostics.py"
FOCUSED_CASES = (
    "impact_x64", "impact_x224", "contact_x64", "contact_x224",
    "contact_disabled_control", "collision_disabled_control", "no_step_control",
    "impulse_isolated", "impulse_omitted_control", "ground_support", "ground_omitted_control",
    "callback_step_witness", "callback_duplicate_flush_control", "contact_16_pairs",
    "state_export_x64", "state_export_x224", "state_export_allowance_x64", "state_export_allowance_x224",
)


def load_reader():
    spec = importlib.util.spec_from_file_location("production_contact_original", READER)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def stage_candidate(original, project, root, request, runtime_path, build):
    text = original.stage(project, root, request, runtime_path, platform.system())
    target = project / runtime_path.relative_to("godot")
    # Original staging can use either a symlink or hardlink to selected bytes.
    # Retire that link before replacing it; never write through it.
    target.unlink()
    try:
        os.link(build["library"], target)
    except OSError:
        shutil.copy2(build["library"], target)
    admission.require(admission.digest(target) == build["runtime_sha256"], "Candidate changed during staging")
    return text


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--target-root", type=Path, default=ROOT)
    parser.add_argument("--rapier-build", type=Path, required=True)
    parser.add_argument("--expected-build-source", required=True)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--cases", help="Comma-separated original full catalog IDs")
    parser.add_argument("--repeat", type=int, default=1)
    parser.add_argument("--timeout", type=float, default=45)
    args = parser.parse_args(argv)
    admission.require(1 <= args.repeat <= 5 and args.timeout > 0, "Invalid repeat or timeout")
    root, output = args.target_root.resolve(strict=True), args.output.resolve()
    admission.require(not output.exists(), "Output exists; retain original observations and choose a fresh directory")
    engine = Path(shutil.which(args.godot) or args.godot).resolve(strict=True)
    build = admission.verify_build(root, args.rapier_build, args.expected_build_source, engine)
    original = load_reader()
    admission.require(subprocess.check_output([str(engine), "--version"], text=True, timeout=30).strip() == original.VERSION,
                      "Exact selected engine version required")
    runtime_path, _ = original.runtime_selection(platform.system())
    admission.committed_runtime(root, root / "godot", build["candidate_source"], str(runtime_path.relative_to("godot")))
    for path in (READER, original.SOURCE):
        relative = path.relative_to(ROOT).as_posix()
        admission.require(path.read_bytes() == admission.blob(ROOT, admission.git(ROOT, "rev-parse", "HEAD"), relative),
                          "Uncommitted historical diagnostic source: " + relative)
    names = args.cases.split(",") if args.cases else ["machinery_diagnostics_" + name for name in FOCUSED_CASES]
    mapping = {row["id"]: row for row in original.catalog()}
    admission.require(len(set(names)) == len(names) and all(name in mapping for name in names), "Unknown or duplicate diagnostic ID")
    plan = [dict(mapping[name], repetition=repeat) for repeat in range(args.repeat) for name in names]
    output.mkdir(parents=True)
    identity = {
        "schema": "cybersand.rapier-production.contact-identity.v1",
        "runtime_admission": {k: v for k, v in build.items() if k != "library"},
        "diagnostic_source": admission.git(ROOT, "rev-parse", "HEAD"),
        "diagnostic_tree": admission.git(ROOT, "rev-parse", "HEAD^{tree}"),
        "engine_version": original.VERSION, "engine_sha256": admission.digest(engine),
        "wrapper_sha256": admission.digest(Path(__file__)), "reader_sha256": admission.digest(READER),
        "probe_sha256": admission.digest(original.SOURCE), "platform": platform.platform(),
        "scope": "Frozen standalone contact diagnostics; no native cellular World or graphical application",
        "owner_physical_acceptance": False, "historical_evidence_overwritten": False,
    }
    write = original.write_json
    write(output / "identity.json", identity)
    write(output / "registration.json", original.ENVELOPES)
    write(output / "plan.json", plan)
    shutil.copy2(READER, output / READER.name)
    shutil.copy2(original.SOURCE, output / original.SOURCE.name)
    campaign = {"schema": "cybersand.rapier-production.contact-campaign.v1", "completed": False,
                "identity_sha256": admission.digest(output / "identity.json"),
                "plan_sha256": admission.digest(output / "plan.json"), "results": []}
    write(output / "campaign.json", campaign)
    for index, request in enumerate(plan):
        case = output / ("%03d-%s-r%d" % (index, request["id"], request["repetition"]))
        case.mkdir()
        write(case / "request.json", request)
        with tempfile.TemporaryDirectory(prefix="cybersand-production-contact-") as temp:
            project = Path(temp) / "project"
            text = stage_candidate(original, project, root, request, runtime_path, build)
            (case / "project.godot").write_text(text)
            command = [str(engine), "--headless", "--audio-driver", "Dummy", "--path", str(project),
                       "--script", "res://machinery_diagnostics.gd"]
            if request["cadence"] == "automatic":
                command += ["--fixed-fps", "60"]
            command += ["--", "--request=" + str(case / "request.json"), "--receipt=" + str(case / "receipt.json")]
            started, timed_out = time.monotonic(), False
            with (case / "process.log").open("wb") as log:
                try:
                    process = subprocess.run(command, stdout=log, stderr=subprocess.STDOUT, timeout=args.timeout)
                    code = process.returncode
                except subprocess.TimeoutExpired:
                    code, timed_out = None, True
            log_text = (case / "process.log").read_text(errors="replace")
            process = {"command": command, "returncode": code, "timed_out": timed_out,
                       "elapsed_seconds": time.monotonic() - started,
                       "runtime_errors": any(word in log_text for word in ("SCRIPT ERROR", "ERROR:", "ObjectDB instances leaked", "RID allocations of type"))}
        try:
            receipt = json.loads((case / "receipt.json").read_text())
        except (ValueError, OSError):
            receipt = None
        process["artifact_errors"] = original.validate_export_artifacts(receipt, request, case)
        write(case / "process.json", process)
        evaluation = original.evaluate(receipt, request, process)
        evaluation.update(case=request["id"], label=case.name)
        evaluation["artifact_hashes"] = {p.name: admission.digest(p) for p in case.iterdir() if p.is_file()}
        write(case / "evaluation.json", evaluation)
        campaign["results"].append(evaluation)
        write(output / "campaign.json", campaign)
        print(request["id"], evaluation["disposition"], evaluation.get("failed_check_codes", []), evaluation["errors"], flush=True)
    campaign["source_unchanged"] = identity["reader_sha256"] == admission.digest(READER) and identity["probe_sha256"] == admission.digest(original.SOURCE)
    campaign["runtime_unchanged"] = build["runtime_sha256"] == admission.digest(build["library"])
    campaign["completed"] = len(campaign["results"]) == len(plan) and campaign["source_unchanged"] and campaign["runtime_unchanged"]
    campaign["counts"] = {disposition: sum(row["disposition"] == disposition for row in campaign["results"])
                          for disposition in sorted({row["disposition"] for row in campaign["results"]})}
    campaign["all_expectations_met"] = campaign["completed"] and all(row["expectation_met"] for row in campaign["results"])
    write(output / "campaign.json", campaign)
    return 0 if campaign["all_expectations_met"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
