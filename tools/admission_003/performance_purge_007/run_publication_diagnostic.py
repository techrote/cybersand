#!/usr/bin/env python3
"""Explicit OFF/ON observation of existing publication boundaries on exact007.

This is supplemental diagnostics, not an original qualification replacement.
It changes no production source and never calls an upload timer GPU execution.
"""
from __future__ import annotations
import argparse
import importlib.util
import json
import math
import os
from pathlib import Path
import statistics
import sys
import time

HERE = Path(__file__).resolve().parent
SOURCE = "cb372da107f94e37d151ad29543889fec035fc38"
ENGINE_GUI = "b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8"
ROW_FIELDS = ("profiled_publication", "profile_observer_started_usec",
              "profile_observer_ended_usec", "profile_observer_usec")


def require(value, message):
    if not value:
        raise ValueError(message)


def module(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    require(spec is not None and spec.loader is not None, "Module unavailable: " + str(path))
    result = importlib.util.module_from_spec(spec)
    sys.modules[name] = result
    spec.loader.exec_module(result)
    return result


def population(values):
    require(bool(values) and all(isinstance(x, (int, float)) and not isinstance(x, bool)
            and math.isfinite(x) and x >= 0 for x in values), "Invalid timing population")
    ordered = sorted(values)
    return {"count": len(values), "mean": statistics.mean(values),
            "p50": statistics.median(values),
            "p95": ordered[math.ceil(len(values) * .95) - 1],
            "p99": ordered[math.ceil(len(values) * .99) - 1],
            "worst": ordered[-1]}


def validate(raw, enabled, observer, repo, runner):
    require(raw.get("ok") is True and raw.get("failures") == []
            and "unsupported" not in raw, "Actual gameplay observer failed")
    require(raw["source"] == SOURCE and raw["native_sha256"] == runner.sha256(
            repo / "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"),
            "Actual source/native identity differs")
    require(raw["main_sha256"] == runner.sha256(repo / "godot/scripts/main.gd")
            and raw["observer_sha256"] == runner.sha256(observer), "Actual source/observer bytes differ")
    require(raw["engine_file_sha256"] == ENGINE_GUI and raw["driver"] == "opengl3_angle"
            and raw["rendering_method"] == "gl_compatibility", "Pinned ANGLE engine did not execute")
    require(raw["fixture"] == "water" and raw["workers"] == 1
            and raw["window_size"] == [1920, 1080] and raw["rectangle_cap"] == 32768,
            "Diagnostic fixture or protected capacity differs")
    require(raw["selected_environment"]["CYBERSAND_PROFILE_PRESENTATION_BOUNDARIES"]
            == ("1" if enabled else "0"), "Actual diagnostic flag differs")
    require(raw.get("warmup_simulation_reset_before_timing") is True
            and raw["initial"]["tick"] == 0
            and raw["final"]["tick"] > raw["initial"]["tick"], "Actual tick-zero work did not progress")
    require(not raw["final"]["worker_failed"], "Native worker failed")
    frames = raw["frames"]
    require(len(frames) >= 2, "Insufficient actual post-draw population")
    uploads = raw["timed_upload_calls"]
    require(bool(uploads), "No measured upload calls")
    counters = []
    complete = []
    observer_cost = []
    before = raw["presentation_before"]["material_publication"]["palette_material_domain"]
    prior = int(before["publication_count"])
    for row in uploads:
        require(row["end_usec"] - row["start_usec"] == row["elapsed_usec"]
                and row["elapsed_usec"] >= 0, "Outer upload interval differs")
        if not enabled:
            require(all(key not in row for key in ROW_FIELDS), "OFF path acquired diagnostic fields")
            continue
        require(all(key in row for key in ROW_FIELDS), "ON upload row lost diagnostic data")
        require(row["profile_observer_started_usec"] >= row["end_usec"]
                and row["profile_observer_ended_usec"] >= row["profile_observer_started_usec"]
                and row["profile_observer_ended_usec"] - row["profile_observer_started_usec"]
                == row["profile_observer_usec"], "Observer acquisition leaked into the upload timer")
        observer_cost.append(row["profile_observer_usec"])
        domain = row["profiled_publication"]["palette_material_domain"]
        count = int(domain["publication_count"])
        require(count >= prior, "Publication counter regressed")
        profile = domain.get("publication_boundaries", {})
        counters.append({"publication_count": count, "since_prior_observed_return": count-prior,
                         "outer_accepted": row["accepted"], "nested_complete": profile.get("complete", False)})
        if count > prior and profile.get("complete") is True:
            require(profile["publication_count"] == count, "Nested profile belongs to another publication")
            if count == prior + 1:
                require(profile["total_usec"] <= row["elapsed_usec"], "Nested call exceeds its observed outer call")
            complete.append(profile)
        prior = count
    require(not enabled or bool(complete), "ON arm did not observe a completed nested publication")
    timed_keys = ("preflight_usec", "payload_duplicate_usec", "domain_classification_usec",
                  "region_capture_usec", "retain_binding_precheck_usec", "retirement_and_invalidation_usec",
                  "companion_begin_usec", "exact_upload_final_check_usec", "texture_call_inclusive_usec",
                  "companion_finish_usec", "postcheck_and_retention_usec", "total_usec")
    return {"status": "passed", "enabled": enabled, "adapter": raw["adapter"],
            "frames": len(frames), "native_ticks": raw["final"]["tick"]-raw["initial"]["tick"],
            "upload_count": len(uploads), "completed_nested_profiles": len(complete),
            "outer_upload_usec": population([row["elapsed_usec"] for row in uploads]),
            "observer_acquisition_usec": population(observer_cost) if observer_cost else None,
            "nested_usec": {key: population([row[key] for row in complete]) for key in timed_keys} if complete else {},
            "publication_progress": counters,
            "recipe": raw["effective_recipe"], "water_options": raw["effective_water_options"],
            "scope": "Latest certificate publication at each outer upload return. Counter gaps are explicit; multiple publications are not reconstructed. CPU wall calls include waits. Callback spans overlap. No GPU, scanout or physical performance inference."}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=Path, required=True)
    parser.add_argument("--inputs", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    repo, inputs, output = args.repo.resolve(strict=True), args.inputs.resolve(strict=True), args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand007.publication-observer-control.v1", "source": SOURCE,
              "status": "running", "errors": [], "cases": [], "production_source_changed": False,
              "physical_gpu_acceptance": False, "original_qualification_replacement": False}
    receipt = output / "publication-diagnostic.json"
    def save():
        receipt.write_text(json.dumps(report, sort_keys=True, indent=2, allow_nan=False) + "\n", encoding="utf-8")
    save()
    began = time.monotonic()
    try:
        require(sys.platform == "win32", "Windows required")
        adapter = module("purge007_publication_retained", HERE / "run_main60_control.py")
        sys.path[:0] = [str(repo / "tools/ci"), str(repo / "tools/admission_003/completion_002/qualification")]
        import run_candidate_controls as original
        runner, windows = original.runner, original.windows
        require(runner.execution_policy.identity()["scale"] == 1.0, "Original watchdog scale differs")
        for imported in (original, runner, windows):
            require(Path(imported.__file__).resolve().is_relative_to(repo), "Wrong original helper source")
        common = adapter.load_module("purge007_diagnostic_common", repo / "tools/wb_ergonomics/common.py")
        custody = adapter.load_module("purge007_diagnostic_custody", repo / "tools/cumulative_runtime_preflight/custody.py")
        with windows.metadata_budget():
            before = adapter.retained_state(repo, SOURCE, original, common, custody)
            godot, engine = windows.prepare_godot(inputs / "godot-4.7.zip")
        observer = HERE / "diagnostic/gameplay_probe.gd"
        require(observer.is_file() and not observer.resolve().is_relative_to(repo),
                "Supplemental observer must be outside the exact production checkout")
        report.update(before=before, engine=engine, adapter_sha256=runner.sha256(Path(__file__)),
                      observer_sha256=runner.sha256(observer), observer_location=str(observer))
        base = {key: value for key, value in os.environ.items()
                if not key.startswith(("CYBERSAND_", "MEGAFLORA_", "ARCHITECTURE_"))}
        def environment(label):
            env = original.fresh_environment(output / "profiles", label, base)
            env.update(CYBERSAND_SOURCE_REVISION=SOURCE, CYBERSAND_CI_WATCHDOG_SCALE="1",
                       GODOT_SILENCE_ROOT_WARNING="1",
                       **runner.native_qualification_environment(adapter.NATIVE_SHA256, SOURCE))
            return env
        import_dir = output / "import"
        import_dir.mkdir()
        import_case = runner.Case("import", ("--editor", "--quit"),
                                 runner.execution_policy.watchdog_seconds("godot_import_seconds"), 3.0)
        process, failed = runner.run_case(str(godot), import_case, import_dir, "preflight",
                                         env=environment("import"))
        report["import"] = process
        save()
        require(not failed and process["returncode"] == 0, "Original import failed")
        for enabled in (False, True):
            label = "on" if enabled else "off"
            directory = output / label
            directory.mkdir()
            env = environment(label)
            env.update(CYBERSAND_PROFILE_PRESENTATION_BOUNDARIES="1" if enabled else "0",
                       CYBERSAND_PALETTE_RGBA_CACHE="0", CYBERSAND_WATER_NEIGHBOUR_REUSE_006A="0",
                       CYBERSAND_EXACT_MATERIAL_UPLOAD="0", CYBERSAND_EXPERIMENTAL_EMISSION_REUSE="0",
                       CYBERSAND_PALETTE_STATIC_REGION_CACHE="0", CYBERSAND_PALETTE_STATIC_REGION_TRACE="0",
                       CYBERSAND_007_OUTPUT=str(directory / "observation"), CYBERSAND_007_FIXTURE="water",
                       CYBERSAND_007_SECONDS="6", CYBERSAND_007_WORKERS="1", CYBERSAND_007_VIEW="source-default",
                       CYBERSAND_007_ARM="selected-007", CYBERSAND_007_PROFILE="publication-diagnostic-"+label)
            case = runner.Case("purge007_publication_diagnostic_"+label,
                               ("--rendering-driver", "opengl3_angle", "--resolution", "1920x1080",
                                "--script", str(observer)), 1200.0, 3.0, requires_display=True)
            process, failed = runner.run_case(str(godot), case, directory, "case", env=env)
            entry = {"enabled": enabled, "process": process, "failed": failed}
            report["cases"].append(entry)
            try:
                require(not failed and process.get("returncode") == 0 and process.get("natural_completion") is True,
                        "Diagnostic process failed or was truncated")
                raw_file = directory / "observation/gameplay.json"
                raw = json.loads(raw_file.read_text(encoding="utf-8"))
                entry["raw_sha256"] = runner.sha256(raw_file)
                entry["observed"] = validate(raw, enabled, observer, repo, runner)
            except Exception as error:
                entry["failed"] = True
                entry["reader_error"] = type(error).__name__ + ": " + str(error)
            save()
        with windows.metadata_budget():
            after = adapter.retained_state(repo, SOURCE, original, common, custody)
        report["source_runtime_unchanged"] = before == after
        require(report["source_runtime_unchanged"], "Production source/runtime custody changed")
        if all(not row["failed"] for row in report["cases"]):
            a, b = [row["observed"] for row in report["cases"]]
            require(a["recipe"] == b["recipe"] and a["water_options"] == b["water_options"],
                    "OFF/ON actual recipe or Water options differ")
        report["status"] = "failed" if any(row["failed"] for row in report["cases"]) else "passed"
    except Exception as error:
        report["status"] = "failed"
        report["errors"].append(type(error).__name__ + ": " + str(error))
    report["seconds"] = time.monotonic()-began
    save()
    summary = {"status": report["status"], "errors": report["errors"],
               "cases": [{key: row.get(key) for key in ("enabled", "failed", "reader_error", "observed")}
                         for row in report["cases"]]}
    print(json.dumps(summary, allow_nan=False))
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
