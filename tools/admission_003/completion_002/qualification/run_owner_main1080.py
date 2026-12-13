#!/usr/bin/env python3
"""Actual1080p Main natural-frame capture over the unchanged original workload.

This is an additional population. It does not replace original1280 controls,
Mature1200, full-history cost or physical adapter/cache authentication.
"""
from __future__ import annotations

from dataclasses import replace
import argparse
import json
import math
import os
from pathlib import Path
import statistics
import sys

ROOT = Path(__file__).resolve().parents[4]
sys.path[:0] = [str(ROOT / "tools/ci"), str(ROOT)]
import probe_foundation_main_frames as original
import run_godot_regressions as runner
import run_windows_godot_regressions as windows

SELF = "tools/admission_003/completion_002/qualification/run_owner_main1080.py"
SCRIPT = "tools/admission_003/completion_002/qualification/owner_main_1080.gd"


def require(value, message):
    if not value:
        raise ValueError(message)


def validate(data, *, source, probe_hash, parent_hash, start_hash, producer_hash):
    require(data.get("schema") == "cybersand.admission003.owner-main1080.v1"
            and data.get("passed") is True and data.get("failures") == [], "Incomplete1080p collection")
    require(data.get("source_revision") == source and data.get("probe_sha256") == probe_hash
            and data.get("parent_probe_sha256") == parent_hash, "1080p source/probe identity differs")
    require(data.get("authored_start_sha256") == start_hash
            and data.get("producer_manifest_sha256") == producer_hash, "Original authored workload differs")
    require(data.get("display") == "Windows" and data.get("driver") == "opengl3_angle"
            and data.get("window_size") == [1920, 1080], "Actual Windows1080p ANGLE output required")
    require(data.get("rectangle_cap") == 32768 and data.get("native_active_core_capacity") == 1024
            and data.get("physics_ticks_per_second") == 60 and data.get("max_fps") == 0,
            "Production capacity/cadence differs")
    require(data.get("single_production_source") is False and data.get("timing_enabled") is True
            and data.get("requested_samples_per_window") == 600 and data.get("order") == [True, False, False, True],
            "Balanced population changed")
    require(data.get("observer_drops") == 0, "Observer capacity dropped records")
    require(data.get("authored_start_origin") == "provided_frozen_fixture", "Original frozen start was not reused")
    require(isinstance(data.get("adapter"), str) and bool(data["adapter"])
            and type(data.get("vsync_mode")) is int, "Actual adapter/VSync observation missing")
    capture = data.get("capture", {})
    require(capture.get("saved") is True and [capture.get("width"), capture.get("height")] == [1920, 1080],
            "Post-timing1080p graphical witness missing")
    intervals = {}
    windows_data = data.get("windows", [])
    require(len(windows_data) == 8, "Incomplete balanced window population")
    for index, window in enumerate(windows_data):
        block, phase = index // 2, "active" if index % 2 else "paused"
        cache = [True, False, False, True][block]
        require(window.get("block") == block and window.get("phase") == phase
                and window.get("cache_requested") is cache, "Window order changed")
        require(window.get("completed") is True and window.get("command_refusals") == 0
                and window.get("requested_samples") == 600, "Incomplete or refused workload")
        samples, first = window.get("samples", []), window.get("first", {})
        require(len(samples) == 600, "Missing raw natural intervals")
        previous = first
        for row in samples:
            elapsed = row.get("interval_usec")
            require(type(elapsed) is int and elapsed > 0 and elapsed == row.get("time_usec", 0) - previous.get("time_usec", 0),
                    "Invalid natural interval")
            require(row.get("drawn_delta") == 1 and row.get("drawn_frames", -1) - previous.get("drawn_frames", -1) == 1,
                    "Interval is not exactly one naturally returned draw")
            require(row.get("cache", {}).get("active") is cache and row.get("paused") is (phase == "paused"),
                    "Cache switch or Pause ineffective")
            require(row.get("actor_fault") == "" and row.get("frame_error") == "", "Worker/actor fault")
            require(type(row.get("observer_call_usec")) is int and row["observer_call_usec"] >= 0,
                    "Observer elapsed measurement missing")
            if phase == "paused":
                require(row.get("native_tick") == first.get("native_tick")
                        and row.get("actor_tick") == first.get("actor_tick"), "Paused owner advanced")
            previous = row
        if phase == "active":
            require(previous.get("native_tick", -1) > first.get("native_tick", -1)
                    and previous.get("actor_tick", -1) > first.get("actor_tick", -1), "Active owner did not advance")
        intervals.setdefault(phase + ("_cache_on" if cache else "_cache_off"), []).extend(row["interval_usec"] for row in samples)
    summaries = {}
    for name, values in intervals.items():
        ordered = sorted(values)
        summaries[name] = {"samples": len(values), "median_usec": statistics.median(values),
            "p95_usec": ordered[math.ceil(len(values) * .95) - 1],
            "p99_usec": ordered[math.ceil(len(values) * .99) - 1], "max_usec": ordered[-1],
            "effective_fps": len(values) * 1_000_000 / sum(values),
            "intervals_over_60hz": sum(value * 60 > 1_000_000 for value in values),
            "effective_rate_at_least_60": len(values) * 1_000_000 >= sum(values) * 60}
    return summaries


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--native-candidate", type=Path, required=True)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.admission003.owner-main1080-execution.v1", "status": "running",
        "physical_acceptance": False, "original_route_acceptance": False, "cases": [], "errors": [],
        "scope": "Additional original-workload1080p capture; actual adapter, raw intervals and tails. Original1280/Mature/full-history remain independent."}
    def save():
        runner.write_json(out / "owner-main1080-execution.json", report)
    def execute(case, directory, role="case", **kwargs):
        directory.mkdir()
        result, failed = runner.run_case(str(godot), case, directory, role, **kwargs)
        report["cases"].append({"directory": directory.relative_to(out).as_posix(), "receipt": result})
        save()
        require(not failed, case.name + " failed; retain original process result")
        return result
    before = None
    save()
    try:
        require(sys.platform == "win32", "Actual Windows host required")
        with windows.metadata_budget():
            source = windows.git(ROOT, "rev-parse", "HEAD").decode().strip()
            require(source == args.expected_source, "Exact source differs")
            report.update(source_commit=source, source_tree=windows.git(ROOT, "rev-parse", "HEAD^{tree}").decode().strip())
            report["runtime"] = windows.verify_retained_runtime(ROOT, native_candidate=args.native_candidate.resolve())
            godot, report["godot_identity"] = windows.prepare_godot(args.godot_archive.resolve())
            before = windows.tested_inputs(ROOT)
            for path in (SELF, SCRIPT, original.SELF):
                require((ROOT / path).read_bytes() == windows.git(ROOT, "show", "HEAD:" + path), "Uncommitted observer input")
                before[path] = runner.sha256(ROOT / path)
            report["tested_inputs"] = before
        for key in list(os.environ):
            if key.startswith(("CYBERSAND_", "ARCHITECTURE_", "MEGAFLORA_")):
                del os.environ[key]
        os.environ.update(CYBERSAND_SOURCE_REVISION=source, CYBERSAND_FOUNDATION_TIMING="1", CYBERSAND_CI_WATCHDOG_SCALE="1")
        os.environ.update(runner.native_qualification_environment(report["runtime"]["cybersand_runtime"]["sha256"], source))
        cases = windows.select_architecture_cases(runner.discover_cases(), "original")
        contexts = runner.architecture_context.prepare_contexts(cases, out)
        producer = next(case for case in cases if case.name == "test_architecture_flagships_native")
        execute(runner.Case("import", ("--editor", "--quit"), runner.execution_policy.watchdog_seconds("godot_import_seconds"), 3.0), out / "import", "preflight")
        producer_receipt = execute(producer, out / "producer", **runner.context_case_kwargs(producer, contexts, []))
        require(not runner.architecture_context.failed_dependencies("test_architecture_gameplay", [producer_receipt]), "Original producer failed")
        environment = {**os.environ, **contexts["test_architecture_gameplay"]}
        manifest_path = Path(environment["ARCHITECTURE_GAMEPLAY_MANIFEST"])
        producer_data = json.loads(manifest_path.read_text())
        require(producer_data.get("source_revision") == source and producer_data.get("checks") == 446
                and producer_data.get("failures") == 0 and producer_data.get("core_capacity") == 1024
                and len(producer_data.get("examples", [])) == 4, "Original complete producer population differs")
        producer_hash = runner.sha256(manifest_path)
        smoke = runner.Case("probe_foundation_main_frames", ("--rendering-driver", "opengl3_angle", "--script",
            "res://tests/probe_foundation_main_frames.gd", "--", "--foundation-main-smoke"), 180, 30.0, True)
        smoke_dir = out / "original-smoke"
        execute(smoke, smoke_dir, "preflight", env={**environment, "CYBERSAND_FOUNDATION_MAIN_OUTPUT": smoke_dir.as_posix()})
        start = smoke_dir / "orbital-fabrication-workbench-start.json"
        start_hash = runner.sha256(start)
        smoke_data = json.loads((smoke_dir / "foundation-main-frames.json").read_text())
        original.validate_frames(smoke_data, smoke=True, source=source, probe_hash=before[original.SCRIPT],
                                 start_hash=start_hash, producer_hash=producer_hash)
        directory = out / "main1080"
        case = runner.Case("admission003_owner_main1080", ("--rendering-driver", "opengl3_angle", "--script",
                            (ROOT / SCRIPT).as_posix()), 1200, 120.0, True)
        execute(case, directory, env={**environment, "CYBERSAND_FOUNDATION_MAIN_OUTPUT": directory.as_posix(),
                                     "CYBERSAND_FOUNDATION_MAIN_START": start.as_posix()})
        data_path = directory / "foundation-main-frames.json"
        data = json.loads(data_path.read_text())
        report["summary"] = validate(data, source=source, probe_hash=before[SCRIPT], parent_hash=before[original.SCRIPT],
                                     start_hash=start_hash, producer_hash=producer_hash)
        sys.path[:0] = [str(ROOT / "tools/rapier_production"), str(ROOT / "tools/rapier_synthesis")]
        import review_evaluator
        capture = Path(data["capture"]["path"]).resolve(strict=True)
        require(capture == (directory / "owner-main1080-after-timing.png").resolve(), "Post-timing capture path differs")
        report["capture"] = review_evaluator.png_identity(capture)
        require(runner.sha256(start) == start_hash and runner.sha256(manifest_path) == producer_hash, "Original fixture drift")
        report.update(status="passed", raw_frames_sha256=runner.sha256(data_path),
                      adapter=data["adapter"], vsync_mode=data["vsync_mode"], authored_world_extent=data.get("authored_world_extent"))
    except Exception as error:
        report["status"] = "failed"
        report["errors"].append(type(error).__name__ + ": " + str(error))
    finally:
        if before is not None:
            drift = [name for name, expected in before.items() if not (ROOT / name).is_file() or runner.sha256(ROOT / name) != expected]
            report["source_drift"] = drift
            if drift: report["status"] = "failed"
        save()
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
