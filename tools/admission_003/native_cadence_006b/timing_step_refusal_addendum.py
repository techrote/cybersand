#!/usr/bin/env python3
"""Explicit replay of one frozen Step observer's Boolean-status false refusal.

Original run48589240923 bytes and failed statuses stay unchanged. The only
admitted collection defect is its None-vs-False test for the original
supervisor's diagnostic_error. No unrelated reader or runtime failure is
accepted. Complete source/producer custody remains independently required.
"""
from __future__ import annotations

import argparse
import ast
import copy
import hashlib
import json
from pathlib import Path
import subprocess
import zipfile

import timing_step_policy_abba as corrected

SOURCE = "02ee99eb882890301af2946c4566ab8b64e587eb"
TREE = "8c3a5229c6ff6a66a7dc719cc52637f182871d10"
OBSERVER = "60796d925e60df6277e57a572af7ef815262a221"
OBSERVER_TREE = "b0458833a8af91d449325b954b01da51f4069612"
DRIVER = corrected.TOOLS + "/timing_step_policy_abba.py"
ORIGINAL_DRIVER_SHA = "42d8542eb918244a72db201e3182144b2fcc4e08f7bf2fd5a17fab5a76a512c9"
REFUSAL = "ValueError('Original supervised Step process failed')"
require, digest, load = corrected.require, corrected.digest, corrected.load


def canonical(value):
    return hashlib.sha256(json.dumps(value, sort_keys=True, separators=(",", ":"), allow_nan=False).encode()).hexdigest()


def verify_archive(campaign, receipt, archive, extracted):
    artifact = receipt["artifact"]
    require(artifact["workflow_run"]["id"] == 48589240923
            and artifact["workflow_run"]["head_sha"] == OBSERVER
            and artifact["name"] == "006b-step-policy-" + ("angle" if campaign["graphical"] else "headless") + "-" + OBSERVER + "-48589240923",
            "Different Step observation artifact")
    require(digest(archive) == receipt["archive_sha256"] == artifact["digest"].removeprefix("sha256:")
            and archive.stat().st_size == artifact["size_in_bytes"] == receipt["bytes"], "Original Step ZIP identity differs")
    actual, names = {}, set()
    with zipfile.ZipFile(archive) as source:
        for info in source.infolist():
            relative = Path(info.filename)
            require(info.filename not in names and not relative.is_absolute() and ".." not in relative.parts,
                    "Unsafe or duplicated original ZIP member")
            names.add(info.filename)
            if info.is_dir():
                continue
            raw = source.read(info)
            path = extracted / relative
            actual[info.filename] = {"bytes": len(raw), "sha256": hashlib.sha256(raw).hexdigest()}
            require(path.is_file() and path.stat().st_size == len(raw) and digest(path) == actual[info.filename]["sha256"],
                    "Extracted Step observation changed")
    require(actual == receipt["members"], "Original ZIP member inventory changed")
    return {"artifact_id": artifact["id"], "zip_sha256": digest(archive), "bytes": archive.stat().st_size,
            "verified_file_members": len(actual)}


def helpers(application, observer, repository, campaign):
    for name, expected in campaign["observer"]["files"].items():
        raw = subprocess.check_output(["git", "-C", str(repository), "show", OBSERVER + ":" + name], timeout=60)
        require(hashlib.sha256(raw).hexdigest() == expected == digest(observer / name), "Frozen observer differs: " + name)
    original = (observer / DRIVER).read_text()
    require(hashlib.sha256(original.encode()).hexdigest() == ORIGINAL_DRIVER_SHA, "Different original collection driver")
    old = 'process["diagnostic_error"] is None'
    new = 'process["diagnostic_error"] is False'
    require(original.count(old) == 1, "Frozen false refusal is not uniquely identified")
    expected = ast.parse(original.replace(old, new))
    actual = ast.parse(Path(corrected.__file__).read_text())
    # Replay CLI hardening may differ. Every validation/helper function must
    # otherwise remain exactly the original AST plus the one Boolean fix.
    def validation_tree(tree):
        return [ast.dump(node, include_attributes=False) for node in tree.body
                if not (isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef)) and node.name == "main")]
    require(validation_tree(expected) == validation_tree(actual), "Corrected validation includes an unrelated semantic change")
    for module in (corrected.application, corrected.application.digest, corrected.application.require):
        # The imported callables come from the frozen timing_wpr and specimen helpers.
        path = Path(module.__file__) if hasattr(module, "__file__") else Path(module.__code__.co_filename)
        relative = corrected.TOOLS + "/" + path.name
        require(digest(path) == campaign["observer"]["files"][relative], "Corrected driver helper differs from observer")
    fixed = corrected.application.application_tools(application)
    scope = corrected.module(application / corrected.SCOPE_READER, "_006b_refusal_frozen_scope")
    require(scope.ROOT == fixed.ROOT and scope.runner is fixed.runner and scope.windows is fixed.windows,
            "Scope imports escaped frozen application")
    step = corrected.module(observer / corrected.READER, "_006b_refusal_frozen_step")
    identities = corrected.application.application_tool_identity(fixed)
    for name in (corrected.SCOPE_READER, corrected.TOOLS + "/read_production_policy.py",
                 corrected.TOOLS + "/run_production_policy_abba.py"):
        identities[name] = digest(application / name)
    require(identities == campaign["application_tools"], "Frozen application helpers differ")
    for name, expected_sha in identities.items():
        raw = subprocess.check_output(["git", "-C", str(repository), "show", SOURCE + ":" + name], timeout=60)
        require(hashlib.sha256(raw).hexdigest() == expected_sha, "Application helper differs from exact source")
    return fixed, scope, step, identities


