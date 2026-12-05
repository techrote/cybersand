"""Independent source and execution admission for the Windows owner evaluator.

Summary success cannot substitute for complete case coverage, actual process
receipts or exact committed native inputs. Original raw execution evidence is
retained by the hosted comparison job; this validator authenticates its summary
and the separate portable native binaries without creating execution claims.
"""
from __future__ import annotations

from collections import Counter
import hashlib
import io
import json
import os
from pathlib import Path, PurePosixPath, PureWindowsPath
import re
import struct
import subprocess
import tarfile

import compare

BASE = "867b31fcb3bee9a7b092e74641e30053fe1bb27a"
SCALE = "native/bench/megaflora_scale.cpp"
PROBE = "native/bench/megaflora_performance_compare.cpp"


def require(condition, message):
    if not condition:
        raise ValueError("performance delivery: " + message)


def hexadecimal(value, length):
    return isinstance(value, str) and re.fullmatch("[0-9a-f]{" + str(length) + "}", value) is not None


def git(repository, *arguments):
    environment = dict(os.environ)
    for key in tuple(environment):
        if key in {"GIT_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE", "GIT_COMMON_DIR",
                   "GIT_OBJECT_DIRECTORY", "GIT_ALTERNATE_OBJECT_DIRECTORIES", "GIT_NAMESPACE",
                   "GIT_CONFIG", "GIT_CONFIG_COUNT", "GIT_CONFIG_PARAMETERS"} or key.startswith(
                       ("GIT_CONFIG_KEY_", "GIT_CONFIG_VALUE_")):
            environment.pop(key)
    environment.update(GIT_CONFIG_NOSYSTEM="1", GIT_CONFIG_GLOBAL=os.devnull)
    return subprocess.check_output(["git", "-C", str(repository), *arguments],
                                   env=environment, stderr=subprocess.PIPE, timeout=120)


def committed_inputs(repository, source):
    require(hexadecimal(source, 40), "full committed source identity required")
    require(git(repository, "rev-parse", source + "^{commit}").decode().strip() == source,
            "source commit does not resolve exactly")
    inventory = {}
    archived = git(repository, "archive", source, "native/include", "native/src")
    with tarfile.open(fileobj=io.BytesIO(archived)) as archive:
        for member in archive.getmembers():
            require(not member.issym() and not member.islnk(), "native source contains a link")
            name = PurePosixPath(member.name)
            if member.isfile() and name.suffix in (".hpp", ".h", ".cpp", ".inc"):
                inventory[member.name] = hashlib.sha256(archive.extractfile(member).read()).hexdigest()
    require(bool(inventory), "committed native input inventory is empty")
    return inventory


def source_custody(sources, builds, repository, candidate, apparatus, *, static_runtime):
    require(isinstance(sources, dict) and isinstance(builds, dict), "source/build receipts are missing")
    require(git(repository, "rev-parse", "HEAD").decode().strip() == candidate,
            "verification repository differs from candidate source")
    require(git(repository, "merge-base", BASE, candidate).decode().strip() == BASE,
            "fixed control is outside candidate ancestry")
    expected_apparatus = hashlib.sha256(git(repository, "show", candidate + ":" + apparatus)).hexdigest()
    if apparatus == SCALE:
        require(hashlib.sha256(git(repository, "show", BASE + ":" + apparatus)).hexdigest() == expected_apparatus,
                "portable workload differs from the original registered apparatus")
    require(sources.get("apparatus_path") == apparatus and sources.get("apparatus_sha256") == expected_apparatus,
            "apparatus differs from committed candidate source")
    flags = compare.compiler_flags(True, False, [], static_runtime)
    compiler = None
    for role, source in (("control", BASE), ("candidate", candidate)):
        recorded, build = sources.get(role, {}), builds.get(role, {})
        require(recorded.get("commit") == source and recorded.get("dirty") is False,
                "clean exact source receipt required: " + role)
        require(recorded.get("tree") == git(repository, "rev-parse", source + "^{tree}").decode().strip(),
                "recorded source tree differs: " + role)
        inventory = committed_inputs(repository, source)
        require(recorded.get("inputs") == inventory and recorded.get("native_inputs_sha256") == hashlib.sha256(
            json.dumps(inventory, sort_keys=True).encode()).hexdigest(), "native source inventory differs: " + role)
        require(build.get("source") == recorded and build.get("apparatus") == apparatus and
                build.get("apparatus_sha256") == expected_apparatus,
                "build belongs to another source or apparatus: " + role)
        require(build.get("flags") == flags and build.get("sanitizers") is False and
                build.get("static_msvc_runtime") is static_runtime,
                "MSVC compiler/runtime configuration differs: " + role)
        identity = build.get("compiler", "")
        require(isinstance(identity, str) and "Microsoft" in identity and "C/C++" in identity and
                (compiler is None or compiler == identity), "matched actual MSVC compiler receipts required")
        compiler = identity
        require(hexadecimal(build.get("binary_sha256"), 64), "built native binary identity missing")
        processes = build.get("processes", [])
        require(len(processes) == len(compare.CORE) + 1 and all(successful(row) for row in processes),
                "complete successful native compile/link receipts required: " + role)


