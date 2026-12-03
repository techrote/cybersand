"""New full 1200-second continuous actor-workshop registration and strict reader.

Historical external driver bytes are unavailable. No byte equivalence, matched
performance, physical display or shorter-run substitution is claimed.
"""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
import hashlib
import io
import json
import math
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import urllib.request

import common as c

sys.path.insert(0, str(c.ROOT / "tools/ci"))
import execution_policy

BASELINE = "8f44c4fda235bdf9b845cc4792b37e524d078694"
BRANCH = "specialist/workbench-production-002-netgraph"
HISTORICAL_REGISTRATION = "694c20fdedad7683856c534b3c64ff5c68603a0d03edb427635499381faf04fa"
REQUEST = ".github/workbench-netgraph-continuous-run.json"
SCRIPT = "godot/tests/observe_workbench_netgraph_continuous.gd"
MIN_AVAILABLE = 2 * 1024**3
PHASES = [{"mode": "laboratory", "seconds": 720}, {"mode": "off", "seconds": 120}, {"mode": "compact", "seconds": 360}]
SETUP_SHA256 = "18314645b21ec2e990cd5117bdc06ae779093a1f5c08e39818dda490ab654c3e"
SETTINGS = {"frame_cap": 60, "native_workers_requested": 2, "native_pixel_target_hz": 60,
            "native_sample_wake": True, "physics_ticks_per_second": 60,
            "rapier_waits_for_native_sample": True, "material_target_hz": 60,
            "extent": [1024, 512], "actors": 6, "bodies": 24, "blueprint": False,
            "viewport": [1280, 800], "camera_mode": 2}
PINNED_INPUTS = ("godot/tests/measure_workbench_netgraph.gd", "godot/scripts/workbench_setup.gd",
                 "tools/wb_ergonomics/common.py", "tools/wb_ergonomics/setup_engine.py", "tools/pubpres_mainline/common.py")
COUNTERS = ("processing_calls", "sampling_calls", "presentation_calls", "draw_calls", "processing_cpu_usec",
            "sampling_cpu_usec", "presentation_cpu_usec", "draw_submission_cpu_usec", "acquisition_wall_usec", "model_wall_usec")
ENGINE_SHA256 = "f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75"
ENGINE_ARCHIVE_SHA256 = "0b1a6c54c2c619c12e169fe9241edda4b81080b519451cec2984bf0d2c6cb73c"
OWNER_FIELDS = {"times_usec", "frame_peak_ms", "native_steps_per_second", "material_publications_per_second"}
READER = "tools/wb_ergonomics/continuous.py"
MATERIALIZED = {c.NATIVE["linux"], c.RAPIER["linux"], "godot/tools/gentek_reciprocal"}

def reject_nonfinite(value):
    raise ValueError("Nonfinite JSON value: " + value)

def read_json(path):
    return json.loads(Path(path).read_bytes(), parse_constant=reject_nonfinite)

def inventory_hash(value):
    return hashlib.sha256(json.dumps(value, sort_keys=True).encode()).hexdigest()

def committed_blobs(source, paths):
    """Read exact Git objects in one batch without checking out or copying them."""
    entries = []
    for entry in c.git(c.ROOT, "ls-tree", "-rz", "--full-tree", source, "--", *paths).split(b"\0"):
        if not entry: continue
        header, relative = entry.split(b"\t", 1)
        mode, kind, sha = header.split()
        c.need(mode in (b"100644", b"100755") and kind == b"blob", "Nonregular committed qualification input")
        entries.append((relative.decode(), sha))
    result = subprocess.run(["git", "-C", str(c.ROOT), "cat-file", "--batch"],
                            input=b"".join(sha + b"\n" for _, sha in entries),
                            stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=300, check=True)
    stream = io.BytesIO(result.stdout)
    blobs = {}
    for relative, expected_sha in entries:
        sha, kind, size = stream.readline().split()
        c.need(sha == expected_sha and kind == b"blob", "Unexpected committed-object response")
        content = stream.read(int(size))
        c.need(len(content) == int(size) and stream.read(1) == b"\n", "Truncated committed qualification input")
        blobs[relative] = content
    c.need(not stream.read(), "Extra committed-object response")
    return blobs

