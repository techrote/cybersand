#!/usr/bin/env python3
"""Experiment only: fresh pinned godot-cpp two/four-job builds, ABBA.

Requires a Linux GitHub-hosted worker with four logical CPUs. This experiment
changes no routine SCons policy and cannot qualify application behaviour.
"""
from __future__ import annotations

import argparse
from collections import Counter
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import resource
import shutil
import subprocess
import sys
import time

import execution_policy
import execution_telemetry
import native_compile_pair as pair
import run_timed_command

ROOT = Path(__file__).resolve().parents[2]
ORDER = (2, 4, 4, 2)
PIN_TREE = "1a7d1ea86a686531bde1db3538dda04b609fcc59"


def configuration(target: str, expected_source: str) -> dict:
    source = pair.tracked_source(ROOT)
    if source["commit"] != expected_source or source["tracked_status"] or os.environ.get("GITHUB_SHA") != expected_source:
        raise ValueError("Experiment requires an exact clean execution source")
    for name in ("CYBERSAND_ALLOW_TOOLCHAIN_DRIFT", "CYBERSAND_DRY_RUN"):
        if os.environ.get(name, "0") != "0":
            raise ValueError(f"{name} cannot qualify the pinned experiment")
    if "SCONS_CACHE" in os.environ or os.environ.get("SCONSFLAGS"):
        raise ValueError("Fresh dependency experiment refuses SCons cache or injected command flags")
    compiler = Path(os.environ["LINUX_CXX" if target == "linux" else "WINDOWS_CXX"])
    components = {"driver": pair.file_identity(compiler)}
    if target == "linux":
        for name in ("cc1plus", "ld", "as", "ar"):
            value = pair.query(str(compiler), "-print-prog-name=" + name)
            components[name] = pair.file_identity(Path(shutil.which(value) or value))
    else:
        for name in ("clang", "ld.lld", "llvm-ar"):
            components[name] = pair.file_identity(Path(os.environ["LLVM_MINGW_ROOT"]) / "bin" / name)
    inputs = [ROOT / "tools/build_pinned_godot_cpp.sh", ROOT / "tools/requirements-build.txt",
              ROOT / "tools/toolchains/g++", *sorted((ROOT / "tools/ci").glob("*.py")),
              ROOT / "godot/tests/support/ci_execution_policy.json"]
    return {"source": source, "target": target, "godot_cpp_commit": pair.PIN,
            "execution_source": execution_telemetry.source_identity(ROOT),
            "build_inputs": {str(path.relative_to(ROOT)): pair.digest(path) for path in inputs},
            "compiler": {"components": components, "version": pair.query(str(compiler), "--version"),
                         "target": pair.query(str(compiler), "-dumpmachine")},
            "scons": pair.query(os.environ["SCONS_PYTHON"], "-c", "import SCons; print(SCons.__version__)"),
            "environment": {key: os.environ.get(key) for key in pair.ENVIRONMENT if key not in ("SCONS_JOBS", "GODOT_CPP_ROOT")},
            "effective_environment": {"LC_ALL": "C", "TZ": "UTC", "SOURCE_DATE_EPOCH": "0"}}


def preflight() -> dict:
    if (not sys.platform.startswith("linux") or os.environ.get("GITHUB_ACTIONS") != "true"
            or os.environ.get("RUNNER_ENVIRONMENT") != "github-hosted"):
        raise ValueError("Four-job experiment requires an actual Linux GitHub-hosted worker")
    cpus = os.cpu_count()
    memory = {line.split(":")[0]: int(line.split()[1]) * 1024
              for line in Path("/proc/meminfo").read_text().splitlines()
              if line.startswith(("MemTotal:", "MemAvailable:", "SwapTotal:", "SwapFree:"))}
    if cpus is None or cpus < 4 or memory["MemAvailable"] < 4 * 1024 ** 3:
        raise ValueError("Worker needs four logical CPUs and four GiB available memory")
    run_timed_command.process_table()
    return {"logical_cpu_count": cpus, "host_memory_bytes": memory}