def successful(row):
    return (isinstance(row, dict) and type(row.get("returncode")) is int and row["returncode"] == 0 and
            not row.get("timed_out", False) and hexadecimal(row.get("log_sha256"), 64))


def exact_row(row):
    return (row.get("passed") is True and row.get("semantic_mismatches") == [] and
            row.get("byte_mismatches") == [] and type(row.get("observations")) is int and
            row["observations"] >= 84 and type(row.get("snapshot_files")) is int and row["snapshot_files"] >= 27)


def validate_exact_report(report, repository: Path, candidate: str):
    """Admit the complete normal MSVC quick/full matrix for this exact source."""
    require(report.get("schema") == "cybersand.megaflora-performance.comparison.v1" and
            report.get("status") == "passed" and report.get("development_subset") is False and
            report.get("physical_owner_acceptance") is False and report.get("sanitizers") is False and
            report.get("registered_95_percent_gate_evaluated") is False and
            report.get("inherited_botanical_campaign_replaced") is False,
            "complete exact comparison disposition is missing or failed")
    require(str(report.get("platform", "")).startswith("Windows"), "actual Windows exact execution required")
    require(type(report.get("full_matrix")) is bool, "exact matrix kind missing")
    source_custody(report.get("source_inputs"), report.get("builds"), repository, candidate,
                   PROBE, static_runtime=False)
    cases = compare.matrix(report["full_matrix"], None, None)
    expected = {f"{scene}-c{chunk}-w{workers}": (scene, workers, chunk) for scene, workers, chunk in cases}
    rows = report.get("comparisons", [])
    require(len(rows) == len(expected) and Counter(row.get("case") for row in rows) == Counter(expected.keys())
            and all(exact_row(row) for row in rows), "exact source cases are missing, duplicated or incomplete")
    expected_workers = {(role, scene, chunk, 1, workers) for role in ("control", "candidate")
                        for scene, workers, chunk in cases if workers != 1}
    parity = report.get("worker_parity", [])
    observed = []
    for row in parity:
        workers = row.get("workers", [])
        require(isinstance(workers, list) and len(workers) == 2 and all(type(value) is int for value in workers),
                "worker comparison pair missing")
        observed.append((row.get("role"), row.get("scenario"), row.get("chunk_size"), *workers))
    require(len(observed) == len(expected_workers) and set(observed) == expected_workers and
            all(exact_row(row) for row in parity), "worker parity cases are missing, duplicated or incomplete")
    processes = report.get("processes", [])
    expected_processes = {(role, case) for role in ("control", "candidate") for case in expected}
    require(len(processes) == len(expected_processes) and
            {(row.get("role"), row.get("case")) for row in processes} == expected_processes and
            all(successful(row) for row in processes), "original exact execution processes are missing or failed")
    for process in processes:
        scene, workers, chunk = expected[process["case"]]
        command = process.get("command", [])
        require(isinstance(command, list) and len(command) == 12 and
                PureWindowsPath(command[0]).name == "trajectory.exe",
                "exact process does not invoke the native Windows probe")
        require(command[2:] == ["--scenario", scene, "--workers", str(workers), "--chunk-size", str(chunk),
                "--ticks", "1024", "--trace-every", "4" if report["full_matrix"] else "16"],
                "executed exact observation horizon or workload differs")
    return report


def windows_executable(path):
    require(path.is_file() and not path.is_symlink(), "portable native executable must be a regular file")
    with path.open("rb") as stream:
        dos = stream.read(64)
        require(len(dos) == 64 and dos[:2] == b"MZ", "portable binary is not Windows PE")
        offset = struct.unpack_from("<I", dos, 60)[0]
        require(64 <= offset <= 1024 * 1024, "portable PE header offset is invalid")
        stream.seek(offset)
        header = stream.read(26)
    require(len(header) == 26 and header[:4] == b"PE\0\0" and
            struct.unpack_from("<H", header, 4)[0] == 0x8664 and
            struct.unpack_from("<H", header, 24)[0] == 0x20B,
            "portable binary must be native Windows x64 PE32+")
    attributes = struct.unpack_from("<H", header, 22)[0]
    require(attributes & 2 and not attributes & 0x2000, "portable comparison must be an executable, not a DLL")


def validate_native_bundle(bundle, binaries, repository: Path, candidate: str):
    """Bind both /MT binaries to original workloads and retained Git inputs."""
    require(bundle.get("schema") == "cybersand.megaflora-performance.portable-native.v1",
            "portable native manifest schema differs")
    source_custody(bundle.get("source_inputs"), bundle.get("builds"), repository, candidate,
                   SCALE, static_runtime=True)
    require(set(binaries) == {"control", "candidate"}, "portable binary pair incomplete")
    for role in ("control", "candidate"):
        path, row = binaries[role], bundle.get("binaries", {}).get(role, {})
        require(row.get("file") == path.name == role + "-megaflora-scale.exe", "portable filename differs")
        windows_executable(path)
        digest = compare.digest(path)
        require(digest == row.get("sha256") == bundle["builds"][role].get("binary_sha256"),
                "portable binary bytes differ from actual build receipt: " + role)
    return bundle