def source_contract(expected_source):
    """Authenticate replay declarations against the explicitly requested commit."""
    c.need(re.fullmatch(r"[0-9a-f]{40}", expected_source) is not None, "An exact expected source commit is required")
    c.git(c.ROOT, "merge-base", "--is-ancestor", BASELINE, expected_source)
    source = {"source_commit": expected_source,
              "source_tree": c.git(c.ROOT, "rev-parse", expected_source + "^{tree}").decode().strip()}
    blobs = committed_blobs(expected_source, ["godot", READER, REQUEST, *PINNED_INPUTS])
    c.need(SCRIPT in blobs and READER in blobs and REQUEST in blobs, "Requested source lacks the committed driver, reader or activation")
    request = validate_request(json.loads(blobs[REQUEST], parse_constant=reject_nonfinite))
    pins = {}
    for name in PINNED_INPUTS:
        c.need(blobs[name] == c.git(c.ROOT, "show", BASELINE + ":" + name), "Original application contract changed: " + name)
        pins[name] = hashlib.sha256(blobs[name]).hexdigest()
    runtime = {}
    manifests = (c.NATIVE_MANIFEST["linux"], "godot/addons/godot-rapier2d/runtime-provenance.linux.json")
    for name in manifests:
        c.need(blobs[name] == c.git(c.ROOT, "show", BASELINE + ":" + name), "Retained runtime manifest changed: " + name)
        manifest = json.loads(blobs[name])
        missing = [relative for relative in manifest["source_inputs"] if relative not in blobs]
        if missing: blobs.update(committed_blobs(expected_source, missing))
        for relative, expected in manifest["source_inputs"].items():
            c.need(hashlib.sha256(blobs[relative].replace(b"\r\n", b"\n")).hexdigest() == expected,
                   "Retained committed runtime input changed: " + relative)
        pointer = c.LFS.fullmatch(blobs[manifest["artifact"]])
        c.need(pointer and pointer[1].decode() == manifest["sha256"] and int(pointer[2]) == manifest["size"],
               "Retained committed runtime pointer changed")
        runtime[name] = {"manifest_sha256": hashlib.sha256(blobs[name]).hexdigest(), "artifact": manifest["artifact"],
                         "sha256": manifest["sha256"], "bytes": manifest["size"],
                         "build_commit": manifest.get("build_commit", manifest.get("source_commit")),
                         "unchanged_source_inputs": len(manifest["source_inputs"])}
    inventory = {}
    for name, content in blobs.items():
        if not name.startswith("godot/"): continue
        pointer = c.LFS.fullmatch(content) if name in MATERIALIZED else None
        if name in MATERIALIZED: c.need(pointer is not None, "Required materialized input lacks its committed LFS pointer")
        inventory[name] = {"sha256": pointer[1].decode() if pointer else hashlib.sha256(content).hexdigest(),
                           "bytes": int(pointer[2]) if pointer else len(content)}
    return {"source": source, "request": request, "original_contract_inputs_sha256": pins,
            "driver_sha256": hashlib.sha256(blobs[SCRIPT]).hexdigest(), "reader_sha256": hashlib.sha256(blobs[READER]).hexdigest(),
            "copied_inputs": inventory, "runtime": runtime}

def validate_request(request):
    c.need(isinstance(request, dict), "Explicit continuous request object is required")
    c.need(request == {"schema": "workbench-production-002-netgraph-continuous-run-v1",
                       "run_epoch": request.get("run_epoch"), "phases": PHASES,
                       "minimum_memavailable_bytes": MIN_AVAILABLE,
                       "scope": "new-full-1200-second-continuous-actor-workshop",
                       "historical_driver_byte_equivalence": False, "disposition": "Draft/HOLD"},
           "Continuous phase population or precondition changed")
    c.need(type(request["run_epoch"]) is int and 1 <= request["run_epoch"] <= 2, "Invalid bounded continuous request epoch")
    c.need(request["historical_driver_byte_equivalence"] is False, "Unavailable historical driver cannot be represented as recovered")
    c.need(type(request["minimum_memavailable_bytes"]) is int, "Memory threshold must use integer bytes")
    c.need(all(type(p["seconds"]) is int for p in request["phases"]), "Phase durations must be exact integers")
    return request

