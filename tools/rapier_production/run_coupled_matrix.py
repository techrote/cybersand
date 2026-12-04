#!/usr/bin/env python3
"""Source-bound native/Rapier comparisons with full latency distributions.

The unchanged synthesis probe exercises accepted-main legacy and candidate owned
sources with selected and repaired libraries, plus an optional cumulative native
candidate. Repeated processes use balanced blocked or interleaved traversal.
These are headless application-shaped proxies, never graphical application FPS.
"""
from __future__ import annotations
import argparse
import importlib.util
import json
import os
from pathlib import Path
import platform
import shutil
import statistics
import subprocess
import sys
import tempfile
import time

import run_candidate_adversarial as admission

ROOT = Path(__file__).resolve().parents[2]
CONFIGURATIONS = ("main-legacy-selected", "main-legacy-repaired", "candidate-owned-selected", "candidate-owned-repaired")
CUMULATIVE_CONFIGURATION = "candidate-owned-cumulative"
AVAILABLE_CONFIGURATIONS = CONFIGURATIONS + (CUMULATIVE_CONFIGURATION,)
ORDER = CONFIGURATIONS + tuple(reversed(CONFIGURATIONS))
APPARATUS_INPUTS = ('tools/rapier_production/run_coupled_matrix.py',
                    'tools/rapier_production/workload_matrix.json',
                    'tools/rapier_synthesis/workload_probe.gd',
                    'tools/rapier_synthesis/run_workloads.py',
                    'tools/rapier_production/run_candidate_adversarial.py',
                    'tools/rapier_production/native_runtime.py',
                    'tools/ci/native_candidate_identity.py',
                    'tools/ci/run_rapier_adversarial.py')


def write(path, value):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    temp = path.with_name(path.name + ".tmp")
    temp.write_text(json.dumps(value, sort_keys=True, indent=2, allow_nan=False) + "\n")
    temp.replace(path)


def load_module(path, name):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def tracked_identity(root):
    head = admission.git(root, "rev-parse", "HEAD")
    scopes = ("godot/scripts", "godot/native_extension", "native/src", "native/include", "godot/project.godot")
    changed = admission.git(root, "diff", "--name-only", "HEAD", "--", *scopes)
    admission.require(not changed, "Uncommitted executable source: " + changed)
    untracked = admission.git(root, 'ls-files', '--others', '--exclude-standard', '--', *scopes).splitlines()
    admission.require(not any(Path(path).suffix in ('.gd', '.cpp', '.hpp', '.h', '.json', '.godot') for path in untracked),
                      'Untracked executable source in measured application')
    paths = admission.git(root, "ls-files", *scopes).splitlines()
    inputs = {}
    for relative in paths:
        data = (root / relative).read_bytes()
        inputs[relative] = admission.sha(data)
    return {"head": head, "tree": admission.git(root, "rev-parse", "HEAD^{tree}"), "source_sha256": inputs}


def apparatus_identity(root):
    head = admission.git(root, 'rev-parse', 'HEAD')
    inputs = {}
    for relative in APPARATUS_INPUTS:
        committed = admission.blob(root, head, relative)
        admission.require((root / relative).read_bytes() == committed,
                          'Uncommitted coupled apparatus: ' + relative)
        inputs[relative] = admission.sha(committed)
    return {'head': head, 'tree': admission.git(root, 'rev-parse', 'HEAD^{tree}'), 'source_sha256': inputs}


def project_inventory(root):
    return {str(p.relative_to(root)): admission.digest(p) for p in sorted(root.rglob("*"))
            if p.is_file() and ".godot" not in p.relative_to(root).parts and p.suffix in (".gd", ".gdextension", ".godot", ".json", ".so", ".dll")}


