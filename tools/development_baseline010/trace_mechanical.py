#!/usr/bin/env python3
"""Execute the unchanged ordinary mechanical fixture in a separate cold project.

This diagnostic follows PAINT. It cannot warm the earlier PAINT project or
profile, and it supplies no whole-application, publication or release credit.
"""
from __future__ import annotations

import argparse
import importlib
import json
import os
from pathlib import Path
import sys

import common as c
import rendering_profile as profile
from request import paint_trace_mode


def observe(godot: Path, package: Path, runtime: Path, output: Path, rendering_policy: str) -> dict:
    c.require(os.name == "nt" and paint_trace_mode(c.request()),
              "An explicit diagnostic-only Windows request is required")
    build = c.verify_runtime(runtime)
    c.require(build["platform"] == "windows", "The original Windows producer is required")
    c.require(not output.exists() and not (package / "godot/.godot").exists(),
              "Mechanical diagnostic requires a new output and freshly staged project")
    output.mkdir(parents=True)
    join = json.loads((package / "provenance/APPLICATION-RUNTIME-JOIN.json").read_text(encoding="utf-8"))
    source, tree = c.git("rev-parse", "HEAD"), c.git("rev-parse", "HEAD^{tree}")
    c.require(join["application_source"] == source and join["application_tree"] == tree and
              join["runtime_manifest_sha256"] == c.sha(runtime / c.NAME), "Mechanical source/runtime staging differs")
    c.git("diff", "--exit-code", "HEAD", "--", "tools", "godot")
    immutable = c.inventory(package)
    c.write(output / "immutable-inputs.json", immutable)
    c.write(output / "APPLICATION-RUNTIME-JOIN.json", join)
    sys.path.insert(0, str(c.ROOT / "tools/ci"))
    sys.path.insert(0, str(c.ROOT / "tools/mainline_feature"))
    runner = importlib.import_module("run_godot_regressions")
    policy = runner.execution_policy
    environment = importlib.import_module("stress_physical_godot").case_environment
    original = importlib.import_module("run_interactions")
    runner.ROOT = package
    policy.ROOT, policy.POLICY_PATH = package, package / "godot/tests/support/ci_execution_policy.json"
    report = {"schema": "cybersand-development-baseline010-mechanical-trace-v1", "status": "RUNNING",
              "source_commit": source, "source_tree": tree, "producer_source": build["source_commit"],
              "native_sha256": build["native_sha256"], "engine_sha256": c.sha(godot),
              "runtime_manifest_sha256": c.sha(runtime / c.NAME), "diagnostic_only": True,
              "qualification_credit": False, "publication_authorized": False,
              "fresh_project_cache": True, "fresh_independent_user_data": True,
              "paint_project_or_profile_reused": False, "staged_project": str(package),
              "original_outer_deadline_seconds": 600, "original_startup_deadline_msec": 60000,
              "startup_observation": {"kind": "existing Main-owned launcher progress and receipt",
                                      "quit_after_ready": False,
                                      "scope": "diagnostic readback only; original fixture and deadlines unchanged"},
              "rendering_profile": profile.contract(rendering_policy),
              "fixture_sha256": c.sha(package / "godot/tests/test_cumulative_mechanical_workbench.gd"),
              "processes": [], "errors": []}

    def save():
        c.write(output / "MECHANICAL-TRACE.json", report)

    save()
    for label, flags, graphical in (
        ("project-import", ("--editor", "--import", "--quit"), False),
        ("cumulative-mechanical-workbench", ("--script", "res://tests/test_cumulative_mechanical_workbench.gd"), True),
    ):
        try:
            c.verify_inventory(package, immutable)
            location = output / label
            location.mkdir()
            env = environment(output / "userdata" / label)
            for key in list(env):
                if key.startswith(("CYBERSAND_", "FEATURE_AUTHORING_", "PAINT_", "STRATA_")) and key != policy.SCALE_ENV:
                    del env[key]
            env.update(CYBERSAND_SOURCE_REVISION=source, CYBERSAND_SOURCE_TREE=tree)
            env[profile.VARIABLE] = rendering_policy
            if graphical:
                # These existing Main-owned callbacks are already admitted by
                # the material certificate. No foreign render observer, test
                # edit, extra draw or readiness-based early exit is installed.
                env["CYBERSAND_LAUNCH_READY_RECEIPT"] = str(location / "launcher-ready.json")
                flags = ("--rendering-driver", "opengl3_angle", *flags)
            case = runner.Case(label, flags, 600, 60.0, requires_display=graphical)
            print("BASELINE010_MECHANICAL_TRACE_START", label, 600, flush=True)
            process, failed = runner.run_case(str(godot), case, location, "case", env=env, observe_process_tree=True)
            c.write(location / "process.json", process)
            report["processes"].append({"label": label, "process": process, "runner_failed": failed})
            print("BASELINE010_MECHANICAL_TRACE_PROCESS", json.dumps({"label": label,
                  "returncode": process.get("returncode"), "seconds": process.get("seconds"),
                  "natural_completion": process.get("natural_completion")}), flush=True)
            if graphical:
                receipt = original.terminal_marker(location / process["log"], "CUMULATIVE_MECHANICAL_WORKBENCH ")
                report["original_receipt"] = receipt
                log = location / process["log"]
                progress = [json.loads(line.removeprefix("WORKBENCH_LAUNCH_PROGRESS "))
                            for line in log.read_text(encoding="utf-8", errors="strict").splitlines()
                            if line.startswith("WORKBENCH_LAUNCH_PROGRESS ")]
                report["startup_observation"].update(log_sha256=c.sha(log), progress=progress)
                ready_path = location / "launcher-ready.json"
                if ready_path.is_file():
                    ready = json.loads(ready_path.read_text(encoding="utf-8"))
                    report["startup_observation"].update(receipt_file="cumulative-mechanical-workbench/launcher-ready.json",
                                                         receipt_sha256=c.sha(ready_path), receipt=ready)
                    c.require(ready.get("ok") is True and ready.get("source") == source and
                              ready.get("scene_path") == "res://main.tscn" and
                              ready.get("material_publication", {}).get("palette_material_domain_policy") == rendering_policy,
                              "Existing Main launcher observation differs from this diagnostic source/profile")
                else:
                    report["startup_observation"]["receipt_status"] = "not emitted; original fixture outcome remains decisive"
            c.require(not failed and process.get("status") == "passed" and type(process.get("returncode")) is int and
                      process["returncode"] == 0 and process.get("natural_completion") is True and not process.get("skip_messages"),
                      "Original mechanical diagnostic process did not pass naturally")
            if graphical:
                c.require(type(receipt.get("checks")) is int and receipt["checks"] == 124 and
                          receipt.get("ok") is True and receipt.get("failures") == [] and
                          receipt.get("native_sha256") == build["native_sha256"] and receipt.get("platform") == "Windows" and
                          receipt.get("display") == "Windows", "Original complete ordinary mechanical receipt differs")
            c.verify_inventory(package, immutable)
        except Exception as error:
            report["errors"].append(label + ": " + type(error).__name__ + ": " + str(error))
            if label == "project-import":
                break
        finally:
            save()
    try:
        c.verify_inventory(package, immutable)
        c.verify_runtime(runtime)
        c.require(c.sha(godot) == report["engine_sha256"] and c.git("rev-parse", "HEAD") == source and
                  c.git("rev-parse", "HEAD^{tree}") == tree, "Mechanical diagnostic inputs changed during execution")
        c.git("diff", "--exit-code", "HEAD", "--", "tools", "godot")
        report["immutable_inputs_unchanged"] = True
    except Exception as error:
        report["errors"].append("After-run custody: " + type(error).__name__ + ": " + str(error))
        report["immutable_inputs_unchanged"] = False
    report["status"] = "FAIL" if report["errors"] else "PASS"
    save()
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("godot", "package", "runtime", "output"):
        parser.add_argument("--" + name, type=Path, required=True)
    parser.add_argument("--policy", choices=(profile.EVALUATOR_POLICY, profile.COMPACT_POLICY, profile.COMPACT_V2_POLICY), required=True)
    args = parser.parse_args()
    result = observe(args.godot.resolve(), args.package.resolve(), args.runtime.resolve(), args.output.resolve(), args.policy)
    print("BASELINE010_MECHANICAL_TRACE_RESULT", json.dumps(result), flush=True)
    return int(result["status"] != "PASS")


if __name__ == "__main__":
    raise SystemExit(main())
