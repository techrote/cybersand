#!/usr/bin/env python3
"""Read authenticated archived WB evidence. Never run an engine or measurement.

This relay does not change an application, original receipt or threshold. It
invokes the committed readers, independently recomputes numerical observations,
and makes bounded source-bound records available in a hosted job log.
"""
from __future__ import annotations

import argparse
import base64
import hashlib
import importlib
import itertools
import json
import math
import os
from pathlib import Path, PurePosixPath
import re
import statistics
import subprocess
import sys
import urllib.error
import urllib.parse
import urllib.request
import zipfile

SCHEMA = "wb002-evidence-relay-request-v1"
REPOSITORY = "techrote/cybersand"
APPLICATION = "421376abe3ce60b33368c9822f6b25c3d3765edd"
TREE = "4577e81c4f70967a423200d4f50436da92fb6b4d"
PREDECESSOR = {
    "id": 15297422783, "run_id": 46225885026, "size_in_bytes": 5310858,
    "sha256": "6730024020c5ec0e45708ff8cbe40e60d70ca5073775ba0eee7d16f2a60eb66f",
    "source_commit": "38771d6935d2cd8ba87c9b55582e564a60e2ca98",
    "source_tree": "2e06833912d18fd864440bfeec15ce6b5c5fd8cf",
}
MAX_ARCHIVE = 32 * 1024 * 1024
MAX_EXPANDED = 128 * 1024 * 1024
MAX_MEMBER = 16 * 1024 * 1024
MAX_LOG_BYTES = 64 * 1024 * 1024
MAX_ARTIFACTS = 24
ARTIFACT_FILES = frozenset({"wb-download-admission.json"})
VERSION = "4.7.stable.official.5b4e0cb0f"
ENGINES = {
    "f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75": 144186224,
    "b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8": 178485256,
}
SUFFIXES = {".gd", ".tscn", ".tres", ".godot", ".gdshader", ".json",
            ".cfg", ".gdextension", ".svg", ".png"}
WORK_KEYS = ("processing_cpu_usec", "sampling_cpu_usec", "presentation_cpu_usec",
             "draw_submission_cpu_usec", "processing_calls", "sampling_calls",
             "presentation_calls", "draw_calls", "sample_count", "frame_observations")
LOG_BYTES = 0
SOURCE = None
BLOBS = {}


def need(condition, message):
    if not condition:
        raise ValueError(message)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def digest(path):
    with Path(path).open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def canonical(value):
    return (json.dumps(value, sort_keys=True, ensure_ascii=False,
                       separators=(",", ":"), allow_nan=False) + "\n").encode()


def read_json(path):
    def reject(value):
        raise ValueError("Nonfinite JSON constant: " + value)
    return json.loads(Path(path).read_bytes(), parse_constant=reject)


def save(path, value):
    path = Path(path)
    with path.open("xb") as stream:
        stream.write(canonical(value))
        stream.flush()
        os.fsync(stream.fileno())


def emit(kind, **fields):
    global LOG_BYTES
    encoded = canonical({"kind": kind, **fields})
    need(len(encoded) <= 128 * 1024, "A relay log record exceeded its bound")
    LOG_BYTES += len(encoded)
    need(LOG_BYTES <= MAX_LOG_BYTES, "Relay log bound reached; retained originals are unchanged")
    print("WB_RELAY " + encoded.decode().rstrip("\n"), flush=True)


def emit_file(path, identity):
    data = Path(path).read_bytes()
    need(len(data) <= MAX_MEMBER, "Requested log export exceeds member bound")
    encoded = base64.b64encode(data).decode("ascii")
    count = max(1, math.ceil(len(encoded) / 6000))
    emit("file", **identity, bytes=len(data), sha256=sha(data), encoding="base64",
         chunks=count)
    for index in range(count):
        emit("file_chunk", **identity, index=index, count=count,
             base64=encoded[index * 6000:(index + 1) * 6000])


def emit_array(identity, name, values):
    need(isinstance(values, list) and len(values) <= 20000, "Invalid bounded original array")
    emit("array", **identity, name=name, count=len(values),
         canonical_sha256=sha(canonical(values)), chunk_size=256)
    for start in range(0, len(values), 256):
        emit("array_chunk", **identity, name=name, start=start,
             values=values[start:start + 256])


def relative(value):
    need(isinstance(value, str) and value and "\\" not in value
         and ":" not in value and not any(ord(c) < 32 for c in value),
         "Unsafe archive/request path")
    path = PurePosixPath(value)
    need(not path.is_absolute() and all(p not in ("", ".", "..") for p in path.parts)
         and str(path) == value, "Noncanonical archive/request path")
    return value


def git(*args):
    return subprocess.check_output(["git", "-C", str(SOURCE), *args], timeout=60)


def blob(path):
    path = relative(path)
    if path not in BLOBS:
        BLOBS[path] = git("show", APPLICATION + ":" + path)
    return BLOBS[path]


def validate_checkout(source):
    global SOURCE
    SOURCE = source.resolve()
    need(git("rev-parse", "HEAD").decode().strip() == APPLICATION, "Application HEAD differs")
    need(git("rev-parse", "HEAD^{tree}").decode().strip() == TREE, "Application tree differs")
    for path in ("tools/wb_ergonomics/benchmark.py", "tools/wb_ergonomics/draw_probe.py",
                 "tools/wb_ergonomics/common.py", "tools/wb_ergonomics/qualification.py"):
        need((SOURCE / path).read_bytes().replace(b"\r\n", b"\n") == blob(path),
             "Executed committed reader bytes differ: " + path)
    sys.dont_write_bytecode = True
    sys.path.insert(0, str(SOURCE / "tools/wb_ergonomics"))


