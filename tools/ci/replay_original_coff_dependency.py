#!/usr/bin/env python3
"""Re-adjudicate retained Windows dependency originals without compiling anything."""
from __future__ import annotations
import argparse
from copy import deepcopy
import hashlib
import json
import math
from pathlib import Path
import re
import subprocess
import sys
import shutil
import tempfile

SOURCE = "e5f84f57d1f16cb5879a22179f19432b6226a485"
TREE = "01643f450d0ca9ae9aab486f2e13069f89231ccf"
RUN = "47022481910"
ORDER = [(1, 2), (2, 4), (3, 4), (4, 2)]
MAX_JSON = 128 * 1024 * 1024

def require(condition, code):
    if not condition:
        raise ValueError(code)

def sha(data):
    return hashlib.sha256(data).hexdigest()

def original(root, name, limit=MAX_JSON):
    relative = Path(name)
    require(not relative.is_absolute() and ".." not in relative.parts, "unsafe_original_path")
    path = root / relative
    require(path.is_file() and path.resolve().is_relative_to(root.resolve())
            and not any(item.is_symlink() for item in [path, *path.parents]
                        if item == root or root in item.parents), "missing_or_linked_original")
    require(path.stat().st_size <= limit, "original_size_bound")
    data = path.read_bytes()
    require(len(data) <= limit, "original_size_bound")
    return data

def number(value, positive=False):
    return type(value) in (int, float) and math.isfinite(value) and (value > 0 if positive else value >= 0)

def envelope(record):
    config = record.get("configuration", {})
    source = config.get("source", {})
    execution = config.get("execution_source", {})
    require(record.get("schema") == "ci-renaissance-godot-cpp-abba-v1"
            and record.get("source") == SOURCE and record.get("run_id") == RUN
            and record.get("run_attempt") == "1" and record.get("target") == "windows"
            and source == {"commit": SOURCE, "tree": TREE, "tracked_status": ""}
            and execution.get("commit") == SOURCE and execution.get("tree") == TREE
            and execution.get("run_id") == RUN and execution.get("run_attempt") == "1"
            and "tracked_delta_sha256" in execution and execution["tracked_delta_sha256"] is None
            and record.get("runner") == execution and record.get("job") == execution.get("job")
            and record.get("job") == "paired-build"
            and record.get("order") == [2, 4, 4, 2], "original_campaign_envelope")

def memory(data, summary, strict_json):
    require(len(data) <= 64 * 1024 * 1024, "memory_size_bound")
    lines = data.splitlines()
    require(1 <= len(lines) <= 100000 and summary.get("raw_samples_sha256") == sha(data)
            and summary.get("error") is None and summary.get("sample_interval_seconds") == .25
            and type(summary.get("samples")) is int and summary["samples"] == len(lines),
            "memory_sample_identity")
    peak, minimum, programs, previous, processes = 0, None, {}, -1.0, 0
    for line in lines:
        row = strict_json(line)
        require(isinstance(row, dict) and number(row.get("seconds")) and row["seconds"] >= previous
                and type(row.get("sum_tree_rss_bytes")) is int and row["sum_tree_rss_bytes"] >= 0
                and type(row.get("processes")) is int and row["processes"] >= 0
                and isinstance(row.get("program_counts"), dict), "memory_sample_shape")
        host = row.get("host_memory_bytes", {})
        require(all(type(host.get(key)) is int and host[key] >= 0
                    for key in ("MemAvailable", "SwapFree", "SwapTotal"))
                and host["SwapFree"] <= host["SwapTotal"], "memory_host_observation")
        for name, count in row["program_counts"].items():
            require(isinstance(name, str) and bool(name) and type(count) is int and count >= 1,
                    "memory_program_observation")
            programs[name] = max(programs.get(name, 0), count)
        previous = row["seconds"]
        processes = max(processes, row["processes"])
        peak = max(peak, row["sum_tree_rss_bytes"])
        minimum = host["MemAvailable"] if minimum is None else min(minimum, host["MemAvailable"])
    require(type(summary.get("peak_sampled_tree_rss_bytes")) is int
            and type(summary.get("minimum_host_memavailable_bytes")) is int
            and isinstance(summary.get("peak_observed_processes_by_program"), dict)
            and all(type(value) is int for value in summary["peak_observed_processes_by_program"].values())
            and summary.get("peak_sampled_tree_rss_bytes") == peak
            and summary.get("minimum_host_memavailable_bytes") == minimum
            and summary.get("peak_observed_processes_by_program") == programs
            and summary.get("scope") ==
                "sampled descendant RSS sum, shared pages counted per process; not physical peak memory",
            "memory_aggregate_contradiction")
    return {"raw_samples_sha256": sha(data), "samples": len(lines), "last_sample_seconds": previous,
            "peak_sampled_tree_rss_bytes": peak, "minimum_host_memavailable_bytes": minimum,
            "peak_observed_processes_by_program": programs, "peak_sampled_process_count": processes,
            "scope": summary["scope"]}

