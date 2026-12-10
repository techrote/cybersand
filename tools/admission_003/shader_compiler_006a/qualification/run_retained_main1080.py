#!/usr/bin/env python3
"""Run the original active/paused Main1080 population on genuine published B DLLs.

The original observer, fixtures, clocks and every assertion remain unchanged.
Three exact runtime-binding substitutions admit the already-supported retained
runtime verifier and retain its real build source identity. This does not award
shader-candidate performance, Main60, cold90 or physical-GPU acceptance.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import sys
import types

import run_original_controls as controls

ROOT = controls.ROOT
ORIGINAL = "tools/admission_003/completion_002/qualification/run_owner_main1080.py"
ORIGINAL_SHA256 = "c3c4c3d1cd76bf28e5efcd04a820d59df4eab89bd3740ea44edce3562d65063a"
SCRIPT = "tools/admission_003/completion_002/qualification/owner_main_1080.gd"
SUBSTITUTIONS = (
    ('parser.add_argument("--native-candidate", type=Path, required=True)',
     'parser.add_argument("--native-candidate", type=Path)'),
    ('native_candidate=args.native_candidate.resolve()',
     'native_candidate=None if args.native_candidate is None else args.native_candidate.resolve()'),
    ('runner.native_qualification_environment(report["runtime"]["cybersand_runtime"]["sha256"], source)',
     'runner.native_qualification_environment(report["runtime"]["cybersand_runtime"]["sha256"], report["runtime"]["runtime_source_commit"])'),
)


def adapted_source(original: bytes) -> bytes:
    """Only the three reviewed runtime bindings may differ from exact B."""
    controls.require(controls.sha(original) == ORIGINAL_SHA256, "Exact published B observer required")
    text = original.decode("utf-8")
    for old, new in SUBSTITUTIONS:
        controls.require(text.count(old) == 1 and new not in text,
                         "Original runtime binding is missing or duplicated")
        text = text.replace(old, new)
    restored = text
    for old, new in reversed(SUBSTITUTIONS):
        controls.require(restored.count(new) == 1, "Adapted runtime binding differs")
        restored = restored.replace(new, old)
    controls.require(restored.encode("utf-8") == original, "Original observer inverse differs")
    return text.encode("utf-8")


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    output = args.output.resolve()
    controls.require(not output.exists(), "Refuse existing original result directory")
    receipt_path = output.parent / (output.name + "-retained-adapter.json")
    controls.require(not receipt_path.exists(), "Refuse existing adapter receipt")
    output.parent.mkdir(parents=True, exist_ok=True)
    receipt = {"schema": "cybersand.006a.retained-main1080-adapter.v1", "status": "running",
               "source_pin": args.expected_source, "baseline": controls.BASELINE,
               "scope": "Original active/paused Main1080 cache ON/OFF context with retained B runtimes; not shader attribution",
               "shader_candidate_performance_acceptance": False, "physical_gpu_acceptance": False,
               "original_Main60_acceptance": False, "original_cold90_acceptance": False}
    def save():
        receipt_path.write_text(json.dumps(receipt, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    before = None
    try:
        receipt["original_registration"] = controls.original_registration(args.expected_source)
        before = controls.observer_identity()
        receipt["observer_inputs_before"] = before
        originals = {}
        for path in (ORIGINAL, SCRIPT, "tools/ci/probe_foundation_main_frames.py"):
            raw = controls.git("show", controls.BASELINE + ":" + path)
            controls.require((ROOT / path).read_bytes() == raw == controls.git("show", args.expected_source + ":" + path),
                             "Original Main1080 population source changed: " + path)
            originals[path] = controls.sha(raw)
        receipt["original_population_inputs"] = originals
        raw = (ROOT / ORIGINAL).read_bytes()
        changed = adapted_source(raw)
        receipt["bindings"] = [{"original": old, "executed": new} for old, new in SUBSTITUTIONS]
        receipt["adapted_source_sha256"] = controls.sha(changed)
        save()
        module = types.ModuleType("retained_original_main1080")
        module.__file__ = str(ROOT / ORIGINAL)
        sys.modules[module.__name__] = module
        exec(compile(changed, module.__file__, "exec"), module.__dict__)
        code = module.main(["--expected-source", args.expected_source, "--godot-archive",
                            str(args.godot_archive.resolve(strict=True)), "--output", str(output)])
        report_path = output / "owner-main1080-execution.json"
        report = controls.strict_json(report_path.read_bytes())
        receipt.update(original_exit_code=code, original_report_sha256=controls.sha(report_path.read_bytes()),
                       original_status=report.get("status"), status="passed" if code == 0 and report.get("status") == "passed" else "failed")
        if report.get("runtime"):
            receipt["actual_runtime_identity"] = report["runtime"]
            with module.windows.metadata_budget():
                after_runtime = module.windows.verify_retained_runtime(ROOT, native_candidate=None)
            receipt["runtime_identity_after"] = after_runtime
            controls.require(after_runtime == report["runtime"], "Retained native or Rapier custody drift")
        for path, expected in originals.items():
            controls.require(controls.sha((ROOT / path).read_bytes()) == expected, "Original Main1080 source drift")
    except Exception as error:
        receipt.update(status="failed", error=type(error).__name__ + ": " + str(error))
    finally:
        if before is not None:
            try:
                after = controls.observer_identity()
                receipt["observer_inputs_after"] = after
                controls.require(after == before, "Adapter observer source drift")
            except Exception as error:
                receipt.update(status="failed", drift_error=type(error).__name__ + ": " + str(error))
        save()
    return int(receipt["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
