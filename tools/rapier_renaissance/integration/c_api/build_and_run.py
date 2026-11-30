#!/usr/bin/env python3
"""Bounded ordinary C ABI research against unmodified pinned upstream source."""
from __future__ import annotations
import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import time

SOURCE = "3406750a38286a0d3c7d0f4be2f9d53153e81d90"
TOOLCHAIN = "1.99.0"
HERE = Path(__file__).resolve().parent

def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()

def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--target", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--lockfile", type=Path, help="Retained research lockfile for exact dependency replay")
    args = parser.parse_args()
    source, target, output = (p.resolve() for p in (args.source, args.target, args.output))
    output.mkdir(parents=True, exist_ok=False)
    def git(*parts: str) -> str:
        return subprocess.check_output(["git", "-C", str(source), *parts], text=True).strip()
    if git("rev-parse", "HEAD") != SOURCE or git("status", "--porcelain", "--untracked-files=no"):
        raise ValueError("Expected clean, exact upstream source")
    consumer = HERE / "ordinary_world.cpp"
    before = {"consumer": sha(consumer), "runner": sha(Path(__file__))}
    report = {"schema_version": 1, "mission": "RAPIER-RENAISSANCE-001", "status": "Draft/HOLD",
              "source": SOURCE, "source_tree": git("rev-parse", "HEAD^{tree}"),
              "compiler_request": TOOLCHAIN, "host": platform.platform(), "logical_cpus": os.cpu_count(),
              "started_utc": datetime.now(timezone.utc).isoformat(), "before": before,
              "features": ["dim2", "f32", "enhanced-determinism"], "parallel": False,
              "commands": [], "completed": False,
              "limitations": ["Linux hosted ordinary fixture only.", "No Godot or CyberSand World integration.",
                              "Snapshot continuation checks one unconstrained rigid body in the identical build.",
                              "No platform-wide or soft-body persistence qualification."]}
    def save() -> None:
        (output / "receipt.json").write_text(json.dumps(report, indent=2) + "\n")
    def run(name: str, command: list[str], timeout: float) -> dict:
        stamp, start = datetime.now(timezone.utc).isoformat(), time.monotonic()
        stdout, stderr = output / (name + ".stdout"), output / (name + ".stderr")
        timed_out = False
        with stdout.open("wb") as out, stderr.open("wb") as err:
            try:
                result = subprocess.run(command, cwd=source, stdout=out, stderr=err, timeout=timeout, check=False)
                code = result.returncode
            except subprocess.TimeoutExpired:
                code, timed_out = 124, True
        row = {"name": name, "command": command, "started_utc": stamp, "returncode": code,
               "timed_out": timed_out, "wall_seconds": time.monotonic() - start,
               "stdout": stdout.name, "stderr": stderr.name,
               "stdout_sha256": sha(stdout), "stderr_sha256": sha(stderr)}
        report["commands"].append(row)
        save()
        print(json.dumps({"phase": name, "returncode": code, "seconds": row["wall_seconds"]}), flush=True)
        return row
    save()
    for name, command in [("rustc", ["rustc", "+" + TOOLCHAIN, "-Vv"]),
                          ("cargo", ["cargo", "+" + TOOLCHAIN, "-V"]),
                          ("cxx", ["c++", "--version"])]:
        if run(name, command, 30)["returncode"]: return 1
    lock = source / "Cargo.lock"
    if args.lockfile:
        shutil.copyfile(args.lockfile.resolve(), lock)
        report["lock_origin"] = "supplied retained research resolution"
    elif not lock.exists():
        # Upstream does not commit a workspace lock. Retain this resolution and
        # use --locked for the actual build; subsequent runs can supply it.
        report["lock_origin"] = "new research resolution; upstream ships no Cargo.lock"
        if run("lock-resolution", ["cargo", "+" + TOOLCHAIN, "generate-lockfile"], 300)["returncode"]: return 1
    else:
        report["lock_origin"] = "existing research workspace lock"
    before["cargo_lock"] = sha(lock)
    shutil.copyfile(lock, output / "Cargo.lock")
    save()
    command = ["cargo", "+" + TOOLCHAIN, "build", "--locked", "--release", "--jobs", "1",
               "-p", "rapier2d-ffi", "--features", "enhanced-determinism", "--target-dir", str(target)]
    if run("ffi-build", command, 1800)["returncode"]: return 1
    library = output / "librapier2d_ffi.so"
    shutil.copyfile(target / "release/librapier2d_ffi.so", library)
    shutil.copytree(source / "bindings/c/include", output / "include")
    shutil.copyfile(consumer, output / consumer.name)
    executable = output / "ordinary-world"
    command = ["c++", "-std=c++17", "-O2", "-Wall", "-Wextra", "-Werror", "-DRAPIER_DIM2", "-DRAPIER_F32",
               "-I", str(output / "include"), str(output / consumer.name), "-L", str(output),
               "-lrapier2d_ffi", "-Wl,-rpath,$ORIGIN", "-o", str(executable)]
    if run("consumer-build", command, 120)["returncode"]: return 1
    report["library"] = {"sha256": sha(library), "bytes": library.stat().st_size}
    report["executable"] = {"sha256": sha(executable), "bytes": executable.stat().st_size}
    report["runs"] = []
    for trial in range(3):
        row = run(f"ordinary-{trial}", [str(executable)], 60)
        records = [json.loads(line) for line in (output / row["stdout"]).read_text().splitlines() if line.startswith("{")]
        row["records"] = records
        row["complete_record"] = bool(records and records[-1].get("kind") == "completion")
        report["runs"].append(row)
        save()
        if row["returncode"] or not row["complete_record"]: return 1
    after = {"consumer": sha(consumer), "runner": sha(Path(__file__)), "cargo_lock": sha(source / "Cargo.lock")}
    report["after"] = after
    report["upstream_tracked_changes"] = git("status", "--porcelain", "--untracked-files=no")
    report["completed"] = before == after and not report["upstream_tracked_changes"]
    report["finished_utc"] = datetime.now(timezone.utc).isoformat()
    save()
    return 0 if report["completed"] else 1

if __name__ == "__main__":
    raise SystemExit(main())
