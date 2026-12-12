#!/usr/bin/env python3
"""Observe the existing Windows PAINT author case; no delivery/admission credit.

The complete cumulative source is staged by package.py. The original process
owner, PAINT fixture, 2400-second outer deadline and in-script operation limits
are retained. Only the explicitly requested read-only observation variables are
added. A failed original process remains a failed diagnostic job.
"""
from __future__ import annotations

import argparse
import importlib
import json
import os
from pathlib import Path
import sys

import common as c
import package as pack
import rendering_profile
from request import paint_trace_mode


def observe(godot: Path, package: Path, runtime: Path, output: Path,
            rendering_policy: str = rendering_profile.EVALUATOR_POLICY) -> dict:
    c.require(os.name == "nt", "This observation requires actual Windows execution")
    c.require(paint_trace_mode(c.request()), "Explicit diagnostic-only request required")
    build = c.verify_runtime(runtime)
    c.require(build["platform"] == "windows", "Original Windows producer required")
    c.require(not output.exists(), "Preserve previous PAINT diagnostic evidence")
    c.require(not (package / "godot/.godot").exists(), "Cold PAINT requires a freshly staged project with no earlier shader cache")
    output.mkdir(parents=True)
    join = json.loads((package / "provenance/APPLICATION-RUNTIME-JOIN.json").read_text(encoding="utf-8"))
    source, tree = c.git("rev-parse", "HEAD"), c.git("rev-parse", "HEAD^{tree}")
    c.require(join["application_source"] == source and join["application_tree"] == tree and
              join["runtime_manifest_sha256"] == c.sha(runtime / c.NAME), "Staged source/runtime differs")
    c.git("diff", "--exit-code", "HEAD", "--", "tools", "godot")
    immutable = c.inventory(package)
    c.write(output / "immutable-inputs.json", immutable)
    c.write(output / "APPLICATION-RUNTIME-JOIN.json", join)
    sys.path.insert(0, str(c.ROOT / "tools/ci"))
    sys.path.insert(0, str(c.ROOT / "tools/mainline_feature"))
    runner = importlib.import_module("run_godot_regressions")
    policy = importlib.import_module("execution_policy")
    environment = importlib.import_module("stress_physical_godot").case_environment
    original = importlib.import_module("run_interactions")
    runner.ROOT = package
    policy.ROOT, policy.POLICY_PATH = package, package / "godot/tests/support/ci_execution_policy.json"
    report = {"schema": "cybersand-development-baseline010-paint-trace-v1", "status": "RUNNING",
              "source_commit": source, "source_tree": tree, "producer_source": build["source_commit"],
              "native_sha256": build["native_sha256"], "engine_sha256": c.sha(godot),
              "runtime_manifest_sha256": c.sha(runtime / c.NAME), "diagnostic_only": True,
              "qualification_credit": False, "publication_authorized": False,
              "fresh_project_cache": True, "fresh_independent_user_data": True,
              "staged_project": str(package), "user_data_root": str(output / "userdata"),
              "original_outer_deadline_seconds": 2400, "rendering_profile": rendering_profile.contract(rendering_policy),
              "fixture_sha256": c.sha(package / "godot/tests/test_paint_editor_workbench.gd"),
              "processes": [], "errors": []}

    def save():
        c.write(output / "PAINT-TRACE.json", report)

    def env_for(name: str) -> dict:
        env = environment(output / "userdata" / name)
        for key in list(env):
            if key.startswith(("CYBERSAND_", "FEATURE_AUTHORING_", "PAINT_", "STRATA_")) and key != policy.SCALE_ENV:
                del env[key]
        env.update(CYBERSAND_SOURCE_REVISION=source, CYBERSAND_SOURCE_TREE=tree)
        env[rendering_profile.VARIABLE] = rendering_policy
        return env

    def execute(label: str, flags: tuple[str, ...], env: dict, *, graphical: bool, timeout: int):
        c.verify_inventory(package, immutable)
        location = output / label
        location.mkdir()
        if graphical:
            flags = ("--rendering-driver", "opengl3_angle", *flags)
        case = runner.Case(label, flags, timeout, 60.0, requires_display=graphical)
        print("BASELINE010_PAINT_TRACE_START", json.dumps({"label": label, "timeout_seconds": timeout}), flush=True)
        process, failed = runner.run_case(str(godot), case, location, "case", env=env, observe_process_tree=True)
        c.write(location / "process.json", process)
        report["processes"].append({"label": label, "process": process, "runner_failed": failed})
        print("BASELINE010_PAINT_TRACE_PROCESS", json.dumps({"label": label, "returncode": process.get("returncode"),
              "seconds": process.get("seconds"), "natural_completion": process.get("natural_completion")}), flush=True)
        save()
        c.verify_inventory(package, immutable)
        return process, failed, location

    save()
    try:
        imported, failed, _ = execute("project-import", ("--editor", "--import", "--quit"), env_for("import"),
                                      graphical=False, timeout=600)
        c.require(not failed and imported["returncode"] == 0 and imported.get("natural_completion") is True,
                  "Original project import did not complete successfully")
        captures = output / "paint-author-captures"
        captures.mkdir()
        env = env_for("paint-pair")
        env.update(PAINT_REOPEN="", PAINT_CAPTURE_DIR=str(captures), PAINT_STARTUP_OUTPUT=str(captures / "startup.json"),
                   PAINT_OPERATION_OUTPUT=str(captures / "operations.json"), CYBERSAND_PROFILE_PRESENTATION_BOUNDARIES="1")
        process, failed, location = execute("paint-author", ("--script", "res://tests/test_paint_editor_workbench.gd"),
                                           env, graphical=True, timeout=2400)
        # Retain the actual original terminal even when its assertions failed.
        report["original_receipt"] = original.terminal_marker(location / process["log"], "PAINT_EDITOR_WORKBENCH ")
        receipt = report["original_receipt"]
        c.require(not failed and process["status"] == "passed" and process["returncode"] == 0 and
                  process.get("natural_completion") is True and not process.get("skip_messages"),
                  "Original PAINT process did not pass naturally; preserve its diagnostic failure")
        c.require(type(receipt.get("checks")) is int and receipt["checks"] > 0 and
                  receipt.get("failures") == [] and receipt.get("reopen") == "",
                  "Original PAINT author receipt failed")
        startup = captures / "startup.json"
        actual = rendering_profile.observations(json.loads(startup.read_text(encoding="utf-8")), rendering_policy)
        c.require(bool(actual) and any(row["active"] for row in actual),
                  "Cold PAINT never observed the explicitly requested active program")
        report["rendering_observations"] = {"file": "paint-author-captures/startup.json",
                                            "sha256": c.sha(startup), "observations": actual}
    except Exception as error:
        report["errors"].append(type(error).__name__ + ": " + str(error))
    finally:
        try:
            c.verify_inventory(package, immutable)
            c.verify_runtime(runtime)
            c.require(c.sha(godot) == report["engine_sha256"] and c.git("rev-parse", "HEAD") == source and
                      c.git("rev-parse", "HEAD^{tree}") == tree, "Diagnostic inputs changed during execution")
            report["immutable_inputs_unchanged"] = True
        except Exception as error:
            report["errors"].append("After-run custody: " + type(error).__name__ + ": " + str(error))
        report["observations_sha256"] = {p.relative_to(output).as_posix(): c.sha(p)
            for p in (output / "paint-author-captures").glob("*.json")}
        report["status"] = "FAIL" if report["errors"] else "PASS"
        save()
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--package", type=Path, required=True)
    parser.add_argument("--runtime", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--policy", choices=(rendering_profile.EVALUATOR_POLICY, rendering_profile.COMPACT_POLICY, rendering_profile.COMPACT_V2_POLICY),
                        default=rendering_profile.EVALUATOR_POLICY)
    args = parser.parse_args()
    result = observe(args.godot.resolve(), args.package.resolve(), args.runtime.resolve(), args.output.resolve(), args.policy)
    print("BASELINE010_PAINT_TRACE_RESULT", json.dumps(result), flush=True)
    return int(result["status"] != "PASS")


if __name__ == "__main__":
    raise SystemExit(main())
