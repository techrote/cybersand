#!/usr/bin/env python3
"""Alternate exact-runtime M5 predecessor/successor workloads on one host.

Identical supplemental apparatus does not promote the original 405-case corpus.
Correctness receipts and advisory timing remain separate.
"""
from __future__ import annotations
import argparse
import ast
import copy
import ctypes
import hashlib
import json
import math
import os
from pathlib import Path
import subprocess
import sys
import build_and_run as campaign

MARKER = "M5_RENAISSANCE_BENCHMARK"
MEMORY_MARKER = "M5_BENCHMARK_PROCESS_MEMORY"
APPARATUS = "godot/tests/test_object_shard_m5_renaissance_benchmark.gd"
CUSTODY_DECLARATION = "tools/objectshard_m5/synthesis_qualification/build_and_run.py"
BASELINE = "caee385d5dc09e1f193d3db97b12d32a08be118b"
BASELINE_BINARIES = {"linux": "cab40a49daf14a40d0ee0b16835873014d51c030084562d4f2cd492738679536",
                     "windows": "b11605ddb8b203437886bb4992b6c08e6775971e9899b6ca09fa9a04363c187f"}
BASELINE_CONTRACTS = {
    "reference924-v1": {"source": BASELINE, "tree": "a710810202326a855600dac39127351d6a0c9d41",
                        "native_sha256": BASELINE_BINARIES, "reference_pr": 924},
    "recovery003-r5-v1": {"source": "26dc800174644d561a82a6406b2afe6d83bfba8b",
                          "tree": "4557a8b6ec0f9ceaec9282e8a16a40a9e452f9e2",
                          "native_sha256": {
                              "linux": "0f115b812e10ceaf9c365559d7d93cbc4e4dbdde2abd558c5e68c17787419f7e",
                              "windows": "e0e2b35df0591dcaef7dd4fc50d137e55bdf03b6d5804ab787d71012ca74adfd"},
                          "reference_pr": 941},
}
PROFILES = ("empty", "intact16", "single_cut", "same_parent", "multiple_parents", "mixed_compact_native", "dense4096")
ADMISSIONS = dict(zip(PROFILES, (0, 0, 1, 3, 6, 6, 16)))
NATIVE = dict(zip(PROFILES, (0, 0, 9, 192, 54, 18, 4096)))
require = campaign.require


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def git(root, *args):
    return subprocess.check_output(["git", "-C", str(root), *args], text=True, timeout=120).strip()


def verify_baseline_contract(name, source, tree, platform=None, native_sha256=None):
    """Named immutable predecessors only; no caller-supplied hash bypass."""
    require(name in BASELINE_CONTRACTS, "Unregistered benchmark baseline contract")
    contract = BASELINE_CONTRACTS[name]
    require(source == contract["source"] and tree == contract["tree"],
            "Benchmark baseline source/tree differs from " + name)
    if platform is not None:
        require(platform in contract["native_sha256"] and
                native_sha256 == contract["native_sha256"][platform],
                "Benchmark baseline runtime differs from executed " + name)
    return contract


def number(value, name, minimum=0):
    require(type(value) in (int, float) and math.isfinite(value) and value >= minimum, "Invalid " + name)
    return value


def distribution(values):
    data = sorted(number(v, "timing") for v in values)
    if not data:
        return {"count": 0, "p50": None, "p95": None, "p99": None, "max": None}
    return {"count": len(data), **{name: data[max(0, math.ceil(len(data) * q) - 1)]
            for name, q in (("p50", .5), ("p95", .95), ("p99", .99))}, "max": data[-1]}