def prepare_source(seed: Path, destination: Path, log: Path) -> dict:
    if destination.exists():
        raise ValueError("Each arm requires a fresh absent source/build root")
    began = time.monotonic()
    commands = [["git", "clone", "--no-hardlinks", "--no-checkout", str(seed), str(destination)],
                ["git", "-C", str(destination), "checkout", "--detach", pair.PIN]]
    with log.open("wb") as stream:
        for command in commands:
            subprocess.run(command, stdout=stream, stderr=subprocess.STDOUT, check=True,
                           timeout=execution_policy.watchdog_seconds("dependency_prepare_seconds"))
    source = pair.tracked_source(destination)
    if source != {"commit": pair.PIN, "tree": PIN_TREE, "tracked_status": ""}:
        raise ValueError("Fresh godot-cpp arm is not at the exact clean pin")
    if (destination / "gen").exists() or (destination / "bin").exists() or list(destination.rglob("*.o")):
        raise ValueError("Fresh arm already contains generated inputs or compiled output")
    return {"commands": commands, "elapsed_seconds": time.monotonic() - began,
            "source": source, "log_sha256": pair.digest(log), "fresh_build_root": True}


def archive_long_name(table: bytes, offset_text: str) -> str:
    """Decode a GNU or COFF long name only at a registered entry boundary."""
    if not offset_text.isdigit() or int(offset_text) >= len(table):
        raise ValueError("Unknown ar long-name reference")
    offset = int(offset_text)
    # COFF uses NUL-terminated names; GNU uses slash/newline. Treating a
    # reference into the middle of a name as another name would lose identity.
    delimiter = b"\0" if b"\0" in table else b"/\n"
    if delimiter == b"\0" and b"/\n" in table:
        raise ValueError("Mixed ar long-name table delimiters")
    if offset and (offset < len(delimiter) or table[offset - len(delimiter):offset] != delimiter):
        raise ValueError("Ar long-name reference is not an entry boundary")
    end = table.find(delimiter, offset)
    if end < 0:
        raise ValueError("Unterminated ar long name")
    return table[offset:end].decode("utf-8")


def archive_member_contents(path: Path) -> list[dict]:
    """Hash every ordinary ar member without losing duplicate basenames.

    GNU slash/newline and COFF NUL-terminated long-name tables and BSD extended
    names are explicit; thin archives and malformed/truncated members fail
    closed. No member is extracted.
    """
    members = []
    long_names = b""
    with path.open("rb") as stream:
        if stream.read(8) != b"!<arch>\n":
            raise ValueError("Expected a complete ordinary ar archive")
        while True:
            header = stream.read(60)
            if not header:
                break
            if len(header) != 60 or header[58:] != b"`\n":
                raise ValueError("Malformed ar member header")
            raw_name = header[:16].decode("ascii").rstrip()
            size_text = header[48:58].decode("ascii").strip()
            if not size_text.isdigit():
                raise ValueError("Malformed ar member size")
            size = remaining = int(size_text)
            if remaining > path.stat().st_size - stream.tell():
                raise ValueError("Truncated ar member")
            if raw_name == "//":
                long_names = stream.read(remaining)
                remaining = 0
                name = None
            elif raw_name in ("/", "/SYM64/"):
                name = None
            elif raw_name.startswith("#1/"):
                name_bytes = raw_name[3:]
                if not name_bytes.isdigit() or int(name_bytes) > remaining:
                    raise ValueError("Malformed BSD ar member name")
                name = stream.read(int(name_bytes)).rstrip(b"\0").decode("utf-8")
                remaining -= int(name_bytes)
            elif raw_name.startswith("/"):
                name = archive_long_name(long_names, raw_name[1:])
            else:
                name = raw_name.removesuffix("/")
            digest = hashlib.sha256()
            payload_size = remaining
            while remaining:
                chunk = stream.read(min(remaining, 65536))
                if not chunk:
                    raise ValueError("Truncated ar member payload")
                digest.update(chunk)
                remaining -= len(chunk)
            if name is not None:
                if (not name or Path(name).name != name or "\\" in name
                        or any(ord(character) < 32 or ord(character) == 127 for character in name)):
                    raise ValueError("Unexpected ar member pathname")
                members.append({"name": name, "bytes": payload_size, "sha256": digest.hexdigest()})
            if size % 2 and stream.read(1) != b"\n":
                raise ValueError("Malformed ar member alignment")
    return members


