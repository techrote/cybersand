#!/usr/bin/env python3
"""Read-only cross-source checks of unchanged native Wave/epoch fixtures.

This observer is auxiliary. It does not qualify performance, desktop execution,
or exact Wave live-state persistence, and never changes the frozen material PR.
"""
from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path
import platform
import re
import shutil
import signal
import subprocess
import sys
import tarfile
import time
import traceback

SOURCES = {
    "material": "6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b",
    "composition": "0900f6088d95d213681f99d895604fb66e18e87b",
}
FIXTURE_REF = SOURCES["composition"]
FIXTURES = ["native/tests/test_wave_mask_extremes.cpp", "native/tests/test_epoch_wrap.cpp"]
CORE = ["native/src/world.cpp", "native/src/material_rules.cpp",
        "native/src/scheduler_geometry.cpp", "native/src/settled_world_discovery.cpp"]
DEFINES = ["CYBERSAND_EPOCH_CLEAR_VERIFY", "CYBERSAND_VERIFY_EPOCH_CLEAR_CERTIFICATE",
           "CYBERSAND_VERIFY_ACTIVITY_SUMMARIES", "CYBERSAND_VERIFY_RESTING_METADATA_CERTIFICATE",
           "CYBERSAND_VERIFY_BOTANICAL_NOOP_CACHE", "CYBERSAND_NATIVE_WORK_PROFILE",
           "CYBERSAND_PHYSICAL_HASH_ORACLE", "CYBERSAND_VERIFY_RESIDENT_ORDER"]
FLAGS = ["-std=c++20", "-O2", "-pthread"] + ["-D" + x for x in DEFINES]
ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "build/material-native-seams"
REPORT = {"schema": 1, "status": "incomplete", "sources": SOURCES, "fixture_ref": FIXTURE_REF,
          "configured_workers": [1, 4], "actual_worker_participation_measured": False,
          "performance_qualification": False, "desktop_qualification": False,
          "exact_wave_live_state_continuation_claim": False, "processes": [],
          "comparisons": [], "builds": {}, "verification_defines": DEFINES}

def digest(data):
    return hashlib.sha256(data).hexdigest()

def write_json(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, sort_keys=True, indent=2) + "\n")

def save_report():
    write_json(OUT / "report.json", REPORT)

