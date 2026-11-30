#!/usr/bin/env python3
"""Build a research probe against immutable CyberSand native source, then retain it.

This uses git archive, never changes the selected checkout, and records failed
builds/runs. The output directory must be new. Pure native kernel/storage probes
do not qualify the application or its physics backend.
"""
from __future__ import annotations
import argparse
from datetime import datetime, timezone
import hashlib
import io
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import tarfile
import tempfile
import time

ROOT = Path(__file__).resolve().parents[3]
LAB = Path(__file__).resolve().parent
DEFAULTS = {
    "objectshard": "eac25f8f8994ec4d2f52a35862a5ca18b6f1f275",
    "hydro": "59913b22bfd2bd653718c95fc203d3cb18967d03",
}

def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()

def git(*args: str) -> str:
    return subprocess.check_output(["git", "-C", str(ROOT), *args], text=True).strip()

def utc() -> str:
    return datetime.now(timezone.utc).isoformat()

def run(command: list[str], cwd: Path, output: Path, name: str, timeout: float) -> dict:
    started, stamp = time.monotonic(), utc()
    stdout, stderr = output / f"{name}.stdout", output / f"{name}.stderr"
    timed_out = False
    with stdout.open("wb") as out, stderr.open("wb") as err:
        try:
            process = subprocess.run(command, cwd=cwd, stdout=out, stderr=err,
                                     timeout=timeout, check=False)
            returncode = process.returncode
        except subprocess.TimeoutExpired:
            timed_out, returncode = True, 124
    return {"command": command, "cwd": str(cwd), "started_utc": stamp,
            "wall_seconds": time.monotonic() - started, "returncode": returncode,
            "timed_out": timed_out, "stdout": stdout.name, "stderr": stderr.name,
            "stdout_sha256": sha(stdout), "stderr_sha256": sha(stderr)}

def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("probe", choices=DEFAULTS)
    parser.add_argument("--source-ref")
    parser.add_argument("--compiler", default="c++")
    parser.add_argument("--repeats", type=int, default=20)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--scratch", type=Path)
    args = parser.parse_args()
    if not 1 <= args.repeats <= 1000:
        parser.error("repeats must be in 1..1000")
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    compiler = shutil.which(args.compiler)
    if not compiler:
        raise SystemExit(f"Compiler unavailable: {args.compiler}; no probe was executed")
    source = git("rev-parse", f"{args.source_ref or DEFAULTS[args.probe]}^{{commit}}")
    unit = LAB / ("objectshard_geometry.cpp" if args.probe == "objectshard" else "hydromechanics.cpp")
    before = {str(p.relative_to(ROOT)): sha(p) for p in [Path(__file__).resolve(), unit]}
    report = {
        "schema_version": 1, "mission": "RAPIER-RENAISSANCE-001",
        "status": "research-only", "probe": args.probe, "started_utc": utc(),
        "source_commit": source, "source_tree": git("rev-parse", f"{source}^{{tree}}"),
        "research_head": git("rev-parse", "HEAD"), "apparatus_before": before,
        "research_delta": git("status", "--short", "--", str(LAB)),
        "host": {"platform": platform.platform(), "machine": platform.machine(),
                 "logical_cpus": os.cpu_count(), "processor": platform.processor()},
        "requested_repetitions": args.repeats, "completed": False,
        "limitations": ["Hosted machine is not the owner's Ryzen 5 5600X.",
                        "Other research processes can share CPU and memory.",
                        "Native storage/kernel layer only; no Godot, Rapier, World, or rendering.",
                        "ObjectShard warm-ups have negative repetition numbers and are retained.",
                        "Hydro geometry and observation providers are controlled approximations."],
    }
    def save() -> None:
        (output / "receipt.json").write_text(json.dumps(report, indent=2) + "\n")
    save()
    paths = ["native/include"]
    if args.probe == "objectshard":
        paths.append("native/src/object_shard.cpp")
    archive = subprocess.check_output(["git", "-C", str(ROOT), "archive", source, *paths])
    with tempfile.TemporaryDirectory(prefix="rapier-native-probe-", dir=args.scratch) as temporary:
        stage = Path(temporary)
        with tarfile.open(fileobj=io.BytesIO(archive)) as bundle:
            bundle.extractall(stage, filter="data")
        report["source_files"] = {str(p.relative_to(stage)): sha(p)
                                  for p in sorted(stage.rglob("*")) if p.is_file()}
        report["compiler"] = run([compiler, "--version"], stage, output, "compiler", 15)
        if report["compiler"]["returncode"]:
            save()
            return 1
        executable = stage / ("probe.exe" if os.name == "nt" else "probe")
        command = [compiler, "-std=c++20", "-O2", "-DNDEBUG", "-I", str(stage / "native/include"), str(unit)]
        if args.probe == "objectshard":
            command.append(str(stage / "native/src/object_shard.cpp"))
        command += ["-o", str(executable)]
        report["build"] = run(command, stage, output, "build", 240)
        save()
        if report["build"]["returncode"]:
            return 1
        report["executable_sha256"] = sha(executable)
        report["run"] = run([str(executable), str(args.repeats)], stage, output, "run", 240)
        report["apparatus_after"] = {p: sha(ROOT / p) for p in before}
        report["apparatus_unchanged"] = report["apparatus_after"] == before
        report["completed"] = report["run"]["returncode"] == 0 and report["apparatus_unchanged"]
        report["completed_utc"] = utc()
        save()
    print(json.dumps({"probe": args.probe, "completed": report["completed"], "output": str(output)}))
    return 0 if report["completed"] else 1

if __name__ == "__main__":
    raise SystemExit(main())