def reader_module(name):
    module = importlib.import_module(name)
    for imported_name in ("common", name) + (("benchmark",) if name == "draw_probe" else ()):
        loaded = sys.modules[imported_name]
        expected = SOURCE / "tools/wb_ergonomics" / (imported_name + ".py")
        need(Path(loaded.__file__).resolve() == expected.resolve()
             and expected.read_bytes().replace(b"\r\n", b"\n") == blob(expected.relative_to(SOURCE).as_posix()),
             "Reader import escaped the exact application checkout")
    return module


def source_closure(registration, draw=False):
    who = registration["source"]
    need(who["source_commit"] == APPLICATION and who["source_tree"] == TREE,
         "Original campaign source differs")
    manifest = registration["source_inputs"]
    entries = manifest["files"]
    need(manifest["sha256"] == sha(canonical(entries))
         and manifest["matches_committed_inputs"] is True
         and manifest["local_delta_paths"] == [], "Original source manifest is inconsistent")
    paths = git("ls-tree", "-r", "--name-only", APPLICATION).decode().splitlines()
    expected = {path for path in paths
                if path.startswith("godot/") and "/.godot/" not in path
                and Path(path).suffix in SUFFIXES
                and (not path.startswith("godot/tests/")
                     or path == "godot/tests/measure_workbench_netgraph.gd")}
    expected.update(("godot/tests/measure_workbench_netgraph.gd",
                     "tools/wb_ergonomics/common.py", "tools/wb_ergonomics/benchmark.py",
                     "tools/pubpres_mainline/common.py"))
    if draw:
        expected.update(("godot/tests/probe_workbench_netgraph_draw.gd",
                         "tools/wb_ergonomics/draw_probe.py",
                         "docs/audits/2026-11-29-wb-ergonomics-002/windows-draw-probe.md"))
    need(set(entries) == expected, "Registered source path population differs from committed inputs")
    for path, expected_sha in entries.items():
        data = blob(path)
        if Path(path).suffix != ".png":
            data = data.replace(b"\r\n", b"\n")
        need(sha(data) == expected_sha, "Registered source bytes differ: " + path)
    return {"paths": len(entries), "sha256": manifest["sha256"],
            "scope": "Exact committed Git bytes and complete registered path population"}


def runtime_closure(runtime, engine):
    need(engine.get("version") == VERSION and engine.get("sha256") in ENGINES,
         "Original engine identity is not the pinned runtime")
    if "bytes" in engine:
        need(engine["bytes"] == ENGINES[engine["sha256"]], "Recorded engine size differs")
    allowed = {
        "linux": ("godot/addons/cybersand_native/runtime-provenance.linux.json",
                  "godot/addons/godot-rapier2d/runtime-provenance.linux.json"),
        "windows": ("godot/addons/cybersand_native/runtime-provenance.json",
                    "godot/addons/godot-rapier2d/runtime-provenance.windows.json"),
    }
    need(any(set(runtime) == set(paths) for paths in allowed.values()),
         "Native provenance manifest population differs")
    count = 0
    for path, retained in runtime.items():
        data = blob(path)
        manifest = json.loads(data)
        need(sha(data) == retained["manifest_sha256"], "Runtime provenance bytes differ")
        for name, expected in manifest["source_inputs"].items():
            need(sha(blob(name).replace(b"\r\n", b"\n")) == expected,
                 "Native source input differs: " + name)
            count += 1
        pointer = re.fullmatch(rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n",
                               blob(manifest["artifact"]))
        need(pointer is not None and pointer[1].decode() == manifest["sha256"]
             and int(pointer[2]) == manifest["size"], "Committed native LFS identity differs")
        expected = {"manifest_sha256": sha(data), "artifact": manifest["artifact"],
                    "sha256": manifest["sha256"], "bytes": manifest["size"],
                    "build_commit": manifest.get("build_commit", manifest.get("source_commit")),
                    "unchanged_source_inputs": len(manifest["source_inputs"])}
        need(retained == expected, "Recorded native runtime identity differs")
    return {"native_source_inputs": count, "engine": engine, "runtime": runtime,
            "scope": "Git source/provenance/LFS identities and original retained digests; "
                     "no fresh engine/native payload download or execution"}


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


def storage_url(url):
    parsed = urllib.parse.urlsplit(url)
    host = (parsed.hostname or "").lower()
    need(parsed.scheme == "https" and parsed.port in (None, 443)
         and parsed.username is None and parsed.password is None
         and (host.endswith(".blob.core.windows.net")
              or host.endswith(".actions.githubusercontent.com")
              or host.endswith(".githubusercontent.com")),
         "Artifact redirect is outside official HTTPS storage")
    return url


class StorageRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return super().redirect_request(req, fp, code, msg, headers, storage_url(newurl))


def api(endpoint, token, limit=2 * 1024 * 1024):
    request = urllib.request.Request("https://api.github.com/repos/" + REPOSITORY + endpoint,
        headers={"Authorization": "Bearer " + token, "Accept": "application/vnd.github+json",
                 "X-GitHub-Api-Version": "2022-11-28", "User-Agent": "cybersand-evidence-relay"})
    with urllib.request.build_opener(NoRedirect()).open(request, timeout=60) as response:
        data = response.read(limit + 1)
    need(len(data) <= limit, "GitHub API response exceeded its bound")
    return json.loads(data)