def member_content_matches(objects: dict, members: list[dict]) -> bool:
    return Counter((Path(name).name, digest) for name, digest in objects.items()) == Counter(
        (row.get("name"), row.get("sha256")) for row in members)


def inventory(root: Path, target: str, *, archive: Path | None = None) -> dict:
    archive = archive or root / f"bin/libgodot-cpp.{target}.template_debug.x86_64.a"
    if not archive.is_file() or not archive.stat().st_size:
        raise ValueError("Successful dependency command produced no nonempty archive")
    objects = {str(path.relative_to(root)): pair.digest(path) for path in sorted(root.rglob("*.o"))}
    generated = {str(path.relative_to(root)): pair.digest(path) for path in sorted((root / "gen").rglob("*"))
                 if path.is_file() and path.suffix in (".h", ".hpp", ".cpp", ".inc")}
    ar = "ar" if target == "linux" else str(Path(os.environ["LLVM_MINGW_ROOT"]) / "bin/llvm-ar")
    members = pair.query(ar, "t", str(archive)).splitlines()
    contents = archive_member_contents(archive)
    basenames = [Path(name).name for name in objects]
    # The pinned library legitimately contains two object.*.o members from
    # different source directories. Preserve multiplicity and archive order;
    # never collapse either the path-indexed objects or the member list to sets.
    if (not objects or not generated or sorted(members) != sorted(basenames)
            or [row["name"] for row in contents] != members or not member_content_matches(objects, contents)):
        raise ValueError("Archive membership does not exactly cover compiled object multiplicity")
    return {"archive_sha256": pair.digest(archive), "archive_size": archive.stat().st_size,
            "objects": objects, "archive_members": members, "archive_member_contents": contents, "generated_inputs": generated}


def preserve_and_inventory(root: Path, target: str, output: Path, arm: Path, row: dict) -> None:
    """Retain the completed original before any archive-format interpretation."""
    archive = root / f"bin/libgodot-cpp.{target}.template_debug.x86_64.a"
    if not archive.is_file() or not archive.stat().st_size:
        raise ValueError("Successful dependency command produced no nonempty archive")
    original_digest = pair.digest(archive)
    payload = output / "archives" / (original_digest + ".a")
    if not payload.exists():
        shutil.copyfile(archive, payload)
    if pair.digest(payload) != original_digest:
        raise ValueError("Retained archive payload differs from the original build")
    row.update(retained_archive=str(payload.relative_to(output)),
               retained_archive_sha256=original_digest, retained_archive_size=payload.stat().st_size)
    preservation = {"schema": "ci-renaissance-original-archive-preservation-v1",
                    "source": row["receipt"]["source"], "index": row["index"], "jobs": row["jobs"],
                    "archive": row["retained_archive"], "sha256": original_digest,
                    "bytes": payload.stat().st_size, "inventory_complete": False,
                    "status": "preserved_unverified"}
    pair.write(arm / "archive-preservation.json", preservation)
    # Parse the already-retained bytes. A decoder/adjudication failure must not
    # erase either this payload or the original command outcome in comparison.
    row["inventory"] = inventory(root, target, archive=payload)
    if row["inventory"]["archive_sha256"] != original_digest:
        raise ValueError("Retained archive changed during inventory")
    pair.write(arm / "build-inventory.json", row["inventory"])
    preservation.update(status="preserved_verified", inventory_complete=True)
    pair.write(arm / "archive-preservation.json", preservation)