def memory_admission(text):
    matches = re.findall(r"^MemAvailable:\s+(\d+) kB\s*$", text, re.MULTILINE)
    c.need(len(matches) == 1, "A unique actual Linux MemAvailable observation is required")
    available = int(matches[0]) * 1024
    return {"observed_utc": datetime.now(timezone.utc).isoformat(), "metric": "Linux /proc/meminfo MemAvailable",
            "observed_bytes": available, "required_bytes": MIN_AVAILABLE, "passed": available >= MIN_AVAILABLE,
            "candidate_copy_started": False, "engine_started": False, "engine_phase_seconds": 0,
            "policy": "One pre-copy observation; no guard relaxation or polling for a favorable sample"}

def file_inventory(source):
    result = {}
    for encoded in c.git(source, "ls-tree", "-r", "-z", "--name-only", "HEAD", "godot").split(b"\0"):
        if not encoded: continue
        relative = encoded.decode()
        path = source / relative
        c.need(path.is_file() and not path.is_symlink(), "Missing/nonregular copied input: " + relative)
        result[relative] = {"sha256": c.digest(path), "bytes": path.stat().st_size}
    c.need(SCRIPT in result, "Commit the continuous driver before source-bound execution")
    return result

def verify_inventory(root, inventory):
    for relative, record in inventory.items():
        path = root / relative
        c.need(path.is_file() and not path.is_symlink() and path.stat().st_size == record["bytes"]
               and c.digest(path) == record["sha256"], "Copied immutable input differs: " + relative)

def copy_candidate_after_admission(source, destination, inventory, precondition):
    c.need(precondition["passed"] is True and precondition["observed_bytes"] >= MIN_AVAILABLE,
           "Original pre-copy memory threshold refused; no candidate copy or engine")
    c.need(not destination.exists(), "Use a fresh candidate directory")
    for relative in inventory:
        target = destination / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(source / relative, target)
    verify_inventory(destination, inventory)

