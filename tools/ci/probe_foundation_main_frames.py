#!/usr/bin/env python3
"""Same-host Windows Main cache ABBA discriminator; never original route acceptance."""
from dataclasses import replace
from pathlib import Path
import argparse
import json
import math
import os
import statistics
import sys

import execution_policy
import run_godot_regressions as runner
import run_windows_godot_regressions as windows

ROOT = windows.ROOT
SCRIPT = "godot/tests/probe_foundation_main_frames.gd"
SELF = "tools/ci/probe_foundation_main_frames.py"


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def validate_frames(data, *, smoke, source, probe_hash, start_hash, producer_hash):
    """Reject truncated, synthetic progression, ineffective switches or moving Pause."""
    order = [True, False] if smoke else [True, False, False, True]
    count = 3 if smoke else 144
    require(data.get("schema") == "cybersand.foundation.main-draw-intervals.v1", "Main receipt schema")
    require(data.get("passed") is True and data.get("failures") == [], "Main assertions failed")
    require(data.get("source_revision") == source and data.get("probe_sha256") == probe_hash,
            "Main source or probe digest mismatch")
    require(data.get("authored_start_sha256") == start_hash
            and data.get("producer_manifest_sha256") == producer_hash, "Main fixture digest mismatch")
    require(data.get("display") == "Windows" and data.get("window_size") == [1280, 900],
            "Main Windows display or dimensions changed")
    require(data.get("timing_enabled") is True and data.get("single_production_source") is False,
            "Main ABBA or timing configuration changed")
    require(data.get("native_active_core_capacity") == 1024 and data.get("max_fps") == 0
            and data.get("physics_ticks_per_second") == 60, "Main production capacity or pacing changed")
    require(data.get("order") == order, "Main block order changed")
    windows_data = data.get("windows", [])
    require(len(windows_data) == len(order) * 2, "Main window population incomplete")
    for index, window in enumerate(windows_data):
        block, phase = index // 2, ("paused" if index % 2 == 0 else "active")
        require(window.get("block") == block and window.get("phase") == phase
                and window.get("cache_requested") is order[block], "Main window order changed")
        require(window.get("completed") is True and window.get("requested_samples") == count
                and window.get("command_refusals") == 0, "Main incomplete window or refused commands")
        samples, first = window.get("samples", []), window.get("first", {})
        require(len(samples) == count, "Main retained sample population incomplete")
        previous = first
        for row in samples:
            require(row.get("drawn_delta") == 1
                    and row.get("drawn_frames", -1) - previous.get("drawn_frames", -1) == 1,
                    "Main sample is not one actual drawn interval")
            interval = row.get("interval_usec", 0)
            require(isinstance(interval, (int, float)) and math.isfinite(interval) and interval > 0
                    and interval == row.get("time_usec", 0) - previous.get("time_usec", 0),
                    "Main elapsed interval is invalid")
            require(row.get("cache", {}).get("active") is order[block], "Main cache switch ineffective")
            require(row.get("paused") is (phase == "paused")
                    and row.get("actor_fault") == "" and row.get("frame_error") == "",
                    "Main pause state, actor or frame failed")
            if phase == "paused":
                require(row.get("native_tick") == first.get("native_tick")
                        and row.get("actor_tick") == first.get("actor_tick"), "Main Pause advanced an owner")
            previous = row
        if phase == "active":
            require(previous.get("native_tick", -1) > first.get("native_tick", -1)
                    and previous.get("actor_tick", -1) > first.get("actor_tick", -1),
                    "Main active window did not advance both owners")
    return len(windows_data) * count


def distribution(values):
    ordered = sorted(values)
    return {"samples": len(values), "median": statistics.median(values),
            "p95": ordered[math.ceil(len(ordered) * .95) - 1],
            "p99": ordered[math.ceil(len(ordered) * .99) - 1], "max": ordered[-1]}