def stage_runtime_libraries(project, baseline, selected, repaired, build, native_build=None):
    """Controls always come from accepted main, even after candidate publication."""
    choices = {relative: {'library': baseline / 'godot' / relative,
                         'sha256': record['sha256'], 'size': record['size'],
                         'origin': 'accepted-main selected control'} for relative, record in selected.items()}
    for candidate, origin in ((build if repaired else None, 'explicit repaired backend candidate'),
                              (native_build, 'explicit native candidate')):
        if candidate is not None:
            admission.require(candidate['runtime_path'] in choices, 'Candidate runtime has no selected control')
            choices[candidate['runtime_path']] = {'library': Path(candidate['library']),
                'sha256': candidate['runtime_sha256'], 'size': candidate['runtime_size'], 'origin': origin}
    for relative, record in choices.items():
        library = record['library']
        admission.require(admission.digest(library) == record['sha256'] and library.stat().st_size == record['size'],
                          'Comparison runtime source changed: ' + relative)
        destination = project / relative
        destination.unlink()  # Source project runtimes may be immutable hardlinks.
        try:
            os.link(library, destination)
        except OSError:
            shutil.copy2(library, destination)
        admission.require(admission.digest(destination) == record['sha256'] and destination.stat().st_size == record['size'],
                          'Staged comparison runtime mismatch: ' + relative)
    return {relative: {key: value for key, value in record.items() if key != 'library'}
            for relative, record in choices.items()}


def stage(source, destination, baseline, selected, repaired, build, native_build=None):
    project = destination / "godot"
    def ignore(directory, names):
        return [".godot"] if ".godot" in names else []
    def copy(source_file, target_file):
        if Path(source_file).suffix in (".so", ".dll"):
            try:
                os.link(source_file, target_file)
                return target_file
            except OSError:
                pass
        return shutil.copy2(source_file, target_file)
    shutil.copytree(source / "godot", project, ignore=ignore, copy_function=copy)
    (project / ".godot").mkdir()
    for filename in ("extension_list.cfg", "global_script_class_cache.cfg", "uid_cache.bin"):
        original = source / "godot/.godot" / filename
        if original.exists():
            shutil.copy2(original, project / ".godot" / filename)
    # Legacy executes only accepted-main bridge source. Its unused Session
    # preload must resolve without importing current owner/bridge changes.
    overlays = {}
    probe = destination / "tools/rapier_synthesis/workload_probe.gd"
    probe.parent.mkdir(parents=True)
    source_probe = (ROOT / "tools/rapier_synthesis/workload_probe.gd").read_bytes()
    if not (project / "scripts/rapier_owned_session.gd").exists():
        original = b'const Session = preload("res://scripts/rapier_owned_session.gd")'
        replacement = b'const Session = preload("res://scripts/rapier_physics_bridge.gd")'
        admission.require(source_probe.count(original) == 1, "Unexpected legacy probe preload")
        source_probe = source_probe.replace(original, replacement)
        overlays["unused_Session_preload"] = {"original": original.decode(), "replacement": replacement.decode(),
                                              "executed_backend": "legacy"}
    probe.write_bytes(source_probe)
    runtimes = stage_runtime_libraries(project, baseline, selected, repaired, build, native_build)
    return {"source": admission.git(source, "rev-parse", "HEAD"), "parser_overlays": overlays,
            "probe_sha256": admission.digest(probe), "runtime_overlays": runtimes,
            "inputs": project_inventory(destination)}