def replay_known_refusal(original, evidence, fixed, scope, step):
    require(original["status"] == "failed" and original["errors"] == [REFUSAL]
            and "comparison" not in original and original["run_id"] == "48589240923"
            and original["run_attempt"] == "1", "Only the exact retained observer false refusal is eligible")
    require(original["source"]["commit"] == SOURCE and original["source"]["tree"] == TREE
            and original["observer"]["commit"] == OBSERVER and original["observer"]["tree"] == OBSERVER_TREE
            and original["observer"]["files"][DRIVER] == ORIGINAL_DRIVER_SHA, "Different frozen Step source")
    require(len(original["executions"]) == 4, "Incomplete actual Step ABBA")
    reviewed = copy.deepcopy(original)
    changes = []
    for index, row in enumerate(reviewed["executions"]):
        require(row["failed"] is True and row.get("error") == REFUSAL and "validation" not in row,
                "Unrelated or absent per-arm reader refusal")
        process = row["process"]
        require(process["status"] == "passed" and process["returncode"] == 0 and type(process["returncode"]) is int
                and process["diagnostic_error"] is False and process["natural_completion"] is True
                and process["timeout_diagnostics"] is None and process["timeout_diagnostic_error"] is None,
                "Actual supervised process failed")
        require(all(name in row for name in ("readback", "owner_scope_trace", "phase_policy_joins", "raw_sha256", "log_sha256")),
                "Collection did not reach the unique false-refusal predicate")
        # This in-memory derived flag is the sole adjustment. Original report,
        # raw data, process receipt, errors and archived bytes remain untouched.
        row["failed"] = False
        changes.append({"path": f"executions/{index}/failed", "original": True, "reviewed": False,
                        "retained_error": row["error"]})
    result = corrected.validate_campaign(reviewed, evidence, fixed, scope, step)
    return {"schema": "cybersand.006b.step-known-false-refusal-addendum.v1",
        "status": "CORRECTED_REPLAY_PASSED", "original_status": original["status"],
        "original_errors": original["errors"], "original_errors_sha256": canonical(original["errors"]),
        "original_arm_errors_sha256": canonical([r["error"] for r in original["executions"]]),
        "source": SOURCE, "tree": TREE, "observer": OBSERVER, "observer_tree": OBSERVER_TREE,
        "original_observer_driver_sha256": ORIGINAL_DRIVER_SHA, "graphical": original["graphical"],
        "explicit_derived_flag_adjustments": changes, "corrected_comparison": result,
        "original_artifacts_rewritten": False, "actual_processes_rerun": False,
        "outer_complete_source_and_producer_custody_independently_required": True,
        "production_selection": False, "original_33_check_step_qualification": False,
        "scope": "All four natural actual Step processes replayed under the single supervisor Boolean-status correction; original failed collection result retained"}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--application-root", type=Path, required=True)
    parser.add_argument("--observer-root", type=Path, required=True)
    parser.add_argument("--repository-root", type=Path, required=True)
    parser.add_argument("--campaign", type=Path, required=True)
    parser.add_argument("--artifact-receipt", type=Path, required=True)
    parser.add_argument("--archive", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=False)
    original = load(args.campaign)
    custody = verify_archive(original, load(args.artifact_receipt), args.archive, args.campaign.resolve().parents[1])
    fixed, scope, step, identities = helpers(args.application_root.resolve(), args.observer_root.resolve(),
                                           args.repository_root.resolve(), original)
    result = replay_known_refusal(original, args.campaign.resolve().parent, fixed, scope, step)
    result.update(artifact=custody, original_report_sha256=digest(args.campaign),
                  original_source_receipt_sha256=canonical(original["source"]), application_helpers=identities,
                  corrected_driver_sha256=digest(Path(corrected.__file__)), addendum_sha256=digest(Path(__file__)))
    (args.output / "step-known-refusal-addendum.json").write_text(json.dumps(result, indent=2, sort_keys=True, allow_nan=False) + "\n")
    print(json.dumps({"status": result["status"], "original_status": result["original_status"],
                      "actual_steps": result["corrected_comparison"]["actual_steps"], "graphical": result["graphical"]}))


if __name__ == "__main__":
    main()