def archive_format_preflight(target: str, output: Path, baseline: dict) -> dict:
    """Check the actual compiler/archiver format before any expensive arm."""
    directory = output / "archive-format-preflight"
    directory.mkdir()
    compiler = os.environ["LINUX_CXX" if target == "linux" else "WINDOWS_CXX"]
    archiver = (shutil.which("ar") if target == "linux" else
                str(Path(os.environ["LLVM_MINGW_ROOT"]) / "bin/x86_64-w64-mingw32-gcc-ar"))
    if not archiver:
        raise ValueError("Actual preflight archiver is unavailable")
    record = {"schema": "ci-renaissance-actual-archive-format-preflight-v1",
              "status": "incomplete", "complete": False, "source": baseline["execution_source"],
              "compiler": pair.file_identity(Path(compiler)), "archiver": pair.file_identity(Path(archiver)),
              "commands": [], "source_files": {}, "objects": {}}
    pair.write(directory / "preflight.json", record)

    def command(arguments: list[str], label: str) -> None:
        receipt = run_timed_command.run(arguments, label=label, output_dir=directory / label,
                    timeout_seconds=execution_policy.watchdog_seconds("operation_seconds"), root=ROOT)
        record["commands"].append(receipt)
        pair.write(directory / "preflight.json", record)
        if (not pair.natural_success(receipt) or receipt.get("source") != baseline["execution_source"]
                or receipt.get("log_sha256") != pair.digest(directory / label / "command.log")):
            raise ValueError("Actual archive-format preflight command did not pass naturally")

    try:
        components = baseline["compiler"]["components"]
        if (record["compiler"]["sha256"] != components["driver"]["sha256"]
                or record["archiver"]["sha256"] != components["ar" if target == "linux" else "llvm-ar"]["sha256"]):
            raise ValueError("Archive-format preflight tool identity differs from registration")
        objects = []
        for index in range(3):
            child = directory / str(index)
            child.mkdir()
            source = child / "archive_format_fixture.cpp"
            source.write_text(f"extern \"C\" int archive_fixture_{index}() {{ return {index + 1}; }}\n", encoding="utf-8")
            name = "duplicate_long_translation_unit_name.o" if index < 2 else "distinct_long_translation_unit_name.o"
            obj = child / name
            record["source_files"][str(source.relative_to(directory))] = pair.digest(source)
            command([compiler, "-c", "-O0", str(source), "-o", str(obj)], f"compile-{index}")
            objects.append(obj)
            record["objects"][str(obj.relative_to(directory))] = pair.digest(obj)
        archive = directory / "actual-compiler-archive.a"
        command([archiver, "rcs", str(archive), *map(str, objects)], "archive-positive")
        record.update(archive_sha256=pair.digest(archive), archive_bytes=archive.stat().st_size)
        pair.write(directory / "preflight.json", record)
        contents = archive_member_contents(archive)
        names = pair.query(archiver, "t", str(archive)).splitlines()
        if ([row["name"] for row in contents] != names
                or not member_content_matches(record["objects"], contents)):
            raise ValueError("Actual archiver fixture member content does not match its original objects")
        record["archive_member_contents"] = contents
        wrong = directory / "duplicate-first-object.a"
        command([archiver, "qc", str(wrong), str(objects[0]), str(objects[0]), str(objects[2])], "archive-negative")
        record.update(negative_archive_sha256=pair.digest(wrong), negative_archive_bytes=wrong.stat().st_size)
        if member_content_matches(record["objects"], archive_member_contents(wrong)):
            raise ValueError("Archive fixture failed to reject replacement of the second object's bytes")
        record.update(status="passed", complete=True, duplicate_content_rejected=True)
        return record
    except (KeyError, OSError, ValueError, RuntimeError, subprocess.SubprocessError) as error:
        record.update(status="invalid_apparatus", complete=False, error=f"{type(error).__name__}: {error}")
        raise
    finally:
        pair.write(directory / "preflight.json", record)