def verify_data(data, identity, registration_sha):
    c.need(data["schema"] == "workbench-netgraph-continuous-v1" and data["source_commit"] == identity["source_commit"]
           and data["registration_sha256"] == registration_sha, "Continuous source or registration differs")
    c.need(data["historical_driver_byte_equivalence"] is False and data["completed"] is True
           and data["failures"] == [] and data["checks"] > 0, "Original continuous process is incomplete or failed")
    c.need(data["platform"] == "Linux" and data["display"] != "headless" and data["renderer"] == "opengl3"
           and data["engine"]["string"] == "4.7-stable (official)", "Platform, renderer or engine differs")
    c.need(data["setup_sha256"] == SETUP_SHA256 and data["settings"] == SETTINGS, "Original actor workshop or settings changed")
    warmup = data["warmup"]
    c.need(warmup["minimum_seconds"] == 60.0 and warmup["limit_usec"] == 300_000_000
           and 60_000_000 <= warmup["ended_usec"] - warmup["started_usec"] <= 300_000_000
           and warmup["owner_count"] == 96 and warmup["callback_count"] == 512, "Actual full-history warmup is absent")
    phases, rows = data["phases"], data["observations"]
    c.need(len(phases) == 3 and 6 <= len(rows) <= 128, "Continuous phase/record population differs")
    c.need(phases[0]["started_usec"] >= warmup["ended_usec"], "Timed Laboratory overlaps the declared warmup")
    generation, epoch = rows[0]["world_generation"], rows[0]["physical_epoch"]
    previous_time = previous_phase_end = -1
    chronological = []
    totals = []
    for index, (expected, phase) in enumerate(zip(PHASES, phases)):
        c.need(phase["index"] == index and phase["mode"] == expected["mode"] and phase["requested_seconds"] == expected["seconds"],
               "Phase order or duration was substituted")
        start, end = phase["started_usec"], phase["ended_usec"]
        c.need(start >= previous_phase_end and end - start == phase["elapsed_usec"]
               and end - start >= expected["seconds"] * 1_000_000 and phase["callbacks"] > 0
               and phase["missed_record_intervals"] == 0, "A full phase or ten-second interval was omitted")
        previous_phase_end = end
        current = [row for row in rows if row["phase"] == index]
        chronological.extend(current)
        c.need(current and current[0] == phase["start"] and current[-1] == phase["end"]
               and current[0]["kind"] == "start" and current[-1]["kind"] == "end", "Phase boundary observations differ")
        c.need([row["nominal_phase_usec"] for row in current[1:-1]]
               == list(range(10_000_000, expected["seconds"] * 1_000_000, 10_000_000)), "Ten-second observation slots are incomplete")
        for row in current:
            stamp = row["monotonic_usec"]
            c.need(previous_time < stamp <= end and row["phase_elapsed_usec"] == stamp - start
                   and row["phase_elapsed_usec"] >= row["nominal_phase_usec"], "Observation clock is inconsistent")
            previous_time = stamp
            c.need(row["mode"] == expected["mode"] and row["healthy"] is True and row["world_generation"] == generation
                   and row["physical_epoch"] == epoch and row["actors"] == 6 and row["bodies"] == 24,
                   "Continuous owner identity, health or population changed")
            observer, history = row["observer"], row["owner_history_usec"]
            c.need(all(type(observer[key]) is int and observer[key] >= 0 for key in COUNTERS), "Observer counters are not nonnegative integers")
            c.need(observer["history_capacity"] == 96 and observer["frame_history_capacity"] == 512
                   and len(history) == observer["history_size"] and 0 <= len(history) <= 96
                   and 0 <= observer["frame_history_size"] <= 512, "Diagnostic history bounds differ")
            c.need(all(type(value) is int and 0 < value <= stamp for value in history)
                   and all(b - a >= 200_000 for a, b in zip(history, history[1:])), "History timestamps are invalid")
            if expected["mode"] == "off":
                c.need(all(observer[key] == 0 for key in COUNTERS) and observer["history_size"] == observer["frame_history_size"] == 0,
                       "Off performed scheduled observer work")
            if row["kind"] == "periodic":
                c.need(row.get("missed_prior_intervals") == 0, "Periodic interval was skipped")
        first, last = current[0], current[-1]
        owner, callbacks = phase["owner_history"], phase["callback_history"]
        c.need(set(owner) == OWNER_FIELDS and owner["times_usec"] == last["owner_history_usec"]
               and all(len(values) == len(owner["times_usec"]) for values in owner.values()), "Full endpoint owner history differs")
        times, intervals = callbacks["times_usec"], callbacks["intervals_ms"]
        c.need(set(callbacks) == {"times_usec", "intervals_ms"} and len(times) == len(intervals) == last["observer"]["frame_history_size"],
               "Full endpoint callback history differs")
        c.need(last["native_tick"] > first["native_tick"] and last["physical_step"] > first["physical_step"],
               "Native semantic and mechanical owners did not advance")
        c.need(all(b[key] > a[key] for key in ("native_tick", "physical_step") for a, b in zip(current, current[1:])),
               "Native and mechanical owners must advance at every continuous observation")
        if expected["mode"] != "off":
            c.need(len(times) == 512, "Enabled endpoint does not preserve the complete 512-callback ring")
            c.need(times[0] == last["callback_history_first_usec"] and times[-1] == last["callback_history_last_usec"]
                   and all(type(value) is int and 0 < value <= end for value in times)
                   and all(math.isfinite(value) and value > 0 for value in intervals)
                   and all(b > a and abs((b - a) / 1000 - interval) < 1e-6
                           for a, b, interval in zip(times, times[1:], intervals[1:])), "Callback history chronology or intervals differ")
            c.need(last["observer"]["history_size"] == 96 and last["observer"]["frame_history_size"] == 512
                   and last["owner_history_usec"][-1] - last["owner_history_usec"][0] >= 19_000_000
                   and 0 < last["callback_history_first_usec"] < last["callback_history_last_usec"] <= end,
                   "Enabled phase did not finish with full real histories")
            for key in COUNTERS:
                c.need(all(b["observer"][key] >= a["observer"][key] for a, b in zip(current, current[1:])), "Observer counter reset inside a phase")
            sample_delta = last["observer"]["sampling_calls"] - first["observer"]["sampling_calls"]
            display_delta = last["observer"]["presentation_calls"] - first["observer"]["presentation_calls"]
            seconds = (end - start) / 1_000_000
            c.need(0 < sample_delta <= math.ceil(seconds * 5) + 1
                   and 0 < display_delta <= math.ceil(seconds * (2 if expected["mode"] == "laboratory" else 1)) + 1
                   and last["observer"]["draw_calls"] > first["observer"]["draw_calls"], "Enabled cadence differs")
        totals.append({"mode": expected["mode"], "elapsed_seconds": (end - start) / 1_000_000,
                       "native_ticks": last["native_tick"] - first["native_tick"],
                       "mechanical_steps": last["physical_step"] - first["physical_step"],
                       "records": len(current), "callbacks": phase["callbacks"]})
    c.need(rows[0]["observer"]["history_size"] == 96 and rows[0]["observer"]["frame_history_size"] == 512,
           "Timed Laboratory phase did not begin with full histories")
    c.need(all(row["phase"] in (0, 1, 2) for row in rows), "Foreign phase record")
    c.need(chronological == rows, "Original record order is not chronological")
    c.need(data["shutdown"] == {"host_tree_exited": True, "host_freed": True, "native_thread_stopped": True}, "Normal shutdown is unproved")
    return {"phases": totals, "timed_seconds": sum(row["elapsed_seconds"] for row in totals),
            "production_admission": False, "matched_performance_comparison": False}