def artifact_identity(entry):
    if entry["id"] == PREDECESSOR["id"]:
        need("artifact_files" not in entry, "Predecessor top-level receipt export is not permitted")
        need(all(entry.get(key) == value for key, value in PREDECESSOR.items()),
             "Predecessor inventory does not match its fixed approved artifact/source")
        need(entry.get("inspections") and all(item.get("kind") == "inventory"
             and item.get("root") == "wb-windows-qualification"
             and item.get("index") == "qualification.json"
             and item.get("index_field") == "files_sha256"
             for item in entry["inspections"]), "Predecessor is permitted only as original image/index inventory")
        return {key: PREDECESSOR[key] for key in ("source_commit", "source_tree")}
    need(entry.get("source_commit", APPLICATION) == APPLICATION
         and entry.get("source_tree", TREE) == TREE, "Only the fixed application may enter current readers")
    top_files = entry.get("artifact_files", [])
    need(isinstance(top_files, list) and len(top_files) <= len(ARTIFACT_FILES)
         and len(set(top_files)) == len(top_files)
         and all(name in ARTIFACT_FILES for name in top_files),
         "Only the literal current-source download-admission receipt may be exported at artifact root")
    return {"source_commit": APPLICATION, "source_tree": TREE}


def acquire(entry, folder, token):
    artifact_id = entry["id"]
    actual_source = artifact_identity(entry)
    need(type(artifact_id) is int and artifact_id > 0, "Invalid artifact ID")
    metadata = api("/actions/artifacts/" + str(artifact_id), token)
    save(folder / "github-metadata.json", metadata)
    need(metadata["id"] == artifact_id and metadata["size_in_bytes"] == entry["size_in_bytes"]
         and 0 < metadata["size_in_bytes"] <= MAX_ARCHIVE
         and metadata.get("digest") == "sha256:" + entry["sha256"]
         and metadata.get("expired") is False, "Artifact metadata differs from the approved request")
    run = metadata.get("workflow_run", {})
    need(run.get("id") == entry["run_id"] and run.get("head_sha") == actual_source["source_commit"],
         "Artifact is from a different workflow/source")
    if "name" in entry:
        need(metadata["name"] == entry["name"], "Artifact name differs")
    request = urllib.request.Request(
        "https://api.github.com/repos/" + REPOSITORY + "/actions/artifacts/" + str(artifact_id) + "/zip",
        headers={"Authorization": "Bearer " + token, "Accept": "application/vnd.github+json",
                 "X-GitHub-Api-Version": "2022-11-28", "User-Agent": "cybersand-evidence-relay"})
    try:
        with urllib.request.build_opener(NoRedirect()).open(request, timeout=60):
            raise ValueError("Expected a signed artifact download redirect")
    except urllib.error.HTTPError as error:
        need(error.code in (301, 302, 303, 307, 308), "Artifact API did not return a download redirect")
        location = storage_url(error.headers["Location"])
    pending = folder / "original.zip.pending"
    total = 0
    # A fresh request/opener carries NO Authorization or Cookie to storage.
    with urllib.request.build_opener(StorageRedirect()).open(
            urllib.request.Request(location, headers={"User-Agent": "cybersand-evidence-relay"}),
            timeout=120) as response, pending.open("xb") as stream:
        while True:
            data = response.read(1024 * 1024)
            if not data:
                break
            total += len(data)
            need(total <= entry["size_in_bytes"] and total <= MAX_ARCHIVE, "Artifact download exceeded its bound")
            stream.write(data)
        stream.flush()
        os.fsync(stream.fileno())
    need(total == entry["size_in_bytes"] and digest(pending) == entry["sha256"],
         "Original artifact ZIP digest/size mismatch")
    archive = folder / "original.zip"
    pending.rename(archive)
    unpack = folder / "original"
    unpack.mkdir()
    index = {}
    directory = {}
    seen = set()
    inventory_only = (artifact_id != PREDECESSOR["id"]
                      and all(item.get("kind") == "inventory" for item in entry["inspections"]))
    inventory_roots = [relative(item["root"]) for item in entry["inspections"]] if inventory_only else []
    expanded_limit = 1024 * 1024 * 1024 if inventory_only else MAX_EXPANDED
    with zipfile.ZipFile(archive) as handle:
        members = handle.infolist()
        need(0 < len(members) <= 10000 and sum(row.file_size for row in members) <= expanded_limit,
             "ZIP population/expanded size exceeds bound")
        for member in members:
            need(member.orig_filename == member.filename, "ZIP filename was normalized or NUL-truncated")
            name = relative(member.filename.rstrip("/") if member.is_dir() else member.filename)
            need(name.casefold() not in seen and not (member.flag_bits & 1)
                 and (member.external_attr >> 16) & 0o170000 != 0o120000,
                 "Duplicate, encrypted or symlink ZIP member")
            seen.add(name.casefold())
            directory[name] = {"bytes": member.file_size, "compressed_bytes": member.compress_size,
                               "crc32": member.CRC, "directory": member.is_dir()}
            selected = not inventory_only or name in entry.get("artifact_files", []) or any(name.startswith(root + "/")
                and "/" not in name[len(root) + 1:] for root in inventory_roots)
            if not selected:
                continue
            target = unpack / name
            if member.is_dir():
                target.mkdir(parents=True, exist_ok=True)
                continue
            need(member.file_size <= MAX_MEMBER, "ZIP member exceeds bound")
            target.parent.mkdir(parents=True, exist_ok=True)
            data = handle.read(member)  # zipfile checks CRC; metadata bounds were checked first.
            need(len(data) == member.file_size, "ZIP member length differs")
            with target.open("xb") as stream:
                stream.write(data)
            index[name] = {"bytes": len(data), "sha256": sha(data)}
    save(folder / "original-index.json", index)
    save(folder / "zip-directory.json", directory)
    emit("artifact", artifact_id=artifact_id, run_id=entry["run_id"],
         **actual_source, archive_bytes=total, archive_sha256=entry["sha256"],
         members=len(index), expanded_bytes=sum(row["bytes"] for row in index.values()),
         index_sha256=sha(canonical(index)), zip_members=len(directory),
         declared_total_expanded_bytes=sum(row["bytes"] for row in directory.values()),
         extraction_scope=("selected top-level inventory files; all ZIP paths validated; complete authenticated ZIP retained unexpanded"
                           if inventory_only else "complete original ZIP extraction"))
    return unpack, index


