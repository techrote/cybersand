#!/usr/bin/env python3
"""Build identical botanical apparatus against frozen native sources and compare.

Exact traces and complete canonical cell/CYPS bytes are mandatory. Observer-
bearing diagnostic timings are deliberately not promoted to performance claims.
The inherited scale and registered 95% campaigns remain separate gates.
"""
from __future__ import annotations

import argparse
from concurrent.futures import ThreadPoolExecutor
import csv
import gzip
import hashlib
import io
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import tarfile
import time

ROOT = Path(__file__).resolve().parents[2]
APPARATUS = Path("native/bench/megaflora_performance_compare.cpp")
CORE = ("world", "material_rules", "scheduler_geometry", "settled_world_discovery")
SCENARIOS = ("species", "woody", "fungal", "wetland", "dormant-wake", "mixed")
SEMANTIC_COLUMNS = ("tick", "event", "physical_hash", "content_hash", "restored_physical_equal")
WORK_COLUMNS = ("visited_cells", "moved_cells", "active_blocks", "scheduled_cores")


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def write(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n")


def git(*args: str, root: Path = ROOT) -> str:
    return subprocess.check_output(["git", *args], cwd=root, text=True).strip()


def native_inputs(root: Path) -> dict[str, str]:
    return {p.relative_to(root).as_posix(): digest(p)
            for part in ("native/include", "native/src")
            for p in sorted((root / part).rglob("*"))
            if p.is_file() and p.suffix in (".hpp", ".h", ".cpp", ".inc")}


def stage_sources(output: Path, control_ref: str, candidate_root: Path,
                  apparatus: Path, *, candidate_ref: str | None = None,
                  apparatus_path: Path = APPARATUS) -> dict:
    control = git("rev-parse", "--verify", control_ref + "^{commit}")
    stages = {"control": output / "sources/control", "candidate": output / "sources/candidate"}
    for stage in stages.values():
        stage.mkdir(parents=True)
    archive = subprocess.check_output(
        ["git", "archive", control, "native/include", "native/src"], cwd=ROOT)
    with tarfile.open(fileobj=io.BytesIO(archive)) as bundle:
        bundle.extractall(stages["control"], filter="data")
    if candidate_ref:
        candidate_commit = git("rev-parse", "--verify", candidate_ref + "^{commit}", root=candidate_root)
        archive = subprocess.check_output(["git", "archive", candidate_commit,
                                           "native/include", "native/src"], cwd=candidate_root)
        with tarfile.open(fileobj=io.BytesIO(archive)) as bundle:
            bundle.extractall(stages["candidate"], filter="data")
        before = native_inputs(stages["candidate"])
        candidate_dirty = False
    else:
        before = native_inputs(candidate_root)
        if not before:
            raise ValueError("Candidate native inputs are absent")
        for relative in before:
            target = stages["candidate"] / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(candidate_root / relative, target)
        if before != native_inputs(candidate_root) or before != native_inputs(stages["candidate"]):
            raise ValueError("Candidate changed during source snapshot")
        candidate_commit = git("rev-parse", "HEAD", root=candidate_root)
        candidate_dirty = bool(git("status", "--porcelain", "--untracked-files=no", root=candidate_root))
    apparatus_bytes = apparatus.read_bytes()
    for stage in stages.values():
        target = stage / apparatus_path
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(apparatus_bytes)
    result = {
        "control": {"commit": control, "tree": git("rev-parse", control + "^{tree}"),
                    "inputs": native_inputs(stages["control"]), "dirty": False},
        "candidate": {"commit": candidate_commit,
                      "tree": git("rev-parse", candidate_commit + "^{tree}", root=candidate_root),
                      "inputs": before, "dirty": candidate_dirty},
        "apparatus_path": apparatus_path.as_posix(),
        "apparatus_sha256": hashlib.sha256(apparatus_bytes).hexdigest(),
    }
    for role, stage in stages.items():
        result[role]["snapshot_path"] = stage.relative_to(output).as_posix()
        result[role]["native_inputs_sha256"] = hashlib.sha256(
            json.dumps(result[role]["inputs"], sort_keys=True).encode()).hexdigest()
    write(output / "source-inputs.json", result)
    return result


def execute(command: list[str], log: Path, cwd: Path, timeout: int = 1800,
            *, measure_memory: bool = False) -> dict:
    start = time.monotonic()
    row = {"command": command, "timeout_seconds": timeout, "log": str(log)}
    try:
        with log.open("w") as stream:
            if measure_memory and hasattr(os, "wait4"):
                process = subprocess.Popen(command, cwd=cwd, stdout=stream, stderr=subprocess.STDOUT)
                while True:
                    pid, status, usage = os.wait4(process.pid, os.WNOHANG)
                    if pid:
                        process.returncode = os.waitstatus_to_exitcode(status)
                        row["returncode"] = process.returncode
                        row["peak_process_rss_bytes"] = int(usage.ru_maxrss) * (1 if platform.system() == "Darwin" else 1024)
                        row["memory_scope"] = "OS wait4 peak resident set of this native child process"
                        row["process_cpu_user_seconds"] = usage.ru_utime
                        row["process_cpu_system_seconds"] = usage.ru_stime
                        break
                    if time.monotonic() - start > timeout:
                        process.kill()
                        _, status, _ = os.wait4(process.pid, 0)
                        process.returncode = os.waitstatus_to_exitcode(status)
                        row.update(returncode=124, timed_out=True)
                        break
                    time.sleep(.1)
            else:
                completed = subprocess.run(command, cwd=cwd, stdout=stream,
                                           stderr=subprocess.STDOUT, timeout=timeout)
                row["returncode"] = completed.returncode
                if measure_memory:
                    row.update(peak_process_rss_bytes=None,
                               memory_scope="Native child peak RSS unavailable on this host; native storage estimates remain separate")
    except subprocess.TimeoutExpired:
        row.update(returncode=124, timed_out=True)
    row.update(wall_seconds=time.monotonic() - start, log_sha256=digest(log))
    return row


def compiler_flags(msvc: bool, sanitizers: bool, defines: list[str], static_runtime: bool = False) -> list[str]:
    if msvc and sanitizers:
        raise ValueError("--sanitizers requires a GCC/Clang ASan+UBSan compiler")
    if static_runtime and not msvc:
        raise ValueError("--static-runtime is explicitly MSVC /MT only")
    flags = (["/nologo", "/std:c++20", "/O2", "/EHsc", "/MT" if static_runtime else "/MD", "/Inative/include"] if msvc
             else ["-std=c++20", "-O1" if sanitizers else "-O2", "-g1" if sanitizers else "-g0",
                   "-pthread", "-Inative/include", "-Wall", "-Wextra"])
    flags += [("/D" if msvc else "-D") + value for value in defines]
    if sanitizers:
        flags += ["-fsanitize=address,undefined", "-fno-omit-frame-pointer"]
    return flags


def build(output: Path, role: str, compiler: str, sanitizers: bool,
          defines: list[str], source: dict, *, apparatus: Path = APPARATUS,
          binary_name: str = "trajectory", static_runtime: bool = False) -> tuple[Path, dict]:
    stage = output / "sources" / role
    if native_inputs(stage) != source["inputs"]:
        raise ValueError("Frozen native snapshot changed before build: " + role)
    destination = output / "build" / role
    destination.mkdir(parents=True)
    msvc = Path(compiler).name.lower() in ("cl", "cl.exe")
    identity = subprocess.run([compiler] if msvc else [compiler, "--version"],
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True).stdout
    flags = compiler_flags(msvc, sanitizers, defines, static_runtime)
    receipt = {"source": source, "compiler": identity, "flags": flags,
               "sanitizers": sanitizers, "static_msvc_runtime": static_runtime, "processes": [],
               "apparatus": apparatus.as_posix(), "apparatus_sha256": digest(stage / apparatus)}

    def compile_one(name: str) -> tuple[Path, dict]:
        obj = destination / (name + (".obj" if msvc else ".o"))
        command = ([compiler, *flags, "/c", "native/src/" + name + ".cpp", "/Fo" + str(obj)] if msvc
                   else [compiler, *flags, "-c", "native/src/" + name + ".cpp", "-o", str(obj)])
        return obj, execute(command, destination / (name + ".log"), stage)

    with ThreadPoolExecutor(max_workers=2) as pool:
        compiled = list(pool.map(compile_one, CORE))
    receipt["processes"].extend(row for _, row in compiled)
    write(destination / "build.json", receipt)
    if any(row["returncode"] != 0 for _, row in compiled):
        raise RuntimeError("Native compilation failed: " + role)
    binary = destination / (binary_name + ".exe" if msvc else binary_name)
    objects = [str(obj) for obj, _ in compiled]
    command = ([compiler, *flags, str(apparatus), *objects, "/Fe" + str(binary)] if msvc
               else [compiler, *flags, str(apparatus), *objects, "-o", str(binary)])
    linked = execute(command, destination / "link.log", stage)
    receipt["processes"].append(linked)
    if native_inputs(stage) != source["inputs"]:
        raise ValueError("Frozen native snapshot changed during build: " + role)
    if digest(stage / apparatus) != receipt["apparatus_sha256"]:
        raise ValueError("Frozen apparatus changed during build: " + role)
    if linked["returncode"] == 0:
        receipt["binary_sha256"] = digest(binary)
    write(destination / "build.json", receipt)
    if linked["returncode"] != 0:
        raise RuntimeError("Apparatus compilation failed: " + role)
    return binary, receipt


def seal(directory: Path) -> dict:
    """Retain lossless snapshots with both original and compressed identities."""
    inventory = {}
    for pattern in ("*.cells", "*.cyps", "*.ppm"):
        for path in sorted(directory.glob(pattern)):
            raw = path.read_bytes()
            packed = path.with_suffix(path.suffix + ".gz")
            packed.write_bytes(gzip.compress(raw, compresslevel=6, mtime=0))
            if gzip.decompress(packed.read_bytes()) != raw:
                raise ValueError("Lossless evidence compression failed")
            inventory[path.name] = {"bytes": len(raw), "sha256": hashlib.sha256(raw).hexdigest(),
                                    "retained_as": packed.name, "retained_sha256": digest(packed)}
            path.unlink()
    write(directory / "snapshot-inventory.json", inventory)
    return inventory


def inspect(directory: Path) -> tuple[list[dict], dict, dict]:
    with (directory / "trace.csv").open(newline="") as stream:
        rows = list(csv.DictReader(stream))
    summary = json.loads((directory / "summary.json").read_text())
    inventory = json.loads((directory / "snapshot-inventory.json").read_text())
    if not rows or rows[0]["tick"] != "0" or int(rows[-1]["tick"]) != summary["ticks"]:
        raise ValueError("Incomplete diagnostic trace")
    if len(rows) != summary["observations"]:
        raise ValueError("Observation count differs from trace")
    ticks = [int(row["tick"]) for row in rows]
    if ticks != sorted(set(ticks)):
        raise ValueError("Trace ticks must be unique and increasing")
    required = {0, summary["ticks"], *range(summary["trace_every"], summary["ticks"] + 1,
                                         summary["trace_every"])}
    required.update(tick for tick in (1, 254, 255, 256, 257, 509, 510, 511,
                                      640, 671, 704, 832, 833, 900, 901)
                    if tick <= summary["ticks"])
    if not required.issubset(ticks):
        raise ValueError("Required intermediate observation missing")
    if any(row["restored_physical_equal"] != "1" for row in rows):
        raise ValueError("Restored physical state mismatch")
    if summary["ticks"] >= 832 and not summary["restored_continuation"]:
        raise ValueError("Required restored continuation missing")
    for suffix in (".cells", ".cyps"):
        if f"tick-0{suffix}" not in inventory or f"tick-{summary['ticks']}{suffix}" not in inventory:
            raise ValueError("Required complete byte checkpoint missing")
    for name, entry in inventory.items():
        path = directory / entry["retained_as"]
        if path.parent != directory or digest(path) != entry["retained_sha256"]:
            raise ValueError("Snapshot custody mismatch: " + name)
        raw = gzip.decompress(path.read_bytes())
        if len(raw) != entry["bytes"] or hashlib.sha256(raw).hexdigest() != entry["sha256"]:
            raise ValueError("Snapshot original bytes mismatch: " + name)
    return rows, summary, inventory


def compare_directories(control: Path, candidate: Path, *, allow_worker_difference: bool = False) -> dict:
    left, left_summary, left_files = inspect(control)
    right, right_summary, right_files = inspect(candidate)
    result = {"passed": False, "control": str(control), "candidate": str(candidate),
              "observations": len(left), "snapshot_files": len(left_files),
              "semantic_mismatches": [], "byte_mismatches": [], "work_differences": []}
    if any(left_summary[key] != right_summary[key]
           for key in ("scenario", "chunk_size", "ticks", "trace_every", "observations")):
        result["semantic_mismatches"].append({"reason": "different requested diagnostic configuration"})
    if not allow_worker_difference and left_summary["workers"] != right_summary["workers"]:
        result["semantic_mismatches"].append({"reason": "different configured worker count"})
    if len(left) != len(right):
        result["semantic_mismatches"].append({"reason": "different observation count"})
    for a, b in zip(left, right):
        fields = [key for key in SEMANTIC_COLUMNS if a[key] != b[key]]
        if fields:
            result["semantic_mismatches"].append({"tick": a["tick"], "fields": fields,
                                                  "control": {k: a[k] for k in fields},
                                                  "candidate": {k: b[k] for k in fields}})
        work = [key for key in WORK_COLUMNS if a[key] != b[key]]
        if work:
            result["work_differences"].append({"tick": a["tick"], "fields": work})
    for name in sorted(set(left_files) | set(right_files)):
        if name not in left_files or name not in right_files:
            result["byte_mismatches"].append({"file": name, "reason": "checkpoint missing"})
            continue
        a, b = left_files[name], right_files[name]
        # Compare actual decompressed bytes, not only matching digests/population.
        equal = gzip.decompress((control / a["retained_as"]).read_bytes()) == gzip.decompress(
            (candidate / b["retained_as"]).read_bytes())
        if not equal:
            result["byte_mismatches"].append({"file": name, "control_sha256": a["sha256"],
                                               "candidate_sha256": b["sha256"]})
    result["passed"] = not result["semantic_mismatches"] and not result["byte_mismatches"]
    result["equal_observed_work"] = not result["work_differences"]
    return result


def matrix(full: bool, scenarios: list[str] | None, workers: list[int] | None) -> list[tuple]:
    selected = scenarios or list(SCENARIOS)
    counts = workers or ([1, 2, 4, 6] if full else [1, 4])
    cases = [(scene, count, 128) for scene in selected for count in counts]
    for chunk in ([32, 48] if full else [48]):
        cases += [(scene, count, chunk) for scene in ("species", "dormant-wake")
                  if scene in selected for count in counts]
    return cases


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--control-ref", required=True)
    parser.add_argument("--candidate-root", type=Path, default=ROOT)
    parser.add_argument("--candidate-ref", help="Use this exact candidate Git commit instead of current source bytes")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--compiler", default="g++")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--quick", action="store_true")
    mode.add_argument("--full", action="store_true")
    parser.add_argument("--sanitizers", action="store_true")
    parser.add_argument("--define", action="append", default=[])
    parser.add_argument("--scenario", action="append", choices=SCENARIOS,
                        help="Explicit development subset; not complete coverage")
    parser.add_argument("--workers", nargs="+", type=int, choices=range(1, 17))
    parser.add_argument("--ticks", type=int, default=1024)
    args = parser.parse_args()
    if not 832 <= args.ticks <= 65536:
        parser.error("ticks must be 832..65536 to include restoration")
    output = args.output.resolve()
    if output.exists():
        parser.error("output must be new; evidence is immutable")
    output.mkdir(parents=True)
    candidate_root = args.candidate_root.resolve(strict=True)
    compiler = shutil.which(args.compiler)
    if compiler is None:
        parser.error("compiler not found")
    report = {"schema": "cybersand.megaflora-performance.comparison.v1", "status": "running",
              "scope": "Exact source and worker comparisons; diagnostic times are not speed claims",
              "platform": platform.platform(), "machine": platform.machine(),
              "cpu_affinity": sorted(os.sched_getaffinity(0)) if hasattr(os, "sched_getaffinity") else None,
              "logical_cpus": os.cpu_count(), "full_matrix": args.full,
              "development_subset": args.scenario is not None or args.workers is not None,
              "sanitizers": args.sanitizers, "builds": {}, "processes": [], "comparisons": [],
              "worker_parity": [], "physical_owner_acceptance": False,
              "registered_95_percent_gate_evaluated": False, "inherited_botanical_campaign_replaced": False}
    write(output / "report.json", report)
    try:
        source = stage_sources(output, args.control_ref, candidate_root, ROOT / APPARATUS,
                               candidate_ref=args.candidate_ref)
        report["source_inputs"] = source
        binaries = {}
        for role in ("control", "candidate"):
            binaries[role], receipt = build(output, role, compiler, args.sanitizers, args.define, source[role])
            report["builds"][role] = receipt
            write(output / "report.json", report)
            print("built", role, receipt["binary_sha256"], flush=True)
        cases = matrix(args.full, args.scenario, args.workers)
        directories = {}
        for index, (scene, workers, chunk) in enumerate(cases):
            key = f"{scene}-c{chunk}-w{workers}"
            for role in (("control", "candidate") if index % 2 == 0 else ("candidate", "control")):
                destination = output / "runs" / role / key
                destination.parent.mkdir(parents=True, exist_ok=True)
                command = [str(binaries[role]), str(destination), "--scenario", scene,
                           "--workers", str(workers), "--chunk-size", str(chunk),
                           "--ticks", str(args.ticks), "--trace-every", "4" if args.full else "16"]
                row = execute(command, output / (role + "-" + key + ".log"), output)
                row.update(role=role, case=key)
                report["processes"].append(row)
                write(output / "report.json", report)
                print(role, key, row["returncode"], flush=True)
                if row["returncode"] != 0:
                    raise RuntimeError("Native diagnostic failed; original partial files retained: " + role + "/" + key)
                seal(destination)
                directories[role, scene, workers, chunk] = destination
            comparison = compare_directories(directories["control", scene, workers, chunk],
                                             directories["candidate", scene, workers, chunk])
            comparison["case"] = key
            report["comparisons"].append(comparison)
            write(output / "report.json", report)
        for role in ("control", "candidate"):
            for scene, workers, chunk in cases:
                if workers == 1 or (role, scene, 1, chunk) not in directories:
                    continue
                parity = compare_directories(directories[role, scene, 1, chunk],
                                             directories[role, scene, workers, chunk],
                                             allow_worker_difference=True)
                parity.update(role=role, scenario=scene, workers=[1, workers], chunk_size=chunk)
                report["worker_parity"].append(parity)
        report["status"] = "passed" if all(row["passed"] for row in report["comparisons"] + report["worker_parity"]) else "failed"
    except BaseException as error:
        report.update(status="failed", error=str(error))
        raise
    finally:
        write(output / "report.json", report)
    raise SystemExit(0 if report["status"] == "passed" else 1)


if __name__ == "__main__":
    main()
