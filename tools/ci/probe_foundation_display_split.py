#!/usr/bin/env python3
"""Separate diagnostics only: original qualification remains unchanged."""
from dataclasses import replace
from pathlib import Path
import argparse
import hashlib
import json
import os
import shutil
import sys
import run_windows_godot_regressions as windows
import run_godot_regressions as runner
import execution_policy

FOUNDATION = "9f5ff7bcc191220c945971708c1643c95df15a2d"
F2 = "ef137144e0f8cfa402c18e11d14dd9fddacddbca"
F3 = "076af7700dfe68e250118196b445bdf61da00e60"
F4 = "cd72696cf560958e88d12083ad8349548fe56699"
ROOT = windows.ROOT

def stage_palette_project(output):
    """Four exact presentation inputs; no extension/native build is involved."""
    staged = output / "standalone-project"
    staged.mkdir()
    source_files = (
        "scripts/material_appearance_lut.gd", "scripts/palette_shader_selector.gd",
        "shaders/material_palette.gdshader", "tests/probe_foundation_palette_hotpath.gd",
    )
    inputs = {}
    for relative in source_files:
        source = ROOT / "godot" / relative
        target = staged / "godot" / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, target)
        inputs[relative] = hashlib.sha256(target.read_bytes()).hexdigest()
    (staged / "godot/project.godot").write_text(
        'config_version=5\n[application]\nconfig/name="Foundation palette diagnostic"\n'
        '[display]\nwindow/size/viewport_width=960\nwindow/size/viewport_height=540\n'
        '[rendering]\nrenderer/rendering_method="gl_compatibility"\n', encoding="utf-8")
    return staged, inputs

def palette_complete(directory, smoke):
    text = (directory / "probe_foundation_palette_hotpath.log").read_text(encoding="utf-8", errors="replace")
    marker = "FOUNDATION_PALETTE_HOTPATH "
    rows = [json.loads(line[len(marker):]) for line in text.splitlines() if line.startswith(marker)]
    return (len(rows) == 1 and rows[0].get("failures") == 0
            and rows[0].get("smoke_only") is smoke and rows[0].get("rows") == (2 if smoke else 19))

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--native-candidate", type=Path)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--palette-only", action="store_true", help="Skip both route diagnostic arms")
    parser.add_argument("--standalone-palette", action="store_true", help="Use a four-file presentation project without native runtime; implies --palette-only")
    parser.add_argument("--smoke-only", action="store_true", help="Only two separately labelled graphical smoke arms; implies --palette-only")
    args = parser.parse_args()
    if not args.standalone_palette and args.native_candidate is None:
        parser.error("--native-candidate is required unless --standalone-palette is selected")
    palette_only = args.palette_only or args.standalone_palette or args.smoke_only
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    receipt = out / "diagnostics.json"
    report = {"scope":"Diagnostic only; no full qualification", "palette_only":palette_only,
              "standalone_palette":args.standalone_palette, "smoke_only":args.smoke_only,
              "status":"running","cases":[]}
    previous_runner_root = runner.ROOT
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
            if not args.standalone_palette:
                report.update(windows.verify_retained_runtime(ROOT, native_candidate=args.native_candidate.resolve()))
            godot, report["godot_identity"] = windows.prepare_godot(args.godot_archive.resolve())
            before = windows.tested_inputs(ROOT)
            report["frozen_shaders"] = {}
            for label, rev in (("ORIGINAL", FOUNDATION), ("F2", F2), ("F3", F3), ("F4", F4)):
                path = out / (label.lower() + "-palette.gdshader")
                path.write_bytes(windows.git(ROOT, "show", rev + ":godot/shaders/material_palette.gdshader"))
                os.environ["CYBERSAND_FOUNDATION_" + label + "_PALETTE"] = path.as_posix()
                report["frozen_shaders"][label] = {"source_commit":rev, "sha256":runner.sha256(path)}
            if args.standalone_palette:
                runner.ROOT, report["standalone_inputs"] = stage_palette_project(out)
        os.environ["CYBERSAND_SOURCE_REVISION"] = source
        if not args.standalone_palette:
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
        smoke = replace(micro, timeout=180, flags=(*micro.flags,"--","--foundation-palette-smoke"))
        _, bad = execute(smoke, out/"palette-smoke", "preflight")
        if bad or not palette_complete(out/"palette-smoke", True):
            raise RuntimeError("Palette smoke failed; full diagnostics were not started")
        if not args.smoke_only:
            _, bad = execute(micro, out/"palette")
            if bad or not palette_complete(out/"palette", False):
                raise RuntimeError("Complete palette diagnostic failed")
        if not palette_only:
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
            if args.standalone_palette:
                report["standalone_source_drift"] = [p for p,h in report["standalone_inputs"].items()
                                                     if runner.sha256(runner.ROOT/"godot"/p) != h]
                if report["standalone_source_drift"]: raise RuntimeError("Staged palette source drift")
        report["status"] = "completed_with_failures" if failed else "completed"
        save()
        return int(failed)
    except Exception as error:
        report["status"] = "incomplete"
        report["error"] = repr(error)
        save()
        print(report["error"], file=sys.stderr)
        return 1
    finally:
        runner.ROOT = previous_runner_root

if __name__ == "__main__":
    raise SystemExit(main())