def verify(directory, expected_source):
    directory = Path(directory)
    registration, receipt = read_json(directory / "registration.json"), read_json(directory / "receipt.json")
    preflight = read_json(directory / "memory-precondition.json")
    contract = source_contract(expected_source)
    c.need(registration["schema"] == "workbench-production-002-continuous-registration-v1",
           "Unknown original registration schema")
    for name, value in contract.items():
        c.need(registration[name] == value, "Original registration differs from requested committed source: " + name)
    validate_request(registration["request"])
    c.need(registration["phases"] == PHASES and registration["maximum_records"] == 128
           and registration["record_interval_seconds"] == 10 and registration["historical_driver_available"] is False,
           "Registered continuous scope differs")
    c.need(preflight["passed"] is True and preflight["observed_bytes"] >= MIN_AVAILABLE and preflight["required_bytes"] == MIN_AVAILABLE,
           "Original memory admission was not satisfied")
    c.need(preflight["candidate_copy_started"] is False and preflight["engine_started"] is False
           and preflight["engine_phase_seconds"] == 0, "Original memory observation was not pre-copy and pre-engine")
    c.need(receipt["memory_precondition_sha256"] == c.digest(directory / "memory-precondition.json"), "Memory record bytes changed")
    c.need(receipt["registration_sha256"] == c.digest(directory / "registration.json"), "Registration bytes changed")
    c.need(receipt["process"]["exit_code"] == 0 and receipt["process"]["timed_out"] is False, "Original continuous process failed or timed out")
    c.need(receipt["source"] == registration["source"] and receipt["engine"]["platform"] == "linux"
           and receipt["engine"]["version"] == c.VERSION and receipt["engine"]["engine_sha256"] == ENGINE_SHA256
           and receipt["engine"]["archive_algorithm"] == "sha256" and receipt["engine"]["archive_digest"] == ENGINE_ARCHIVE_SHA256,
           "Original process source or pinned engine identity differs")
    required = {"process.log", "continuous.json", "observations.jsonl", "laboratory-start.png", "compact-complete.png"}
    c.need(set(receipt["files_sha256"]) == required, "Original continuous evidence inventory is incomplete")
    for relative, digest in receipt["files_sha256"].items():
        c.need(c.digest(directory / "engine-evidence" / relative) == digest, "Original continuous evidence changed: " + relative)
    log = (directory / "engine-evidence/process.log").read_text(encoding="utf-8", errors="replace")
    c.need(not re.search(r"SCRIPT ERROR:|ERROR:|FAIL:", log), "Original process contains an error")
    data = read_json(directory / "engine-evidence/continuous.json")
    streamed = [json.loads(line, parse_constant=reject_nonfinite) for line in (directory / "engine-evidence/observations.jsonl").read_text().splitlines()]
    c.need(streamed == data["observations"], "Streamed records differ from final application receipt")
    c.need(inventory_hash(registration["copied_inputs"]) == registration["source_inputs_sha256"]
           and receipt["source_inputs_after_sha256"] == registration["source_inputs_sha256"]
           and receipt["copied_inputs_after_verified"] is True and receipt["runtime_after"] == registration["runtime"]
           and receipt["engine_after_sha256"] == receipt["engine"]["engine_sha256"], "Source/runtime/engine continuity failed")
    result = verify_data(data, registration["source"], receipt["registration_sha256"])
    c.need(receipt["process"]["seconds"] >= (data["phases"][-1]["ended_usec"] - data["warmup"]["started_usec"]) / 1_000_000,
           "External process duration cannot contain the declared continuous observations")
    markers = re.findall(r"WB_NETGRAPH_CONTINUOUS (\{[^\n]+\})", log)
    c.need(len(markers) == 1 and json.loads(markers[0]) == {"checks": data["checks"], "failures": [], "completed": True, "phases": 3},
           "Normal terminal marker differs")
    c.need(receipt["process"]["memory"]["samples"], "External process RSS observations are missing")
    return {**result, "status": "complete_continuous_scope", "source": registration["source"],
            "registration_sha256": receipt["registration_sha256"], "historical_driver_byte_equivalence": False}

