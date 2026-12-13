#!/usr/bin/env python3
"""Authenticate retained runtimes, import once, then run the seven original render controls."""
from __future__ import annotations
import argparse
import importlib.util
import json
import os
from pathlib import Path
import sys
import time

HERE = Path(__file__).resolve().parent
SOURCE = "cb372da107f94e37d151ad29543889fec035fc38"

def module(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    if spec is None or spec.loader is None:
        raise ValueError("Missing control module")
    result = importlib.util.module_from_spec(spec)
    sys.modules[name] = result
    spec.loader.exec_module(result)
    return result

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=Path, required=True)
    parser.add_argument("--inputs", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    repo, inputs, output = args.repo.resolve(strict=True), args.inputs.resolve(strict=True), args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    receipt = {"schema": "cybersand007.retained-render-control-admission.v1",
               "source": SOURCE, "status": "running", "errors": [],
               "physical_acceptance": False, "fresh_native_build": False}
    target = output / "admission.json"
    def save():
        target.write_text(json.dumps(receipt, indent=2, sort_keys=True, allow_nan=False) + "\n", encoding="utf-8")
    save()
    began = time.monotonic()
    try:
        adapter = module("purge007_retained_control_adapter", HERE / "run_main60_control.py")
        rendering = module("purge007_render_control_adapter", HERE / "render/run_render_controls.py")
        adapter.require(sys.platform == "win32", "Windows is required")
        sys.path[:0] = [str(repo / "tools/ci"),
                       str(repo / "tools/admission_003/completion_002/qualification")]
        import run_candidate_controls as original
        runner, windows = original.runner, original.windows
        for imported in (original, runner, windows):
            adapter.require(Path(imported.__file__).resolve().is_relative_to(repo),
                            "Original helper came from another checkout")
        common = adapter.load_module("purge007_renderer_retained_common", repo / "tools/wb_ergonomics/common.py")
        custody = adapter.load_module("purge007_renderer_native_custody", repo / "tools/cumulative_runtime_preflight/custody.py")
        adapter.require(runner.execution_policy.identity()["scale"] == 1.0,
                        "Original parent watchdog scale must remain1")
        with windows.metadata_budget():
            before = adapter.retained_state(repo, SOURCE, original, common, custody)
            godot, engine = windows.prepare_godot(inputs / "godot-4.7.zip")
        receipt.update(before=before, engine=engine, adapter_sha256=runner.sha256(Path(__file__)))
        import_dir = output / "import"
        import_dir.mkdir()
        base = {key: value for key, value in os.environ.items()
                if not key.startswith(("CYBERSAND_", "MEGAFLORA_", "ARCHITECTURE_"))}
        env = original.fresh_environment(output / "import-profiles", "import", base)
        env.update(CYBERSAND_SOURCE_REVISION=SOURCE, CYBERSAND_CI_WATCHDOG_SCALE="1",
                   GODOT_SILENCE_ROOT_WARNING="1",
                   **runner.native_qualification_environment(adapter.NATIVE_SHA256, SOURCE))
        case = runner.Case("import", ("--editor", "--quit"),
                           runner.execution_policy.watchdog_seconds("godot_import_seconds"), 3.0)
        process, failed = runner.run_case(str(godot), case, import_dir, "preflight", env=env)
        receipt["import"] = process
        save()
        adapter.require(not failed and process.get("returncode") == 0, "Original import supervisor refused")
        results = rendering.run_controls(repo, repo / "godot", godot, output / "render-controls",
                    HERE / "render/WINDOWS-RENDER-CONTROLS-PLAN.json",
                    reference=inputs / "frozen-p3.gdshader", admission_started=began)
        receipt["render_status"] = results["status"]
        receipt["render_receipt_sha256"] = runner.sha256(output / "render-controls/render-controls.json")
        with windows.metadata_budget():
            after = adapter.retained_state(repo, SOURCE, original, common, custody)
        receipt["source_runtime_unchanged"] = before == after
        adapter.require(receipt["source_runtime_unchanged"], "Original source/runtime custody changed")
        receipt["status"] = "passed" if results["status"] == "passed" else results["status"]
    except Exception as error:
        receipt["status"] = "failed"
        receipt["errors"].append(type(error).__name__ + ": " + str(error))
    receipt["seconds"] = time.monotonic() - began
    save()
    print(json.dumps({"status": receipt["status"], "errors": receipt["errors"]}))
    return int(receipt["status"] != "passed")

if __name__ == "__main__":
    raise SystemExit(main())