def adjudicate(arms: list[dict], baseline: dict) -> dict:
    failures = []
    if [(arm["index"], arm["jobs"]) for arm in arms] != list(enumerate(ORDER, 1)):
        failures.append("Incomplete, duplicate or reordered two/four-job ABBA population")
    reference = arms[0].get("inventory") if arms else None
    execution_source = baseline.get("execution_source", {})
    if not pair.valid_execution_identity(baseline):
        failures.append("Invalid registered source/run/attempt envelope")
    for arm in arms:
        if arm.get("before") != baseline or arm.get("after") != baseline:
            failures.append(f"Arm {arm['index']} exact compiler/source/environment changed")
        if not pair.natural_success(arm.get("receipt", {})):
            failures.append(f"Arm {arm['index']} did not pass naturally")
        if arm.get("receipt", {}).get("source") != execution_source or arm.get("execution_log_verified") is not True:
            failures.append(f"Arm {arm['index']} original source/run/attempt or log identity differs")
        source = arm.get("source_after", {})
        prepared = arm.get("preparation", {}).get("source", {})
        if (source != {"commit": pair.PIN, "tree": PIN_TREE, "tracked_status": ""}
                or prepared != source):
            failures.append(f"Arm {arm['index']} dependency source changed")
        if arm.get("preparation", {}).get("fresh_build_root") is not True:
            failures.append(f"Arm {arm['index']} did not establish a fresh build root")
        result = arm.get("inventory", {})
        if (not result.get("objects") or not result.get("generated_inputs") or not result.get("archive_members")
                or not result.get("archive_sha256") or not result.get("archive_size") or result != reference
                or sorted(result.get("archive_members", [])) != sorted(Path(name).name for name in result.get("objects", {}))
                or not member_content_matches(result.get("objects", {}), result.get("archive_member_contents", []))
                or [row.get("name") for row in result.get("archive_member_contents", [])] != result.get("archive_members")
                or arm.get("retained_archive_sha256") != result.get("archive_sha256")
                or arm.get("retained_archive_size") != result.get("archive_size")):
            failures.append(f"Arm {arm['index']} archive/object/generated-input identity differs")
        if not arm.get("memory", {}).get("samples") or arm["memory"].get("error"):
            failures.append(f"Arm {arm['index']} memory observations are incomplete")
    return {"status": "passed" if not failures else "failed", "complete": not failures, "failures": failures}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--target", choices=("linux", "windows"), required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--seed-source", type=Path, required=True)
    parser.add_argument("--workspace-root", type=Path, required=True)
    parser.add_argument("--output-dir", type=Path, required=True)
    parser.add_argument("--coff-reproducible", action="store_true",
                        help="Separate Windows-only experiment; add the registered object reproducibility option")
    parser.add_argument("--coff-toolchain-archive", type=Path)
    args = parser.parse_args()
    if args.coff_reproducible and (args.target != "windows" or args.coff_toolchain_archive is None):
        parser.error("The COFF experiment requires target windows and its original pinned toolchain archive")
    if args.coff_toolchain_archive is not None and not args.coff_reproducible:
        parser.error("A COFF toolchain archive is applicable only to the separate COFF experiment")
    args.workspace_root = args.workspace_root.resolve()
    output = args.output_dir.resolve()
    output.mkdir(parents=True, exist_ok=False)

    def current_configuration():
        result = configuration(args.target, args.expected_source)
        if args.coff_reproducible:
            import godot_cpp_coff_experiment as coff
            result["coff_reproducible"] = coff.registration(
                args.expected_source, output, args.workspace_root, args.coff_toolchain_archive)
        return result

    record = {"schema": "ci-renaissance-godot-cpp-abba-v1", "status": "incomplete", "complete": False,
              "target": args.target, "started_utc": datetime.now(timezone.utc).isoformat(), "order": list(ORDER),
              "source": args.expected_source, "run_id": os.environ.get("GITHUB_RUN_ID"),
              "run_attempt": os.environ.get("GITHUB_RUN_ATTEMPT"), "job": os.environ.get("GITHUB_JOB"),
              "host": execution_telemetry.host_identity(), "runner": execution_telemetry.source_identity(ROOT),
              "scope": "Fresh dependency experiment only; no routine scheduling or behavioural-gate change",
              "cache_policy": "Fresh source/build root per arm; no object reuse; OS caches not cleared", "arms": []}
    pair.write(output / "comparison.json", record)
    try:
        record["preflight"] = preflight()
        baseline = current_configuration()
        seed_source = pair.tracked_source(args.seed_source)
        if seed_source != {"commit": pair.PIN, "tree": PIN_TREE, "tracked_status": ""}:
            raise ValueError("Seed source must be the exact clean pinned godot-cpp source")
        record.update(configuration=baseline, seed_source=seed_source)
        pair.write(output / "registration.json", record)
        record["archive_format_preflight"] = archive_format_preflight(args.target, output, baseline)
        if args.coff_reproducible:
            import godot_cpp_coff_experiment as coff
            coff.verify_archive_preflight(record, output, baseline)
        args.workspace_root.mkdir(parents=True, exist_ok=False)
        (output / "archives").mkdir()
        for index, jobs in enumerate(ORDER, 1):
            arm = output / f"{index}-jobs{jobs}"
            arm.mkdir()
            source_root = args.workspace_root / f"{index}-jobs{jobs}"
            preparation = prepare_source(args.seed_source, source_root, arm / "source-preparation.log")
            before = current_configuration()
            if before != baseline:
                raise ValueError("Configuration changed before a registered arm")
            command = ["bash", str(ROOT / "tools/build_pinned_godot_cpp.sh"), args.target]
            coff_plan = None
            if args.coff_reproducible:
                import godot_cpp_coff_experiment as coff
                command, coff_plan = coff.prepare(source_root, arm, index, jobs, baseline)
            sampler = pair.MemorySamples(arm / "memory-samples.jsonl")
            usage_before = resource.getrusage(resource.RUSAGE_CHILDREN)
            sampler.thread.start()
            try:
                environment = {"GODOT_CPP_ROOT": str(source_root), "SCONS_JOBS": str(jobs)}
                if args.coff_reproducible:
                    environment.update(LC_ALL="C", TZ="UTC", SOURCE_DATE_EPOCH="0")
                with pair.environment(environment):
                    receipt = run_timed_command.run(command,
                        timeout_seconds=execution_policy.watchdog_seconds("native_compile_seconds"),
                        label=f"godot-cpp-{args.target}-{index}-jobs{jobs}", output_dir=arm / "execution", root=ROOT)
            finally:
                sampler.stop.set()
                sampler.thread.join(timeout=10)
            usage_after = resource.getrusage(resource.RUSAGE_CHILDREN)
            row = {"index": index, "jobs": jobs, "preparation": preparation, "before": before,
                   "after": current_configuration(), "receipt": receipt,
                   "source_after": pair.tracked_source(source_root), "memory": sampler.summary(),
                   "execution_log_verified": receipt.get("log_sha256") == pair.digest(arm / "execution/command.log"),
                   "user_cpu_seconds": usage_after.ru_utime - usage_before.ru_utime,
                   "system_cpu_seconds": usage_after.ru_stime - usage_before.ru_stime,
                   "cpu_scope": "waited child processes including descendants; apparatus queries may contribute"}
            if args.coff_reproducible:
                row["coff_plan"] = coff_plan
            record["arms"].append(row)
            pair.write(output / "comparison.json", record)
            if receipt["status"] == "passed":
                preserve_and_inventory(source_root, args.target, output, arm, row)
            pair.write(output / "comparison.json", record)
            if receipt["status"] != "passed":
                break
        record.update(adjudicate(record["arms"], baseline))
        if args.coff_reproducible:
            record.update(coff.adjudicate(record, output))
        if record["complete"]:
            two = sum(arm["receipt"]["elapsed_seconds"] for arm in record["arms"] if arm["jobs"] == 2)
            four = sum(arm["receipt"]["elapsed_seconds"] for arm in record["arms"] if arm["jobs"] == 4)
            record["observed"] = {"two_job_mean_seconds": two / 2, "four_job_mean_seconds": four / 2,
                                  "build_wall_reduction_percent": (two - four) / two * 100,
                                  "dependency_runner_minutes_saved_per_build": (two - four) / 120,
                                  "scope": "Same-worker dependency compilation only; setup and workflow excluded"}
    except (KeyError, OSError, ValueError, RuntimeError, subprocess.SubprocessError) as error:
        record.update(status="invalid_apparatus", complete=False, error=f"{type(error).__name__}: {error}")
    finally:
        pair.write(output / "comparison.json", record)
    print(json.dumps({key: record[key] for key in ("status", "complete")}, sort_keys=True), flush=True)
    return 0 if record["complete"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