def numeric(value):
    need(isinstance(value, (int, float)) and not isinstance(value, bool)
         and math.isfinite(value), "Missing/nonfinite numerical observation")
    return value


def percentile(values, percent):
    ordered = sorted(numeric(value) for value in values)
    need(ordered, "Empty numerical sample")
    position = (len(ordered) - 1) * percent / 100.0
    low = math.floor(position)
    high = math.ceil(position)
    return ordered[low] + (ordered[high] - ordered[low]) * (position - low)


def descriptive(values):
    return {"count": len(values), "median": statistics.median(values),
            "min": min(values), "max": max(values)}


def paired(values):
    samples = [statistics.median(row) for row in itertools.product(values, repeat=len(values))]
    return {**descriptive(values), "values": values,
            "descriptive_bootstrap95": [percentile(samples, 2.5), percentile(samples, 97.5)],
            "method": "exhaustive paired n-of-n percentile bootstrap of median; "
                      + str(len(values)) + " pairs, descriptive only"}


def target(interval):
    if interval[0] > 5.0:
        return "above_diagnostic_target"
    if interval[1] <= 5.0:
        return "within_sample_diagnostic_target"
    return "inconclusive_interval_crosses_target"


def same(actual, expected, label):
    if isinstance(expected, dict):
        need(isinstance(actual, dict) and actual.keys() == expected.keys(), label + ": keys differ")
        for key in expected:
            same(actual[key], expected[key], label + "." + str(key))
    elif isinstance(expected, list):
        need(isinstance(actual, list) and len(actual) == len(expected), label + ": list size differs")
        for index, (left, right) in enumerate(zip(actual, expected)):
            same(left, right, label + "[" + str(index) + "]")
    elif isinstance(expected, (int, float)) and not isinstance(expected, bool):
        need(isinstance(actual, (int, float)) and not isinstance(actual, bool)
             and math.isclose(numeric(actual), numeric(expected), rel_tol=1e-12, abs_tol=1e-9),
             label + ": numerical reduction differs")
    else:
        need(actual == expected, label + ": value differs")


def raw_metrics(data, receipt):
    frames = data["frame_intervals_ms"]
    seconds = numeric(data["elapsed_seconds"])
    need(frames and seconds > 0, "Missing original frame window")
    for value in frames:
        need(numeric(value) > 0, "Invalid original frame interval")
    start, end = data["observer_start"], data["observer_end"]
    keys = ("processing_cpu_usec", "sampling_cpu_usec", "draw_submission_cpu_usec",
            "processing_calls", "sampling_calls", "draw_calls")
    delta = {key: numeric(end[key]) - numeric(start[key]) for key in keys}
    memory = receipt["process"]["memory"]
    first, last = data["measurement_started_unix_seconds"], data["measurement_ended_unix_seconds"]
    rss = [row["rss_bytes"] for row in memory["samples"] if first <= row["unix_seconds"] <= last]
    need(len(rss) >= 2, "No original measurement-aligned RSS")
    work = delta["processing_cpu_usec"] + delta["draw_submission_cpu_usec"]
    return {
        "frame_count": len(frames), "engine_process_callbacks_per_second": len(frames) / seconds,
        "frame_p50_ms": percentile(frames, 50), "frame_p95_ms": percentile(frames, 95),
        "frame_p99_ms": percentile(frames, 99), "frame_max_ms": max(frames),
        "stalls_over_50ms": sum(value > 50.0 for value in frames),
        "native_steps_per_second": (data["native_tick_end"] - data["native_tick_start"]) / seconds,
        "material_publications_per_second": (data["material_serial_end"] - data["material_serial_start"]) / seconds,
        "process_rss_measurement_median_bytes": statistics.median(rss),
        "process_rss_measurement_max_bytes": max(rss), "process_rss_measurement_samples": len(rss),
        "process_rss_whole_process_max_bytes": memory["max_bytes"],
        "godot_static_bytes": int(data["godot_static_bytes"]), "observer_counters_delta": delta,
        "observer_cpu_mean_ms_per_frame": work / 1000.0 / len(frames),
        "observer_cpu_percent_wall": work / (seconds * 10000.0),
    }


def decomposition(data):
    start, end = data["observer_start"], data["observer_end"]
    seconds, frames = data["elapsed_seconds"], len(data["frame_intervals_ms"])
    delta = {key: end[key] - start[key] for key in WORK_KEYS if key in start and key in end}
    regions = {
        "processing": ("processing_cpu_usec", "processing_calls"),
        "sampling": ("sampling_cpu_usec", "sampling_calls"),
        "presentation": ("presentation_cpu_usec", "presentation_calls"),
        "draw": ("draw_submission_cpu_usec", "draw_calls"),
    }
    result = {"elapsed_seconds": seconds, "callbacks": frames,
              "callbacks_per_second": frames / seconds, "raw_counter_deltas": delta,
              "scope": "Elapsed wall regions; sampling/presentation are inside processing, "
                       "so do not add them again; CPU consumption and GPU attribution unavailable"}
    for name, (cost, calls) in regions.items():
        if cost in delta and calls in delta:
            result[name] = {"total_usec": delta[cost], "calls": delta[calls],
                            "usec_per_callback": delta[cost] / frames,
                            "usec_per_call": delta[cost] / delta[calls] if delta[calls] else None,
                            "calls_per_second": delta[calls] / seconds}
    return result


