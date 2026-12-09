#!/usr/bin/env python3
"""Same-host P/candidate/candidate/P original Main cases, with literal readers.

Each arm keeps the original import1200 and graphical Main600 process limits and
the unchanged fixture-local Main60 predicates. Fresh user profiles are not a
claim of cold driver caches. Compiler API diagnostics are a separate population.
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
sys.path.insert(0, str(ROOT / "tools/admission_003/completion_004/performance"))
import run_shader_mature_abba as custody

SELF = "tools/admission_003/completion_004/startup/run_original_main_abba.py"
UTILITY = "tools/admission_003/completion_004/performance/run_shader_mature_abba.py"
ADAPTER = custody.ADAPTER
CASE = "test_cumulative_mechanical_workbench"
FIXTURE = "godot/tests/" + CASE + ".gd"


def summarize(directory, expected, domain):
    receipt = directory / "published-shader-original-cases.json"
    report = custody.read(receipt)
    custody.require(report.get("source", {}).get("commit") == expected["commit"]
        and report["source"].get("tree") == expected["tree"]
        and report.get("source_drift") is False, "Original exact-source custody differs")
    custody.require(report.get("group") == "main" and report.get("material_domain_requested") == domain
        and report.get("static_region_cache_requested") == "off", "Requested original route differs")
    cases = report.get("cases", [])
    custody.require(len(cases) == 2 and [row.get("case", {}).get("name") for row in cases] == ["import", CASE],
                    "Original import/Main population differs")
    row = cases[1]; process = row["process"]
    custody.require(row["case"].get("requires_display") is True
        and row["case"].get("timeout_seconds") == 600
        and process.get("timeout_seconds") == 600, "Original Main process deadline changed")
    log = directory / ("01-" + CASE) / process["log"]
    custody.require(custody.sha(log) == row.get("log_sha256"), "Raw original log changed")
    raw = log.read_text(encoding="utf-8", errors="replace")
    terminals = custody.rows(raw, "CUMULATIVE_MECHANICAL_WORKBENCH ")
    ready = custody.rows(raw, "WORKBENCH_LAUNCH_READY ")
    passed = report.get("status") == "passed" and row.get("failed") is False
    for entry, limit in ((cases[0], 1200), (row, 600)):
        p = entry["process"]
        passed = passed and entry.get("failed") is False and p.get("status") == "passed" \
            and p.get("returncode") == 0 and p.get("natural_completion") is True \
            and p.get("timeout_seconds") == limit and type(p.get("seconds")) in (int, float) \
            and math.isfinite(p["seconds"]) and 0 <= p["seconds"] <= limit
    result = {"status": "passed" if passed else "failed", "process": process,
        "seconds": process.get("seconds"), "source": expected, "route": domain,
        "receipt_sha256": custody.sha(receipt), "log_sha256": custody.sha(log),
        "engine": report.get("engine"), "runtime": report.get("runtime"),
        "profiles": [entry.get("profile_roots", {}) for entry in cases],
        "ready": ready, "terminals": terminals, "errors": report.get("errors", []),
        "reader_error": row.get("reader_error"), "captures": []}
    if passed:
        custody.require(len(terminals) == 1 and terminals[0].get("ok") is True
            and terminals[0].get("checks") == 125 and terminals[0].get("failures") == [],
            "Original complete125-check terminal missing")
        custody.require(ready and ready == row.get("installed_world_raw_rows")
            and ready[-1] == row.get("installed_world"), "Original readiness reader/raw records differ")
        for observed in ready:
            custody.require(observed.get("source") == expected["commit"]
                and observed.get("rendering_driver") == "opengl3_angle"
                and observed.get("root_hdr_2d") is True
                and bool(observed.get("video_adapter")), "Actual source/ANGLE/HDR/adapter witness missing")
            shader = observed.get("palette_shader", {})
            custody.require(shader.get("program_specialization") == ("none" if domain == "off" else "material_domain"),
                            "Complete/default program selection changed")
        captures = terminals[0].get("captures", [])
        custody.require(len(captures) == 2 and all(c.get("saved") is True
            and c.get("width") == 1920 and c.get("height") == 1080 for c in captures),
            "Original authored/fragments captures incomplete")
        for captured in captures:
            path = directory / ("01-" + CASE) / "captures" / PureWindowsPath(captured["path"]).name
            data = path.read_bytes()
            custody.require(data[:8] == b"\x89PNG\r\n\x1a\n"
                and int.from_bytes(data[16:20], "big") == 1920
                and int.from_bytes(data[20:24], "big") == 1080, "Actual capture absent or wrong dimensions")
            result["captures"].append({"name": path.name, "bytes": len(data), "sha256": hashlib.sha256(data).hexdigest()})
    return result


def compare(arms):
    custody.require(len(arms) == 4 and [a["arm"] for a in arms] == list(custody.ORDER),
                    "Balanced original occurrence missing or reordered")
    custody.require(all(a.get("returncode") == 0 and a.get("result", {}).get("status") == "passed"
        and "readback_error" not in a for a in arms), "An original case or independent readback failed")
    results = [a["result"] for a in arms]
    profiles = []
    for row in results:
        for roots in row["profiles"]:
            custody.require(set(roots) == custody.PROFILES, "Seven-variable fresh profile population differs")
            for value in roots.values():
                custody.require(isinstance(value, str) and PureWindowsPath(value).is_absolute(), "Nonabsolute Windows profile")
                profiles.append(str(PureWindowsPath(value)).casefold())
    custody.require(len(profiles) == len(set(profiles)) == 56, "An original import/application profile was reused")
    for key in ("route", "engine", "runtime"):
        custody.require(all(row[key] == results[0][key] for row in results), "Same-host dependency or route changed: " + key)
    adapter = results[0]["ready"][0]["video_adapter"]
    custody.require(all(r["video_adapter"] == adapter for row in results for r in row["ready"]), "Observed adapter changed")
    before = (results[0]["seconds"] + results[3]["seconds"]) / 2
    after = (results[1]["seconds"] + results[2]["seconds"]) / 2
    return {"all_four_original_natural_completions": True, "raw_process_seconds": [r["seconds"] for r in results],
        "baseline_mean_seconds": before, "candidate_mean_seconds": after,
        "candidate_over_baseline": after / before, "causal_gain_qualified": False,
        "fixture_local_elapsed_seconds": None,
        "clock_scope": "Original Main60 predicates passed; their internal elapsed value is not emitted. Process/readiness clocks are distinct.",
        "driver_gpu_cache_coldness": "unverified; eight genuine fresh user profiles, no hidden prewarming"}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--candidate-root", type=Path, required=True)
    parser.add_argument("--candidate-source", required=True)
    parser.add_argument("--candidate-tree", required=True)
    parser.add_argument("--baseline-root", type=Path, required=True)
    parser.add_argument("--observer-source", required=True)
    parser.add_argument("--material-domain", choices=("default", "off"), required=True)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    output = args.output.resolve(); output.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.completion004.original-main-abba.v1", "status": "running", "arms": [], "errors": [],
        "order": list(custody.ORDER), "route": args.material_domain, "full_admission": False, "physical_acceptance": False,
        "host": {"node": platform.node(), "platform": platform.platform(), "processor": platform.processor()},
        "run_id": os.environ.get("GITHUB_RUN_ID"), "attempt": os.environ.get("GITHUB_RUN_ATTEMPT")}
    started = time.monotonic()
    try:
        custody.require(sys.platform == "win32", "Actual Windows required")
        report["observer"] = custody.identity(ROOT, args.observer_source)
        sealed = {}
        for relative in (SELF, UTILITY, ADAPTER):
            custody.require((ROOT / relative).read_bytes() == custody.git(ROOT, "show", "HEAD:" + relative), "Observer byte drift")
            sealed[relative] = custody.sha(ROOT / relative)
        roots = {"baseline": args.baseline_root.resolve(strict=True), "candidate": args.candidate_root.resolve(strict=True)}
        custody.require(roots["baseline"] != roots["candidate"], "Separate application/import roots required")
        sources = {"baseline": custody.identity(roots["baseline"], custody.BASELINE, custody.BASELINE_TREE),
                   "candidate": custody.identity(roots["candidate"], args.candidate_source, args.candidate_tree)}
        fixture = custody.git(roots["baseline"], "show", custody.BASELINE + ":" + FIXTURE)
        for root in roots.values():
            custody.require((root / FIXTURE).read_bytes() == fixture, "Original fixture bytes changed")
        report.update(sources=sources, observer_inputs=sealed, fixture_sha256=hashlib.sha256(fixture).hexdigest())
        archive = args.godot_archive.resolve(strict=True)
        report["engine_archive_sha256"] = custody.sha(archive)
        custody.write(output / "receipt.json", report)
        for ordinal, arm in enumerate(custody.ORDER):
            directory = output / (str(ordinal) + "-" + arm)
            command = [sys.executable, "-B", str(ROOT / ADAPTER), "--root", str(roots[arm]),
                "--expected-source", sources[arm]["commit"], "--group", "main", "--material-domain", args.material_domain,
                "--godot-archive", str(archive), "--output", str(directory)]
            entry = {"ordinal": ordinal, "arm": arm, "source": sources[arm], "command": command}
            report["arms"].append(entry); custody.write(output / "receipt.json", report)
            print(json.dumps({"phase": "original-starting", "ordinal": ordinal, "arm": arm}), flush=True)
            with (output / (str(ordinal) + "-" + arm + "-supervisor.log")).open("w", encoding="utf-8") as log:
                completed = subprocess.run(command, cwd=roots[arm], stdout=log, stderr=subprocess.STDOUT, check=False)
            entry["returncode"] = completed.returncode
            try:
                entry["result"] = summarize(directory, sources[arm], args.material_domain)
            except Exception as error:
                entry["readback_error"] = type(error).__name__ + ": " + str(error)
            custody.write(output / "receipt.json", report)
            print(json.dumps({"phase": "original-returned", "ordinal": ordinal, "arm": arm,
                "returncode": completed.returncode, "readback_error": entry.get("readback_error")}), flush=True)
        report["comparison"] = compare(report["arms"])
        custody.require(custody.identity(ROOT, args.observer_source) == report["observer"], "Observer identity drift")
        custody.require(all(custody.sha(ROOT / p) == h for p, h in sealed.items()), "Observer input drift")
        for arm in roots:
            custody.require(custody.identity(roots[arm], sources[arm]["commit"], sources[arm]["tree"]) == sources[arm], "Application identity drift")
            custody.require((roots[arm] / FIXTURE).read_bytes() == fixture, "Original fixture changed during execution")
        report["status"] = "passed"
    except Exception as error:
        report["status"] = "failed"; report["errors"].append(type(error).__name__ + ": " + str(error))
    report["seconds"] = time.monotonic() - started
    custody.write(output / "receipt.json", report)
    print(json.dumps({key: report[key] for key in ("status", "seconds", "errors")}))
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