def metrics(arms):
    require([(arm.get("index"), arm.get("jobs")) for arm in arms] == ORDER, "abba_population")
    wall, cpu = {2: [], 4: []}, {2: [], 4: []}
    for arm in arms:
        require(type(arm.get("index")) is int and type(arm.get("jobs")) is int, "abba_integer_identity")
        elapsed = arm.get("receipt", {}).get("elapsed_seconds")
        user, system = arm.get("user_cpu_seconds"), arm.get("system_cpu_seconds")
        require(number(elapsed, True) and number(user) and number(system) and number(user + system, True),
                "finite_original_measurements")
        require(arm.get("cpu_scope") ==
                "waited child processes including descendants; apparatus queries may contribute", "original_cpu_scope")
        wall[arm["jobs"]].append(elapsed)
        cpu[arm["jobs"]].append(user + system)
    two, four = sum(wall[2]), sum(wall[4])
    require(all(number(value, True) for value in (two, four, sum(cpu[2]), sum(cpu[4]))), "finite_aggregate_measurements")
    original_metrics = {"two_job_mean_seconds": two / 2, "four_job_mean_seconds": four / 2,
                "build_wall_reduction_percent": (two - four) / two * 100,
                "dependency_runner_minutes_saved_per_build": (two - four) / 120,
                "scope": "Same-worker dependency compilation only; setup and workflow excluded"}
    return {"wall": original_metrics, "original_arm_elapsed_seconds": [row["receipt"]["elapsed_seconds"] for row in arms],
            "two_job_mean_child_cpu_seconds": sum(cpu[2]) / 2,
            "four_job_mean_child_cpu_seconds": sum(cpu[4]) / 2,
            "child_cpu_change_percent": (sum(cpu[4]) / sum(cpu[2]) - 1) * 100,
            "cpu_scope": arms[0]["cpu_scope"],
            "measurement_scope": "Recomputed from original recorded durations/child-CPU deltas; no fresh execution"}

WRAPPER_SOURCE = "tools/ci/godot_cpp_coff_sconstruct.py"
WRAPPER_NAME = ".ci-renaissance-coff-SConstruct.py"

def supplement(source, packet, overlay, record, strict_json):
    """Keep missing originals explicit; recover only one immutable source input."""
    data = original(source, WRAPPER_SOURCE, 1024 * 1024)
    digest = sha(data)
    config = record["configuration"]
    require(config["build_inputs"].get(WRAPPER_SOURCE) == digest
            and config["coff_reproducible"]["build_inputs"].get(WRAPPER_SOURCE) == digest,
            "supplement_source_hash")
    require([(arm.get("index"), arm.get("jobs")) for arm in record["arms"]] == ORDER,
            "supplement_population")
    names = []
    for arm in record["arms"]:
        relative = f"{arm['index']}-jobs{arm['jobs']}/command-plans"
        plans = strict_json(original(packet, relative + "/plans.json"))
        name = relative + "/" + WRAPPER_NAME
        require(plans == arm.get("coff_plan") and plans.get("wrapper_sha256") == digest
                and not (packet / name).exists() and not (packet / name).is_symlink(),
                "supplement_original_hash_or_presence")
        names.append(name)
    require(not overlay.exists(), "supplement_overlay_must_be_new")
    shutil.copytree(packet, overlay)
    for name in names:
        with (overlay / name).open("xb") as output:
            output.write(data)
    return {"schema": "ci-renaissance-immutable-source-supplement-v1",
            "kind": "Retrieved immutable source bytes; not recovered original uploaded files",
            "source": SOURCE, "tree": TREE, "source_path": WRAPPER_SOURCE,
            "source_blob": hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest(),
            "sha256": digest, "bytes": len(data), "missing_original_paths": names,
            "replay_overlay": str(overlay), "original_packet_modified": False}