def compare_pair(off, on, pair_number):
    return {
        "pair": pair_number,
        "frame_p50_overhead_percent": 100.0 * (on["frame_p50_ms"] / off["frame_p50_ms"] - 1.0),
        "frame_p95_overhead_percent": 100.0 * (on["frame_p95_ms"] / off["frame_p95_ms"] - 1.0),
        "frame_p99_overhead_percent": 100.0 * (on["frame_p99_ms"] / off["frame_p99_ms"] - 1.0),
        "native_throughput_loss_percent": (
            100.0 * (1.0 - on["native_steps_per_second"] / off["native_steps_per_second"])
            if off["native_steps_per_second"] > 0 else None),
        "rss_median_delta_mib": (
            on["process_rss_measurement_median_bytes"] - off["process_rss_measurement_median_bytes"]) / 1048576.0,
        "off": off, "on": on,
    }


def independent_workloads(registration, arms):
    result = {}
    survey = registration.get("breadth_survey", False)
    if registration.get("development_smoke") or registration.get("blueprint_pilot"):
        return result
    pair_count = 2 if survey else 4
    for name in (("paused_small", "large2048", "active_publication") if survey else ("ordinary", "actors")):
        pairs = []
        for number in range(1, pair_count + 1):
            off, on = (arms.get(name + "-pair" + str(number) + "-" + suffix)
                       for suffix in ("off", "on"))
            if off is not None and on is not None:
                pairs.append(compare_pair(off, on, number))
        row = {"pairs": pairs, "paired_count": len(pairs)}
        if len(pairs) == pair_count:
            for metric in ("frame_p50_overhead_percent", "frame_p95_overhead_percent",
                           "frame_p99_overhead_percent", "native_throughput_loss_percent",
                           "rss_median_delta_mib"):
                values = [entry[metric] for entry in pairs]
                row[metric] = paired(values) if all(value is not None for value in values) else None
            observers = [entry["on"]["observer_cpu_mean_ms_per_frame"] for entry in pairs]
            row["observer_cpu_mean_ms_per_frame"] = descriptive(observers)
            row["targets"] = {
                "observer_cpu": ("within_budget" if max(observers) <= registration["budgets"]["observer_cpu_mean_ms_per_frame"]
                                 else "above_budget"),
                "frame_p50": target(row["frame_p50_overhead_percent"]["descriptive_bootstrap95"]),
                "native_throughput": (
                    target(row["native_throughput_loss_percent"]["descriptive_bootstrap95"])
                    if row["native_throughput_loss_percent"] else "not_applicable_paused_control"),
            }
            if survey:
                row["targets"]["acceptance"] = "not_qualified_two_pair_descriptive_survey"
        else:
            row["targets"] = {"status": "not_qualified_incomplete_pairs"}
        result[name] = row
    return result


def draw_regions(data):
    probe = data["draw_probe"]
    fields = probe["fields"]
    first, last = data["measurement_started_monotonic_usec"], data["measurement_ended_monotonic_usec"]
    records = [row for row in probe["records"] if first <= row[0] < last]
    regions = {name: {"sum_usec": sum(row[index] for row in records),
                      "max_usec": max((row[index] for row in records), default=0)}
               for index, name in enumerate(fields) if 1 <= index < 14}
    result = {"measured_draw_records": len(records), "regions": regions,
              "fallback_shape_calls": sum(row[15] for row in records),
              "scope": "descriptive instrumented/ablated observations only; no acceptance targets"}
    events = []
    callbacks = data["callback_trace"]["measurement_usec"]
    posts = data["frame_post_draw_trace"]["measurement_usec"]
    for row in records:
        if row[1] < 50000:
            continue
        before = [stamp for stamp in callbacks if stamp <= row[0]]
        after = [stamp for stamp in callbacks if stamp >= row[0] + row[1]]
        post = [stamp for stamp in posts if stamp >= row[0] + row[1]]
        events.append({"record": dict(zip(fields, row)), "seconds_into_window": (row[0] - first) / 1e6,
                       "callback_before_usec": max(before) if before else None,
                       "callback_after_usec": min(after) if after else None,
                       "enclosing_callback_gap_usec": (min(after) - max(before)) if before and after else None,
                       "draw_end_to_post_draw_usec": min(post) - row[0] - row[1] if post else None,
                       "interpretation": "Enclosing wall regions only; no execution/preemption/font/GPU cause established"})
    return result, events