def command(name, argv, cwd=ROOT, timeout=300):
    logs = OUT / "logs"
    logs.mkdir(parents=True, exist_ok=True)
    stdout_path, stderr_path = logs / (name + ".stdout"), logs / (name + ".stderr")
    record = {"name": name, "argv": list(map(str, argv)), "cwd": str(cwd),
              "timeout_seconds": timeout, "natural_exit": False,
              "returncode": None, "termination_kind": "not_started"}
    REPORT["processes"].append(record)
    save_report()
    started = time.monotonic()
    error = None
    process = None

    def terminate_group():
        if process is None:
            return
        try:
            os.killpg(process.pid, signal.SIGTERM)
        except ProcessLookupError:
            pass
        try:
            process.wait(timeout=5)
        except subprocess.TimeoutExpired:
            try:
                os.killpg(process.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
            process.wait(timeout=5)
        # The compiler driver may exit before a descendant; close the owned group too.
        try:
            os.killpg(process.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass

    with stdout_path.open("wb") as stdout, stderr_path.open("wb") as stderr:
        try:
            process = subprocess.Popen(record["argv"], cwd=cwd, stdout=stdout, stderr=stderr,
                                       start_new_session=True)
            record.update(pid=process.pid, termination_kind="running")
            save_report()
            try:
                returncode = process.wait(timeout=timeout)
                record.update(returncode=returncode, natural_exit=returncode >= 0,
                              termination_kind="exited" if returncode >= 0 else "signal",
                              signal_number=-returncode if returncode < 0 else None)
            except subprocess.TimeoutExpired:
                record.update(timed_out=True, termination_kind="timeout")
                terminate_group()
                record["returncode"] = process.returncode
        except BaseException as exc:
            record.update(termination_kind="observer_exception", exception=repr(exc))
            try:
                terminate_group()
            except Exception as cleanup:
                record["cleanup_exception"] = repr(cleanup)
            if process is not None:
                record["returncode"] = process.returncode
            error = exc
    record["elapsed_wall_seconds_not_a_performance_measure"] = time.monotonic() - started
    for label, path in [("stdout", stdout_path), ("stderr", stderr_path)]:
        data = path.read_bytes()
        record[label] = {"path": str(path.relative_to(OUT)), "bytes": len(data), "sha256": digest(data)}
    save_report()
    if error is not None:
        raise error
    if not record["natural_exit"] or record["returncode"] != 0:
        raise RuntimeError("Command failed or incomplete: " + name)
    return stdout_path.read_bytes(), stderr_path.read_bytes()

def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT)

def source_checkout(role, ref):
    command("fetch-" + role, ["git", "fetch", "--no-tags", "--depth=1", "origin", ref])
    if git("rev-parse", ref + "^{commit}").decode().strip() != ref:
        raise RuntimeError("Exact commit mismatch")
    target = OUT / "sources" / role
    target.mkdir(parents=True)
    archive = OUT / (role + "-native.tar")
    command("archive-" + role, ["git", "archive", "--format=tar", "--output=" + str(archive), ref, "native"])
    with tarfile.open(archive) as package:
        for member in package.getmembers():
            if not (member.name == "native" or member.name.startswith("native/")) or member.issym() or member.islnk():
                raise RuntimeError("Unexpected native archive member")
        package.extractall(target, filter="data")
    inventory = {}
    for row in git("ls-tree", "-r", "-z", ref, "--", "native").split(b"\0"):
        if not row:
            continue
        metadata, raw_path = row.split(b"\t", 1)
        mode, kind, blob = metadata.decode().split(" ")
        path = raw_path.decode()
        if kind != "blob" or mode not in ("100644", "100755"):
            raise RuntimeError("Unexpected native source type")
        data = (target / path).read_bytes()
        actual_blob = hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest()
        if actual_blob != blob:
            raise RuntimeError("Native blob mismatch: " + path)
        inventory[path] = {"git_blob": blob, "mode": mode, "bytes": len(data), "sha256": digest(data)}
    actual_files = {str(p.relative_to(target)) for p in target.rglob("*") if p.is_file()}
    if actual_files != set(inventory):
        raise RuntimeError("Native inventory mismatch")
    write_json(OUT / (role + "-native-inputs.json"), inventory)
    REPORT["builds"][role] = {"source": ref, "tree": git("rev-parse", ref + "^{tree}").decode().strip(),
                             "native_tree": git("rev-parse", ref + ":native").decode().strip(),
                             "native_input_count": len(inventory)}
    return target

def validate_trace(data, ticks, columns):
    lines = data.decode("ascii").splitlines()
    if len(lines) != ticks:
        raise RuntimeError("Missing or extra trace rows")
    for number, line in enumerate(lines, 1):
        parts = line.split()
        if len(parts) != columns or parts[0] != str(number):
            raise RuntimeError("Invalid trace sequence")
        if any(re.fullmatch("[0-9a-f]{16}", value) is None for value in parts[1:]):
            raise RuntimeError("Invalid physical hash")
    return len(lines)

def main():
    OUT.mkdir(parents=True, exist_ok=False)
    REPORT["observer_source"] = git("rev-parse", "HEAD").decode().strip()
    REPORT["observer_tree"] = git("rev-parse", "HEAD^{tree}").decode().strip()
    REPORT["github"] = {k: os.environ.get(k) for k in
                        ["GITHUB_RUN_ID", "GITHUB_RUN_ATTEMPT", "GITHUB_SHA", "GITHUB_WORKFLOW", "RUNNER_OS"]}
    REPORT["platform"] = platform.platform()
    REPORT["cpu_affinity"] = sorted(os.sched_getaffinity(0)) if hasattr(os, "sched_getaffinity") else None
    for path in ["tools/material_convergence/native_seam_trace.py",
                 ".github/workflows/material-native-seam-trace.yml"]:
        target = OUT / "observer" / path
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT / path, target)
    command("compiler-version", ["g++", "--version"])
    command("cpu", ["lscpu"])
    sources = {role: source_checkout(role, ref) for role, ref in SOURCES.items()}
    fixture_dir = OUT / "fixtures"
    fixture_dir.mkdir()
    fixture_data = {}
    for path in FIXTURES:
        data = git("show", FIXTURE_REF + ":" + path)
        fixture = fixture_dir / Path(path).name
        fixture.write_bytes(data)
        if data != (sources["composition"] / path).read_bytes():
            raise RuntimeError("Fixture changed")
        fixture_data[path] = {"source": FIXTURE_REF, "git_blob": git("rev-parse", FIXTURE_REF + ":" + path).decode().strip(),
                              "sha256": digest(data), "bytes": len(data)}
    REPORT["fixtures"] = fixture_data
    traces = {}
    cases = [("wave-w" + str(w), "test_wave_mask_extremes", ["120", str(w)], 120, 3,
              b"failed high=0 low=0\n") for w in [1, 4]]
    cases += [("epoch-" + mode + "-w" + str(w), "test_epoch_wrap", ["800", str(w), mode], 800, 2,
               b"failed=0\n") for mode in ["dense", "sparse", "small", "none"] for w in [1, 4]]
    for role, source in sources.items():
        build = OUT / "binaries" / role
        build.mkdir(parents=True)
        objects = []
        for path in CORE:
            obj = build / (Path(path).stem + ".o")
            command("compile-" + role + "-" + Path(path).stem,
                    ["g++", *FLAGS, "-I", source / "native/include", "-c", source / path, "-o", obj])
            objects.append(obj)
        binaries = {}
        for path in FIXTURES:
            stem = Path(path).stem
            binary = build / stem
            command("link-" + role + "-" + stem,
                    ["g++", *FLAGS, "-I", source / "native/include", fixture_dir / Path(path).name,
                     *objects, "-o", binary])
            binaries[stem] = binary
        REPORT["builds"][role]["binaries"] = {
            name: {"path": str(path.relative_to(OUT)), "sha256": digest(path.read_bytes()), "bytes": path.stat().st_size}
            for name, path in binaries.items()}
        for name, executable, args, ticks, columns, stderr_expected in cases:
            stdout, stderr = command("run-" + role + "-" + name, [binaries[executable], *args], timeout=240)
            if stderr != stderr_expected:
                raise RuntimeError("Unexpected native stderr: " + name)
            validate_trace(stdout, ticks, columns)
            traces[(role, name)] = stdout
    for name, _, _, ticks, _, _ in cases:
        left, right = traces[("material", name)], traces[("composition", name)]
        if left != right:
            raise RuntimeError("Cross-source trace differs: " + name)
        REPORT["comparisons"].append({"kind": "cross_source", "case": name, "rows": ticks, "sha256": digest(left)})
    for role in SOURCES:
        for prefix, ticks in [("wave", 120)] + [("epoch-" + x, 800) for x in ["dense", "sparse", "small", "none"]]:
            left, right = traces[(role, prefix + "-w1")], traces[(role, prefix + "-w4")]
            if left != right:
                raise RuntimeError("Configured-worker trace differs: " + role + " " + prefix)
            REPORT["comparisons"].append({"kind": "configured_worker", "role": role, "case": prefix,
                                          "rows": ticks, "sha256": digest(left)})
    REPORT.update(status="passed", native_processes=20, cross_source_pairs=10,
                  configured_worker_pairs=10, physical_hash_trace_rows_per_role=6640)
    save_report()

if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        REPORT.update(status="failed", error=str(exc), traceback=traceback.format_exc())
        OUT.mkdir(parents=True, exist_ok=True)
        save_report()
        raise
    finally:
        if OUT.exists():
            inventory = {}
            for path in sorted(OUT.rglob("*")):
                if path.is_file() and path.name != "payload-inventory.json":
                    data = path.read_bytes()
                    inventory[str(path.relative_to(OUT))] = {"bytes": len(data), "sha256": digest(data)}
            write_json(OUT / "payload-inventory.json", inventory)