def replay(source, packet, strict_json, coff):
    data = original(packet, "comparison.json")
    record = strict_json(data)
    envelope(record)
    baseline = record["configuration"]
    paths = [source / "tools/build_pinned_godot_cpp.sh", source / "tools/requirements-build.txt",
             source / "tools/toolchains/g++", *sorted((source / "tools/ci").glob("*.py")),
             source / "godot/tests/support/ci_execution_policy.json"]
    hashes = {str(path.relative_to(source)): sha(original(source, str(path.relative_to(source)), 8 * 1024 * 1024))
              for path in paths}
    require(baseline.get("build_inputs") == hashes, "original_complete_build_inputs")
    original_adjudication = coff.adjudicate(record, packet)
    recovery = None
    adjudication = original_adjudication
    if not original_adjudication["complete"]:
        failures = original_adjudication.get("failures", [])
        require(record.get("complete") is True and record.get("status") == "passed"
                and len(failures) == 1 and WRAPPER_NAME in failures[0]
                and ("FileNotFoundError" in failures[0] or "Missing" in failures[0]),
                "unregistered_original_failure")
        overlay = packet.parent / (packet.name + "-immutable-source-supplement")
        recovery = supplement(source, packet, overlay, record, strict_json)
        adjudication = coff.adjudicate(record, overlay)
    require(all(record.get(key) == value for key, value in adjudication.items()), "original_reduction_changed")
    require(len(record.get("arms", [])) == 4, "original_full_population_required")
    observations = []
    for arm in record["arms"]:
        child = packet / f"{arm['index']}-jobs{arm['jobs']}"
        require(arm["preparation"].get("log_sha256") == sha(original(child, "source-preparation.log")),
                "source_preparation_log")
        inventory_data = original(child, "build-inventory.json")
        require(strict_json(inventory_data) == arm.get("inventory"), "original_inventory_contradiction")
        preservation_data = original(child, "archive-preservation.json")
        preservation = strict_json(preservation_data)
        expected = {"schema": "ci-renaissance-original-archive-preservation-v1",
                    "source": arm["receipt"]["source"], "index": arm["index"], "jobs": arm["jobs"],
                    "archive": arm["retained_archive"], "sha256": arm["retained_archive_sha256"],
                    "bytes": arm["retained_archive_size"], "inventory_complete": True,
                    "status": "preserved_verified"}
        require(preservation == expected, "original_archive_preservation")
        observed_memory = memory(original(child, "memory-samples.jsonl", 64 * 1024 * 1024),
                                 arm["memory"], strict_json)
        observations.append({"index": arm["index"], "jobs": arm["jobs"],
            "archive_sha256": arm["inventory"]["archive_sha256"], "archive_bytes": arm["inventory"]["archive_size"],
            "objects": len(arm["inventory"]["objects"]), "generated_inputs": len(arm["inventory"]["generated_inputs"]),
            "inventory_sha256": sha(inventory_data), "preservation_sha256": sha(preservation_data),
            "memory": observed_memory})
    calculated = metrics(record["arms"])
    if adjudication["complete"]:
        require(record.get("observed") == calculated["wall"], "original_performance_aggregate")
    else:
        require("observed" not in record, "failed_identity_cannot_report_performance")
        calculated = None
    return {"schema": "ci-renaissance-original-coff-dependency-replay-v1", "status": "originals-replayed",
            "source": SOURCE, "tree": TREE, "run_id": RUN, "run_attempt": "1",
            "comparison_sha256": sha(data), "build_inputs_verified": len(hashes),
            "original_producer_qualification": {"status": record["status"], "complete": record["complete"], "failures": record.get("failures")},
            "original_qualification": original_adjudication,
            "supplemented_adjudication": adjudication if recovery else None,
            "immutable_source_supplement": recovery,
            "admission_limit": "Original upload remains incomplete; supplemented dependency readback only",
            "host": record["host"],
            "original_host_preflight": record["preflight"], "arms": observations, "observations": calculated,
            "scope": "Original fresh dependency builds only; no extension or Windows behavioural admission",
            "fresh_compilation_or_behavioural_execution": False,
            "toolchain_bytes_reacquired": False,
            "toolchain_scope": "Pinned original tool/component/header inventory authenticated through frozen reducer"}