def replay_campaign(root, output, identity, draw=False):
    registration = read_json(root / "registration.json")
    closure = source_closure(registration, draw)
    runtime = runtime_closure(registration["runtime"], registration["engine"])
    module = reader_module("draw_probe" if draw else "benchmark")
    # Both functions are read-only. In particular, benchmark.reduce() is NEVER called.
    verified = module.verify(root)
    save(output / "original-reader.json", verified)
    original = read_json(root / "summary.json")
    if not draw:
        for key, expected in {"source": registration["source"], "engine": registration["engine"],
                              "runtime": registration["runtime"], "budgets": registration["budgets"],
                              "errors": verified["errors"], "arms": verified["arms"],
                              "source_inputs_sha256": registration["source_inputs"]["sha256"]}.items():
            same(original[key], expected, "stored_summary_header." + key)
    rows = verified["arms"]
    independent = {}
    emit("campaign", **identity, source=registration["source"], source_closure=closure,
         runtime_closure=runtime, registration_sha256=digest(root / "registration.json"),
         original_summary_sha256=digest(root / "summary.json"), planned=len(registration["schedule"]),
         recorded=len(rows), original_status=verified.get("status", verified.get("functional_status")),
         errors=verified["errors"], budgets=registration.get("budgets"),
         diagnostic_only=draw)
    for row in rows:
        arm_id = row["id"]
        arm_identity = {**identity, "arm_id": arm_id}
        arm_root = root / relative(arm_id)
        receipt = read_json(arm_root / "receipt.json")
        data = read_json(arm_root / "measurement.json") if (arm_root / "measurement.json").is_file() else None
        if row["status"] != "pass":
            emit("failed_arm", **arm_identity, original_reader=row,
                 measurement=data, original_process=receipt.get("process"))
            emit_file(arm_root / "receipt.json", {**arm_identity, "member": arm_id + "/receipt.json"})
            emit_file(arm_root / "process.log", {**arm_identity, "member": arm_id + "/process.log"})
            continue
        metrics = raw_metrics(data, receipt)
        same(metrics, row["metrics"], arm_id + ".original_reader")
        independent[arm_id] = metrics
        if not draw:
            stored = next(item for item in original["arms"] if item["id"] == arm_id)
            same(metrics, stored["metrics"], arm_id + ".stored_summary")
        emit("arm", **arm_identity, metrics=metrics, decomposition=decomposition(data),
             measurement_sha256=digest(arm_root / "measurement.json"),
             receipt_sha256=digest(arm_root / "receipt.json"),
             raw_boundaries={key: data.get(key) for key in (
                 "elapsed_seconds", "native_tick_start", "native_tick_end", "material_serial_start",
                 "material_serial_end", "measurement_started_monotonic_usec",
                 "measurement_ended_monotonic_usec", "measurement_started_unix_seconds",
                 "measurement_ended_unix_seconds", "warmup_elapsed_seconds", "world_generation_start",
                 "world_generation_end")},
             observer_boundary_counters={
                 name: {key: data[name].get(key) for key in WORK_KEYS}
                 for name in ("observer_start", "observer_end")},
             actual_identity={key: data.get(key) for key in (
                 "workload", "presentation_mode", "diagnostic_variant", "extent", "camera_origin",
                 "camera_size", "viewport", "actors", "bodies", "engine", "platform", "renderer", "adapter")})
        emit_array(arm_identity, "frame_intervals_ms", data["frame_intervals_ms"])
        for name in ("observer_history_start_usec", "observer_history_end_usec"):
            emit_array(arm_identity, name, data[name])
        if draw:
            probe, events = draw_regions(data)
            same(probe, row["probe"], arm_id + ".independent_draw_regions")
            emit("draw_regions", **arm_identity, reductions=probe, long_draws=events,
                 trace_disclosure={key: data["draw_probe"][key] for key in
                    ("capacity", "count", "total_records", "overwritten_records", "fields")},
                 first_label_scope="cached label lookup, canvas handle, baseline/cached-ascent arithmetic and TextLine.draw; "
                                   "get_line_ascent is outside this final draw timer")
            emit_array(arm_identity, "draw_probe_records", data["draw_probe"]["records"])
            emit_array(arm_identity, "callback_trace_measurement_usec", data["callback_trace"]["measurement_usec"])
            emit_array(arm_identity, "frame_post_draw_trace_measurement_usec", data["frame_post_draw_trace"]["measurement_usec"])
    if draw:
        same(verified, original, "stored_draw_summary")
        result = {"arms": independent, "stored_summary_equal": True, "errors": verified["errors"],
                  "scope": "Diagnostic only; no mode acceptance"}
    else:
        workloads = independent_workloads(registration, independent)
        same(workloads, original["workloads"], "stored_paired_reductions")
        for name, row in workloads.items():
            emit("workload", **identity, workload=name, result=row,
                 range_semantics="min/max are actual paired ranges; descriptive_bootstrap95 is a different summary",
                 consistent_tail_increase={metric: bool(row.get("pairs")) and
                    all(pair[metric] > 0 for pair in row["pairs"])
                    for metric in ("frame_p95_overhead_percent", "frame_p99_overhead_percent")})
        blueprint = {}
        if registration.get("blueprint_pilot") and all(row["status"] == "pass" for row in rows) and len(rows) == 2:
            compared = compare_pair(independent[rows[0]["id"]], independent[rows[1]["id"]], 1)
            blueprint = {key: value for key, value in compared.items() if key != "pair"}
            stored = original["blueprint_pilot"]
            for key, value in blueprint.items():
                same(value, stored[key], "stored_blueprint." + key)
            emit("blueprint", **identity, result=blueprint,
                 scope="One fixed-order pair; no replication, equivalence, inferred direction or acceptance claim")
        result = {"arms": independent, "workloads": workloads, "blueprint": blueprint,
                  "errors": verified["errors"], "stored_reduced_metrics_and_headers_equal": True}
    save(output / "independent-reduction.json", result)
    return {"kind": "draw" if draw else "benchmark", **identity, "source_closure": closure,
            "runtime_closure": runtime, "recorded": len(rows), "original_errors": verified["errors"],
            "independent_reduction_sha256": digest(output / "independent-reduction.json"),
            "original_reader_sha256": digest(output / "original-reader.json")}