def reduce_report(report, profile, workers):
    require(report.get("schema") == "cybersand.m5.renaissance-matched-benchmark.v1" and report.get("revision") == 1,
            "Wrong benchmark contract")
    require(report.get("ok") is True and report.get("failures") == [] and report.get("checks", 0) > 500,
            "Benchmark did not complete its correctness assertions")
    require(report.get("profile") == profile and report.get("workers_requested") == workers and
            report.get("mechanical_segments") == 4, "Benchmark configuration changed")
    require(report.get("canonical_405_matched_cases") == "NOT_RUN" and report.get("physical_owner_acceptance") is False,
            "Supplemental benchmark relabelled as representation/owner acceptance")
    count = 400 if profile == "dense4096" else 192
    rows = report.get("samples", [])
    require(report.get("intervals_required") == len(rows) == count, "Incomplete fixed interval population")
    require(report.get("initial_motion_active") == report.get("peak_motion_active") == NATIVE[profile],
            "Benchmark omitted registered native population")
    previous_tick, previous_active = None, NATIVE[profile]
    for index, row in enumerate(rows):
        require(row.get("interval") == index and type(row.get("tick")) is int and
                (previous_tick is None or row["tick"] == previous_tick + 1), "Missing/duplicated native interval")
        require(row.get("motion_active_before") == previous_active and
                type(row.get("motion_active")) is int and 0 <= row["motion_active"] <= previous_active and
                row["motion_active"] + row.get("deposited", -1) == NATIVE[profile], "Broken native custody progression")
        for key in ("owner_interval_usec", "status_observation_usec", "native_tick_usec", "motion_ns", "publication_ns",
                    "last_mechanical_segment_usec", "engine_static_memory_bytes"):
            number(row.get(key), key)
        previous_tick, previous_active = row["tick"], row["motion_active"]
    require(report.get("final_motion_active") == previous_active and
            report.get("final_deposited") + previous_active == NATIVE[profile], "Final native custody mismatch")
    expected_full = 0 if profile == "empty" else 1 if profile == "single_cut" else 16
    require(report.get("full_body_count") == expected_full, "Ordinary mechanical population changed")
    admissions = report.get("admissions", [])
    require(len(admissions) == ADMISSIONS[profile] and all(a.get("accepted") is True for a in admissions),
            "Missing/refused registered admissions")
    stages = {}
    for admission in admissions:
        number(admission.get("whole_admission_usec"), "whole admission")
        require(admission.get("representation") in ("native", "compact") and admission.get("stages"),
                "Missing actual admission stage measurements")
        expected = (["prepare_micro", "micro_reserved", "frozen", "geometry", "micro_install"]
                    if admission["representation"] == "compact" else
                    ["prepare", "frozen", "geometry", "reserve_placement", "commit_placement", "terrain"])
        require([s.get("operation") for s in admission["stages"]] == expected,
                "Registered authoritative admission stages changed")
        for stage in admission["stages"]:
            require(stage.get("accepted") is True, "Failed admission stage hidden by final receipt")
            duration = number(stage.get("duration_usec"), "bridge call")
            stages.setdefault(stage["operation"], []).append(duration)
        require(sum(s["duration_usec"] for s in admission["stages"]) <= admission["whole_admission_usec"],
                "Nested admission timing exceeds enclosing API interval")
    traces = report.get("traces", [])
    require(len(traces) == 1 + count // 16 and traces[0]["tick"] == rows[0]["tick"] - 1 and
            traces[-1]["tick"] == rows[-1]["tick"], "Incomplete semantic observations")
    expected_ticks = [rows[0]["tick"] - 1] + [r["tick"] for r in rows if r["interval"] % 16 == 15]
    require([t["tick"] for t in traces] == expected_ticks, "Sample schedule changed")
    counts = traces[0]["material_counts"]
    require(len(counts) == 256 and all(type(v) is int and v >= 0 for v in counts) and
            all(t["material_counts"] == counts for t in traces), "Material custody changed")
    for trace in traces:
        require(isinstance(trace.get("sample_sha256"), str) and len(trace["sample_sha256"]) == 64,
                "Missing semantic observation digest")
    return {"profile": profile, "workers_configured": workers, "intervals": count,
            "owner_usec": distribution(r["owner_interval_usec"] for r in rows),
            "loaded_owner_usec": distribution(r["owner_interval_usec"] for r in rows if r["motion_active_before"] > 0),
            "status_usec": distribution(r["status_observation_usec"] for r in rows),
            "native_tick_usec": distribution(r["native_tick_usec"] for r in rows),
            "native_motion_usec": distribution(r["motion_ns"] / 1000 for r in rows),
            "native_publication_usec": distribution(r["publication_ns"] / 1000 for r in rows),
            "last_mechanical_segment_usec": distribution(r["last_mechanical_segment_usec"] for r in rows),
            "admission_usec": distribution(a["whole_admission_usec"] for a in admissions),
            "preparation_usec": number(report.get("preparation_usec"), "complete fixture preparation"),
            "bridge_call_usec_by_operation": {k: distribution(v) for k, v in sorted(stages.items())},
            "longest_measured_bridge_call_usec": max((x for v in stages.values() for x in v), default=0),
            "owner_work_outside_measured_bridge_calls_usec": distribution(
                a["whole_admission_usec"] - sum(s["duration_usec"] for s in a["stages"]) for a in admissions),
            "cut_api_usec": distribution(report["cut_api_usec"]),
            "shutdown_usec": number(report.get("shutdown_usec"), "shutdown"),
            "wave_workers_observed": sorted({r["wave_workers_observed"] for r in rows}),
            "engine_static_memory_max_bytes": max(r["engine_static_memory_bytes"] for r in rows),
            "final_motion_active": previous_active, "final_deposited": report["final_deposited"],
            "traces": traces, "checks": report["checks"]}


