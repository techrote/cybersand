#!/usr/bin/env python3
"""Build one exact native extension and matching SWARM definition for 010A.

The retained PUBPRES native producer and pinned SWARM build commands do the
compilation. Their historical acceptance records are not edited or repurposed.
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import time

import common as c

sys.path.insert(0, str(c.ROOT / "tools/pubpres_playability_build"))
from process_owner import bounded_process


def build(platform: str, output: Path, evidence: Path) -> dict:
    c.require(os.environ.get("CYBERSAND_ALLOW_TOOLCHAIN_DRIFT", "0") == "0", "Pinned builds forbid toolchain drift")
    before = c.source()
    context = c.context()
    c.require(os.environ.get("GITHUB_SHA") == before["source_commit"], "Build is not the workflow source")
    c.require(not output.exists(), "Runtime destination must be new")
    output.mkdir(parents=True)
    evidence.mkdir(parents=True, exist_ok=True)
    commands = []

    def run(label: str, command: list[str], timeout: int = 1800) -> None:
        log = evidence / (label + ".log")
        started = time.monotonic()
        with log.open("w", encoding="utf-8") as stream:
            code, timed_out = bounded_process(command, cwd=c.ROOT, env=dict(os.environ), stdout=stream, timeout=timeout)
        record = {"label": label, "command": command, "returncode": code, "timed_out": timed_out,
                  "elapsed_seconds": time.monotonic() - started, "log_sha256": c.sha(log)}
        commands.append(record)
        c.write(evidence / "commands.json", commands)
        if code or timed_out:
            print("\n".join(log.read_text(encoding="utf-8", errors="replace").splitlines()[-100:]), file=sys.stderr)
            raise ValueError("Source build failed: " + label)

    run("canonical-input-capture", [sys.executable, "tools/cumulative_runtime_preflight/custody.py", "capture",
        "--output", str(evidence / "native-input-before.json")])
    run("native-extension", [sys.executable, "tools/pubpres_playability_build/build_runtime.py",
        "--source-root", str(c.ROOT), "--source-sha", before["source_commit"],
        "--platform", platform, "--output-dir", str(output / "native")])
    native_receipt = json.loads((output / "native/PUBPRES-RUNTIME.json").read_text(encoding="utf-8"))
    toolchain = {"compiler": native_receipt["compiler_version"], "godot_cpp_commit": native_receipt["godot_cpp_commit"],
                 "scons": "4.10.1", "godot_cpp_library_sha256": native_receipt["godot_cpp_library_sha256"],
                 "platform": platform, "toolchain_drift": native_receipt["toolchain_drift_allowed"],
                 "windows_toolchain_archive_sha256": os.environ["LLVM_MINGW_SHA256"] if platform == "windows" else None}
    c.write(output / "native/toolchain.json", toolchain)
    run("canonical-native-candidate", [sys.executable, "tools/rapier_production/native_runtime.py", "--create",
        "--manifest", str(output / "native/native-candidate.json"), "--library", str(output / "native" / c.EXTENSIONS[platform]),
        "--platform", platform, "--toolchain", str(output / "native/toolchain.json")])
    run("canonical-input-seal", [sys.executable, "tools/cumulative_runtime_preflight/custody.py", "seal",
        "--record", str(evidence / "native-input-before.json"), "--manifest", str(output / "native/native-candidate.json"),
        "--platform", platform, "--output", str(output / "native/native-input-custody.json")])
    run("canonical-input-verification", [sys.executable, "tools/cumulative_runtime_preflight/custody.py", "verify",
        "--record", str(output / "native/native-input-custody.json"), "--manifest", str(output / "native/native-candidate.json"),
        "--platform", platform])
    compiler = os.environ["WINDOWS_CXX"] if platform == "windows" else str(c.ROOT / "tools/toolchains/g++")
    objects = output.parent / (output.name + "-reciprocal-objects")
    c.require(not objects.exists(), "Preserve earlier reciprocal build products")
    make = ["make", "-C", "native/experiments/gentek_swarm", "-f", "Makefile.reciprocal", "-j2",
            "CXX=" + compiler, "BUILD=" + str(objects)]
    if platform == "linux":
        make += ["CPPFLAGS=-D_GLIBCXX_USE_CXX11_ABI=0", "MODE=-O2"]
    else:
        make += ["MODE=-O2 -include cstdlib", "LDFLAGS=-static"]
    run("reciprocal-definition-and-tests", [*make, "tests", str(objects / "gentek_reciprocal")])
    (output / "cli").mkdir()
    (output / "tests").mkdir()
    shutil.copyfile(objects / c.CLI_PATHS[platform], output / "cli" / c.CLI_PATHS[platform])
    custody = c.module("baseline010_original_tests", c.ROOT / "tools/swarm45/runtime_custody.py")
    suffix = ".exe" if platform == "windows" else ""
    tests = list(custody.RECIPROCAL_TESTS)
    for name in tests:
        shutil.copyfile(objects / (name + suffix), output / "tests" / (name + suffix))
    flags = [compiler, "-std=c++20", "-Wall", "-Wextra", "-Wpedantic", "-Wconversion", "-Wshadow", "-Inative/include"]
    run("authoring-patch-strict", [*flags, "-Werror", "-fsyntax-only", "native/tests/test_workbench_authoring_patch.cpp"])
    simulation = ["native/src/" + name for name in ("world.cpp", "material_rules.cpp", "scheduler_geometry.cpp", "settled_world_discovery.cpp")]
    run("authoring-patch", [*flags, "-O2", "-g", "-pthread", *( ["-static"] if platform == "windows" else [] ),
        *simulation, "native/tests/test_workbench_authoring_patch.cpp",
        "-o", str(output / "tests" / ("test_workbench_authoring_patch" + suffix))])
    tests.append("test_workbench_authoring_patch")
    # The unchanged full epoch oracle includes the cumulative parallel clear,
    # historical populations, and the integrated PressureFlow bulk/inertia arms.
    run("epoch-certificate", [*flags, "-O2", "-g", "-pthread", "-DCYBERSAND_VERIFY_EPOCH_CLEAR_CERTIFICATE",
        *(["-static"] if platform == "windows" else []), *simulation,
        "native/tests/test_epoch_clear_certificate.cpp", "-o",
        str(output / "tests" / ("test_epoch_clear_certificate" + suffix))])
    tests.append("test_epoch_clear_certificate")
    run("support-wake-graph", [compiler, "-std=c++20", "-O2", "-Wall", "-Wextra", "-Wpedantic", "-Werror",
        *(["-static"] if platform == "windows" else []), "tools/objectshard_m5/test_support_wake_graph.cpp",
        "-o", str(output / "tests" / ("test_support_wake_graph" + suffix))])
    tests.append("test_support_wake_graph")
    if context["branch"] in c.OWNER_BRANCHES:
        run("owner-m5-coordinator", [*flags, "-O2", "-g", "-pthread",
            *(["-static"] if platform == "windows" else []), *simulation,
            "native/src/object_shard.cpp", "native/src/object_shard_coordinator.cpp",
            "native/tests/test_object_shard_coordinator.cpp", "-o",
            str(output / "tests" / ("test_object_shard_coordinator" + suffix))])
        tests.append("test_object_shard_coordinator")
        for logical, test_source in (("test_object_shard_native_contact", "native/tests/test_object_shard_native_contact.cpp"),
                                     ("test_m5_native_world_owner", "tools/objectshard_m5/native_debris/world_renaissance_probe.cpp")):
            run("owner-" + logical, [*flags, "-O2", "-g", "-pthread",
                *(["-static"] if platform == "windows" else []), *simulation,
                "native/src/object_shard.cpp", "native/src/object_shard_coordinator.cpp", test_source,
                "-o", str(output / "tests" / (logical + suffix))])
            tests.append(logical)
        for logical, test_source in (("test_m5_native_contact_science", "native_contact_science.cpp"),
                                     ("test_m5_native_chain_axes_science", "native_chain_axes_science.cpp")):
            run("owner-" + logical, [*flags, "-O2", *(["-static"] if platform == "windows" else []),
                "tools/objectshard_m5/native_debris/" + test_source,
                "-o", str(output / "tests" / (logical + suffix))])
            tests.append(logical)
    native_file = output / "native" / c.EXTENSIONS[platform]
    cli_file = output / "cli" / c.CLI_PATHS[platform]
    c.require(c.source() == before, "Source changed during compilation")
    if platform == "linux":
        for path in [native_file, cli_file, *(output / "tests" / name for name in tests)]:
            path.chmod(path.stat().st_mode | 0o111)
    record = {"schema": c.SCHEMA, "status": "PASS", "platform": platform, **before,
              "build_context": context, "commands": commands,
              "compiler": compiler,
              "compiler_version": subprocess.check_output([compiler, "--version"], text=True, timeout=30).strip(),
              "native_file": "native/" + c.EXTENSIONS[platform], "native_sha256": c.sha(native_file),
              "native_bytes": native_file.stat().st_size,
              "cli_file": "cli/" + c.CLI_PATHS[platform], "cli_sha256": c.sha(cli_file), "cli_bytes": cli_file.stat().st_size,
              "tests": {name: "tests/" + name + suffix for name in tests},
              "actual_target_os_execution": False, "production_runtime_promotion": False,
              "full_scientific_programme_qualification": False,
              "files_sha256": c.inventory(output)}
    c.write(output / c.NAME, record)
    c.verify_runtime(output)
    c.write(evidence / "build-result.json", record)
    return record


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--platform", choices=c.EXTENSIONS, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--evidence", type=Path, required=True)
    args = parser.parse_args()
    try:
        record = build(args.platform, args.output.resolve(), args.evidence.resolve())
    except Exception as error:
        c.write(args.evidence / "build-failure.json", {"status": "FAIL", "error": type(error).__name__ + ": " + str(error)})
        raise
    print({key: record[key] for key in ("source_commit", "source_tree", "platform", "native_sha256", "cli_sha256")})
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
