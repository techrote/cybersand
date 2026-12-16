#!/usr/bin/env python3
"""Counterbalanced same-host comparison of the original 6000-step mixed fixture.

All variants use the same pinned engine, fresh candidate runtime with identical
native input roster, Rapier binary, and fixture bytes. No full repository clone
or dependency rebuild. Only the exact changed script/test paths are overlaid.
"""
from __future__ import annotations
import argparse
import datetime
import hashlib
import json
import os
from pathlib import Path
import platform
import shutil
import statistics
import subprocess
import tempfile
import time

from gate_records import application_result

ROOT = Path(__file__).resolve().parents[2]
BASE = "e78ee70b03696f8a9e49b1afb11f7ac25b20463a"
QUALIFIED = "b0acff0546d80acf076e965ea610720314e5f2bc"
SUITE = "pixelflyers/test_flight_workbench.gd"
ORDER = ("baseline", "qualified", "candidate", "candidate", "qualified", "baseline")

def need(ok, message):
    if not ok:
        raise ValueError(message)

def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT, timeout=90)

def sha(data):
    return hashlib.sha256(data).hexdigest()

def canonical(data):
    return data.replace(b"\r\n", b"\n")

def hash_file(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()

def committed(ref, path):
    return git("show", ref+":"+path)

def snapshot(path):
    disk = shutil.disk_usage(path)
    row = {"utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
           "system": platform.platform(), "cpu_visible": os.cpu_count(),
           "workspace_path": str(path), "disk_total_bytes": disk.total,
           "disk_free_bytes": disk.free, "compiler": shutil.which("g++") or shutil.which("clang"),
           "git": shutil.which("git")}
    if hasattr(os, "statvfs"):
        stats = os.statvfs(path)
        row["inodes_free"] = stats.f_favail
        row["shm_free_bytes"] = shutil.disk_usage("/dev/shm").free if Path("/dev/shm").exists() else None
    for name in ("memory.max", "memory.current", "cpu.max", "pids.max"):
        source = Path("/sys/fs/cgroup") / name
        if source.is_file():
            row[name] = source.read_text().strip()
    if Path("/proc/meminfo").is_file():
        row["meminfo"] = [line for line in Path("/proc/meminfo").read_text().splitlines()
                          if line.startswith(("MemTotal:", "MemAvailable:", "SwapTotal:"))]
    return row

def prepare(source, destination, revision, head):
    shutil.copytree(source, destination, ignore=shutil.ignore_patterns(".godot"))
    changes = []
    for entry in git("diff", "--name-status", "--no-renames", revision, head, "--", "godot").decode().splitlines():
        status, name = entry.split("\t", 1)
        need(status in ("A", "M", "D") and name.startswith(("godot/scripts/", "godot/tests/")),
             "Unreviewed project difference: "+entry)
        relative = name.removeprefix("godot/")
        target = destination / relative
        if status in ("A", "M"):
            need(canonical((source / relative).read_bytes()) == canonical(committed(head, name)),
                 "Candidate source differs from committed file: "+name)
        if status == "A":
            target.unlink()
            uid = target.with_name(target.name+".uid")
            if uid.exists():
                uid.unlink()
        else:
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(committed(revision, name))
            need(canonical(target.read_bytes()) == canonical(committed(revision, name)),
                 "Overlay source identity mismatch")
        changes.append({"status_from_variant_to_head": status, "path": name})
    return changes

def execute(engine, project, output, revision, runtime_hash, run_index):
    log = output / f"{run_index:02d}-mixed.log"
    evidence = output / f"{run_index:02d}-workbench.json"
    # Separate writable XDG roots on POSIX, and request distinct application
    # data roots on Windows (the platform may resolve known-folder APIs).
    user_root = output / f"{run_index:02d}-user"
    for subdir in ("data", "config", "cache", "appdata", "localappdata"):
        (user_root / subdir).mkdir(parents=True)
    env = os.environ | {"CYBERSAND_SOURCE_REVISION": revision,
                        "PIXELFLYERS_WORKBENCH_EVIDENCE": str(evidence),
                        "XDG_DATA_HOME": str(user_root/"data"),
                        "XDG_CONFIG_HOME": str(user_root/"config"),
                        "XDG_CACHE_HOME": str(user_root/"cache")}
    if os.name == "nt":
        env.update({"APPDATA": str(user_root/"appdata"), "LOCALAPPDATA": str(user_root/"localappdata")})
    command = [str(engine), "--headless", "--path", str(project), "--script",
               "res://tests/"+SUITE, "--", "--pixelflyers", "--pixelflyers-mixed-only"]
    row = {"source_commit": revision, "order": run_index, "status": "FAIL",
           "resources_before": snapshot(output)}
    begun = time.monotonic()
    try:
        with log.open("w", encoding="utf-8") as stream:
            process = subprocess.run(command, stdout=stream, stderr=subprocess.STDOUT, env=env, timeout=900)
        row["exit_code"] = process.returncode
        text = log.read_text(encoding="utf-8", errors="replace")
        need(process.returncode == 0, "Mixed fixture returned nonzero")
        receipt = application_result(SUITE, text)
        need(receipt["complete"] is True and receipt["native_sha256_start"] == runtime_hash
             and receipt["native_sha256"] == runtime_hash, "Mixed runtime identity differs")
        need(json.loads(evidence.read_text(encoding="utf-8")) == receipt, "Terminal and retained receipt differ")
        rows = [s for s in receipt["stages"] if s.get("stage") == "integrated_mixed_operation"]
        need(len(rows) == 1, "Missing mixed-stage witness")
        mixed = rows[0]
        need(mixed["physical_steps"] == 6000 and mixed["native_steps"] >= 5998
             and mixed["extent"] == [512, 512] and mixed["weather"] == "gusts"
             and mixed["seed"] == 713 and mixed["weather_transport_enabled"] is False
             and mixed["identity_stable"] is True and mixed["finite"] is True and not mixed["faults"],
             "Mixed fixture scope or physical gate differs")
        row.update({"status": "PASS", "semantic_steps_per_wall_second": mixed["semantic_steps_per_wall_second"],
                    "physical_steps": mixed["physical_steps"], "native_steps": mixed["native_steps"],
                    "timings": mixed["timings"], "native_timing_profile": mixed["native_timing_profile"],
                    "godot_tracked_static_peak_bytes": mixed["godot_tracked_static_peak_bytes"],
                    "cut_tail_transactions": [s for s in receipt["stages"]
                        if s.get("stage") == "aircraft_edit" and s.get("operation") == "cut_tail"],
                    "receipt_sha256": hash_file(evidence)})
    except (ValueError, KeyError, OSError, subprocess.TimeoutExpired) as error:
        row["reason"] = str(error)
    row["wall_seconds_including_setup_teardown"] = time.monotonic()-begun
    row["resources_after"] = snapshot(output)
    if log.is_file():
        row["log_sha256"] = hash_file(log)
    return row

def main(args):
    source = args.project.resolve()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    head = git("rev-parse", "HEAD").decode().strip()
    need(head == os.environ.get("CYBERSAND_SOURCE_REVISION"), "Candidate source mismatch")
    revisions = {"baseline": BASE, "qualified": QUALIFIED, "candidate": head}
    manifest = json.loads(args.native_manifest.read_text(encoding="utf-8"))
    need(manifest["source_commit"] == head, "Fresh native build receipt not bound to head")
    native_name = "cybersand_native.windows.x86_64.dll" if os.name == "nt" else "libcybersand_native.linux.x86_64.so"
    native = source / "addons/cybersand_native/bin" / native_name
    runtime_hash = hash_file(native)
    need(runtime_hash == manifest["sha256"], "Fresh native runtime bytes mismatch")
    for revision in revisions.values():
        for group in ("source_inputs", "builder_inputs"):
            for path, expected in manifest[group].items():
                need(sha(canonical(committed(revision, path))) == expected,
                     "Native or builder inputs differ at "+revision+":"+path)
        need(git("diff", "--name-only", revision, head, "--", "native", "godot/native_extension") == b"",
             "Native source roster differs")
    fixture = source / "tests" / SUITE
    fixture_hash = sha(canonical(fixture.read_bytes()))
    for revision in revisions.values():
        need(sha(canonical(committed(revision, "godot/tests/"+SUITE))) == fixture_hash,
             "Mixed fixture source differs")
    rapier_name = "libgodot_rapier.windows.x86_64-pc-windows-msvc.dll" if os.name == "nt" else "libgodot_rapier.linux.x86_64-unknown-linux-gnu.so"
    rapier = source / "addons/godot-rapier2d/bin" / rapier_name
    rapier_hash = hash_file(rapier)
    engine = args.godot.resolve()
    report = {"schema": "pixelflyers-mixed-counterbalanced-v1", "revisions": revisions,
              "engine_sha256": hash_file(engine), "native_sha256": runtime_hash,
              "rapier_sha256": rapier_hash, "fixture_canonical_sha256": fixture_hash,
              "resources_intake": snapshot(output), "rows": [], "staging": {},
              "scope": "Same host, identical native inputs and runtime, unchanged real 6000-step mixed fixture. "
                       "Trajectories and hosted resource noise remain potential confounders. Not rendering FPS."}
    if engine.name.endswith("_console.exe"):
        report["gui_engine_sha256"] = hash_file(engine.with_name(engine.name.replace("_console.exe", ".exe")))
    def save():
        (output/"comparison.json").write_text(json.dumps(report, indent=2)+"\n", encoding="utf-8")
    with tempfile.TemporaryDirectory(prefix="pxf-mixed-") as scratch:
        for label, revision in revisions.items():
            project = Path(scratch)/label
            report["staging"][label] = prepare(source, project, revision, head)
            need(hash_file(project/"addons/cybersand_native/bin"/native_name) == runtime_hash
                 and hash_file(project/"addons/godot-rapier2d/bin"/rapier_name) == rapier_hash,
                 "Staged runtime differs")
            with (output/(label+"-import.log")).open("w", encoding="utf-8") as stream:
                result = subprocess.run([str(engine), "--headless", "--path", str(project), "--editor", "--quit"],
                                        stdout=stream, stderr=subprocess.STDOUT, timeout=180)
            need(result.returncode == 0, "Variant import failed: "+label)
        save()
        for index, label in enumerate(ORDER):
            row = execute(engine, Path(scratch)/label, output, revisions[label], runtime_hash, index)
            row["variant"] = label
            report["rows"].append(row)
            save()
    valid = all(r["status"] == "PASS" for r in report["rows"]) and len(report["rows"]) == len(ORDER)
    report["passed"] = valid
    if valid:
        medians = {label: statistics.median(r["semantic_steps_per_wall_second"] for r in report["rows"]
                                           if r["variant"] == label) for label in revisions}
        report["median_semantic_steps_per_second"] = medians
        report["candidate_over_baseline"] = medians["candidate"]/medians["baseline"]
        report["candidate_over_qualified"] = medians["candidate"]/medians["qualified"]
    report["resources_final"] = snapshot(output)
    save()
    print(json.dumps({k:v for k,v in report.items() if k not in ("rows","staging")}))
    return 0 if valid else 1

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ("godot", "project", "output", "native-manifest"):
        parser.add_argument("--"+key, type=Path, required=True)
    raise SystemExit(main(parser.parse_args()))