def memory_child(command):
    """Owned child inherits the wrapper process group and log stream."""
    child = subprocess.Popen(command)
    code = child.wait()
    memory = {"pid": child.pid, "child_returncode": code, "scope": "Godot lifetime including setup and diagnostics"}
    if os.name != "nt":
        import resource
        usage = resource.getrusage(resource.RUSAGE_CHILDREN)
        memory.update(measured=True, method="getrusage(RUSAGE_CHILDREN), one child",
                      peak_rss_bytes=int(usage.ru_maxrss) * (1 if sys.platform == "darwin" else 1024),
                      cpu_user_seconds=usage.ru_utime, cpu_system_seconds=usage.ru_stime)
    else:
        from ctypes import wintypes
        class Counters(ctypes.Structure):
            _fields_ = [("cb", wintypes.DWORD), ("PageFaultCount", wintypes.DWORD)] + [
                (name, ctypes.c_size_t) for name in ("PeakWorkingSetSize", "WorkingSetSize", "QuotaPeakPagedPoolUsage",
                    "QuotaPagedPoolUsage", "QuotaPeakNonPagedPoolUsage", "QuotaNonPagedPoolUsage", "PagefileUsage", "PeakPagefileUsage")]
        counters = Counters(); counters.cb = ctypes.sizeof(counters)
        function = ctypes.WinDLL("psapi", use_last_error=True).GetProcessMemoryInfo
        function.argtypes = (wintypes.HANDLE, ctypes.POINTER(Counters), wintypes.DWORD)
        function.restype = wintypes.BOOL
        measured = bool(function(int(child._handle), ctypes.byref(counters), counters.cb))
        memory.update(measured=measured, method="GetProcessMemoryInfo.PeakWorkingSetSize",
                      peak_rss_bytes=int(counters.PeakWorkingSetSize) if measured else None)
    print(MEMORY_MARKER + " " + json.dumps(memory, sort_keys=True), flush=True)
    return code


def adverse_controls(report):
    def short_rows(r): r["samples"].pop()
    def duplicate_tick(r): r["samples"][1]["tick"] = r["samples"][0]["tick"]
    def broken_custody(r): r["samples"][0]["deposited"] += 1
    def material_loss(r): r["traces"][-1]["material_counts"][43] += 1
    def missing_trace(r): r["traces"].pop()
    def not_finite(r): r["samples"][0]["owner_interval_usec"] = float("nan")
    def wrong_workers(r): r["workers_requested"] = 99
    def extra_body(r): r["full_body_count"] += 1
    def false_history(r): r["canonical_405_matched_cases"] = "PASS"
    controls = (short_rows, duplicate_tick, broken_custody, material_loss, missing_trace, not_finite,
                wrong_workers, extra_body, false_history)
    if report["admissions"]:
        def missing_stage(r): r["admissions"][0]["stages"].pop()
        def false_stage_success(r): r["admissions"][0]["stages"][0]["accepted"] = False
        def impossible_nested_time(r): r["admissions"][0]["stages"][0]["duration_usec"] = r["admissions"][0]["whole_admission_usec"] + 1
        controls += (missing_stage, false_stage_success, impossible_nested_time)
    rejected = []
    for control in controls:
        bad = copy.deepcopy(report); control(bad)
        try: reduce_report(bad, report["profile"], report["workers_requested"])
        except (ValueError, KeyError, TypeError, IndexError): rejected.append(control.__name__)
        else: raise ValueError("Adverse benchmark evidence was accepted: " + control.__name__)
    return rejected