def replay_qualification(root, output, identity):
    module = reader_module("qualification")
    record = read_json(root / "qualification.json")
    need(record.get("schema") == module.SCHEMA and record.get("mission") == "WB-ERGONOMICS-NETGRAPH-002",
         "Foreign graphical cohort")
    need(record.get("source_commit") == APPLICATION and record.get("source_tree") == TREE,
         "Graphical cohort source identity differs")
    runtime = runtime_closure(record["runtime"], record["engine"])
    need(record["population"] == [case[0] for case in module.CASES],
         "Graphical planned population differs")
    need(len(record["cases"]) <= len(module.CASES), "Unexpected extra graphical case")
    actual_index = module.files(root)
    need(actual_index == record["files_sha256"], "Original complete graphical payload index differs")
    emit_file(root / "qualification.json", {**identity, "member": "qualification.json"})
    emit("graphical_original_status", **identity, original_passed=record["passed"],
         planned=len(module.CASES), recorded=len(record["cases"]),
         failed_cases=[row["name"] for row in record["cases"] if not row["passed"]],
         qualification_sha256=digest(root / "qualification.json"))
    results = []
    for row, case in zip(record["cases"], module.CASES):
        name, script, marker, receipt = case
        need(row["name"] == name and row["script"] == "godot/tests/" + script,
             "Original graphical case order/script differs")
        need(sha(blob(row["script"])) == row["script_sha256"], "Original graphical script bytes differ")
        log_path = root / name / "process.log"
        need(digest(log_path) == row["process"]["log_sha256"], "Original graphical process log differs")
        error = None
        replayed = None
        try:
            replayed = module.summary(root / name, case, SOURCE)
        except (ValueError, KeyError, TypeError, OSError) as exc:
            error = str(exc)
        if row["passed"]:
            need(error is None and row["process"]["exit_code"] == 0
                 and row["process"]["timed_out"] is False, "Original passing graphical case does not replay")
            same(replayed, row["summary"], "stored_graphical_summary." + name)
        result = {"name": name, "original_passed": row["passed"],
                  "process_exit_code": row["process"]["exit_code"],
                  "process_timed_out": row["process"]["timed_out"],
                  "process_seconds": row["process"]["seconds"],
                  "original_argv": row["process"]["argv"],
                  "original_error": row.get("error"), "original_summary": row.get("summary"),
                  "summary_replay_error": error, "script_sha256": row["script_sha256"],
                  "process_log_sha256": row["process"]["log_sha256"]}
        results.append(result)
        compact = {key: value for key, value in result.items() if key != "original_summary"}
        stored_summary = row.get("summary")
        compact["original_summary_canonical_sha256"] = sha(canonical(stored_summary))
        if isinstance(stored_summary, dict):
            compact["checks"] = stored_summary.get("checks")
            failures = stored_summary.get("failures")
            compact["failure_count"] = len(failures) if isinstance(failures, list) else failures
        emit("graphical_case", **identity, result=compact)
        if not row["passed"]:
            for path in sorted((root / name).rglob("*")):
                if path.is_file() and path.suffix in (".json", ".log") and "profiles" not in path.parts:
                    emit_file(path, {**identity, "case": name, "member": path.relative_to(root).as_posix()})
    by_name = {row["name"]: row for row in record["cases"]}
    restarts = {}
    for label, writer, reader, function in (
        ("canvas", "canvas-save-load", "canvas-reopen", module.verify_canvas_restart),
        ("preferences", "preferences-seed", "preferences-reopen", module.verify_preferences_restart),
    ):
        if all(by_name.get(name, {}).get("passed") is True for name in (writer, reader)):
            function(by_name[writer], by_name[reader], root)
            restarts[label] = "original_committed_restart_reader_pass"
        else:
            restarts[label] = "not_qualified_incomplete_or_failed_original_pair"
    result = {"source_commit": APPLICATION, "source_tree": TREE, "original_passed": record["passed"],
              "planned": len(module.CASES), "recorded": len(results),
              "original_passed_cases": sum(row["original_passed"] is True for row in results),
              "results": results, "restarts": restarts, "runtime_closure": runtime,
              "indexed_members": len(actual_index), "index_canonical_sha256": sha(canonical(actual_index)),
              "scope": "Read-only partial receipt/source/index/case-summary replay. "
                       "Whole qualification.verify is not invoked without materialized engine/native bytes. "
                       "An original failed or incomplete cohort remains failed; no curation acceptance."}
    save(output / "graphical-replay.json", result)
    emit("graphical_cohort", **identity, result={key: value for key, value in result.items() if key != "results"})
    return result


