#!/usr/bin/env python3
"""Separate diagnostics only: original qualification remains unchanged."""
from dataclasses import replace
from pathlib import Path
import argparse
import os
import sys
import run_windows_godot_regressions as windows
import run_godot_regressions as runner
import execution_policy

F2 = "ef137144e0f8cfa402c18e11d14dd9fddacddbca"
F3 = "076af7700dfe68e250118196b445bdf61da00e60"
ROOT = windows.ROOT

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--native-candidate", type=Path, required=True)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    receipt = out / "diagnostics.json"
    report = {"scope":"Diagnostic only, one original route on each display arm; no full qualification",
              "status":"running","cases":[]}
    def save():
        runner.write_json(receipt, report)
    save()
    try:
        if sys.platform != "win32": raise RuntimeError("Windows host required")
        with windows.metadata_budget():
            source = windows.git(ROOT, "rev-parse", "HEAD").decode().strip()
            if source != args.expected_source: raise RuntimeError("Source mismatch")
            report["source_commit"] = source
            report["source_tree"] = windows.git(ROOT, "rev-parse", "HEAD^{tree}").decode().strip()
            report.update(windows.verify_retained_runtime(ROOT, native_candidate=args.native_candidate.resolve()))
            godot, report["godot_identity"] = windows.prepare_godot(args.godot_archive.resolve())
            before = windows.tested_inputs(ROOT)
            for label, rev in (("F2", F2), ("F3", F3)):
                path = out / (label.lower() + "-palette.gdshader")
                path.write_bytes(windows.git(ROOT, "show", rev + ":godot/shaders/material_palette.gdshader"))
                os.environ["CYBERSAND_FOUNDATION_" + label + "_PALETTE"] = path.as_posix()
        os.environ["CYBERSAND_SOURCE_REVISION"] = source
        os.environ.update(runner.native_qualification_environment(report["cybersand_runtime"]["sha256"], source))
        os.environ["CYBERSAND_FOUNDATION_TIMING"] = "1"
        os.environ.pop("CYBERSAND_WORKBENCH_EMPTY_EFFECTS", None)
        failed = False
        def execute(case, directory, role="case", **kwargs):
            directory.mkdir(parents=True, exist_ok=True)
            record, bad = runner.run_case(str(godot), case, directory, role, **kwargs)
            report["cases"].append({"directory":str(directory.relative_to(out)),"receipt":record})
            save()
            return record, bad
        imp = runner.Case("import", ("--editor","--quit"), execution_policy.watchdog_seconds("godot_import_seconds"), 3.0)
        _, bad = execute(imp, out/"import", "preflight")
        if bad: raise RuntimeError("Fresh import failed")
        micro = runner.Case("probe_foundation_palette_hotpath",
                            ("--rendering-driver","opengl3_angle","--script","res://tests/probe_foundation_palette_hotpath.gd"),
                            1200, 30.0, True)
        _, bad = execute(micro, out/"palette")
        failed |= bad
        cases = windows.select_architecture_cases(runner.discover_cases(), "original")
        by_name = {case.name:case for case in cases}
        for label, displayed in (("displayed", True), ("headless", False)):
            directory = out / label
            directory.mkdir(parents=True, exist_ok=True)
            contexts = runner.architecture_context.prepare_contexts(cases, directory)
            producer = by_name["test_architecture_flagships_native"]
            record, bad = execute(producer, directory, **runner.context_case_kwargs(producer, contexts, []))
            failed |= bad
            if bad: continue
            case = replace(by_name["test_architecture_gameplay"], requires_display=displayed,
                           flags=("--script","res://tests/probe_cumulative_architecture_recovery.gd"))
            kwargs = runner.context_case_kwargs(case, contexts, [record])
            kwargs["env"]["ARCHITECTURE_GAMEPLAY_FAMILY"] = "orbital-fabrication"
            _, bad = execute(case, directory, **kwargs)
            failed |= bad
        with windows.metadata_budget():
            after = windows.tested_inputs(ROOT)
            report["source_drift"] = sorted(k for k in before.keys() | after.keys() if before.get(k) != after.get(k))
            if report["source_drift"]: raise RuntimeError("Source/runtime drift")
        report["status"] = "completed_with_failures" if failed else "completed"
        save()
        return int(failed)
    except Exception as error:
        report["status"] = "incomplete"
        report["error"] = repr(error)
        save()
        print(report["error"], file=sys.stderr)
        return 1

if __name__ == "__main__":
    raise SystemExit(main())