def declared_source_scopes(root):
    # A frozen predecessor supplement describes its own builder's inventory.
    # Read the literal from its immutable Git tree; never import old code or
    # derive a permissive inventory from the downloaded manifest's keys.
    declaration = git(root, "show", "HEAD:" + CUSTODY_DECLARATION)
    values = [node.value for node in ast.parse(declaration).body
              if isinstance(node, ast.Assign) and
              any(isinstance(target, ast.Name) and target.id == "SCOPES" for target in node.targets)]
    require(len(values) == 1, "Missing or ambiguous committed source inventory declaration")
    scopes = ast.literal_eval(values[0])
    require(isinstance(scopes, list) and scopes and all(isinstance(p, str) and p for p in scopes) and
            len(scopes) == len(set(scopes)), "Invalid committed source inventory declaration")
    return scopes


def source_state(root, apparatus_overlay=False):
    scopes = declared_source_scopes(root)
    # Keep the successor's expanded dirty/untracked coverage, including
    # native/bench, even when the frozen predecessor did not inventory it.
    guard_scopes = list(dict.fromkeys([*campaign.SCOPES, *scopes]))
    paths = git(root, "ls-files", "--", *scopes).splitlines()
    require(paths, "Empty source inventory")
    git(root, "diff", "--exit-code", "HEAD", "--", *guard_scopes)
    untracked = git(root, "ls-files", "--others", "--exclude-standard", "--", *guard_scopes).splitlines()
    untracked = [p for p in untracked if not p.endswith((".uid", ".import", ".pyc")) and "/__pycache__/" not in p]
    require(not untracked or apparatus_overlay and untracked == [APPARATUS], "Unexpected uncommitted benchmark inputs")
    return {"source": git(root, "rev-parse", "HEAD"), "tree": git(root, "rev-parse", "HEAD^{tree}"),
            "inputs": {p: hashlib.sha256((root / p).read_bytes().replace(b"\r\n", b"\n")).hexdigest() for p in paths},
            "apparatus_sha256": sha(root / APPARATUS), "apparatus_is_supplemental_overlay": apparatus_overlay,
            "inventory_declaration": {"path": CUSTODY_DECLARATION,
                                      "git_blob": git(root, "rev-parse", "HEAD:" + CUSTODY_DECLARATION),
                                      "scopes": scopes},
            "dirty_and_untracked_guard_scopes": guard_scopes}


def runtime(root, manifest, platform, godot, source_identity):
    native = campaign.native_runtime.verify(root, manifest, platform)
    supplement_path = manifest.parent / "m5-source-inputs.json"
    supplement = json.loads(supplement_path.read_text(encoding="utf-8"))
    require(supplement.get("commit") == native["manifest"]["source_commit"] == source_identity["source"] and
            supplement.get("tree") == native["manifest"]["source_tree"] == source_identity["tree"] and
            supplement.get("inputs") == source_identity["inputs"],
            "Complete compiled M5 input inventory differs from this comparative checkout")
    provenance = root / ("godot/addons/godot-rapier2d/runtime-provenance." + platform + ".json")
    rapier = json.loads(provenance.read_text())
    library = root / rapier["artifact"]
    require(library.is_file() and sha(library) == rapier["sha256"] and library.stat().st_size == rapier["size"],
            "Selected mechanical runtime bytes differ")
    require(sha(godot) == rapier["godot_sha256"], "Engine differs from selected backend identity")
    import shutil
    destination = root / "godot" / native["runtime_path"]
    shutil.copy2(native["library"], destination)
    require(sha(destination) == native["runtime_sha256"], "Native runtime overlay differs")
    return {"native": native, "rapier_sha256": rapier["sha256"], "engine_sha256": sha(godot),
            "complete_m5_source_inventory_sha256": sha(supplement_path), "complete_m5_source_inputs_match": True}


