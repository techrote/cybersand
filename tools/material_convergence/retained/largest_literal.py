#!/usr/bin/env python3
"""Separate functional largest-forest witness; never a performance admission."""
from __future__ import annotations
import argparse
import csv
import gzip
import hashlib
import importlib.util
import io
import json
import os
from pathlib import Path
import platform
import signal
import struct
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
CONTROL = "867b31fcb3bee9a7b092e74641e30053fe1bb27a"
CANDIDATE = "6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b"
APPARATUS = Path("native/bench/material_largest_literal.cpp")
HELPER = Path("native/bench/megaflora_scale.cpp")
HELPER_SHA = "c67ef016aa2474f53a66c606816de9505355a437674690ffe49988889dc0320c"
COMPARE = Path("tools/megaflora_performance/compare.py")
WORKFLOW = Path(".github/workflows/material-largest-literal.yml")
TICKS = [0,64,254,255,256,257,1024,4096,8192,16384,21246,21247,32768]
ROLES = {"control": CONTROL, "candidate": CANDIDATE}


def write(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n")


def digest(path):
    value = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            value.update(block)
    return value.hexdigest()


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT, text=True).strip()


def bytes_at(ref, path):
    return subprocess.check_output(["git", "show", ref + ":" + str(path)], cwd=ROOT)


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def execute(command, output, timeout):
    output.mkdir(parents=True, exist_ok=False)
    stdout, stderr = output / "stdout.log", output / "stderr.log"
    record = {"command": command, "cwd": str(ROOT), "status": "running",
              "wall_timeout_seconds": timeout,
              "started_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())}
    write(output / "process.json", record)
    start, process = time.monotonic(), None
    timed_out = False
    try:
        with stdout.open("wb") as out, stderr.open("wb") as err:
            process = subprocess.Popen(command, cwd=ROOT, stdout=out, stderr=err,
                                       start_new_session=True)
            record["pid"] = process.pid
            write(output / "process.json", record)
            published = 0
            while True:
                remaining = timeout - (time.monotonic() - start)
                if remaining <= 0:
                    timed_out = True
                    os.killpg(process.pid, signal.SIGTERM)
                    try:
                        code = process.wait(timeout=5)
                    except subprocess.TimeoutExpired:
                        os.killpg(process.pid, signal.SIGKILL)
                        code = process.wait(timeout=10)
                    break
                try:
                    code = process.wait(timeout=min(20, remaining))
                    break
                except subprocess.TimeoutExpired:
                    with stdout.open("rb") as live:
                        live.seek(published)
                        new_output = live.read()
                        published += len(new_output)
                    if new_output:
                        print(new_output.decode("utf-8", errors="replace"), end="", flush=True)
        record.update(returncode=code,
                      exit_kind="timeout" if timed_out else "signal" if code < 0 else "natural",
                      status="incomplete" if timed_out or code < 0 else "passed" if code == 0 else "failed")
    except BaseException as error:
        record.update(status="failed", exception=repr(error))
        if process is not None and process.poll() is None:
            os.killpg(process.pid, signal.SIGKILL)
            process.wait(timeout=10)
        raise
    finally:
        record["observer_wall_seconds_not_native_timing"] = time.monotonic() - start
        for path in (stdout, stderr):
            if path.exists():
                record[path.name] = {"bytes": path.stat().st_size, "sha256": digest(path)}
        write(output / "process.json", record)
    return record


def seal_snapshots(output):
    rows = {}
    for path in sorted((output / "captures").glob("tick-*")):
        if path.suffix not in {".cells", ".cyps"}:
            continue
        original = {"bytes": path.stat().st_size, "sha256": digest(path)}
        compressed = path.with_name(path.name + ".gz")
        with path.open("rb") as source, compressed.open("wb") as target:
            with gzip.GzipFile(filename="", fileobj=target, mode="wb", compresslevel=6, mtime=0) as packed:
                for block in iter(lambda: source.read(1024 * 1024), b""):
                    packed.write(block)
        check, count = hashlib.sha256(), 0
        with gzip.open(compressed, "rb") as stream:
            for block in iter(lambda: stream.read(1024 * 1024), b""):
                check.update(block); count += len(block)
        require(count == original["bytes"] and check.hexdigest() == original["sha256"],
                "Lossless checkpoint compression mismatch")
        rows[path.relative_to(output).as_posix()] = {
            **original, "gzip_path": compressed.relative_to(output).as_posix(),
            "gzip_bytes": compressed.stat().st_size, "gzip_sha256": digest(compressed)}
        write(output / "snapshot-manifest.json", {"snapshots": rows})
        path.unlink()
    write(output / "snapshot-manifest.json", {"snapshots": rows})


def inventory(output):
    rows = {}
    for path in sorted(output.rglob("*")):
        if path.is_file() and path != output / "artifact-manifest.json":
            rows[path.relative_to(output).as_posix()] = {
                "bytes": path.stat().st_size, "sha256": digest(path)}
    write(output / "artifact-manifest.json", {"files": rows})

def run_role(role, output):
    output.mkdir(parents=True, exist_ok=False)
    report = {
        "schema": 1, "status": "running", "role": role, "source_commit": ROLES[role],
        "source_tree": git("rev-parse", ROLES[role] + "^{tree}"),
        "observer_commit": git("rev-parse", "HEAD"),
        "observer_tree": git("rev-parse", "HEAD^{tree}"),
        "run_id": os.environ.get("GITHUB_RUN_ID"),
        "run_attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
        "runner_name": os.environ.get("RUNNER_NAME"),
        "platform": platform.platform(),
        "python": sys.version,
        "observer_cpp_sha256": digest(ROOT / APPARATUS),
        "controller_sha256": digest(Path(__file__)),
        "workflow_sha256": digest(ROOT / WORKFLOW),
        "fixture_source": CANDIDATE, "fixture_sha256": HELPER_SHA,
        "scope": "FUNCTIONAL_LITERAL_STATE_ONLY_NOT_PERFORMANCE_OR_ADMISSION",
        "original_native_budget_seconds": 600,
        "original_performance_gate_executed": False,
        "functional_process_wall_timeout_seconds": 3600,
        "native_timing_measured": False,
    }
    write(output / "role-report.json", report)
    try:
        require(git("rev-parse", "HEAD:" + str(COMPARE)) ==
                git("rev-parse", CANDIDATE + ":" + str(COMPARE)),
                "Retained source/build apparatus changed")
        spec = importlib.util.spec_from_file_location("literal_retained_compare", ROOT / COMPARE)
        retained = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(retained)
        sources = retained.stage_sources(output, CONTROL, ROOT, ROOT / APPARATUS,
                                         candidate_ref=CANDIDATE, apparatus_path=APPARATUS)
        helper = bytes_at(CANDIDATE, HELPER)
        require(hashlib.sha256(helper).hexdigest() == HELPER_SHA,
                "Immutable original scale fixture differs")
        for name in ROLES:
            target = output / "sources" / name / HELPER
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(helper)
        write(output / "fixture-binding.json", {
            "source": CANDIDATE, "path": str(HELPER),
            "git_blob": git("rev-parse", CANDIDATE + ":" + str(HELPER)),
            "sha256": HELPER_SHA, "observer_cpp_sha256": report["observer_cpp_sha256"],
            "production_native_inputs": sources[role]["native_inputs_sha256"],
        })
        (output / "cpuinfo.txt").write_text(Path("/proc/cpuinfo").read_text())
        (output / "meminfo-before.txt").write_text(Path("/proc/meminfo").read_text())
        report["native_inputs_sha256"] = sources[role]["native_inputs_sha256"]
        report["native_input_count"] = len(sources[role]["inputs"])
        report["compiler"] = subprocess.check_output(["g++-13", "--version"], text=True)
        write(output / "role-report.json", report)
        write(output / "build-plan.json", {
            "status": "planned_not_execution_evidence", "compiler": "g++-13",
            "flags": retained.compiler_flags(False, False, []),
            "translation_units": ["native/src/" + x + ".cpp" for x in retained.CORE],
            "apparatus": str(APPARATUS), "source": ROLES[role],
            "execution_receipt": "build/" + role + "/build.json",
        })
        binary, build = retained.build(output, role, "g++-13", False, [], sources[role],
                                       apparatus=APPARATUS, binary_name="large_forest_literal")
        require(digest(output / "sources" / role / HELPER) == HELPER_SHA,
                "Original scale helper changed during build")
        report["binary_sha256"] = digest(binary)
        process = execute([str(binary), str(output / "captures")],
                          output / "execution", 3600)
        report["process"] = process
        report["status"] = process["status"]
        if process["status"] == "passed":
            summary = json.loads((output / "captures/summary.json").read_bytes())
            require(summary["completed_original_ticks"] == 32768 and
                    summary["checkpoints"] == TICKS and
                    summary["configured_workers"] == summary["observed_workers"] == 1 and
                    summary["final_flora"] == 812661 and
                    summary["native_timing_measured"] is False,
                    "Successful native process has incomplete witness scope")
            report["native_summary"] = summary
            require("LARGE_FOREST_LITERAL_PASS ticks=32768 workers=1 checkpoints=13" in
                    (output / "execution/stdout.log").read_text(),
                    "Natural exit lacks mandatory final witness trailer")
    except BaseException as error:
        report.update(status="failed", exception=repr(error))
        raise
    finally:
        try:
            seal_snapshots(output)
        except BaseException as error:
            report.update(status="failed", snapshot_sealing_error=repr(error))
        report["completed_utc"] = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
        write(output / "role-report.json", report)
        inventory(output)
        print("LARGE_FOREST_ROLE_BEGIN")
        print(json.dumps(report, indent=2))
        print("LARGE_FOREST_ROLE_END")
    return 0 if report["status"] == "passed" else 1


def equal_streams(left, right):
    size = 0
    left_hash, right_hash = hashlib.sha256(), hashlib.sha256()
    while True:
        a, b = left.read(1024 * 1024), right.read(1024 * 1024)
        if a != b:
            return False, size, None, None
        if not a:
            return True, size, left_hash.hexdigest(), right_hash.hexdigest()
        left_hash.update(a); right_hash.update(b)
        size += len(a)


def validate_artifact(root):
    record = json.loads((root / "artifact-manifest.json").read_bytes())
    actual = {p.relative_to(root).as_posix() for p in root.rglob("*")
              if p.is_file() and p != root / "artifact-manifest.json"}
    require(set(record["files"]) == actual, "Artifact has missing or unlisted files")
    for name, expected in record["files"].items():
        path = (root / name).resolve()
        require(path.is_relative_to(root.resolve()), "Artifact path escapes its root")
        require(path.stat().st_size == expected["bytes"] and
                digest(path) == expected["sha256"], "Artifact member identity differs: " + name)
    return len(actual)

def compare_roles(inputs, output):
    output.mkdir(parents=True, exist_ok=False)
    result = {
        "schema": 1, "status": "running",
        "scope": "FUNCTIONAL_LITERAL_STATE_ONLY_NOT_PERFORMANCE_OR_ADMISSION",
        "sources": ROLES, "observer_commit": git("rev-parse", "HEAD"),
        "run_id": os.environ.get("GITHUB_RUN_ID"),
        "run_attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
        "producer_artifact_ids": {
            "control": os.environ.get("CONTROL_ARTIFACT_ID"),
            "candidate": os.environ.get("CANDIDATE_ARTIFACT_ID")},
        "original_performance_gate_executed": False,
    }
    write(output / "summary.json", result)
    try:
        checks = []
        for a, b, expected in ((b"abc", b"abc", True), (b"abc", b"abx", False),
                               (b"abc", b"ab", False), (b"abc", b"abcd", False)):
            found, _, _, _ = equal_streams(io.BytesIO(a), io.BytesIO(b))
            require(found is expected, "Literal byte comparator control failed")
            checks.append({"left": a.hex(), "right": b.hex(), "equal": found})
        result["literal_comparator_controls"] = checks
        records, snapshots = {}, {}
        for role, source in ROLES.items():
            root = inputs / role
            members = validate_artifact(root)
            report = json.loads((root / "role-report.json").read_bytes())
            require(report["role"] == role and report["source_commit"] == source and
                    report["run_id"] == result["run_id"] and
                    report["run_attempt"] == result["run_attempt"] and
                    report["observer_commit"] == result["observer_commit"],
                    "Source/role/run/attempt/observer custody mismatch")
            if report["status"] != "passed":
                result["status"] = report["status"]
                raise ValueError("Original functional role is not complete: " + role)
            require(report["process"]["exit_kind"] == "natural" and
                    report["process"]["returncode"] == 0, "No natural role completion")
            require(report["observer_cpp_sha256"] == digest(ROOT / APPARATUS) and
                    report["controller_sha256"] == digest(Path(__file__)) and
                    report["workflow_sha256"] == digest(ROOT / WORKFLOW) and
                    report["fixture_sha256"] == HELPER_SHA,
                    "Observer or retained fixture identity mismatch")
            ledger = json.loads((root / "source-inputs.json").read_bytes())[role]
            native_digest = hashlib.sha256(
                json.dumps(ledger["inputs"], sort_keys=True).encode()).hexdigest()
            require(report["native_inputs_sha256"] == ledger["native_inputs_sha256"] ==
                    native_digest, "Native source digest is not complete")
            expected_paths = git("ls-tree", "-r", "--name-only", source,
                                 "native/include", "native/src").splitlines()
            expected_paths = [p for p in expected_paths if Path(p).suffix in
                              {".hpp", ".h", ".cpp", ".inc"}]
            require(set(ledger["inputs"]) == set(expected_paths),
                    "Incomplete original native source inventory")
            for path in expected_paths:
                source_hash = hashlib.sha256(bytes_at(source, path)).hexdigest()
                require(ledger["inputs"][path] == source_hash and
                        digest(root / "sources" / role / path) == source_hash,
                        "Native source drift: " + role + "/" + path)
            build = json.loads((root / "build" / role / "build.json").read_bytes())
            require(build["source"]["commit"] == source and
                    all(p["returncode"] == 0 and not p.get("timed_out")
                        for p in build["processes"]), "Incomplete original native build")
            require(digest(root / "build" / role / "large_forest_literal") ==
                    report["binary_sha256"] == build["binary_sha256"],
                    "Actual executed native binary identity mismatch")
            require(digest(root / "sources" / role / HELPER) == HELPER_SHA and
                    digest(root / "sources" / role / APPARATUS) ==
                    report["observer_cpp_sha256"], "Compiled apparatus drift")
            snapshots[role] = json.loads((root / "snapshot-manifest.json").read_bytes())["snapshots"]
            expected = {"captures/tick-" + str(t) + "." + extension
                        for t in TICKS for extension in ("cells", "cyps")}
            require(set(snapshots[role]) == expected, "Missing or extra literal checkpoints")
            records[role] = {
                "source": source, "native_inputs": len(expected_paths),
                "artifact_members": members, "binary_sha256": report["binary_sha256"],
                "native_summary": report["native_summary"],
            }
        result["role_reviews"] = records
        left, right = inputs / "control", inputs / "candidate"
        literal = []
        for name in sorted(snapshots["control"]):
            a, b = snapshots["control"][name], snapshots["candidate"][name]
            pa, pb = left / a["gzip_path"], right / b["gzip_path"]
            require(digest(pa) == a["gzip_sha256"] and digest(pb) == b["gzip_sha256"],
                    "Compressed checkpoint identity differs")
            with gzip.open(pa, "rb") as sa, gzip.open(pb, "rb") as sb:
                equal, size, ha, hb = equal_streams(sa, sb)
            require(equal, "Literal native bytes differ: " + name)
            require(size == a["bytes"] == b["bytes"] and
                    ha == a["sha256"] == hb == b["sha256"],
                    "Logical checkpoint custody differs: " + name)
            if name.endswith(".cells"):
                with gzip.open(pa, "rb") as stream:
                    header = stream.read(38)
                require(header[:6] == b"CYMF1\0" and
                        struct.unpack("<4q", header[6:]) == (0, 0, 8192, 1024) and
                        size == 38 + 8192 * 1024 * 6, "Dense tuple coverage differs")
            else:
                with gzip.open(pa, "rb") as stream:
                    require(stream.read(4) == b"CYPS", "Saved-state format marker differs")
            literal.append({"path": name, "bytes": size, "sha256": ha, "literal_equal": True})
        result["literal_checkpoints"] = literal
        result["literal_pairs"] = len(literal)
        result["logical_bytes_compared"] = sum(x["bytes"] for x in literal)
        require((left / "captures/seed-recipe.rects").read_bytes() ==
                (right / "captures/seed-recipe.rects").read_bytes(),
                "Original authored recipe differs")
        result["recipe_sha256"] = digest(left / "captures/seed-recipe.rects")
        state_checks, census_checks = [], []
        for tick in TICKS:
            name = "captures/tick-" + str(tick)
            sa = json.loads((left / (name + ".state.json")).read_bytes())
            sb = json.loads((right / (name + ".state.json")).read_bytes())
            require(sa == sb and sa["tick"] == tick and
                    sa["dense_tuple_cells"] == 8388608,
                    "Complete physical/state/content hash checkpoint differs")
            state_checks.append(sa)
            ca = json.loads((left / (name + ".census.json")).read_bytes())
            cb = json.loads((right / (name + ".census.json")).read_bytes())
            # Exactly these derived-allocation estimates legitimately differ.
            # Every original species/resource/role/bounds/work field remains.
            for field in ("owned_storage_estimate_bytes", "reservation_estimate_bytes"):
                ca.pop(field); cb.pop(field)
            require(ca == cb and ca["tick"] == tick, "Original semantic census differs")
            census_checks.append(ca)
        result["state_checkpoints"] = state_checks
        result["semantic_censuses"] = census_checks
        require((left / "captures/ticks.csv").read_bytes() ==
                (right / "captures/ticks.csv").read_bytes(), "Per-tick semantic work differs")
        with (left / "captures/ticks.csv").open(newline="") as stream:
            work = list(csv.DictReader(stream))
        require([int(r["tick"]) for r in work] == list(range(1, 32769)) and
                all(r["native_ns"] == "0" for r in work) and
                max(int(r["observed_workers"]) for r in work) == 1,
                "Original tick window or actual worker coverage incomplete")
        result["semantic_work_rows"] = len(work)
        result["semantic_work_sha256"] = digest(left / "captures/ticks.csv")
        for path in ("summary.json", "post-window-replay.json"):
            a = json.loads((left / "captures" / path).read_bytes())
            b = json.loads((right / "captures" / path).read_bytes())
            if path == "post-window-replay.json":
                for field in ("save_ns", "restore_ns"):
                    a.pop(field); b.pop(field)
                require(a["initial_physical_equal"] and a["continued_physical_equal"] and
                        a["continuation_ticks"] == 64, "Supported native replay failed")
            require(a == b, "Original summary/replay differs: " + path)
        result.update(status="passed", completed_original_ticks=32768,
                      actual_workers=1, original_final_flora=812661,
                      production_admission_granted=False)
        return 0
    except BaseException as error:
        if result["status"] == "running":
            result["status"] = "failed"
        result["exception"] = repr(error)
        raise
    finally:
        result["completed_utc"] = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
        write(output / "summary.json", result)
        print("LARGE_FOREST_COMPARE_BEGIN")
        # Native censuses and per-file custody remain complete in the artifact.
        print(json.dumps({k: v for k, v in result.items()
                          if k not in {"semantic_censuses"}}, indent=2))
        print("LARGE_FOREST_COMPARE_END")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--role", choices=("control", "candidate", "compare"), required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--inputs", type=Path)
    args = parser.parse_args()
    if args.role == "compare":
        require(args.inputs is not None, "Comparison input artifacts are required")
        return compare_roles(args.inputs.resolve(), args.output.resolve())
    return run_role(args.role, args.output.resolve())


if __name__ == "__main__":
    raise SystemExit(main())