def run(args):
    output = args.output.resolve()
    c.need(not output.exists(), "Preserve each continuous attempt in a new directory")
    output.mkdir(parents=True)
    source = c.identity()
    c.need(source["source_commit"] == args.expected_source, "Requested continuous source differs")
    c.need(not c.git(c.ROOT, "diff", "--name-only", "HEAD").strip(), "Commit all tracked changes before source-bound execution")
    c.git(c.ROOT, "merge-base", "--is-ancestor", BASELINE, args.expected_source)
    c.need(c.platform() == "linux", "The contemporary memory contract is Linux MemAvailable")
    request = validate_request(read_json(c.ROOT / REQUEST))
    contract = source_contract(args.expected_source)
    pins = contract["original_contract_inputs_sha256"]
    if os.environ.get("GITHUB_ACTIONS") == "true":
        c.need(os.environ.get("GITHUB_SHA") == args.expected_source and os.environ.get("GITHUB_EVENT_NAME") == "push"
               and os.environ.get("GITHUB_REF") == "refs/heads/" + BRANCH and not c.git(c.ROOT, "diff", "--name-only", "HEAD").strip(),
               "Foreign or dirty hosted continuous source")
        headers = {"Accept": "application/vnd.github+json", "Authorization": "Bearer " + os.environ["GITHUB_TOKEN"]}
        with urllib.request.urlopen(urllib.request.Request("https://api.github.com/repos/techrote/cybersand/pulls/882", headers=headers), timeout=60) as response:
            pr = json.load(response)
        c.need(pr["state"] == "open" and pr["draft"] is True and pr["head"]["sha"] == args.expected_source
               and pr["base"]["sha"] == BASELINE, "Freeze exact optional Draft/HOLD source for continuous execution")
    inventory = file_inventory(c.ROOT)
    c.need(inventory == contract["copied_inputs"] and request == contract["request"] and c.runtime() == contract["runtime"],
           "Materialized source, request or runtimes differ from their committed contract")
    registration = {"schema": "workbench-production-002-continuous-registration-v1", "source": source,
                    "request": request, "original_contract_inputs_sha256": pins, "runtime": c.runtime(),
                    "historical_registration_sha256": HISTORICAL_REGISTRATION, "historical_driver_available": False,
                    "historical_driver_byte_equivalence": False, "source_inputs_sha256": inventory_hash(inventory),
                    "copied_inputs": inventory, "driver_sha256": c.digest(c.ROOT / SCRIPT), "reader_sha256": c.digest(Path(__file__)),
                    "settings": SETTINGS, "setup_sha256": SETUP_SHA256, "phases": PHASES,
                    "history_warmup": {"minimum_seconds": 60, "limit_seconds": 300, "owner_entries": 96, "callback_entries": 512},
                    "record_interval_seconds": 10, "maximum_records": 128,
                    "process_watchdog_seconds": execution_policy.complex_process_seconds(),
                    "execution_policy": execution_policy.identity(), "production_admission": False}
    c.write_json(output / "registration.json", registration)
    preflight = memory_admission(Path("/proc/meminfo").read_text())
    c.write_json(output / "memory-precondition.json", preflight)
    staged = output / "Continuous Actor Workshop Source"
    copy_candidate_after_admission(c.ROOT, staged, inventory, preflight)
    engine_folder = output / "pinned-engine"
    with (output / "engine-acquisition.log").open("wb") as log:
        acquired = subprocess.run([sys.executable, str(c.ROOT / "tools/wb_ergonomics/setup_engine.py"), "--output", str(engine_folder)],
                                  stdout=log, stderr=subprocess.STDOUT, timeout=1200, check=False)
    c.need(acquired.returncode == 0, "Pinned engine acquisition failed after memory admission")
    engine = read_json(engine_folder / "ENGINE.json")
    evidence = output / "engine-evidence"
    evidence.mkdir()
    env = c.environment(staged, output / "profile", source_identity=source)
    env["CYBERSAND_NETGRAPH_CONTINUOUS_REGISTRATION_SHA256"] = c.digest(output / "registration.json")
    argv = c.engine_flags(engine["engine"], staged) + ["--script", "res://tests/observe_workbench_netgraph_continuous.gd", "--", "--wb-evidence=" + str(evidence)]
    process = c.execute(argv, evidence / "process.log", env, timeout=registration["process_watchdog_seconds"], cwd=staged)
    receipt = {"schema": "workbench-production-002-continuous-process-v1", "source": source,
               "registration_sha256": c.digest(output / "registration.json"), "memory_precondition_sha256": c.digest(output / "memory-precondition.json"),
               "engine": engine, "process": process, "copied_inputs_after_verified": False,
               "files_sha256": {p.name: c.digest(p) for p in sorted(evidence.iterdir()) if p.is_file()}}
    c.write_json(output / "receipt.json", receipt)
    verify_inventory(staged, inventory)
    c.need(c.identity() == source, "Source commit changed during continuous execution")
    receipt.update(copied_inputs_after_verified=True, source_inputs_after_sha256=inventory_hash(file_inventory(c.ROOT)),
                   runtime_after=c.runtime(), engine_after_sha256=c.digest(Path(engine["engine"])))
    c.write_json(output / "receipt.json", receipt)
    result = verify(output, args.expected_source)
    c.write_json(output / "summary.json", result)
    print(json.dumps(result))

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    launch = commands.add_parser("run")
    launch.add_argument("--expected-source", required=True)
    launch.add_argument("--output", type=Path, required=True)
    review = commands.add_parser("verify")
    review.add_argument("directory", type=Path)
    review.add_argument("--expected-source", required=True)
    args = parser.parse_args()
    try:
        if args.command == "run": run(args)
        else: print(json.dumps(verify(args.directory, args.expected_source)))
        return 0
    except (ValueError, KeyError, OSError, TypeError, subprocess.SubprocessError) as error:
        print("NETGRAPH_CONTINUOUS: " + str(error), file=sys.stderr)
        return 1

if __name__ == "__main__":
    raise SystemExit(main())
