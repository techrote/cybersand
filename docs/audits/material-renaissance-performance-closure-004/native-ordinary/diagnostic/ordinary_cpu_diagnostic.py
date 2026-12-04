#!/usr/bin/env python3
"""Fixed separate CPU/resource diagnostic; never an admission campaign.

The original benchmark stays byte-frozen. An additive driver samples Linux
resources outside its unchanged World::tick timer. Normal/observer links share
identical native objects; one separately labelled build enables the existing
candidate native work profile. Every original process and failure is retained.
"""
from __future__ import annotations
import argparse
import datetime as dt
import hashlib
import io
import json
import math
import os
from pathlib import Path
import platform
import resource
import signal
import shutil
import socket
import statistics
import subprocess
import tarfile
import time

CONTROL = "2e8d81dd9510657e537e52a6e9e493e9576bf89c"
CANDIDATE = "382be4d1f4459edb1d66ae48d7010be0e64c6ec6"
IDENTITIES = {
    "control": {"commit": CONTROL, "tree": "9a4b712956c51bed0d918cc4e8acac57206ab904", "native_tree": "9524c70a9132985a7db26e02bb53ba4d8b85cd34"},
    "candidate": {"commit": CANDIDATE, "tree": "baa6053d24f0122d42e41c987097c6cd8d16e65f", "native_tree": "bf04ffc31c14ec527df702a58805d7e6553e0f9d"}}
APPARATUS = "native/bench/material_renaissance.cpp"
APPARATUS_SHA = "48d2030ae7fc59c85044c38077bad2a6323c85cd3f7c20269f95d92e489692e3"
CORE = ("world", "material_rules", "scheduler_geometry", "settled_world_discovery")
FLAGS = ("-std=c++20", "-O2", "-pthread", "-Inative/include")
RESOURCE_KEYS = ("process_voluntary_switches", "process_involuntary_switches", "process_minor_faults", "process_major_faults",
                 "caller_voluntary_switches", "caller_involuntary_switches", "caller_minor_faults", "caller_major_faults")
SEMANTICS = ("setup_tuple_digest", "final_tuple_digest", "visited_cells", "moved_cells", "scheduled_cores", "water_quantity",
             "mean_active_blocks", "maximum_active_blocks", "resident_chunks", "zero_work_ticks", "living_cells", "nano_cells")
HERE = Path(__file__).resolve().parent

def require(ok, reason):
    if not ok: raise ValueError("ordinary CPU diagnostic: " + reason)

def sha(path):
    with Path(path).open("rb") as stream: return hashlib.file_digest(stream, "sha256").hexdigest()