def self_test(strict_json):
    passed = 0
    def refuses(call):
        nonlocal passed
        try:
            call()
        except (ValueError, TypeError, KeyError):
            passed += 1
        else:
            raise AssertionError("adverse_control_was_accepted")
    rows = [{"seconds": .1, "sum_tree_rss_bytes": 9, "processes": 1,
             "program_counts": {"synthetic": 1}, "host_memory_bytes": {"MemAvailable": 0, "SwapFree": 2, "SwapTotal": 2}},
            {"seconds": .2, "sum_tree_rss_bytes": 12, "processes": 2,
             "program_counts": {"synthetic": 2}, "host_memory_bytes": {"MemAvailable": 10, "SwapFree": 2, "SwapTotal": 2}}]
    data = "".join(json.dumps(row) + "\n" for row in rows).encode()
    summary = {"raw_samples_sha256": sha(data), "samples": 2, "sample_interval_seconds": .25, "error": None,
               "peak_sampled_tree_rss_bytes": 12, "minimum_host_memavailable_bytes": 0,
               "peak_observed_processes_by_program": {"synthetic": 2},
               "scope": "sampled descendant RSS sum, shared pages counted per process; not physical peak memory"}
    require(memory(data, summary, strict_json)["minimum_host_memavailable_bytes"] == 0, "zero_memory_minimum_control")
    for key, value in (("samples", True), ("samples", 1), ("raw_samples_sha256", "0" * 64),
                       ("error", "failed"), ("minimum_host_memavailable_bytes", 10), ("minimum_host_memavailable_bytes", False),
                       ("peak_sampled_tree_rss_bytes", 9), ("peak_sampled_tree_rss_bytes", False),
                       ("peak_observed_processes_by_program", {}), ("peak_observed_processes_by_program", {"synthetic": True})):
        refuses(lambda key=key, value=value: memory(data, {**summary, key: value}, strict_json))
    duplicate = data.replace(b'{"seconds": 0.1,', b'{"seconds": 19,"seconds": 0.1,', 1)
    refuses(lambda: memory(duplicate, {**summary, "raw_samples_sha256": sha(duplicate)}, strict_json))
    arms = [{"index": index, "jobs": jobs, "receipt": {"elapsed_seconds": 2.0 if jobs == 2 else 1.0},
             "user_cpu_seconds": 1.0, "system_cpu_seconds": .2,
             "cpu_scope": "waited child processes including descendants; apparatus queries may contribute"}
            for index, jobs in ORDER]
    require(metrics(arms)["wall"]["build_wall_reduction_percent"] == 50.0, "positive_metric_control")
    for key, value in (("user_cpu_seconds", float("nan")), ("system_cpu_seconds", -1),
                       ("jobs", True), ("cpu_scope", "changed")):
        bad = deepcopy(arms); bad[0][key] = value
        refuses(lambda bad=bad: metrics(bad))
    bad = deepcopy(arms); bad[0]["receipt"]["elapsed_seconds"] = True
    refuses(lambda: metrics(bad))
    refuses(lambda: metrics(arms[::-1]))
    bad = deepcopy(arms); bad[0].update(user_cpu_seconds=1e308, system_cpu_seconds=1e308)
    refuses(lambda: metrics(bad))
    bad = deepcopy(arms)
    for row in bad:
        row["receipt"]["elapsed_seconds"] = 1e308
    refuses(lambda: metrics(bad))
    execution = {"commit": SOURCE, "tree": TREE, "run_id": RUN, "run_attempt": "1",
                 "job": "paired-build", "tracked_delta_sha256": None}
    record = {"schema": "ci-renaissance-godot-cpp-abba-v1", "source": SOURCE, "run_id": RUN,
              "run_attempt": "1", "target": "windows", "job": "paired-build", "order": [2, 4, 4, 2],
              "configuration": {"source": {"commit": SOURCE, "tree": TREE, "tracked_status": ""},
                                "execution_source": execution}, "runner": execution}
    envelope(record)
    for key, value in (("source", "0" * 40), ("run_attempt", "2"), ("job", "other-producer")):
        refuses(lambda key=key, value=value: envelope({**record, key: value}))
    missing = deepcopy(record); del missing["configuration"]["execution_source"]["tracked_delta_sha256"]
    refuses(lambda: envelope(missing))
    with tempfile.TemporaryDirectory() as temporary:
        root = Path(temporary); source = root / "source"; packet = root / "packet"
        (source / "tools/ci").mkdir(parents=True); packet.mkdir()
        payload = b"immutable synthetic input\n"; (source / WRAPPER_SOURCE).write_bytes(payload)
        digest = sha(payload)
        arms = []
        for index, jobs in ORDER:
            plans = {"wrapper_sha256": digest}
            child = packet / f"{index}-jobs{jobs}/command-plans"; child.mkdir(parents=True)
            (child / "plans.json").write_text(json.dumps(plans))
            arms.append({"index": index, "jobs": jobs, "coff_plan": plans})
        evidence = {"configuration": {"build_inputs": {WRAPPER_SOURCE: digest},
                    "coff_reproducible": {"build_inputs": {WRAPPER_SOURCE: digest}}}, "arms": arms}
        recovered = supplement(source, packet, root / "overlay", evidence, strict_json)
        require(len(recovered["missing_original_paths"]) == 4
                and not any((packet / name).exists() for name in recovered["missing_original_paths"])
                and all((root / "overlay" / name).read_bytes() == payload for name in recovered["missing_original_paths"]),
                "immutable_supplement_positive")
        bad = deepcopy(evidence); bad["configuration"]["build_inputs"][WRAPPER_SOURCE] = "0" * 64
        refuses(lambda: supplement(source, packet, root / "bad-source", bad, strict_json))
        (source / WRAPPER_SOURCE).write_bytes(payload + b"changed")
        refuses(lambda: supplement(source, packet, root / "changed-source", evidence, strict_json))
        (source / WRAPPER_SOURCE).write_bytes(payload)
        path = packet / "1-jobs2/command-plans/plans.json"
        path.write_text(json.dumps({"wrapper_sha256": "0" * 64}))
        refuses(lambda: supplement(source, packet, root / "changed-plan", evidence, strict_json))
        path.write_text(json.dumps(evidence["arms"][0]["coff_plan"]))
        (packet / recovered["missing_original_paths"][0]).write_bytes(payload)
        refuses(lambda: supplement(source, packet, root / "unexpected-original", evidence, strict_json))
    print(json.dumps({"status": "passed", "adverse_subcontrols": passed, "fresh_builds": 0}, sort_keys=True))

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-dir", type=Path, required=True)
    parser.add_argument("--packet", type=Path)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    source = args.source_dir.resolve()
    def git(*values):
        return subprocess.run(["git", "-C", str(source), *values], capture_output=True, text=True,
                              check=True, timeout=30).stdout.strip()
    require(git("rev-parse", "HEAD") == SOURCE and git("rev-parse", "HEAD^{tree}") == TREE
            and not git("status", "--porcelain", "--untracked-files=no"), "frozen_verifier_identity")
    sys.path.insert(0, str(source / "tools/ci"))
    from performance_history import strict_json
    import godot_cpp_coff_experiment as coff
    if args.self_test:
        self_test(strict_json)
        return 0
    require(args.packet is not None and args.output is not None and not args.output.exists(), "new_output_required")
    try:
        result = replay(source, args.packet, strict_json, coff)
    except Exception as error:
        result = {"schema": "ci-renaissance-original-coff-dependency-replay-v1", "status": "failed",
                  "fresh_compilation_or_behavioural_execution": False, "failure_type": type(error).__name__}
        if isinstance(error, ValueError) and re.fullmatch(r"[a-z_]{3,80}", str(error)):
            result["failure_code"] = str(error)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_bytes((json.dumps(result, sort_keys=True, indent=2, allow_nan=False) + "\n").encode("utf-8"))
    print(json.dumps(result, sort_keys=True, allow_nan=False))
    return 0 if result["status"] == "originals-replayed" else 1

if __name__ == "__main__":
    raise SystemExit(main())