def inventory(root, output, identity, inspection):
    selected = inspection.get("files", [])
    need(isinstance(selected, list) and len(selected) <= 32, "Unbounded inventory file selectors")
    index_name = inspection.get("index")
    index = None
    if index_name:
        index_name = relative(index_name)
        original_index = read_json(root / index_name)
        field = inspection.get("index_field")
        if field is not None:
            need(field == "files_sha256" and index_name == "qualification.json",
                 "Unsupported nested original index")
            need(original_index.get("source_commit") == identity["source_commit"]
                 and original_index.get("source_tree") == identity["source_tree"],
                 "Original indexed qualification belongs to a different source")
            if identity["artifact_id"] == PREDECESSOR["id"]:
                need(original_index.get("passed") is True
                     and original_index.get("population") == [row["name"] for row in original_index["cases"]]
                     and all(row.get("passed") is True for row in original_index["cases"]),
                     "Predecessor image provenance is not its complete originally passed cohort")
            index = original_index[field]
        else:
            index = original_index
        need(isinstance(index, dict) and 0 < len(index) <= 10000, "Invalid original file index")
        for name, expected in index.items():
            path = root / relative(name)
            need(isinstance(expected, str) and re.fullmatch("[0-9a-f]{64}", expected)
                 and path.is_file() and digest(path) == expected, "Indexed original member differs")
        # Art's committed driver deliberately indexes regular top-level files,
        # excluding hashes.json; profile subtrees are outside that receipt.
        if field == "files_sha256":
            actual = {path.relative_to(root).as_posix() for path in root.rglob("*")
                      if path.is_file() and path.name != "qualification.json" and "profiles" not in path.parts}
            need(set(index) == actual, "Original complete qualification index population differs")
            emit("indexed_qualification_identity", **identity, original_passed=original_index["passed"],
                 original_case_count=len(original_index["cases"]), indexed_members=len(index),
                 qualification_sha256=digest(root / index_name),
                 scope="Original source-bound index and recorded cohort status; no current-reader or engine requalification")
        if index_name == "hashes.json":
            actual = {path.name for path in root.iterdir() if path.is_file() and path.name != index_name}
            need(set(index) == actual, "Art top-level original index population differs")
    inventory_rows = {}
    for path in sorted(root.rglob("*")):
        if path.is_file():
            inventory_rows[path.relative_to(root).as_posix()] = {
                "bytes": path.stat().st_size, "sha256": digest(path)}
    save(output / "inventory.json", inventory_rows)
    emit("inventory", **identity, members=len(inventory_rows),
         indexed_members=len(index) if index is not None else None,
         original_index_sha256=digest(root / index_name) if index_name else None,
         scope="Authenticated original inventory only; application/Art assertions require separate raw receipt review")
    for name in selected:
        path = root / relative(name)
        need(path.is_file() and (index is None or name == index_name or name in index),
             "Requested original file is absent/unindexed")
        emit_file(path, {**identity, "member": name})
        if path.suffix == ".log":
            lines = [line for line in path.read_text(encoding="utf-8", errors="replace").splitlines()
                     if any(marker in line for marker in
                            ("ART_FINAL_STARTUP ", "ERROR", "FAIL", "Traceback", "ART_WORKBENCH_FINAL"))]
            emit("log_observations", **identity, member=name, matching_lines=lines[:256],
                 matching_total=len(lines), truncated=len(lines) > 256)
    return {"kind": "inventory", **identity, "members": len(inventory_rows),
            "indexed_members": len(index) if index is not None else None,
            "inventory_sha256": digest(output / "inventory.json")}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--request", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    need(not args.output.exists(), "Use a fresh relay output directory; no overwrite")
    args.output.mkdir(parents=True)
    request = read_json(args.request)
    save(args.output / "request.json", request)
    need(request.get("schema") == SCHEMA and request.get("repository") == REPOSITORY
         and request.get("source_commit") == APPLICATION and request.get("source_tree") == TREE,
         "Relay request is not the fixed approved application")
    entries = request.get("artifacts")
    need(isinstance(entries, list) and 0 < len(entries) <= MAX_ARTIFACTS
         and len({entry["id"] for entry in entries}) == len(entries), "Invalid artifact request population")
    need(all(type(entry.get("size_in_bytes")) is int and 0 < entry["size_in_bytes"] <= MAX_ARCHIVE
             and type(entry.get("run_id")) is int and entry["run_id"] > 0
             and re.fullmatch("[0-9a-f]{64}", entry.get("sha256", ""))
             for entry in entries), "Invalid artifact expected identity")
    token = os.environ.get("GH_TOKEN", "")
    need(bool(token), "Read-only job token is required")
    validate_checkout(args.source)
    before = git("status", "--porcelain", "--untracked-files=no").decode()
    need(not before, "Application checkout has tracked changes")
    emit("relay_start", source_commit=APPLICATION, source_tree=TREE,
         request_sha256=digest(args.request), reader_sha256=digest(Path(__file__)),
         artifacts=len(entries), observation_policy="No engine execution, measurements, retries or source mutation")
    results, failures = [], []
    for entry in entries:
        folder = args.output / str(entry["id"])
        folder.mkdir()
        try:
            unpack, index = acquire(entry, folder, token)
            for name in entry.get("artifact_files", []):
                need(name in index, "Requested original top-level artifact receipt is absent")
                emit_file(unpack / name, {"artifact_id": entry["id"], "member": name,
                          "artifact_root_file": True, **artifact_identity(entry)})
            inspections = entry.get("inspections")
            need(isinstance(inspections, list) and 0 < len(inspections) <= 16, "Invalid inspection population")
            for number, inspection in enumerate(inspections):
                relative_root = relative(inspection["root"])
                root = unpack / relative_root
                need(root.is_dir(), "Requested original evidence root is absent")
                output = folder / ("inspection-" + str(number + 1))
                output.mkdir()
                identity = {"artifact_id": entry["id"], "root": relative_root, **artifact_identity(entry)}
                kind = inspection["kind"]
                if kind in ("benchmark", "draw"):
                    result = replay_campaign(root, output, identity, draw=kind == "draw")
                elif kind == "qualification":
                    result = replay_qualification(root, output, identity)
                elif kind == "inventory":
                    result = inventory(root, output, identity, inspection)
                else:
                    raise ValueError("Unknown relay inspection kind")
                if kind != "inventory":
                    for name in inspection.get("files", []):
                        name = relative(name)
                        need(relative_root + "/" + name in index, "Requested export is absent from original ZIP")
                        emit_file(root / name, {**identity, "member": name})
                results.append(result)
            after_index = {name: {"bytes": (unpack / name).stat().st_size,
                                  "sha256": digest(unpack / name)} for name in index}
            need(after_index == index, "Read-only relay changed original extracted bytes")
            save(folder / "closure.json", {"artifact_id": entry["id"],
                 "archive_sha256": digest(folder / "original.zip"),
                 "index_sha256": sha(canonical(index)), "all_extracted_original_files_unchanged": True})
        except Exception as exc:
            # Do not expose HTTP signed URLs, headers or token through exception repr.
            message = str(exc) if isinstance(exc, (ValueError, KeyError, TypeError)) else type(exc).__name__
            failure = {"artifact_id": entry["id"], "error": message, "type": type(exc).__name__}
            save(folder / "relay-failure.json", failure)
            failures.append(failure)
            emit("relay_failure", **failure)
    need(git("status", "--porcelain", "--untracked-files=no").decode() == before,
         "Application checkout changed during read-only replay")
    summary = {"schema": "wb002-evidence-relay-v1", "source_commit": APPLICATION, "source_tree": TREE,
               "request_sha256": digest(args.request), "results": results, "relay_errors": failures,
               "scope": "Artifact custody and independent archival replay, not a new application run. "
                        "Original failed campaigns and adverse numerical outcomes remain unchanged."}
    save(args.output / "relay-summary.json", summary)
    emit("relay_complete", artifact_count=len(entries), inspections=len(results), errors=failures,
         summary_sha256=digest(args.output / "relay-summary.json"))
    return 1 if failures else 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as error:
        message = str(error) if isinstance(error, (ValueError, KeyError, TypeError)) else type(error).__name__
        emit("relay_fatal", error=message, type=type(error).__name__)
        raise SystemExit(1)
