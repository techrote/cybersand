#!/usr/bin/env python3
"""Forward bounded original numerical readers, preserving all original clocks.

Standalone shader readers do not exercise 006C Main reuse switches. Their exact
production shader/helper inputs and original adverse populations remain useful
regression gates. Native GL atlas is its original visual cohort, not the full
six-cohort cross-backend suite. No runtime manifest is rewritten.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import subprocess
import sys
import time

from original_routes import NUMERICAL_ROUTES, configuration, git, load_originals, protected_inputs, request_matrix, require

BODY_SOURCE = "e3361ce07abc0ca9dcdfe9936e969357ced93865"
BODY_PATH = "tools/admission_003/completion_004/performance/run_original_body_controls.py"
BODY_SHA256 = "d6b2b65e71b8196a11ffe27bbdec6a2823d3c77301427a93aef2c7fddc8d2414"


def body_observer(root, output):
    original = git(root, "show", BODY_SOURCE + ":" + BODY_PATH)
    require(hashlib.sha256(original).hexdigest() == BODY_SHA256, "Recovered original23 observer source differs")
    tree = output / "frozen-body-observer"
    git(root, "worktree", "add", "--detach", "--no-checkout", str(tree), BODY_SOURCE)
    git(tree, "sparse-checkout", "set", "--cone", "tools/admission_003/completion_004/performance")
    git(tree, "checkout", "--detach", BODY_SOURCE)
    require((tree / BODY_PATH).read_bytes() == original, "Materialized original23 observer differs")
    return tree / BODY_PATH


def plan(route, root, source, tree, archive, output, body=None):
    target = output / "original"
    base = [sys.executable]
    common = ["--expected-source", source, "--godot-archive", str(archive), "--output", str(target)]
    if route.startswith("display-"):
        return [*base, str(root / "tools/ci/probe_foundation_display_split.py"), *common,
                NUMERICAL_ROUTES[route]["flag"]], target / "diagnostics.json"
    if route == "full-history-visual":
        return [*base, str(root / "tools/ci/probe_foundation_full_history_visual.py"), *common], target / "experiment.json"
    if route == "live-body-original23":
        require(body is not None, "Frozen original23 observer path required")
        return [*base, str(body), *common, "--root", str(root), "--expected-tree", tree,
                "--observer-source", BODY_SOURCE], target / "original-body-controls.json"
    require(route == "native-gl-atlas", "Unknown numerical route")
    return [*base, str(root / "tools/play/run_palette_shader_qualification.py"),
            "--expected-source-sha", source, "--godot-archive", str(archive), "--output", str(target),
            "--group", "visual", "--shard-index", "1"], target / "qualification.json"


def run(command, root, env, log, seconds, runner):
    began = time.monotonic()
    timed_out = False
    with log.open("wb") as stream:
        process = subprocess.Popen(command, cwd=root, env=env, stdout=stream, stderr=subprocess.STDOUT,
                                   start_new_session=sys.platform != "win32")
        try:
            process.wait(timeout=seconds)
        except subprocess.TimeoutExpired:
            timed_out = True
            runner._kill_process_tree(process, wait_seconds=10)
    return {"command": command, "seconds": time.monotonic() - began, "outer_seconds": seconds,
            "returncode": process.returncode, "timed_out": timed_out,
            "natural_completion": not timed_out and process.returncode == 0,
            "log": log.name, "log_sha256": hashlib.sha256(log.read_bytes()).hexdigest()}


def validate_original(route, value):
    accepted = "completed" if route.startswith("display-") else "passed"
    require(value.get("status") == accepted or
            (route == "native-gl-atlas" and value.get("completed") is True and value.get("errors") == []),
            "Original numerical reader did not accept its complete population")
    if route.startswith("display-"):
        require(len(value.get("cases", [])) == 3, "Original import/smoke/full population changed")
        processes = [case["receipt"] for case in value["cases"]]
    elif route == "full-history-visual":
        require([case.get("name") for case in value.get("cases", [])] ==
                ["smoke-opaque", "smoke-transparent", "full-opaque", "full-transparent", "full1080-row-wrap"],
                "Original full-history five-population sequence changed")
        processes = [case["process"] for case in value["cases"]]
    elif route == "live-body-original23":
        require(len(value.get("registered_rows", [])) == 23 and len(value.get("cases", [])) == 2,
                "Original23 live-body population changed")
        require(value.get("original_observer", {}).get("source") == "95ae6500b9df9450da575e2ef7f484b4f4e69304",
                "Original body fixture/reader origin changed")
        processes = [case["process"] for case in value["cases"]]
    else:
        require(value.get("platform") == "linux" and value.get("group") == "visual" and value.get("shard_index") == 1,
                "Native GL atlas ran a different original cohort")
        require(value.get("native_parity", {}).get("passed") is True, "Original native GL byte equality failed")
        # The original independent verify-only below replays all source, process
        # and raw capture claims, including exact original case inventory.
        processes = [value["import"]]
    require(all(p.get("natural_completion") is True and p.get("returncode") == 0 for p in processes),
            "Original numerical process did not complete naturally with zero exit")


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[4])
    parser.add_argument("--route", choices=tuple(NUMERICAL_ROUTES), required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--platform", choices=("windows", "linux"), required=True)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--request", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    root, output = args.root.resolve(), args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    originals = load_originals(root)
    runner, windows, _foundation, controls, runtime = originals
    request_bytes = args.request.read_bytes()
    request = json.loads(request_bytes)
    request_matrix(request)
    require(args.route in request["routes"], "Numerical route is not present in the sealed request")
    spec = NUMERICAL_ROUTES[args.route]
    report = {"schema": "cybersand.006c.original-numerical-observer.v1", "route": args.route, "status": "running",
              "errors": [], "original_selection": spec, "request_sha256": hashlib.sha256(request_bytes).hexdigest(),
              "requested_application_configuration": configuration(request.get("configuration", {})),
              "configuration_scope": "Original standalone readers retain their original environments; this is a numerical regression gate, not Main opt-in efficacy.",
              "observer_sha256": hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
              "host": {"platform": platform.platform(), "node": platform.node()},
              "run_id": os.getenv("GITHUB_RUN_ID"), "attempt": os.getenv("GITHUB_RUN_ATTEMPT"),
              "full_application_qualification": False, "complete_backend_suite": False,
              "physical_owner_acceptance": False, "cpu_submission_is_gpu_time": False}
    receipt = output / "numerical-observer.json"
    def save():
        runner.write_json(receipt, report)
    save()
    try:
        require(spec["platform"] == args.platform and (sys.platform == "win32") == (args.platform == "windows"),
                "Actual route-specific OS required")
        report["original_inputs"] = protected_inputs(root)
        with windows.metadata_budget():
            report["source"] = controls.source_identity(args.expected_source)
            report["runtime"] = runtime.verify_runtime_identity()
            require(report["runtime"]["runtime_source_commit"] == "5feaf97c9bde0525b360bbb3f25a978d75aaddc6", "Native provenance changed")
            rapier = json.loads((root / f"godot/addons/godot-rapier2d/runtime-provenance.{args.platform}.json").read_text())
            require(rapier["source_commit"] == "ec3755372b78ab6929c86492b8e2a9eeeb3cfe52", "Rapier source changed")
            report["rapier_source_commit"] = rapier["source_commit"]
        frozen = body_observer(root, output) if args.route == "live-body-original23" else None
        command, original_receipt = plan(args.route, root, args.expected_source, report["source"]["tree"],
                                          args.godot_archive.resolve(strict=True), output, frozen)
        env = {key: value for key, value in os.environ.items() if not key.startswith(("CYBERSAND_", "MEGAFLORA_", "ARCHITECTURE_"))}
        env.update(CYBERSAND_CI_WATCHDOG_SCALE="1", GODOT_SILENCE_ROOT_WARNING="1")
        report["process"] = run(command, root, env, output / "original-reader.log", spec["outer_seconds"], runner)
        save()
        require(report["process"]["natural_completion"], "Original reader process failed or exhausted its unchanged aggregate allowance")
        result = json.loads(original_receipt.read_text(encoding="utf-8"))
        validate_original(args.route, result)
        report["original_receipt"] = {"path": str(original_receipt.relative_to(output)),
                                      "sha256": hashlib.sha256(original_receipt.read_bytes()).hexdigest()}
        if args.route == "native-gl-atlas":
            verify = [sys.executable, str(root / "tools/play/run_palette_shader_qualification.py"), "--verify-only",
                      "--expected-source-sha", args.expected_source, "--output", str(output / "original")]
            report["independent_readback"] = run(verify, root, env, output / "independent-readback.log", 900, runner)
            require(report["independent_readback"]["natural_completion"], "Original independent native atlas readback failed")
        with windows.metadata_budget():
            require(controls.source_identity(args.expected_source) == report["source"], "Source changed during numerical gate")
            require(runtime.verify_runtime_identity() == report["runtime"], "Runtime changed during numerical gate")
        require(args.request.read_bytes() == request_bytes, "Numerical request changed during execution")
        report["status"] = "passed"
    except Exception as error:
        report["status"] = "failed"
        report["errors"].append(type(error).__name__ + ": " + str(error))
    save()
    print(json.dumps({"route": args.route, "status": report["status"], "errors": report["errors"]}))
    return 0 if report["status"] == "passed" else 1


if __name__ == "__main__":
    raise SystemExit(main())
