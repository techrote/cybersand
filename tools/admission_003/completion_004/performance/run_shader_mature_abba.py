#!/usr/bin/env python3
"""Four unchanged original Mature cases on one Windows host, P/C/C/P.

The existing retained-runtime adapter owns every import, process watchdog,
source/runtime check, natural-shutdown decision and original terminal reader.
This wrapper records comparisons; it never changes simulation or rendering.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import math
import os
from pathlib import Path, PureWindowsPath
import platform
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[4]
BASELINE = "4ef3b80abec9ffb29186467ba11258abb538ef3b"
BASELINE_TREE = "f22108570a1da921814793ddae503590a213b89d"
ORDER = ("baseline", "candidate", "candidate", "baseline")
ADAPTER = "tools/admission_003/completion_004/qualification/run_published_shader_controls.py"
SELF = "tools/admission_003/completion_004/performance/run_shader_mature_abba.py"
PROFILES = frozenset(("APPDATA", "LOCALAPPDATA", "TEMP", "TMP", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"))
WORK_COUNTERS = ("eligible_cores", "moves", "scheduled_jobs", "visited_cells")
MATURE_CASE = "test_megaflora_performance_app"


def require(value, message):
    if not value:
        raise ValueError(message)


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def write(path, value):
    Path(path).write_text(json.dumps(value, indent=2, allow_nan=False) + "\n", encoding="utf-8")


def read(path):
    return json.loads(Path(path).read_text(encoding="utf-8"),
                      parse_constant=lambda value: (_ for _ in ()).throw(ValueError("Nonfinite JSON: " + value)))


def git(root, *arguments):
    return subprocess.check_output(["git", "-C", str(root), *arguments], timeout=60)


def identity(root, expected, tree=None):
    source = git(root, "rev-parse", "HEAD").decode().strip()
    actual_tree = git(root, "rev-parse", "HEAD^{tree}").decode().strip()
    require(source == expected and (tree is None or actual_tree == tree), "Exact source/tree changed")
    return {"commit": source, "tree": actual_tree}


def rows(raw, marker):
    return [json.loads(line[len(marker):]) for line in raw.splitlines() if line.startswith(marker)]


def distribution(values):
    require(values and all(type(v) in (int, float) and math.isfinite(v) and v >= 0 for v in values),
            "Missing, negative or nonfinite timing sample")
    ordered = sorted(values)
    def percentile(fraction):
        position = (len(ordered) - 1) * fraction
        low = math.floor(position)
        high = math.ceil(position)
        return ordered[low] + (ordered[high] - ordered[low]) * (position - low)
    return {"count": len(values), "sum": sum(values), "p50": percentile(.5),
            "p95": percentile(.95), "p99": percentile(.99), "worst": ordered[-1]}


def phase_observations(terminal):
    samples = terminal.get("samples")
    require(isinstance(samples, list) and samples, "Original per-phase samples absent")
    grouped = {}
    for sample in samples:
        require(isinstance(sample, dict) and isinstance(sample.get("phase"), str), "Invalid original phase sample")
        grouped.setdefault(sample["phase"], []).append(sample)
    require(set(grouped) == {"growth", "mature-before-cut", "damage-response", "mature-after-cut"},
            "Original phase population changed")
    for phase in ("mature-before-cut", "mature-after-cut"):
        require(len(grouped[phase]) == 257, "Original fixed257-Step population incomplete")
        require(all(sample.get(key) == 0 for sample in grouped[phase] for key in WORK_COUNTERS),
                "Original rested phase performed native work")
    result = {}
    for phase, values in grouped.items():
        for sample in values:
            require(all(type(sample.get(key)) is int and sample[key] >= 0 for key in WORK_COUNTERS),
                    "Invalid original native work counter")
        result[phase] = {"samples": len(values),
                        "acknowledgement_ms": distribution([v["acknowledgement_ms"] for v in values]),
                        "native_ms": distribution([v["native_ms"] for v in values]),
                        "native_work_sums": {key: sum(v[key] for v in values) for key in WORK_COUNTERS},
                        "first_tick": values[0]["tick"], "last_tick": values[-1]["tick"],
                        "work_trace_sha256": hashlib.sha256(json.dumps(
                            [[v["tick"] - values[0]["tick"], *[v[k] for k in WORK_COUNTERS]] for v in values],
                            separators=(",", ":")).encode()).hexdigest()}
    windows = terminal.get("play_windows")
    require(isinstance(windows, list) and len(windows) == 1, "Original growth window missing or duplicated")
    growth = windows[0]
    require(growth.get("phase") == "growth" and growth.get("requested_ticks") == 32768
            and type(growth.get("completed_ticks")) is int and growth["completed_ticks"] >= 32768
            and growth.get("timeout_seconds") == 1800, "Original growth work or internal deadline changed")
    result["growth"]["play_window"] = growth
    result["clock_scope"] = "Step acknowledgement is not additive with native time; growth samples are latest publication per rendered frame, not all native ticks."
    return result


def summarize(directory, expected):
    receipt = directory / "published-shader-original-cases.json"
    report = read(receipt)
    require(report.get("source", {}).get("commit") == expected["commit"]
            and report["source"].get("tree") == expected["tree"]
            and report.get("source_drift") is False, "Original source/runtime custody incomplete or changed")
    require(report.get("group") == "mature" and report.get("material_domain_requested") == "default"
            and report.get("static_region_cache_requested") == "off", "Original presentation selection changed")
    cases = report.get("cases", [])
    require(len(cases) == 2 and [row.get("case", {}).get("name") for row in cases] == ["import", MATURE_CASE],
            "Original import/Mature population differs")
    row = cases[1]
    case, process = row["case"], row["process"]
    require(case.get("requires_display") is True and case.get("timeout_seconds") == 1200
            and case.get("flags") == ["--script", "res://tests/" + MATURE_CASE + ".gd"]
            and process.get("timeout_seconds") == 1200, "Original graphical Mature registration changed")
    require(type(process.get("seconds")) in (int, float) and math.isfinite(process["seconds"]) and process["seconds"] >= 0,
            "Actual process elapsed time missing")
    log = directory / ("01-" + MATURE_CASE) / process["log"]
    require(sha(log) == row.get("log_sha256"), "Raw original log does not match its receipt")
    raw = log.read_text(encoding="utf-8", errors="replace")
    ready = row.get("installed_world", {})
    ready_rows = rows(raw, "WORKBENCH_LAUNCH_READY ")
    require(ready_rows and ready_rows[-1] == ready and ready.get("source") == expected["commit"]
            and ready.get("rendering_driver") == "opengl3_angle" and ready.get("root_hdr_2d") is True
            and isinstance(ready.get("video_adapter"), str) and bool(ready["video_adapter"]),
            "Actual source/ANGLE/adapter/HDR readiness witness missing")
    require(set(row.get("profile_roots", {})) == PROFILES, "Original seven-variable fresh profile missing")
    terminal = rows(raw, "MEGAFLORA_PERFORMANCE_APP_RESULT ")
    passed = (report.get("status") == "passed" and row.get("failed") is False
              and process.get("status") == "passed" and process.get("returncode") == 0
              and process.get("natural_completion") is True)
    result = {"status": "passed" if passed else "failed", "seconds": process["seconds"],
              "margin_seconds": 1200 - process["seconds"], "process": process,
              "receipt_sha256": sha(receipt), "log_sha256": sha(log), "source": expected,
              "video_adapter": ready["video_adapter"], "rendering_driver": ready["rendering_driver"],
              "root_hdr_2d": ready["root_hdr_2d"], "engine": report["engine"], "runtime": report["runtime"],
              "profile_roots": row["profile_roots"], "errors": report.get("errors", []),
              "reader_error": row.get("reader_error"), "progress_observations": rows(raw, "MEGAFLORA_PERFORMANCE_PROGRESS ")}
    if passed:
        imported = cases[0]["process"]
        require(cases[0].get("failed") is False and imported.get("status") == "passed"
                and imported.get("natural_completion") is True and imported.get("returncode") == 0
                and imported.get("timeout_seconds") == 1200 and 0 <= imported["seconds"] <= 1200
                and process["seconds"] <= 1200, "Original natural process or import deadline failed")
        require(len(terminal) == 1 and terminal[0].get("ok") is True and terminal[0].get("failures") == []
                and terminal[0].get("native_backend") is True
                and terminal[0].get("performance", {}).get("natural_shutdown") is True
                and row.get("original_mature_terminal", {}).get("terminal_ok") is True,
                "Original natural terminal or independent reader missing")
        identity_row = terminal[0]["source_identity"]
        require(identity_row.get("source_sha") == expected["commit"]
                and identity_row.get("native_sha256") == identity_row.get("expected_native_sha256")
                == report["runtime"]["cybersand_runtime"]["sha256"], "Terminal source/native custody differs")
        perf = terminal[0]["performance"]
        for key in ("mature_census", "recovered_census"):
            require(isinstance(perf.get(key), dict) and bool(perf[key]), "Original census missing")
        result.update(checks=terminal[0]["checks"], source_identity=identity_row,
                      mature_census=perf["mature_census"], recovered_census=perf["recovered_census"],
                      response_steps=perf["response_steps"], phases=phase_observations(terminal[0]))
    return result


def compare(arms):
    require(len(arms) == 4 and [a["arm"] for a in arms] == list(ORDER), "Missing or reordered original occurrence")
    require(all(a.get("returncode") == 0 and a.get("result", {}).get("status") == "passed"
                and "readback_error" not in a for a in arms), "At least one original case or reader failed")
    results = [a["result"] for a in arms]
    profile_paths = []
    for row in results:
        require(set(row["profile_roots"]) == PROFILES, "Profile variable population differs")
        for path in row["profile_roots"].values():
            require(isinstance(path, str) and PureWindowsPath(path).is_absolute(), "Nonabsolute Windows profile")
            profile_paths.append(str(PureWindowsPath(path)).casefold())
    require(len(set(profile_paths)) == 28, "Original applications reused profile roots")
    for key in ("video_adapter", "rendering_driver", "root_hdr_2d", "engine", "runtime"):
        require(all(row[key] == results[0][key] for row in results), "Same-host/runtime identity differs: " + key)
    for key in ("performance_app_sha256", "performance_fixture_sha256"):
        require(all(row["source_identity"][key] == results[0]["source_identity"][key] for row in results),
                "Original workload source differs")
    before = (results[0]["seconds"] + results[3]["seconds"]) / 2
    after = (results[1]["seconds"] + results[2]["seconds"]) / 2
    observation = {"all_four_original_natural_completions": True,
                   "raw_seconds": [r["seconds"] for r in results], "raw_margins_seconds": [r["margin_seconds"] for r in results],
                   "mature_censuses_equal": all(r["mature_census"] == results[0]["mature_census"] for r in results),
                   "recovered_censuses_equal": all(r["recovered_census"] == results[0]["recovered_census"] for r in results),
                   "response_steps": [r["response_steps"] for r in results],
                   "growth_completed_ticks": [r["phases"]["growth"]["play_window"]["completed_ticks"] for r in results],
                   "response_observed_work_trace_equal": all(
                       r["phases"]["damage-response"]["work_trace_sha256"] == results[0]["phases"]["damage-response"]["work_trace_sha256"]
                       for r in results),
                   "baseline_mean_seconds": before, "candidate_mean_seconds": after,
                   "candidate_over_baseline": after / before,
                   "candidate_max_seconds": max(results[1]["seconds"], results[2]["seconds"]),
                   "candidate_repetitions_below_1000_engineering_target": all(results[i]["seconds"] < 1000 for i in (1, 2)),
                   "material_history_byte_equality_observed": False, "causal_gain_qualified": False,
                   "interpretation": "Whole original observations and fixed257-Step phase timings are retained. Unequal measured work precludes causal attribution; even equal counters do not prove unobserved history bytes. No normalization, deadline grace, new threshold or automatic promotion."}
    observation["observed_work_equal"] = (observation["mature_censuses_equal"] and observation["recovered_censuses_equal"]
        and len(set(observation["response_steps"])) == 1 and len(set(observation["growth_completed_ticks"])) == 1
        and observation["response_observed_work_trace_equal"])
    return observation


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--candidate-root", type=Path, required=True)
    p.add_argument("--candidate-source", required=True)
    p.add_argument("--candidate-tree", required=True)
    p.add_argument("--baseline-root", type=Path, required=True)
    p.add_argument("--observer-source", required=True)
    p.add_argument("--godot-archive", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    args = p.parse_args(argv)
    out = args.output.resolve(); out.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.completion004.original-mature-shader-abba.v1", "status": "running",
              "order": list(ORDER), "arms": [], "errors": [], "full_admission": False, "physical_acceptance": False,
              "scope": "Same host, exact P/candidate/candidate/P original Mature1200; retained source-built native publication",
              "host": {"node": platform.node(), "platform": platform.platform(), "processor": platform.processor()},
              "run_id": os.environ.get("GITHUB_RUN_ID"), "attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
              "driver_cache_coldness": "unverified; each original child uses seven fresh profile roots"}
    started = time.monotonic()
    try:
        require(sys.platform == "win32", "Actual Windows required")
        report["observer"] = identity(ROOT, args.observer_source)
        for relative in (SELF, ADAPTER):
            require((ROOT / relative).read_bytes() == git(ROOT, "show", "HEAD:" + relative), "Observer source changed")
        roots = {"baseline": args.baseline_root.resolve(strict=True), "candidate": args.candidate_root.resolve(strict=True)}
        require(roots["baseline"] != roots["candidate"], "Applications must have independent checkout/import roots")
        sources = {"baseline": identity(roots["baseline"], BASELINE, BASELINE_TREE),
                   "candidate": identity(roots["candidate"], args.candidate_source, args.candidate_tree)}
        report.update(sources=sources, adapter_sha256=sha(ROOT / ADAPTER), observer_sha256=sha(__file__))
        archive = args.godot_archive.resolve(strict=True)
        report["engine_archive_sha256"] = sha(archive)
        write(out / "receipt.json", report)
        for ordinal, arm in enumerate(ORDER):
            directory = out / (str(ordinal) + "-" + arm)
            command = [sys.executable, "-B", str(ROOT / ADAPTER), "--root", str(roots[arm]),
                       "--expected-source", sources[arm]["commit"], "--group", "mature", "--material-domain", "default",
                       "--godot-archive", str(archive), "--output", str(directory)]
            entry = {"ordinal": ordinal, "arm": arm, "source": sources[arm], "command": command}
            report["arms"].append(entry)
            write(out / "receipt.json", report)
            print(json.dumps({"phase": "original-starting", "ordinal": ordinal, "arm": arm, "source": sources[arm]}), flush=True)
            # Original run_case owns each unchanged process deadline and cleanup.
            # The workflow budgets the sum; this wrapper never kills native owners.
            with (out / (str(ordinal) + "-" + arm + "-supervisor.log")).open("w", encoding="utf-8") as log:
                completed = subprocess.run(command, cwd=roots[arm], stdout=log, stderr=subprocess.STDOUT, check=False)
            entry["returncode"] = completed.returncode
            try:
                entry["result"] = summarize(directory, sources[arm])
            except Exception as error:
                entry["readback_error"] = type(error).__name__ + ": " + str(error)
            write(out / "receipt.json", report)
            print(json.dumps({"phase": "original-returned", "ordinal": ordinal, "arm": arm,
                "returncode": completed.returncode, "seconds": entry.get("result", {}).get("seconds"),
                "readback_error": entry.get("readback_error")}), flush=True)
        report["comparison"] = compare(report["arms"])
        require(identity(ROOT, args.observer_source) == report["observer"], "Observer identity drift")
        for arm in ("baseline", "candidate"):
            require(identity(roots[arm], sources[arm]["commit"], sources[arm]["tree"]) == sources[arm], "Application identity drift")
        report["status"] = "passed"
    except Exception as error:
        report["status"] = "failed"; report["errors"].append(type(error).__name__ + ": " + str(error))
    report["seconds"] = time.monotonic() - started
    write(out / "receipt.json", report)
    print(json.dumps({key: report[key] for key in ("status", "seconds", "errors")}))
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