def compare(pairs):
    result = []
    for key, members in sorted(pairs.items()):
        if set(members) != {"baseline", "candidate"}:
            result.append({"profile": key[0], "workers": key[1], "repeat": key[2], "complete": False})
            continue
        left, right = members["baseline"], members["candidate"]
        ratios = {}
        for scope in ("owner_usec", "loaded_owner_usec", "admission_usec", "status_usec", "native_tick_usec"):
            ratios[scope] = {metric: right[scope][metric] / left[scope][metric]
                            if left[scope][metric] not in (None, 0) else None for metric in ("p50", "p95", "p99", "max")}
        result.append({"profile": key[0], "workers": key[1], "repeat": key[2], "complete": True,
                       "candidate_over_baseline": ratios, "sampled_semantics_exact": left["traces"] == right["traces"],
                       "baseline": left, "candidate": right})
    return result


def parse_args():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("baseline-root", "baseline-native-manifest", "candidate-native-manifest", "godot-archive", "output"):
        parser.add_argument("--" + name, type=Path, required=True)
    parser.add_argument("--candidate-root", type=Path, default=campaign.ROOT)
    parser.add_argument("--platform", choices=("linux", "windows"), required=True)
    parser.add_argument("--baseline-contract", choices=tuple(BASELINE_CONTRACTS), default="reference924-v1")
    parser.add_argument("--workers", default="1,2,4,6")
    parser.add_argument("--profiles", default=",".join(PROFILES))
    parser.add_argument("--repeats", type=int, default=3)
    args = parser.parse_args()
    args.workers = [int(x) for x in args.workers.split(",")]
    args.profiles = args.profiles.split(",")
    require(args.workers and len(set(args.workers)) == len(args.workers) and all(w in (1, 2, 4, 6) for w in args.workers), "Unregistered workers")
    require(args.profiles and len(set(args.profiles)) == len(args.profiles) and all(p in PROFILES for p in args.profiles), "Unregistered profiles")
    require(1 <= args.repeats <= 5, "Repeats must be bounded")
    return args


def run_process(root, godot, out, name, profile, worker):
    command = [sys.executable, str(Path(__file__).resolve()), "--memory-child", str(godot), "--headless",
        "--audio-driver", "Dummy", "--path", str(root / "godot"), "--script", "res://" + APPARATUS.removeprefix("godot/"),
        "--", "--rapier-production-owned", "--m5-benchmark-profile=" + profile, "--m5-benchmark-workers=" + str(worker)]
    row = campaign.qualify.execute(name, command, out, 600, MARKER, cwd=root)
    reduced, error = None, None
    try:
        require(row["status"] == "pass", "Actual benchmark process failed")
        log = (out / (name + ".log")).read_text(encoding="utf-8", errors="replace")
        report = campaign.terminal(log, MARKER)
        reduced = reduce_report(report, profile, worker)
        reduced["adverse_controls"] = adverse_controls(report)
        memory = [json.loads(line[len(MEMORY_MARKER)+1:]) for line in log.splitlines() if line.startswith(MEMORY_MARKER + " ")]
        require(len(memory) == 1 and memory[0].get("child_returncode") == 0, "Missing process memory/exit receipt")
        reduced["process_memory"] = memory[0]
        campaign.write(out / (name + ".reduced.json"), reduced)
    except (ValueError, KeyError, TypeError, IndexError) as failure:
        reduced, error = None, {"process": name, "error": str(failure)}
    return row, reduced, error