def save(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    require(not path.exists(), "immutable output already exists: " + str(path))
    path.write_text(json.dumps(value, indent=2, sort_keys=True, allow_nan=False) + "\n")

def load(path): return json.loads(path.read_text())

def git(repo, *args): return subprocess.check_output(["git", "-C", str(repo), *args], timeout=120)

def environment():
    result = dict(os.environ)
    for key in ("CPATH", "C_INCLUDE_PATH", "CPLUS_INCLUDE_PATH", "LIBRARY_PATH", "LD_PRELOAD", "LD_LIBRARY_PATH"):
        result.pop(key, None)
    result["LC_ALL"] = "C"
    return result

def host():
    observed = {"observed_utc": dt.datetime.now(dt.timezone.utc).isoformat(), "platform": platform.platform(), "machine": platform.machine(), "hostname": socket.gethostname(),
                "logical_cpus": os.cpu_count(), "affinity": sorted(os.sched_getaffinity(0))}
    try:
        observed["cpu_model"] = next(line.split(":", 1)[1].strip() for line in Path("/proc/cpuinfo").read_text().splitlines()
                                     if line.startswith("model name"))
    except (OSError, StopIteration): observed["cpu_model"] = "unavailable"
    observed["resource_context"] = {}
    for name in ("/proc/self/cgroup", "/sys/fs/cgroup/cpu.max", "/sys/fs/cgroup/cpu.stat", "/sys/fs/cgroup/cpu.pressure",
                 "/proc/pressure/cpu", "/proc/loadavg", "/proc/sys/kernel/perf_event_paranoid"):
        try: observed["resource_context"][name] = {"status": "observed", "text": Path(name).read_text()[:65536]}
        except OSError as error: observed["resource_context"][name] = {"status": "unavailable", "reason": str(error)}
    return observed

def schedule():
    result = []
    comparisons = (("source-cpu", "control-cpu", "candidate-cpu", 2),
                   ("control-observer-effect", "control-plain", "control-cpu", 1),
                   ("candidate-observer-effect", "candidate-plain", "candidate-cpu", 1),
                   ("candidate-profile-effect", "candidate-cpu", "candidate-profile", 1))
    for workers in (4, 1):
        for comparison, first, second, blocks in comparisons:
            for block in range(blocks):
                order = (first, second, second, first) if block % 2 == 0 else (second, first, first, second)
                for position, variant in enumerate(order):
                    result.append({"index": len(result), "comparison": comparison, "workers": workers,
                                   "block": block, "position": position, "variant": variant})
    require(len(result) == 40, "fixed diagnostic population changed")
    return result

def campaign():
    value = load(HERE / "campaign-registration.json")
    require(value["allocations"] == [1, 2, 3, 4] and value["sources"] == IDENTITIES and value["schedule"] == schedule() and
            value["scene"] == "active_liquids" and value["side"] == 512 and value["seed"] == 807 and
            value["warmup_ticks"] == 32 and value["measured_ticks"] == 128 and value["redraw_allowed"] is False and
            value["production_admission_eligible"] is False, "committed diagnostic registration changed")
    return value

def screen(args):
    campaign();require(os.getenv("GITHUB_RUN_ATTEMPT", "1") == "1", "diagnostic host allocations cannot be redrawn")
    hardware = host()
    value = {"schema": "cybersand.material-closure.ordinary-cpu-host.v1", "candidate": CANDIDATE, "control": CONTROL,
        "allocation": args.allocation, "hardware": hardware, "campaign_registration_sha256": sha(HERE / "campaign-registration.json"),
        "supported_amd_host": hardware["cpu_model"].startswith("AMD ") and hardware["machine"] == "x86_64" and len(hardware["affinity"]) >= 4,
        "workflow_source": os.getenv("GITHUB_SHA", "local"), "workflow_run_id": os.getenv("GITHUB_RUN_ID", "local"),
        "workflow_attempt": os.getenv("GITHUB_RUN_ATTEMPT", "local"), "production_admission_eligible": False,
        "physical_owner_acceptance": False}
    save(args.output / "host-screen.json", value)
    return value

def replace_once(text, original, replacement):
    require(text.count(original) == 1, "original diagnostic insertion anchor changed")
    return text.replace(original, replacement)

def observer_driver(raw):
    require(hashlib.sha256(raw).hexdigest() == APPARATUS_SHA, "original benchmark bytes changed")
    text = replace_once(raw.decode(), '#include "cybersand/sha256.hpp"',
                        '#include "cybersand/sha256.hpp"\n#include "ordinary_cpu_probe.hpp"')
    text = replace_once(text, "        const auto options = parse(argc, argv);",
        "        const auto options = parse(argc, argv);\n        const auto probe_calibration = ordinary_cpu_probe::calibration();")
    text = replace_once(text, "        timings.reserve(static_cast<std::size_t>(options.ticks));",
        "        timings.reserve(static_cast<std::size_t>(options.ticks));\n"
        "        std::vector<ordinary_cpu_probe::Sample> probe_rows;\n"
        "        probe_rows.reserve(static_cast<std::size_t>(options.ticks));")
    timer = ("            const auto begin = Clock::now();\n            const auto result = world.tick();\n"
        "            timings.push_back(std::chrono::duration<double, std::milli>(Clock::now() - begin).count());")
    text = replace_once(text, timer,
        "            const auto probe_before = ordinary_cpu_probe::snapshot();\n" + timer + "\n"
        "            const auto probe_after = ordinary_cpu_probe::snapshot();\n"
        "            probe_rows.push_back(ordinary_cpu_probe::observe(probe_before, probe_after, result, timings.back()));")
    ending = r'        std::cout << "]}\n";'
    text = replace_once(text, ending, ending + "\n        ordinary_cpu_probe::print(probe_calibration, probe_rows);")
    require(text.count(timer) == 1, "native timing boundary changed")
    return text.encode()

def prepare(args):
    registered_campaign = campaign()
    require(not (args.output / "registration.json").exists(), "diagnostic already registered")
    recorded = load(args.output / "host-screen.json") if (args.output / "host-screen.json").exists() else screen(args)
    require(recorded["allocation"] == args.allocation and recorded["candidate"] == CANDIDATE and recorded["control"] == CONTROL and
            recorded["campaign_registration_sha256"] == sha(HERE / "campaign-registration.json"), "host screen belongs to another registration")
    require(recorded["supported_amd_host"] or args.allow_non_amd, "actual non-AMD host is unsupported for AMD attribution")
    actual = host()
    require(all(actual[k] == recorded["hardware"][k] for k in ("cpu_model", "machine", "hostname", "affinity")), "host changed after screen")
    require(len(args.cpus) == 4 and len(set(args.cpus)) == 4 and set(args.cpus) <= set(actual["affinity"]), "choose exactly four available CPUs")
    compiler = shutil.which(args.compiler);require(compiler is not None, "requested compiler unavailable")
    compiler_major = subprocess.check_output([compiler, "-dumpversion"], text=True).strip().split(".")[0]
    require(not recorded["supported_amd_host"] or compiler_major == "13", "hosted AMD diagnostic requires the registered GCC13 toolchain")
    raw = git(args.repository, "show", CANDIDATE + ":" + APPARATUS)
    driver = observer_driver(raw);header = (HERE / "ordinary_cpu_probe.hpp").read_bytes();sources = {}
    originals = args.output / "diagnostic-source";originals.mkdir()
    for filename in ("ordinary_cpu_diagnostic.py", "ordinary_cpu_probe.hpp", "campaign-registration.json"):
        shutil.copyfile(HERE / filename, originals / filename)
    for role, identity in IDENTITIES.items():
        ref = identity["commit"]
        require(git(args.repository, "rev-parse", ref + "^{tree}").decode().strip() == identity["tree"] and
                git(args.repository, "rev-parse", ref + ":native").decode().strip() == identity["native_tree"], "frozen source identity differs")
        archive = git(args.repository, "archive", ref, "native/include", "native/src")
        destination = args.output / "sources" / role;destination.mkdir(parents=True)
        with tarfile.open(fileobj=io.BytesIO(archive)) as source_archive:
            require(all(m.isdir() or m.isfile() for m in source_archive), "native archive contains alias")
            source_archive.extractall(destination, filter="data")
        inputs = {p.relative_to(destination).as_posix(): sha(p) for p in sorted(destination.rglob("*")) if p.is_file()}
        bench = destination / "native/bench";bench.mkdir()
        (bench / "material_renaissance.cpp").write_bytes(raw)
        (bench / "material_renaissance_cpu_probe.cpp").write_bytes(driver)
        (bench / "ordinary_cpu_probe.hpp").write_bytes(header)
        sources[role] = {**identity, "native_inputs": inputs, "git_archive_sha256": hashlib.sha256(archive).hexdigest()}
    value = {**registered_campaign, "schema": "cybersand.material-closure.ordinary-cpu-registration.v1",
        "created_utc": dt.datetime.now(dt.timezone.utc).isoformat(), "sources": sources,
        "campaign_registration_sha256": sha(HERE / "campaign-registration.json"), "host_screen_sha256": sha(args.output / "host-screen.json"),
        "compiler": compiler, "compiler_sha256": sha(compiler), "compiler_major": compiler_major,
        "compiler_version": subprocess.check_output([compiler, "--version"], text=True),
        "flags": list(FLAGS), "cpus": args.cpus, "allocation": args.allocation, "diagnostic_script_sha256": sha(Path(__file__)),
        "probe_header_sha256": hashlib.sha256(header).hexdigest(), "original_apparatus_sha256": APPARATUS_SHA,
        "observer_driver_sha256": hashlib.sha256(driver).hexdigest(), "allow_non_amd": args.allow_non_amd}
    save(args.output / "registration.json", value)
    return value

def checked_registration(args, check_compiler=True):
    value = load(args.output / "registration.json");campaign()
    require(value["diagnostic_script_sha256"] == sha(Path(__file__)) and value["probe_header_sha256"] == sha(HERE / "ordinary_cpu_probe.hpp") and
            value["campaign_registration_sha256"] == sha(HERE / "campaign-registration.json"), "registered diagnostic source changed")
    require((not check_compiler or value["compiler_sha256"] == sha(value["compiler"])) and value["schedule"] == schedule(), "compiler or population changed")
    require(value["host_screen_sha256"] == sha(args.output / "host-screen.json") and
            load(args.output / "host-screen.json")["allocation"] == value["allocation"], "original host screen changed")
    for filename in ("ordinary_cpu_diagnostic.py", "ordinary_cpu_probe.hpp", "campaign-registration.json"):
        require(sha(args.output / "diagnostic-source" / filename) == sha(HERE / filename), "retained diagnostic source changed")
    for role in IDENTITIES:
        root = args.output / "sources" / role
        require(all(value["sources"][role][key] == expected for key, expected in IDENTITIES[role].items()), "expected native source changed")
        raw = git(args.repository, "archive", IDENTITIES[role]["commit"], "native/include", "native/src")
        with tarfile.open(fileobj=io.BytesIO(raw)) as archive:
            expected_inputs = {item.name: hashlib.sha256(archive.extractfile(item).read()).hexdigest() for item in archive if item.isfile()}
        actual = {p.relative_to(root).as_posix(): sha(p) for part in ("native/include", "native/src") for p in sorted((root / part).rglob("*")) if p.is_file()}
        require(actual == value["sources"][role]["native_inputs"] == expected_inputs, "native source inventory changed")
        for name, digest in (("material_renaissance.cpp", APPARATUS_SHA), ("material_renaissance_cpu_probe.cpp", value["observer_driver_sha256"]),
                             ("ordinary_cpu_probe.hpp", value["probe_header_sha256"])):
            require(sha(root / "native/bench" / name) == digest, "diagnostic driver changed")
    return value

def invoke(command, cwd, log, timeout):
    start = time.monotonic();started_utc = dt.datetime.now(dt.timezone.utc).isoformat();require(not log.exists(), "original process log exists")
    with log.open("xb") as stream:
        try:
            process = subprocess.Popen(command, cwd=cwd, env=environment(), stdout=stream, stderr=subprocess.STDOUT, start_new_session=True)
            try: code = process.wait(timeout=timeout);timed_out = False
            except subprocess.TimeoutExpired: os.killpg(process.pid, signal.SIGKILL);process.wait();code = None;timed_out = True
            result = {"returncode": code, "timed_out": timed_out, "process_id": process.pid}
        except OSError as error: result = {"returncode": None, "timed_out": False, "error": str(error)}
    result.update(command=command, cwd=str(cwd), elapsed_seconds=time.monotonic() - start, timeout_seconds=timeout,
                  started_utc=started_utc, finished_utc=dt.datetime.now(dt.timezone.utc).isoformat(), log_sha256=sha(log))
    save(log.with_suffix(".process.json"), result)
    require(result["returncode"] == 0 and not result["timed_out"], "process failed; original log retained: " + str(log))
    return result

def build(args):
    registration = checked_registration(args);require(not (args.output / "builds.json").exists(), "builds already sealed")
    builds = {}
    for group, role, profile in (("control", "control", False), ("candidate", "candidate", False), ("candidate-profile", "candidate", True)):
        root = args.output / "sources" / role;output = args.output / "build" / group;output.mkdir(parents=True)
        flags = [*FLAGS, *(["-DCYBERSAND_NATIVE_WORK_PROFILE=1"] if profile else [])];objects = [];processes = []
        for name in CORE:
            target = output / (name + ".o")
            command = [registration["compiler"], *flags, "-c", "native/src/" + name + ".cpp", "-o", str(target)]
            processes.append(invoke(command, root, output / (name + ".log"), 1800));objects.append(target)
        variants = (("candidate-profile", "material_renaissance_cpu_probe.cpp"),) if profile else (
            (role + "-plain", "material_renaissance.cpp"), (role + "-cpu", "material_renaissance_cpu_probe.cpp"))
        object_hashes = {p.name: sha(p) for p in objects}
        for variant, driver in variants:
            binary = output / variant
            process = invoke([registration["compiler"], *flags, *map(str, objects), "native/bench/" + driver, "-o", str(binary)],
                             root, output / (variant + ".link.log"), 1800)
            require(object_hashes == {p.name: sha(p) for p in objects}, "link changed native objects")
            builds[variant] = {"source": registration["sources"][role], "profile_enabled": profile, "flags": flags,
                "native_objects_sha256": object_hashes, "native_compile_processes": processes, "link": process,
                "binary": str(binary), "binary_sha256": sha(binary), "binary_bytes": binary.stat().st_size}
    save(args.output / "builds.json", builds)
    return {"status": "built-not-executed", "binaries": len(builds), "production_admission_eligible": False}

def percentile(values, fraction): return sorted(values)[math.ceil(len(values) * fraction) - 1]

def validate(native, row, probe, cpus):
    expected = {"scene": "active_liquids", "side": 512, "workers": row["workers"], "seed": 807,
                "warmup_ticks": 32, "semantic_ticks": 128, "first_tick": 32, "last_tick": 160}
    require(all(native.get(k) == v for k, v in expected.items()) and native.get("observed_workers") == row["workers"],
            "original fixture/interval/worker population changed")
    values = native["tick_ms"]
    require(len(values) == 128 and all(type(v) in (int, float) and math.isfinite(v) and v > 0 for v in values), "native intervals incomplete")
    total = math.fsum(values)
    for key, actual in {"elapsed_ms": total, "ticks_per_second": 128000 / total, "median_tick_ms": percentile(values, .5),
                        "p95_tick_ms": percentile(values, .95), "p99_tick_ms": percentile(values, .99), "maximum_tick_ms": max(values)}.items():
        require(math.isclose(native[key], actual, rel_tol=1e-9, abs_tol=1e-9), "native timing reduction differs")
    if probe is None:
        require(row["variant"].endswith("-plain"), "observer result absent")
        return
    require(probe.get("production_timing") is False and probe.get("worker_wait_time_available") is False and
            probe.get("actual_cpu_affinity") == sorted(cpus) and type(probe.get("process_id")) is int and
            probe["process_id"] > 0 and probe.get("caller_thread_id") == probe["process_id"] and
            len(probe["rows"]) == 128 and len(probe["calibration_before_world_construction"]) == 256,
            "resource observation population incomplete")
    for item in [*probe["rows"], *probe["calibration_before_world_construction"]]:
        before, after = item["before"], item["after"]
        require(before["begin_ns"] <= before["end_ns"] <= after["begin_ns"] <= after["end_ns"], "resource clock order differs")
        require(item["bracket_elapsed_ns"] == after["end_ns"] - before["begin_ns"], "observer bracket differs")
        for key in ("process_cpu_ns", "caller_thread_cpu_ns", *RESOURCE_KEYS):
            require(all(type(record[key]) is int for record in (item, before, after)) and
                    item[key] == after[key] - before[key] >= 0, "raw resource deltas differ")
    for tick, item in enumerate(probe["rows"], 33):
        require(item["tick"] == tick and abs(item["native_ns"] - values[tick - 33] * 1000000) < 1.1, "probe/native interval differs")
        require(sum(item["phase_jobs"]) == item["scheduled_cores"] and item["native_ns"] <= item["bracket_elapsed_ns"], "work/enclosure differs")
        work = item["native_work_profile"]
        require((work is not None) == (row["variant"] == "candidate-profile"), "profile mode changed")
        if work is not None:
            require(work["execute_ns"] == sum(work["phase_execute_ns"]) and work["job_sum_ns"] >= work["job_max_ns"] and
                    work["scanned_cells"] >= item["visited_cells"] and work["botanical_visits"] == 0 and
                    work["epoch_clear_cells"] == 0, "existing phase accounting or ordinary eligibility differs")
    for key in ("visited_cells", "moved_cells", "scheduled_cores"):
        require(sum(item[key] for item in probe["rows"]) == native[key], "per-tick work differs from original total")

def execute(args):
    registration = checked_registration(args);builds = load(args.output / "builds.json")
    require(not (args.output / "executions.jsonl").exists(), "fixed population already began; no redraw")
    current = host();recorded = load(args.output / "host-screen.json")["hardware"]
    require(all(current[k] == recorded[k] for k in ("cpu_model", "machine", "hostname", "affinity")), "host changed before execution")
    execution_root = args.output / "executions";execution_root.mkdir()
    with (args.output / "executions.jsonl").open("x") as ledger:
        for row in registration["schedule"]:
            entry = dict(row, status="running", host_before=host())
            selected = builds[row["variant"]];binary = Path(selected["binary"])
            require(sha(binary) == selected["binary_sha256"], "actual diagnostic binary changed")
            stem = f"{row['index']:03d}-{row['comparison']}-w{row['workers']}-{row['variant']}"
            command = ["taskset", "-c", ",".join(map(str, registration["cpus"])), str(binary), "--scene", "active_liquids",
                       "--size", "512", "--workers", str(row["workers"]), "--warmup", "32", "--ticks", "128", "--seed", "807"]
            before = resource.getrusage(resource.RUSAGE_CHILDREN)
            try:
                entry["process"] = invoke(command, args.output, execution_root / (stem + ".log"), 120)
                lines = (execution_root / (stem + ".log")).read_text().splitlines()
                require(len(lines) == (1 if row["variant"].endswith("-plain") else 2), "unexpected native/diagnostic output")
                native = json.loads(lines[0]);probe = None
                if len(lines) == 2:
                    require(lines[1].startswith("ORDINARY_CPU_DIAGNOSTIC "), "diagnostic marker missing")
                    probe = json.loads(lines[1].removeprefix("ORDINARY_CPU_DIAGNOSTIC "))
                validate(native, row, probe, registration["cpus"])
                if probe is not None: require(probe["process_id"] == entry["process"]["process_id"], "resource samples belong to another process")
                save(execution_root / (stem + ".native.json"), native)
                if probe is not None: save(execution_root / (stem + ".probe.json"), probe)
                entry.update(status="completed", native_receipt=stem + ".native.json", native_receipt_sha256=sha(execution_root / (stem + ".native.json")),
                             probe_receipt=stem + ".probe.json" if probe is not None else None)
                if probe is not None: entry["probe_receipt_sha256"] = sha(execution_root / (stem + ".probe.json"))
            except Exception as error: entry.update(status="failed", reason=str(error))
            after = resource.getrusage(resource.RUSAGE_CHILDREN)
            entry.update(whole_child_cpu_seconds=(after.ru_utime + after.ru_stime) - (before.ru_utime + before.ru_stime),
                         whole_child_cpu_scope="Includes setup, warmup, output and teardown; never per-tick CPU", host_after=host())
            ledger.write(json.dumps(entry, sort_keys=True, allow_nan=False) + "\n");ledger.flush()
    return reduce(args)

def reduce(args):
    registration = checked_registration(args, check_compiler=False);builds = load(args.output / "builds.json")
    rows = [json.loads(line) for line in (args.output / "executions.jsonl").read_text().splitlines()]
    require(len(rows) == 40 and [{k: row[k] for k in plan} for row, plan in zip(rows, registration["schedule"])] == registration["schedule"] and
            all(row["status"] == "completed" for row in rows), "fixed original population incomplete or failed")
    reference = {};per_tick = {};enriched = []
    for row in rows:
        directory = args.output / "executions";native_path = directory / row["native_receipt"]
        require(sha(native_path) == row["native_receipt_sha256"], "original native receipt changed")
        native = load(native_path);probe = None
        if row["probe_receipt"]:
            probe_path = directory / row["probe_receipt"]
            require(sha(probe_path) == row["probe_receipt_sha256"], "original probe receipt changed")
            probe = load(probe_path)
        stem = row["native_receipt"].removesuffix(".native.json")
        original_process = load(directory / (stem + ".process.json"))
        require(original_process == row["process"] and original_process["returncode"] == 0 and
                original_process["timed_out"] is False and original_process["timeout_seconds"] == 120 and
                type(original_process["process_id"]) is int and original_process["process_id"] > 0 and
                sha(directory / (stem + ".log")) == original_process["log_sha256"], "original execution receipt/log differs")
        original_binary = builds[row["variant"]]["binary"]
        require(original_process["command"] == ["taskset", "-c", ",".join(map(str, registration["cpus"])), original_binary,
                "--scene", "active_liquids", "--size", "512", "--workers", str(row["workers"]), "--warmup", "32",
                "--ticks", "128", "--seed", "807"] and original_process["cwd"] == str(Path(original_binary).parents[2]),
                "actual invocation or original fixture command differs")
        original_lines = (directory / (stem + ".log")).read_text().splitlines()
        require(len(original_lines) == (1 if probe is None else 2) and json.loads(original_lines[0]) == native and
                (probe is None or (original_lines[1].startswith("ORDINARY_CPU_DIAGNOSTIC ") and
                 json.loads(original_lines[1].removeprefix("ORDINARY_CPU_DIAGNOSTIC ")) == probe)), "derived records differ from actual stdout")
        validate(native, row, probe, registration["cpus"])
        if probe is not None: require(probe["process_id"] == row["process"]["process_id"], "resource samples belong to another process")
        semantics = {key: native[key] for key in SEMANTICS}
        reference.setdefault(row["workers"], semantics)
        require(reference[row["workers"]] == semantics, "source/mode/repeat state or aggregate work differs")
        observation = {"index": row["index"], "workers": row["workers"], "comparison": row["comparison"], "variant": row["variant"],
            "elapsed_ms": native["elapsed_ms"], "p50_ms": native["median_tick_ms"], "p99_ms": native["p99_tick_ms"],
            "whole_child_cpu_seconds": row["whole_child_cpu_seconds"]}
        if probe is not None:
            work = [{key: item[key] for key in ("tick", "visited_cells", "moved_cells", "active_blocks", "scheduled_cores", "phase_jobs")}
                    for item in probe["rows"]]
            per_tick.setdefault(row["workers"], work);require(per_tick[row["workers"]] == work, "per-tick counted work differs")
            observation["resource_totals"] = {key: sum(item[key] for item in probe["rows"])
                for key in ("process_cpu_ns", "caller_thread_cpu_ns", "bracket_elapsed_ns", *RESOURCE_KEYS)}
            observation["largest_elapsed_intervals"] = sorted(probe["rows"], key=lambda item: item["native_ns"], reverse=True)[:8]
            observation["post_warmup_windows"] = []
            for start in (0, 32, 64, 96):
                window = probe["rows"][start:start + 32]
                values = {key: sum(item[key] for item in window) for key in ("native_ns", "process_cpu_ns", "caller_thread_cpu_ns", *RESOURCE_KEYS)}
                observation["post_warmup_windows"].append({"first_tick": 33 + start, "last_tick": 64 + start, **values,
                    "elapsed_minus_process_cpu_ns": values["native_ns"] - values["process_cpu_ns"],
                    "elapsed_minus_caller_cpu_ns": values["native_ns"] - values["caller_thread_cpu_ns"],
                    "residual_scope": "Arithmetic differences include probe overhead/concurrency; neither is a worker-wait measurement"})
            observation["calibration"] = {key: {"p50": percentile([item[key] for item in probe["calibration_before_world_construction"]], .5),
                    "p95": percentile([item[key] for item in probe["calibration_before_world_construction"]], .95),
                    "maximum": max(item[key] for item in probe["calibration_before_world_construction"])}
                for key in ("process_cpu_ns", "caller_thread_cpu_ns", "bracket_elapsed_ns")}
            if row["variant"] == "candidate-profile":
                columns = probe["rows"][0]["native_work_profile"]
                observation["profile_totals"] = {key: sum(item["native_work_profile"][key] for item in probe["rows"])
                                                  for key in columns if key != "phase_execute_ns"}
                observation["phase_execute_ns"] = [sum(item["native_work_profile"]["phase_execute_ns"][i] for item in probe["rows"]) for i in range(4)]
        enriched.append(observation)
    groups = []
    for workers in (4, 1):
        for comparison in ("source-cpu", "control-observer-effect", "candidate-observer-effect", "candidate-profile-effect"):
            selected = [row for row in enriched if row["workers"] == workers and row["comparison"] == comparison]
            variants = list(dict.fromkeys(row["variant"] for row in selected));by_variant = {}
            for variant in variants:
                population = [row for row in selected if row["variant"] == variant]
                reduced = {key: statistics.median(row[key] for row in population) for key in ("elapsed_ms", "p50_ms", "p99_ms", "whole_child_cpu_seconds")}
                reduced.update(processes=len(population), indices=[row["index"] for row in population])
                if "resource_totals" in population[0]:
                    reduced["resource_medians"] = {key: statistics.median(row["resource_totals"][key] for row in population)
                                                   for key in population[0]["resource_totals"]}
                by_variant[variant] = reduced
            first, second = variants
            groups.append({"workers": workers, "comparison": comparison, "variants": by_variant,
                "ratio_order": {"numerator": second, "denominator": first}, "elapsed_ratio": by_variant[second]["elapsed_ms"] / by_variant[first]["elapsed_ms"],
                "whole_child_cpu_ratio": by_variant[second]["whole_child_cpu_seconds"] / by_variant[first]["whole_child_cpu_seconds"],
                "process_cpu_ratio": (by_variant[second]["resource_medians"]["process_cpu_ns"] / by_variant[first]["resource_medians"]["process_cpu_ns"])
                    if all("resource_medians" in by_variant[v] for v in variants) else None,
                "scope": "Descriptive fixed diagnostic comparison; no admission threshold or replacement"})
    require(reference[1] == reference[4], "worker-count state/aggregate work differs")
    for variant, built in builds.items():
        group = "candidate-profile" if variant == "candidate-profile" else variant.split("-")[0]
        directory = args.output / "build" / group
        require(sha(directory / variant) == built["binary_sha256"] and (directory / variant).stat().st_size == built["binary_bytes"],
                "retained executable changed")
        require({name + ".o": sha(directory / (name + ".o")) for name in CORE} == built["native_objects_sha256"], "retained native objects changed")
        role = "control" if variant.startswith("control-") else "candidate"
        flags = [*FLAGS, *(["-DCYBERSAND_NATIVE_WORK_PROFILE=1"] if variant == "candidate-profile" else [])]
        require(built["source"] == registration["sources"][role] and built["flags"] == flags and
                built["profile_enabled"] is (variant == "candidate-profile"), "original build source/profile differs")
        original_directory = Path(built["binary"]).parent
        original_stage = original_directory.parent.parent / "sources" / role
        for name, process in zip(CORE, built["native_compile_processes"], strict=True):
            require(process == load(directory / (name + ".process.json")) and process["returncode"] == 0 and
                    process["timed_out"] is False and process["cwd"] == str(original_stage) and
                    process["command"] == [registration["compiler"], *flags, "-c", "native/src/" + name + ".cpp", "-o", str(original_directory / (name + ".o"))] and
                    process["log_sha256"] == sha(directory / (name + ".log")), "original native build process differs")
        driver = "material_renaissance.cpp" if variant.endswith("-plain") else "material_renaissance_cpu_probe.cpp"
        link = built["link"]
        require(link == load(directory / (variant + ".link.process.json")) and link["returncode"] == 0 and link["timed_out"] is False and
                link["command"] == [registration["compiler"], *flags, *[str(original_directory / (name + ".o")) for name in CORE],
                                    "native/bench/" + driver, "-o", built["binary"]] and link["cwd"] == str(original_stage) and
                link["log_sha256"] == sha(directory / (variant + ".link.log")), "original link process differs")
    result = {"schema": "cybersand.material-closure.ordinary-cpu-review.v1", "status": "completed",
        "sources": {role: registration["sources"][role]["commit"] for role in IDENTITIES}, "registration_sha256": sha(args.output / "registration.json"),
        "host_screen_sha256": sha(args.output / "host-screen.json"), "executions_sha256": sha(args.output / "executions.jsonl"),
        "processes": 40, "native_intervals": 5120, "state_and_aggregate_work_equal": True,
        "per_tick_work_equal_across_diagnostic_sources_and_modes": True, "groups": groups, "process_observations": enriched,
        "production_admission_eligible": False, "prior_Q_R_failures_retained": True, "physical_owner_acceptance": False,
        "limitations": registration["limitations"]}
    save(args.review_output.resolve() if args.review_output else args.output / "review.json", result)
    return result

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("screen", "prepare", "build", "run", "reduce"))
    parser.add_argument("--repository", type=Path, required=True);parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--compiler", default="g++-13");parser.add_argument("--cpus", default="0,1,2,3")
    parser.add_argument("--allocation", type=int, choices=(1, 2, 3, 4), default=1);parser.add_argument("--allow-non-amd", action="store_true")
    parser.add_argument("--review-output", type=Path, help="Fresh independent replay output; never overwrite the original review")
    args = parser.parse_args();args.repository = args.repository.resolve();args.output = args.output.resolve()
    args.cpus = [int(value) for value in args.cpus.split(",")]
    try: result = {"screen": screen, "prepare": prepare, "build": build, "run": execute, "reduce": reduce}[args.mode](args)
    except Exception as error:
        failure = args.output / ("failure-" + args.mode + ".json")
        if not failure.exists(): save(failure, {"status": "failed", "mode": args.mode, "error": str(error), "production_admission_eligible": False})
        raise
    print(json.dumps({key: result[key] for key in ("status", "supported_amd_host", "processes", "binaries", "production_admission_eligible") if key in result}))

if __name__ == "__main__": main()