def summarize(records, profiles, configurations=CONFIGURATIONS, repetitions=2):
    pairs = {}
    for profile in profiles:
        key = "w%d-%s" % (profile["workers"], profile["id"])
        groups = {name: [r for r in records if r["configuration"] == name and r["profile_key"] == key] for name in configurations}
        group_valid = {name: len(rows) == repetitions and {r["attempt"] for r in rows} == set(range(repetitions))
                       and all(r["status"] == "pass" for r in rows) for name, rows in groups.items()}
        valid = all(group_valid.values())
        combined = [row for rows in groups.values() for row in rows]
        exact = valid and all(bool(row.get("trace_sha256")) for row in combined) and len({row.get("trace_sha256") for row in combined}) == 1
        pair = {"all_pass": valid, "all_traces_exact": exact, "configurations": {}, "comparisons": {}}
        for name, rows in groups.items():
            if not group_valid[name]:
                continue
            pair["configurations"][name] = {"semantic_ticks_s": statistics.median(r["transaction_steps_per_second"] for r in rows),
                "setup_us": [r["setup_us"] for r in rows], "retirement_us": [r["teardown_us"] for r in rows],
                "repeat_trace_exact": len({r["trace_sha256"] for r in rows}) == 1,
                "latency_us": {phase: {q: [r["timing_us"][phase][q] for r in rows] for q in ("median", "p95", "p99", "max")} for phase in rows[0]["timing_us"]}}
        for a, b, label in ((CONFIGURATIONS[0], CONFIGURATIONS[1], "backend_on_legacy"),
                             (CONFIGURATIONS[0], CONFIGURATIONS[2], "owned_on_selected"),
                             (CONFIGURATIONS[1], CONFIGURATIONS[3], "owned_on_repaired"),
                             (CONFIGURATIONS[0], CONFIGURATIONS[3], "ownership_and_backend"),
                             (CONFIGURATIONS[2], CONFIGURATIONS[3], "backend_on_owned"),
                             (CONFIGURATIONS[3], CUMULATIVE_CONFIGURATION, "native_on_owned_repaired"),
                             (CONFIGURATIONS[2], CUMULATIVE_CONFIGURATION, "cumulative_on_owned"),
                             (CONFIGURATIONS[0], CUMULATIVE_CONFIGURATION, "production_cumulative")):
            if a not in groups or b not in groups:
                continue
            rows = groups[a] + groups[b]
            comparable = group_valid[a] and group_valid[b] and all(bool(r.get("trace_sha256")) for r in rows) and len({r.get("trace_sha256") for r in rows}) == 1
            comparison = {"physical_results_pass": group_valid[a] and group_valid[b],
                          "physical_trace_exact": comparable, "timing_comparable": comparable, "control": a, "candidate": b}
            if comparable:
                comparison["semantic_throughput_ratio"] = pair["configurations"][b]["semantic_ticks_s"] / pair["configurations"][a]["semantic_ticks_s"]
                controls = {row["attempt"]: row for row in groups[a]}
                candidates = {row["attempt"]: row for row in groups[b]}
                ratios = [candidates[index]["transaction_steps_per_second"] / controls[index]["transaction_steps_per_second"] for index in range(repetitions)]
                comparison["paired_semantic_ratios"] = ratios
                comparison["paired_ratio_median"] = statistics.median(ratios)
                comparison["paired_ratio_range"] = [min(ratios), max(ratios)]
            pair["comparisons"][label] = comparison
        pairs[key] = pair
    return pairs


def schedule(profiles, configurations, repetitions, ordering):
    if ordering == "interleaved":
        for index, profile in enumerate(profiles):
            for repeat in range(repetitions):
                order = configurations if repeat % 2 == 0 else tuple(reversed(configurations))
                for name in order:
                    yield index * repetitions + repeat, name, profile, repeat
    else:
        for repeat in range(repetitions):
            order = configurations if repeat % 2 == 0 else tuple(reversed(configurations))
            for index, name in enumerate(order):
                for profile in profiles if repeat % 2 == 0 else list(reversed(profiles)):
                    yield repeat * len(configurations) + index, name, profile, repeat