def main():
    if len(sys.argv) > 1 and sys.argv[1] == "--memory-child":
        return memory_child(sys.argv[2:])
    args = parse_args()
    out = args.output.resolve(); out.mkdir(parents=True, exist_ok=False)
    roots = {"baseline": args.baseline_root.resolve(), "candidate": args.candidate_root.resolve()}
    require(roots["baseline"] != roots["candidate"], "Expected isolated baseline and candidate checkouts")
    baseline_contract = verify_baseline_contract(args.baseline_contract,
        git(roots["baseline"], "rev-parse", "HEAD"), git(roots["baseline"], "rev-parse", "HEAD^{tree}"))
    apparatus = (roots["candidate"] / APPARATUS).read_bytes()
    target = roots["baseline"] / APPARATUS
    require(not target.exists() or target.read_bytes() == apparatus, "Predecessor apparatus differs")
    target.write_bytes(apparatus)
    identities = {label: source_state(root, label == "baseline") for label, root in roots.items()}
    require(identities["baseline"]["apparatus_sha256"] == identities["candidate"]["apparatus_sha256"], "Apparatus not matched")
    godot, engine = campaign.qualify.prepare_engine(args.godot_archive.resolve())
    runtimes = {label: runtime(roots[label], manifest.resolve(), args.platform, godot, identities[label]) for label, manifest in (
        ("baseline", args.baseline_native_manifest), ("candidate", args.candidate_native_manifest))}
    require(runtimes["baseline"]["rapier_sha256"] == runtimes["candidate"]["rapier_sha256"], "Mechanical backend changed")
    verify_baseline_contract(args.baseline_contract,
        runtimes["baseline"]["native"]["manifest"]["source_commit"],
        runtimes["baseline"]["native"]["manifest"]["source_tree"], args.platform,
        runtimes["baseline"]["native"]["runtime_sha256"])
    campaign.write(out / "inputs.json", {"sources": identities, "runtimes": runtimes, "engine": engine,
        "profiles": args.profiles, "workers": args.workers, "repeats": args.repeats,
        "order": "alternating AB/BA by paired ordinal", "quantile": "nearest rank", "warmup_discard": 0,
        "owner_acceptance": False, "baseline_contract": args.baseline_contract,
        "baseline_reference": baseline_contract})
    for label, root in roots.items():
        row = campaign.qualify.execute(label + "-import", [str(godot), "--headless", "--audio-driver", "Dummy",
            "--path", str(root / "godot"), "--editor", "--quit"], out, 600, cwd=root)
        require(row["status"] == "pass", "Benchmark import failed")
    return run_campaign(args, roots, identities, runtimes, godot, out)


def run_campaign(args, roots, identities, runtimes, godot, out):
    errors, processes, pairs = [], [], {}
    ordinal = 0
    for repeat in range(args.repeats):
        for worker in args.workers:
            for profile in args.profiles:
                key = (profile, worker, repeat); pairs[key] = {}
                order = ("baseline", "candidate") if ordinal % 2 == 0 else ("candidate", "baseline")
                for label in order:
                    name = f"{label}-{profile}-w{worker}-r{repeat}"
                    row, reduced, error = run_process(roots[label], godot, out, name, profile, worker)
                    processes.append(row)
                    if error is None:
                        pairs[key][label] = reduced
                    else:
                        errors.append(error)
                    campaign.write(out / "progress.json", {"processes": processes, "errors": errors})
                ordinal += 1
    for label, root in roots.items():
        require(source_state(root, label == "baseline") == identities[label], "Source moved during matched campaign")
        require(sha(root / "godot" / runtimes[label]["native"]["runtime_path"]) == runtimes[label]["native"]["runtime_sha256"],
                "Runtime changed during matched campaign")
    report = {"schema": "cybersand.m5.renaissance-matched-performance.v1", "ok": not errors,
        "platform": args.platform, "source": identities["candidate"]["source"], "tree": identities["candidate"]["tree"],
        "baseline_source": identities["baseline"]["source"], "baseline_contract": args.baseline_contract,
        "expected_processes": len(args.profiles)*len(args.workers)*args.repeats*2,
        "executed_processes": len(processes), "errors": errors, "pairs": compare(pairs),
        "owner_physical_acceptance": False, "general_representation_equivalence": "NOT_CLAIMED",
        "original_405_matched_trajectories": "NOT_RUN", "performance_targets_are_aspirational": True,
        "indivisible_operation_and_scheduling_delay": "NOT_ISOLATED", "graphical_FPS": "NOT_MEASURED"}
    require(report["executed_processes"] == report["expected_processes"], "Missing comparative processes")
    campaign.write(out / "comparison.json", report)
    print("M5_MATCHED_PERFORMANCE " + json.dumps({k: v for k, v in report.items() if k != "pairs"}, sort_keys=True))
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