def summarize(data):
    fields = ("interval_usec", "observed_main_callback_usec", "observed_material_calls_usec",
              "observed_shader_calls_usec", "observed_main_physics_usec", "native_usec",
              "worker_usec", "physics_handoff_usec")
    result = {}
    for phase in ("paused", "active"):
        for cache in (False, True):
            samples = [row for window in data["windows"]
                       if window["phase"] == phase and window["cache_requested"] is cache
                       for row in window["samples"]]
            result[phase + ("_cache_on" if cache else "_cache_off")] = {
                key: distribution([row[key] for row in samples]) for key in fields}
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--native-candidate", type=Path, required=True)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    receipt = out / "main-cache-execution.json"
    report = {"schema": "cybersand.foundation.main-cache-discriminator.v1", "status": "running",
              "full_regression_qualification": False, "cases": [], "errors": [],
              "scope": "Supplemental same-host natural-frame ABBA. Original native producer only; not original route acceptance, full cumulative qualification, isolated GPU timing or owner FPS."}
    before = None

    def save():
        runner.write_json(receipt, report)

    def execute(case, directory, role="case", **kwargs):
        directory.mkdir(parents=True, exist_ok=True)
        record, failed = runner.run_case(str(godot), case, directory, role, **kwargs)
        report["cases"].append({"directory": str(directory.relative_to(out)), "receipt": record})
        save()
        require(not failed, case.name + " failed; retained raw process receipt")
        return record

    save()
    try:
        require(sys.platform == "win32", "Actual Windows host required")
        with windows.metadata_budget():
            source = windows.git(ROOT, "rev-parse", "HEAD").decode().strip()
            require(source == args.expected_source, "Source mismatch")
            report.update(source_commit=source, source_tree=windows.git(ROOT, "rev-parse", "HEAD^{tree}").decode().strip())
            report.update(windows.verify_retained_runtime(ROOT, native_candidate=args.native_candidate.resolve()))
            windows.git(ROOT, "diff", "--exit-code", "HEAD", "--", *windows.INPUT_SCOPES,
                        SELF, ":!godot/.godot", ":!" + windows.NATIVE)
            before = windows.tested_inputs(ROOT)
            before[SELF] = runner.sha256(ROOT / SELF)
            report["tested_inputs"] = before
            godot, report["godot_identity"] = windows.prepare_godot(args.godot_archive.resolve())
        # Explicit ordinary defaults; inherited experiment selectors cannot alter this run.
        for key in list(os.environ):
            if key.startswith(("CYBERSAND_", "ARCHITECTURE_", "MEGAFLORA_")):
                del os.environ[key]
        os.environ.update(CYBERSAND_SOURCE_REVISION=source, CYBERSAND_FOUNDATION_TIMING="1",
                          CYBERSAND_CI_WATCHDOG_SCALE="1")
        os.environ.update(runner.native_qualification_environment(report["cybersand_runtime"]["sha256"], source))
        original = windows.select_architecture_cases(runner.discover_cases(), "original")
        by_name = {case.name: case for case in original}
        contexts = runner.architecture_context.prepare_contexts(original, out)
        report["original_context_cases"] = [case.name for case in original]
        import_case = runner.Case("import", ("--editor", "--quit"),
                                 execution_policy.watchdog_seconds("godot_import_seconds"), 3.0)
        execute(import_case, out / "import", "preflight")
        producer = by_name["test_architecture_flagships_native"]
        producer_receipt = execute(producer, out / "producer",
                                   **runner.context_case_kwargs(producer, contexts, []))
        require(not runner.architecture_context.failed_dependencies("test_architecture_gameplay", [producer_receipt]),
                "Original native producer dependency failed")
        process_env = {**os.environ, **contexts["test_architecture_gameplay"]}
        producer_path = Path(process_env["ARCHITECTURE_GAMEPLAY_MANIFEST"])
        native = json.loads(producer_path.read_text(encoding="utf-8"))
        require(native.get("source_revision") == source and native.get("checks") == 446
                and native.get("failures") == 0 and native.get("core_capacity") == 1024
                and len(native.get("examples", [])) == 4, "Original full native producer predicate changed")
        producer_hash = runner.sha256(producer_path)
        report["producer_manifest"] = {"path": str(producer_path), "sha256": producer_hash}
        probe = runner.Case("probe_foundation_main_frames",
                            ("--rendering-driver", "opengl3_angle", "--script", "res://tests/probe_foundation_main_frames.gd"),
                            1200, 30.0, True)
        start_path = None
        for smoke in (True, False):
            directory = out / ("main-smoke" if smoke else "main-abba")
            env = {**process_env, "CYBERSAND_FOUNDATION_MAIN_OUTPUT": directory.as_posix()}
            if start_path is not None:
                env["CYBERSAND_FOUNDATION_MAIN_START"] = start_path.as_posix()
            case = replace(probe, timeout=180, flags=(*probe.flags, "--", "--foundation-main-smoke")) if smoke else probe
            execute(case, directory, "preflight" if smoke else "case", env=env)
            data_path = directory / "foundation-main-frames.json"
            data = json.loads(data_path.read_text(encoding="utf-8"))
            if smoke:
                start_path = directory / "orbital-fabrication-workbench-start.json"
                require(data.get("authored_start_origin") == "original_native_producer_and_ordinary_actor_save",
                        "Smoke did not author its fixture through original producer and ordinary Save")
                report["authored_start"] = {"path": str(start_path), "sha256": runner.sha256(start_path)}
            else:
                require(data.get("authored_start_origin") == "provided_frozen_fixture", "Full run did not reuse frozen smoke fixture")
            require(runner.sha256(start_path) == report["authored_start"]["sha256"]
                    and runner.sha256(producer_path) == producer_hash, "Producer fixture drift")
            samples = validate_frames(data, smoke=smoke, source=source, probe_hash=before[SCRIPT],
                                      start_hash=report["authored_start"]["sha256"], producer_hash=producer_hash)
            report["smoke" if smoke else "abba"] = {"sha256": runner.sha256(data_path),
                    "samples": samples, "checks": data.get("checks"), "summary_usec": summarize(data)}
            save()
        report["status"] = "passed"
    except Exception as error:
        report["status"] = "failed"
        report["errors"].append(repr(error))
        print(repr(error), file=sys.stderr)
    finally:
        if before is not None:
            try:
                with windows.metadata_budget():
                    after = windows.tested_inputs(ROOT)
                    after[SELF] = runner.sha256(ROOT / SELF)
                report["tested_inputs_after"] = after
                report["source_drift"] = sorted(p for p in before.keys() | after.keys() if before.get(p) != after.get(p))
                require(not report["source_drift"], "Source/runtime changed during Main experiment")
            except Exception as error:
                report["status"] = "failed"
                report["errors"].append(repr(error))
        save()
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