def host_context():
    result = {"platform": platform.platform(), "cpu_count": os.cpu_count(), "utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())}
    if hasattr(os, "sched_getaffinity"):
        result["cpu_affinity"] = sorted(os.sched_getaffinity(0))
    if hasattr(os, "getloadavg"):
        result["load_average"] = os.getloadavg()
    pressure = Path("/proc/pressure/cpu")
    if pressure.is_file():
        result["cpu_pressure"] = pressure.read_text()
    return result


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--target-root", type=Path, default=ROOT)
    parser.add_argument("--baseline-root", type=Path, required=True)
    parser.add_argument("--expected-baseline", required=True)
    parser.add_argument("--rapier-build", type=Path, required=True)
    parser.add_argument("--expected-build-source", required=True)
    parser.add_argument("--native-build", type=Path, help="Source-exact native overlay for the additional cumulative configuration")
    parser.add_argument("--godot", required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--profile-set", choices=("smoke", "full"), default="smoke")
    parser.add_argument("--cases", nargs="+", help="Exact registered profile IDs, overriding profile-set")
    parser.add_argument("--configurations", choices=AVAILABLE_CONFIGURATIONS, nargs="+")
    parser.add_argument("--repetitions", type=int, choices=range(2, 13), default=2)
    parser.add_argument("--ordering", choices=("blocked", "interleaved"), default="blocked")
    parser.add_argument("--steps", type=int, help="Measured semantic ticks; registered warmup remains unchanged")
    parser.add_argument("--workers", type=int, nargs="+", default=[1, 4])
    parser.add_argument("--wall-budget", type=float, default=5400)
    args = parser.parse_args(argv)
    if args.configurations is None:
        args.configurations = list(AVAILABLE_CONFIGURATIONS if args.native_build else CONFIGURATIONS)
    admission.require((CUMULATIVE_CONFIGURATION in args.configurations) == (args.native_build is not None),
                      "Cumulative configuration requires its explicit native candidate, and the overlay must be used")
    admission.require(bool(args.workers) and len(args.workers) == len(set(args.workers)) and all(1 <= w <= 32 for w in args.workers), "Invalid native worker set")
    admission.require(len(set(args.configurations)) == len(args.configurations) and len(args.configurations) >= 2, "At least two distinct configurations required")
    admission.require(args.steps is None or 30 <= args.steps <= 3600, "Measured steps outside 30..3600")
    root, baseline, output = args.target_root.resolve(), args.baseline_root.resolve(), args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    engine = Path(shutil.which(args.godot) or args.godot).resolve()
    manifest = admission.strict_json(ROOT / "tools/rapier_production/workload_matrix.json")
    registered = {row["id"]: row for row in manifest["cases"]}
    if args.cases:
        admission.require(len(args.cases) == len(set(args.cases)) and set(args.cases) <= set(registered), "Unknown or duplicate profile IDs")
    cases = [dict(manifest["defaults"], **row) for row in manifest["cases"]
             if (row["id"] in args.cases if args.cases else args.profile_set == "full" or row["id"] in manifest["smoke_cases"])]
    for case in cases:
        extent = case["extent"]
        admission.require(isinstance(extent, list) and len(extent) == 2
                          and all(type(value) is int and 64 <= value <= 2048 for value in extent),
                          "Profile exceeds the native diagnostic_reset extent contract: " + case["id"])
        if args.steps is not None:
            case["steps"] = args.steps
    profiles = [dict(case, workers=workers) for workers in args.workers for case in cases]
    configurations = tuple(args.configurations)
    report = {"schema": "cybersand.rapier-production.coupled-matrix.v1", "source": {}, "configurations": configurations,
              "ordering": args.ordering, "repetitions": args.repetitions, "host_before": host_context(),
              "order": [name for repeat in range(args.repetitions) for name in (configurations if repeat % 2 == 0 else tuple(reversed(configurations)))],
              "profiles": profiles, "rows": [], "pairs": {}, "complete": False, "ok": False,
              "scope": manifest["scope"], "owner_physical_acceptance": False, "host_contention_controlled": False,
              "historical_timing_pooling": False, "expected_processes": len(configurations) * args.repetitions * len(profiles)}
    summary = output / "summary.json"
    deadline = time.monotonic() + args.wall_budget
    workloads = load_module(ROOT / "tools/rapier_synthesis/run_workloads.py", "production_matrix_workloads")
    try:
        admission.require(admission.git(baseline, "rev-parse", "HEAD") == args.expected_baseline, "Baseline source mismatch")
        report["source"] = {"baseline": tracked_identity(baseline), "candidate": tracked_identity(root),
                            "apparatus": apparatus_identity(ROOT),
                            "matrix_sha256": admission.digest(ROOT / "tools/rapier_production/workload_matrix.json"),
                            "runner_sha256": admission.digest(Path(__file__)), "probe_sha256": admission.digest(ROOT / "tools/rapier_synthesis/workload_probe.gd")}
        build = admission.verify_build(root, args.rapier_build, args.expected_build_source, engine)
        report["runtime_admission"] = {k: v for k, v in build.items() if k != "library"}
        native_build = None
        if args.native_build is not None:
            import native_runtime
            native_build = native_runtime.verify(root, args.native_build.resolve(strict=True), build["platform"])
            report["native_runtime_admission"] = {k: v for k, v in native_build.items() if k != "library"}
        version = subprocess.check_output([str(engine), "--version"], text=True, timeout=30).strip()
        admission.require(version == "4.7.stable.official.5b4e0cb0f", "Engine mismatch")
        report["engine"] = {"version": version, "sha256": admission.digest(engine)}
        sys.path.insert(0, str(ROOT / "tools/ci"))
        import run_rapier_adversarial as original
        report['candidate_committed_runtimes'] = original.verify_lfs(root, root / "godot", report["source"]["candidate"]["head"])
        selected = original.verify_lfs(baseline, baseline / "godot", args.expected_baseline)
        report["selected_runtimes"] = selected
        native_path = next(path for path in selected if "cybersand_native" in path)
        report["configuration_identity"] = {name: {
            "application_source": report["source"]["baseline" if name.startswith("main-") else "candidate"]["head"],
            "application_scope": "accepted-main legacy bridge" if name.startswith("main-") else "candidate owned-session source",
            "backend_sha256": build["runtime_sha256"] if name.endswith("repaired") or name == CUMULATIVE_CONFIGURATION else selected[build["runtime_path"]]["sha256"],
            "native_sha256": native_build["runtime_sha256"] if name == CUMULATIVE_CONFIGURATION else selected[native_path]["sha256"],
            "native_scope": "source-exact candidate" if name == CUMULATIVE_CONFIGURATION else "retained selected-runtime control"}
            for name in configurations}
        with tempfile.TemporaryDirectory(prefix="cybersand-production-matrix-") as temp:
            stages = {}
            report["staging"] = {}
            for name in configurations:
                destination = Path(temp) / name
                source = baseline if name.startswith("main-") else root
                cumulative = name == CUMULATIVE_CONFIGURATION
                report["staging"][name] = stage(source, destination, baseline, selected,
                                               name.endswith("repaired") or cumulative, build,
                                               native_build if cumulative else None)
                stages[name] = destination
                log = output / (name + "-import.log")
                with log.open("wb") as stream:
                    result = subprocess.run([str(engine), "--headless", "--audio-driver", "Dummy", "--path", str(destination / "godot"), "--editor", "--quit"], stdout=stream, stderr=subprocess.STDOUT, timeout=600)
                text = log.read_text(errors="replace")
                admission.require(result.returncode == 0 and "SCRIPT ERROR:" not in text and "ERROR:" not in text, "Staged project import failed: " + name)
            for block, name, profile, repeat in schedule(profiles, configurations, args.repetitions, args.ordering):
                remaining = deadline - time.monotonic()
                admission.require(remaining > 0, "Campaign wall budget exhausted")
                key = "w%d-%s" % (profile["workers"], profile["id"])
                directory = output / ("block-%02d-%s" % (block, name)) / ("w%d" % profile["workers"])
                directory.mkdir(parents=True, exist_ok=True)
                config = dict(profile, backend="legacy" if name.startswith("main-") else "owned")
                row = workloads.run(stages[name], engine, directory, config, repeat, min(180, remaining))
                row.update(configuration=name, profile_key=key, block=block, phase=profile["phase"], execution_ordinal=len(report["rows"]))
                report["rows"].append(row)
                write(summary, report)
                print(name, key, row["status"], flush=True)
            drift = {}
            for name, initial in report["staging"].items():
                final = project_inventory(stages[name])
                drift[name] = sorted(p for p in set(initial["inputs"]) | set(final) if initial["inputs"].get(p) != final.get(p))
            report["source_drift"] = drift
            report["pairs"] = summarize(report["rows"], profiles, configurations, args.repetitions)
            report["complete"] = len(report["rows"]) == report["expected_processes"] and not any(drift.values())
            report["ok"] = report["complete"] and all(p["all_pass"] and p["all_traces_exact"] for p in report["pairs"].values())
    except (Exception, SystemExit) as error:
        report["error"] = type(error).__name__ + ": " + str(error)
    finally:
        report["host_after"] = host_context()
        write(summary, report)
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
