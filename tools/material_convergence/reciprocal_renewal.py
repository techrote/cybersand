#!/usr/bin/env python3
"""Renew the existing material-dependent CLI without changing its generator.

Build only Makefile.reciprocal's existing CLI and eight native test targets.
Actual Linux/Windows execution is mandatory. This limited source-coherence
renewal does not grant the separate reciprocal research or graphical acceptance.
"""
from __future__ import annotations

import argparse
import ast
import hashlib
from importlib.util import module_from_spec, spec_from_file_location
import json
import os
from pathlib import Path, PurePosixPath, PureWindowsPath
import platform as host_platform
import re
import shlex
import shutil
import signal
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
BRANCH = "integration/material-renaissance-performance-closure-004"
WORKFLOW = ".github/workflows/material-performance-closure-004.yml"
MEGAFLORA_BRANCH = "integration/megaflora-definitive-completion-008"
MEGAFLORA_WORKFLOW = ".github/workflows/megaflora-008-qualification.yml"
MEGAFLORA_009_BRANCH = "integration/megaflora-ordinary-hotpath-closure-009"
MEGAFLORA_009_WORKFLOW = ".github/workflows/megaflora-009-apparatus-repair.yml"
HOSTED_ROUTES = {BRANCH: WORKFLOW, MEGAFLORA_BRANCH: MEGAFLORA_WORKFLOW,
                 MEGAFLORA_009_BRANCH: MEGAFLORA_009_WORKFLOW}
QUALIFICATION = "MATERIAL-RENAISSANCE-PERFORMANCE-CLOSURE-004-RECIPROCAL-COHERENCE"
GENERATOR_REFERENCE = "58186571629d0eba0cd9616b14b04b60921c77a5"
DIRECTORY = "native/experiments/gentek_swarm"
MAKEFILE = DIRECTORY + "/Makefile.reciprocal"
MANIFEST = "reciprocal-build.json"
EXECUTION = "execution.json"
SHA = re.compile(r"[0-9a-f]{40}")
FIXTURE = ("island", "industrial", "605", "4", "reciprocal_4")
BUILD_HELPERS = ("tools/material_convergence/reciprocal_renewal.py", "tools/swarm45/runtime_custody.py",
    "tools/swarm45/native_checks.py", "tools/swarm45/linux_floor.py", "tools/ci/check_swarm_runtime.py",
    "tools/ci/native_candidate_identity.py", "third_party/native-toolchain.lock.json", WORKFLOW)
CORE = ("common", "fixtures", "meshing", "io", "frameweaver", "mosaic", "receptor", "negotiated",
        "mosaic_admission", "resilience_solver", "assembly", "reciprocal_mosaic", "mosaic_recovery",
        "recovery_admission", "reciprocal", "reciprocal_io", "generation_spatial")
LINKS = {
    "gentek_reciprocal": (*CORE, "reciprocal_main"),
    "test_assembly": ("assembly", "assembly_tests"),
    "test_reciprocal_mosaic": (*CORE, "reciprocal_mosaic_tests"),
    "test_reciprocal": (*CORE, "reciprocal_tests"),
    "test_swarm005": (*CORE, "swarm005_research_tests"),
    "test_swarm006_source": (*CORE, "swarm006_source_tests"),
    "test_swarm006_admission": ("recovery_admission", "recovery_admission_tests"),
    "test_custody_hash": ("custody_hash_tests",),
    "test_swarm006_recovery": (*CORE, "swarm006_recovery_tests"),
}


def require(condition, message):
    if not condition:
        raise ValueError("reciprocal source-coherence renewal: " + message)


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def digest(path):
    require(path.is_file() and not path.is_symlink(), "missing or aliased evidence: " + str(path))
    return sha(path.read_bytes())


def write(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    # Source-bound bindings are copied into a later Linux publication commit;
    # preserve identical bytes across Windows execution and portable rereads.
    path.write_bytes((json.dumps(value, sort_keys=True, indent=2) + "\n").encode("utf-8"))


def read(path):
    digest(path)
    return json.loads(path.read_bytes())


def private(name, relative, aliases=None):
    aliases = aliases or {}
    saved, old_path = {key: sys.modules.get(key) for key in aliases}, sys.path[:]
    try:
        sys.modules.update(aliases)
        sys.path.insert(0, str(ROOT / "tools/ci"))
        spec = spec_from_file_location("_material_reciprocal_" + name, ROOT / relative)
        module = module_from_spec(spec)
        spec.loader.exec_module(module)
        return module
    finally:
        sys.path[:] = old_path
        for key, value in saved.items():
            if value is None:
                sys.modules.pop(key, None)
            else:
                sys.modules[key] = value


swarm = private("custody", "tools/swarm45/runtime_custody.py")
floor = private("floor", "tools/swarm45/linux_floor.py", {"runtime_custody": swarm})
swarm_check = private("check", "tools/ci/check_swarm_runtime.py")
TESTS = swarm.RECIPROCAL_TESTS


def markers():
    # Reuse the unchanged declarative completion expressions without importing
    # the original full graphical/research programme's execution driver.
    tree = ast.parse((ROOT / "tools/swarm45/native_checks.py").read_text())
    value = next(ast.literal_eval(node.value) for node in tree.body if isinstance(node, ast.Assign)
                 and any(isinstance(target, ast.Name) and target.id == "MARKERS" for target in node.targets))
    require(len(TESTS) == 8 and set(TESTS).issubset(value), "original eight native suites changed")
    return {name: value[name] for name in TESTS}


def git(*arguments):
    return subprocess.check_output(["git", "-C", str(ROOT), *arguments], timeout=120)


def build_helpers(workflow):
    require(workflow in HOSTED_ROUTES.values(), "unregistered source-coherence workflow")
    return (*BUILD_HELPERS[:-1], workflow)


def source_identity(source, stage=None, workflow=WORKFLOW):
    require(SHA.fullmatch(source), "full frozen source required")
    names = git("ls-tree", "-r", "--name-only", source, "--", "native/include", DIRECTORY).decode().splitlines()
    compiled = sorted(name for name in names if name.startswith("native/include/") or
                      (Path(name).parent.as_posix() == DIRECTORY and Path(name).suffix in (".cpp", ".hpp")) or name == MAKEFILE)
    compiled.append("native/src/generation_spatial.cpp")
    require(MAKEFILE in compiled and len(compiled) > 20, "complete original make/source inventory absent")
    inputs, helpers, content = {}, {}, {}
    for name in [*compiled, *build_helpers(workflow)]:
        raw = git("show", source + ":" + name)
        require((ROOT / name).is_file() and (ROOT / name).read_bytes().replace(b"\r\n", b"\n") == raw,
                "working source differs from frozen input: " + name)
        (inputs if name in compiled else helpers)[name] = sha(raw)
        content[name] = raw
        if name.startswith(DIRECTORY + "/") or name in tuple(value for value in swarm_check.EXTRA if not value.endswith("/material.hpp")):
            require(raw == git("show", GENERATOR_REFERENCE + ":" + name),
                    "bounded renewal cannot change the existing generator or its geometry helpers: " + name)
        if stage is not None:
            destination = stage / name
            destination.parent.mkdir(parents=True, exist_ok=True)
            destination.write_bytes(raw)
    cpp = sorted(name for name in compiled if Path(name).parent.as_posix() == DIRECTORY and name.endswith(".cpp"))
    hpp = sorted(name for name in compiled if Path(name).parent.as_posix() == DIRECTORY and name.endswith(".hpp"))
    definition_names = [(Path(name).name, name) for name in cpp + hpp]
    definition_names += [("../../../" + name, name) for name in swarm_check.EXTRA]
    definition = sha(b"".join(label.encode() + b"\0" + content[name] for label, name in definition_names))
    definition_inputs = {name: sha(content[name]) for _, name in definition_names}
    require(swarm_check.definition_inputs(stage or ROOT) == (definition, definition_inputs),
            "unchanged repository definition checker disagrees")
    return {"source_commit": source, "source_tree": git("rev-parse", source + "^{tree}").decode().strip(),
            "source_inputs_sha256": inputs, "build_inputs_sha256": helpers,
            "unchanged_generator_reference": GENERATOR_REFERENCE,
            "native_definition_sha256": definition, "native_definition_inputs_sha256": definition_inputs}


def context(source):
    branch = os.environ.get("GITHUB_REF", "").removeprefix("refs/heads/")
    workflow = HOSTED_ROUTES.get(branch)
    require(os.environ.get("GITHUB_REPOSITORY") == "techrote/cybersand" and
            workflow is not None and os.environ.get("GITHUB_REF") == "refs/heads/" + branch and
            os.environ.get("GITHUB_WORKFLOW_REF") == "techrote/cybersand/" + workflow + "@refs/heads/" + branch and
            os.environ.get("GITHUB_SHA") == source and os.environ.get("GITHUB_EVENT_NAME") in ("push", "workflow_dispatch"),
            "renewal must execute in its own exact-source hosted workflow")
    run, attempt = os.environ.get("GITHUB_RUN_ID", ""), os.environ.get("GITHUB_RUN_ATTEMPT", "")
    require(run.isdecimal() and int(run) > 0 and attempt.isdecimal() and int(attempt) > 0,
            "hosted producer run and attempt required")
    require(git("rev-parse", "HEAD").decode().strip() == source, "hosted checkout differs from frozen source")
    return {"repository": "techrote/cybersand", "branch": branch, "workflow": workflow,
            "run_id": int(run), "run_attempt": int(attempt), "source_commit": source,
            "job": os.environ.get("GITHUB_JOB"), "host_os": host_platform.system(), "machine": host_platform.machine()}


def verify_context(value, source, system):
    require(value.get("repository") == "techrote/cybersand" and value.get("branch") in HOSTED_ROUTES and
            value.get("workflow") == HOSTED_ROUTES[value["branch"]] and value.get("source_commit") == source and
            value.get("host_os") == system and value.get("machine", "").lower() in ("x86_64", "amd64") and
            all(type(value.get(key)) is int and value[key] > 0 for key in ("run_id", "run_attempt")) and
            isinstance(value.get("job"), str) and bool(value["job"]), "hosted source/run/target context differs")


def windows_toolchain_pin():
    entry = next(row for row in read(ROOT / "third_party/native-toolchain.lock.json")["artifacts"]
                 if row["name"] == "llvm-mingw")
    return {"sha256": entry["sha256"], "bytes": entry["size"], "version": entry["version"]}


def verify_compiler(toolchain, target):
    version, machine = toolchain["version"], toolchain["target"]
    require(re.fullmatch(r"[0-9a-f]{64}", toolchain.get("compiler_binary_sha256", "")) and
            ((target == "linux" and "13.3.0" in version.splitlines()[0] and machine == "x86_64-linux-gnu") or
             (target == "windows" and "clang version 23.1.0" in version and
              machine in ("x86_64-w64-windows-gnu", "x86_64-w64-mingw32"))),
            "registered compiler version or target changed")
    if target == "windows":
        require(toolchain.get("archive") == windows_toolchain_pin(), "retained Windows toolchain pin differs")


def process(command, cwd, log, timeout):
    started = time.monotonic()
    result = {"command": list(map(str, command)), "cwd": str(cwd), "timeout_seconds": timeout}
    environment = dict(os.environ)
    for name in ("MAKEFLAGS", "GNUMAKEFLAGS", "MAKEFILES", "MFLAGS"):
        environment.pop(name, None)
    try:
        with log.open("w", encoding="utf-8") as stream:
            child = subprocess.Popen(result["command"], cwd=cwd, env=environment, stdout=stream,
                                     stderr=subprocess.STDOUT, start_new_session=os.name != "nt")
            result["process_id"] = child.pid
            try:
                result["returncode"] = child.wait(timeout=timeout)
            except subprocess.TimeoutExpired:
                if os.name == "nt":
                    child.kill()
                else:
                    os.killpg(child.pid, signal.SIGKILL)
                child.wait(timeout=30)
                result.update(returncode=124, timed_out=True)
    finally:
        result.update(wall_seconds=time.monotonic() - started, log=log.name,
                      log_sha256=digest(log) if log.exists() else None)
        write(log.with_suffix(".receipt.json"), result)
    return result


def success(row):
    return type(row.get("returncode")) is int and row["returncode"] == 0 and not row.get("timed_out", False)


def expected_files(target):
    suffix = ".exe" if target == "windows" else ""
    return ["gentek_reciprocal" + suffix, *[name + suffix for name in TESTS]]


def make_command(make, compiler, stage, objects, target):
    require(target in ("linux", "windows"), "unknown target")
    require(not any(character.isspace() for value in (str(stage), str(objects), str(compiler)) for character in value),
            "Makefile build paths must not contain whitespace")
    return [str(make), "--no-print-directory", "-C", str(stage / DIRECTORY), "-f", "Makefile.reciprocal", "-j2",
            "CXX=" + str(compiler), "BUILD=" + str(objects), "SANITIZE=0",
            "CPPFLAGS=" + ("-D_GLIBCXX_USE_CXX11_ABI=0" if target == "linux" else ""),
            "MODE=" + ("-O2" if target == "linux" else "-O2 -include cstdlib"),
            "LDFLAGS=" + ("" if target == "linux" else "-static"), "tests", str(objects / "gentek_reciprocal")]


def compiler_commands(text, compiler, objects, target, definition):
    """Re-read every actual make-printed compile/link, with no inferred outputs."""
    commands = [shlex.split(line) for line in text.splitlines() if line.startswith(str(compiler) + " ")]
    object_names = sorted({name for values in LINKS.values() for name in values})
    mode = ["-O2"] + (["-include", "cstdlib"] if target == "windows" else [])
    flags = ["-std=c++20", "-Wall", "-Wextra", "-Wpedantic", "-Werror", "-I../../../native/include",
             '-DGENTEK_DEFINITION_SHA256="' + definition + '"']
    if target == "linux":
        flags.append("-D_GLIBCXX_USE_CXX11_ABI=0")
    expected = []
    for name in object_names:
        source = "../../../native/src/generation_spatial.cpp" if name == "generation_spatial" else name + ".cpp"
        expected.append([str(compiler), *flags, *mode, "-c", source, "-o", str(objects / (name + ".o"))])
    for name, inputs in LINKS.items():
        expected.append([str(compiler), *mode, *[str(objects / (part + ".o")) for part in inputs],
                         *(["-static"] if target == "windows" else []), "-o", str(objects / name)])
    require(sorted(commands) == sorted(expected), "actual Makefile compiler/linker commands or complete target set changed")
    return {"commands": commands, "objects": [name + ".o" for name in object_names]}


def build(source, target, compiler, output, toolchain_archive=None):
    require(not output.exists(), "build evidence must be fresh")
    require(host_platform.system() == "Linux" and host_platform.machine() == "x86_64",
            "registered build uses the existing Linux GCC/LLVM-Mingw toolchains")
    build_context = context(source)
    output.mkdir(parents=True)
    logs, payload, stage, objects = (output / name for name in ("logs", "payload", "sources", "objects"))
    logs.mkdir(); payload.mkdir()
    identity = source_identity(source, stage, build_context["workflow"])
    compiler = Path(shutil.which(str(compiler)) or str(compiler)).absolute()
    require(compiler.is_file(), "explicit target compiler absent")
    toolchain = {"compiler_path": str(compiler), "compiler_binary_sha256": sha(compiler.read_bytes())}
    report = {"schema": "cybersand.material-closure-004.reciprocal-build.v1", "status": "running",
              "platform": target, **identity, "build_commit": source, "build_context": build_context,
              "qualification_programme": QUALIFICATION, "processes": {}, "files": {},
              "original_generator_changed": False, "reciprocal_research_acceptance": False,
              "physical_owner_acceptance": False}
    try:
        if target == "windows":
            require(toolchain_archive is not None, "existing pinned LLVM-Mingw archive required")
            pin = windows_toolchain_pin()
            require(digest(toolchain_archive) == pin["sha256"] and toolchain_archive.stat().st_size == pin["bytes"],
                    "Windows toolchain archive differs from repository lock")
            toolchain["archive"] = pin
        else:
            require(toolchain_archive is None, "Linux compiler is the registered hosted GCC")
        for label, command in (("compiler-version", [compiler, "--version"]), ("compiler-target", [compiler, "-dumpmachine"])):
            report["processes"][label] = process(command, ROOT, logs / (label + ".log"), 60)
            require(success(report["processes"][label]), "compiler identity command failed")
        version = (logs / "compiler-version.log").read_text().strip()
        machine = (logs / "compiler-target.log").read_text().strip()
        toolchain.update(version=version, target=machine)
        verify_compiler(toolchain, target)
        report["toolchain"] = toolchain
        make = shutil.which("make")
        require(make, "GNU make is unavailable")
        command = make_command(make, compiler, stage, objects, target)
        report["processes"]["make"] = process(command, ROOT, logs / "make.log", 2700)
        require(success(report["processes"]["make"]), "unchanged reciprocal Makefile build failed")
        compilation = compiler_commands((logs / "make.log").read_text(), compiler, objects, target,
                                        identity["native_definition_sha256"])
        report["compiler_commands"] = compilation["commands"]
        report["object_files"] = {name: {"sha256": digest(objects / name), "bytes": (objects / name).stat().st_size}
                                  for name in compilation["objects"]}
        for name in expected_files(target):
            built = objects / name
            require(swarm.binary_format(built, target), "built payload has another target format: " + name)
            shutil.copyfile(built, payload / name)
            if target == "linux":
                (payload / name).chmod(0o755)
            report["files"][name] = {"sha256": digest(payload / name), "bytes": (payload / name).stat().st_size}
        report["cli"] = expected_files(target)[0]
        if target == "linux":
            objdump = shutil.which("objdump")
            require(objdump, "original Linux floor requires objdump")
            report["processes"]["linux-floor"] = process([objdump, "-T", payload / report["cli"]], ROOT, logs / "linux-floor.log", 60)
            require(success(report["processes"]["linux-floor"]), "Linux CLI symbol inspection failed")
            report["linux_floor"] = floor.symbol_versions((logs / "linux-floor.log").read_text())
        require(identity == source_identity(source, workflow=build_context["workflow"]) and compiler.read_bytes() and
                sha(compiler.read_bytes()) == toolchain["compiler_binary_sha256"], "source or compiler changed during build")
        report["status"] = "built-not-executed"
    except BaseException as error:
        report.update(status="failed", error=str(error))
        raise
    finally:
        write(output / MANIFEST, report)
    return report


def verify_process(directory, row, timeout):
    require(success(row) and row.get("timeout_seconds") == timeout and type(row.get("process_id")) is int
            and row["process_id"] > 0 and re.fullmatch(r"[A-Za-z0-9_-]+\.log", row.get("log", "")) and
            isinstance(row.get("wall_seconds"), (float, int)) and 0 <= row["wall_seconds"] <= timeout + 60,
            "original process did not complete naturally")
    log = directory / row["log"]
    require(read(log.with_suffix(".receipt.json")) == row and digest(log) == row["log_sha256"],
            "original process receipt or log changed")


def verify_build(bundle, source):
    report = read(bundle / MANIFEST)
    require(report.get("schema") == "cybersand.material-closure-004.reciprocal-build.v1" and
            report.get("status") == "built-not-executed" and report.get("build_commit") == source and
            report.get("qualification_programme") == QUALIFICATION, "CLI build is incomplete or has another scope")
    target = report["platform"]
    require(target in ("linux", "windows"), "CLI build target invalid")
    verify_context(report["build_context"], source, "Linux")
    identity = source_identity(source, workflow=report["build_context"]["workflow"])
    require(all(report.get(key) == value for key, value in identity.items()), "CLI source definition changed")
    for name, expected in identity["source_inputs_sha256"].items() | identity["build_inputs_sha256"].items():
        require(digest(bundle / "sources" / name) == expected, "retained compiled/controller input changed: " + name)
    require(swarm_check.definition_inputs(bundle / "sources") ==
            (identity["native_definition_sha256"], identity["native_definition_inputs_sha256"]), "retained native definition differs")
    require(set(report["files"]) == set(expected_files(target)) and report.get("cli") == expected_files(target)[0],
            "CLI or eight-test binary inventory changed")
    for name, record in report["files"].items():
        path = bundle / "payload" / name
        require(digest(path) == record["sha256"] and path.stat().st_size == record["bytes"] and swarm.binary_format(path, target),
                "source-built binary changed: " + name)
        require(digest(bundle / "objects" / name) == record["sha256"], "packaged executable differs from linker output")
    processes, toolchain = report["processes"], report["toolchain"]
    require(set(processes) == {"compiler-version", "compiler-target", "make", *(["linux-floor"] if target == "linux" else [])},
            "build process inventory changed")
    for name, row in processes.items():
        verify_process(bundle / "logs", row, 2700 if name == "make" else 60)
    command = processes["make"]["command"]
    recorded_stage = PurePosixPath(command[3]).parents[2]
    recorded_objects = PurePosixPath(next(value[6:] for value in command if value.startswith("BUILD=")))
    require(command == make_command(command[0], toolchain["compiler_path"], recorded_stage, recorded_objects, target),
            "actual build changed its original targets, paths or strict flags")
    require(recorded_stage.is_absolute() and recorded_objects == recorded_stage.parent / "objects" and
            recorded_stage.name == "sources", "recorded source/object paths do not belong to one fresh build")
    compilation = compiler_commands((bundle / "logs/make.log").read_text(), toolchain["compiler_path"],
                                    recorded_objects, target, identity["native_definition_sha256"])
    require(report.get("compiler_commands") == compilation["commands"] and
            set(report.get("object_files", {})) == set(compilation["objects"]), "retained actual compiler commands or objects differ")
    for name, record in report["object_files"].items():
        path = bundle / "objects" / name
        require(digest(path) == record["sha256"] and path.stat().st_size == record["bytes"], "actual linked object bytes changed")
    for name, option in (("compiler-version", "--version"), ("compiler-target", "-dumpmachine")):
        require(processes[name]["command"] == [toolchain["compiler_path"], option], "compiler identity invocation changed")
    require(toolchain["version"] == (bundle / "logs/compiler-version.log").read_text().strip() and
            toolchain["target"] == (bundle / "logs/compiler-target.log").read_text().strip(), "compiler identity log differs")
    verify_compiler(toolchain, target)
    if target == "linux":
        require(processes["linux-floor"]["command"][1:] == ["-T", str(recorded_stage.parent / "payload" / report["cli"])],
                "dynamic-symbol floor inspected another executable")
        require(report["linux_floor"] == floor.symbol_versions((bundle / "logs/linux-floor.log").read_text()),
                "retained Linux dynamic-symbol floor differs")
    return report


def single_result(raw, source, definition):
    value = json.loads(raw)
    require(value.get("schema") == 5 and value.get("type") == "reciprocal_assembly" and value.get("source") == source,
            "actual CLI result has another source or protocol version")
    for owner, prefix in (("frame", "frameweaver.frontier-growth-v0."), ("mosaic", "mosaic.prepared-regions-v0.")):
        row = value.get("input", {}).get(owner, {})
        require(row.get("source") == source and row.get("definition") == prefix + definition and row.get("seed") == 605 and
                row.get("fixture") == "island" and row.get("profile", {}).get("name") == "industrial" and
                row.get("width") == 192 and row.get("height") == 112,
                "actual CLI result was not produced by the exact compiled definition")
    require(value["input"]["options"]["rounds"] == 4,
            "bounded deterministic fixture changed")
    cells = value.get("cells")
    require(isinstance(cells, list) and len(cells) == 192 * 112 and
            all(type(cell) is int and 0 <= cell < 198 and cell != 10 for cell in cells), "actual fixture material plane invalid")
    metrics = value.get("metrics", {})
    observed = ("still_required", "total_charged_work", "frame_work", "mosaic_work", "solver_work", "shared_work")
    require(isinstance(metrics, dict) and all(type(metrics.get(key)) is int and metrics[key] >= 0 for key in observed),
            "actual native closure/work observations are incomplete")
    # Composition inserts hard_violations only on failure; protected_violations
    # is normally a nested Result scalar. Absence is not a measured zero.
    flags = {key: metrics.get(key) for key in ("hard_violations", "protected_violations")}
    require(value.get("status") in ("complete", "blocked", "exhausted", "unsat", "oscillation") and
            all(type(metrics[key]) is int and metrics[key] == 0 for key in flags if key in metrics),
            "native fixture was invalid or reported a hard/protected diagnostic")
    require(value.get("can_apply") is (value["status"] == "complete" and metrics.get("still_required") == 0),
            "fixture Apply authority differs from actual closure")
    return {"schema": value["schema"], "status": value["status"], "can_apply": value["can_apply"],
            "cells": len(cells), "material_plane_sha256": sha(b"".join(cell.to_bytes(2, "little") for cell in cells)),
            "raw_sha256": sha(raw), "compiled_definition_verified": True,
            "closure_work_observations": {key: metrics[key] for key in observed},
            "sparse_failure_diagnostic_flags": flags}


def binding(build_report, execution_sha):
    value = swarm.cli_binding(build_report)
    value.update(qualification_programme=QUALIFICATION, qualification_kind="source-coherence-renewal",
                 native_execution_sha256=execution_sha, reciprocal_research_acceptance=False,
                 qualification_scope="Existing CLI and eight native suites on the actual target OS; one bounded deterministic fixture repeated exactly. Separate graphical and research admission unchanged.")
    return value


def execute(source, bundle, output):
    require(not output.exists(), "execution evidence must be fresh")
    consumer = context(source)
    report = verify_build(bundle, source)
    target = "windows" if os.name == "nt" else "linux"
    require(host_platform.machine().lower() in ("x86_64", "amd64") and report["platform"] == target and
            host_platform.system() == {"linux": "Linux", "windows": "Windows"}[target], "actual target-OS execution required")
    require(report["build_context"]["run_id"] == consumer["run_id"] and
            all(report["build_context"][key] == consumer[key] for key in ("branch", "workflow")) and
            0 < report["build_context"]["run_attempt"] <= consumer["run_attempt"], "consumer belongs to another producer run")
    output.mkdir(parents=True)
    result = {"schema": "cybersand.material-closure-004.reciprocal-execution.v1", "status": "running",
        "source_commit": source, "platform": target, "build_manifest_sha256": digest(bundle / MANIFEST),
        "context": consumer, "bundle_directory": str(bundle), "execution_directory": str(output),
        "tests": [], "cli_runs": [], "original_generator_changed": False,
        "reciprocal_research_acceptance": False, "physical_owner_acceptance": False}
    try:
        suffix = ".exe" if target == "windows" else ""
        for name, expression in markers().items():
            binary = bundle / "payload" / (name + suffix)
            if target == "linux": binary.chmod(0o755)
            row = process([binary], output, output / (name + ".log"), 180)
            text = (output / row["log"]).read_text(errors="replace")
            row = {"name": name, "binary_sha256": digest(binary), "process": row}
            result["tests"].append(row)
            require(success(row["process"]) and len(re.findall(expression, text, re.M)) == 1 and
                    not re.search(r"AddressSanitizer:|LeakSanitizer:|UndefinedBehaviorSanitizer:|runtime error:", text),
                    "original native test did not complete: " + name)
        cli = bundle / "payload" / report["cli"]
        if target == "linux": cli.chmod(0o755)
        for index in (0, 1):
            destination = output / f"single-{index}.json"
            row = process([cli, "single", destination, source, *FIXTURE], output, output / f"single-{index}.log", 180)
            result["cli_runs"].append({"process": row, "binary_sha256": digest(cli)})
            require(success(row), "bounded native CLI fixture did not finish naturally")
            result["cli_runs"][-1]["result"] = single_result(destination.read_bytes(), source, report["native_definition_sha256"])
        require((output / "single-0.json").read_bytes() == (output / "single-1.json").read_bytes(),
                "unchanged repeated CLI fixture is nondeterministic")
        require(verify_build(bundle, source) == report, "build payload changed during actual execution")
        result.update(status="passed", repeated_cli_bytes_equal=True, full_original_test_population_complete=True,
                      cli_version_route="No --version command exists; actual schema 5 and compiled definition verified from native output")
    except BaseException as error:
        result.update(status="failed", error=str(error))
        raise
    finally:
        write(output / EXECUTION, result)
    write(output / "binding.json", binding(report, digest(output / EXECUTION)))
    return result


def verify(source, bundle, execution):
    build_report = verify_build(bundle, source)
    result = read(execution / EXECUTION)
    target = build_report["platform"]
    require(result.get("schema") == "cybersand.material-closure-004.reciprocal-execution.v1" and result.get("status") == "passed"
            and result.get("source_commit") == source and result.get("platform") == target
            and result.get("build_manifest_sha256") == digest(bundle / MANIFEST)
            and result.get("full_original_test_population_complete") is True,
            "actual CLI execution is incomplete, stale or not joined to this build")
    consumer = result["context"]
    verify_context(consumer, source, {"linux": "Linux", "windows": "Windows"}[target])
    require(consumer["run_id"] == build_report["build_context"]["run_id"]
            and all(consumer[key] == build_report["build_context"][key] for key in ("branch", "workflow"))
            and 0 < build_report["build_context"]["run_attempt"] <= consumer["run_attempt"], "actual target OS or producer join differs")
    path_type = PureWindowsPath if target == "windows" else PurePosixPath
    actual_bundle, actual_execution = path_type(result["bundle_directory"]), path_type(result["execution_directory"])
    require(actual_bundle.is_absolute() and actual_execution.is_absolute() and actual_bundle != actual_execution,
            "recorded native bundle/execution paths invalid")
    require([row["name"] for row in result["tests"]] == list(TESTS) and len(result["cli_runs"]) == 2, "execution test population changed")
    suffix = ".exe" if target == "windows" else ""
    for row in result["tests"]:
        name, run = row["name"], row["process"]
        verify_process(execution, run, 180)
        text = (execution / run["log"]).read_text(errors="replace")
        require(len(re.findall(markers()[name], text, re.M)) == 1 and row["binary_sha256"] == build_report["files"][name + suffix]["sha256"]
                and not re.search(r"AddressSanitizer:|LeakSanitizer:|UndefinedBehaviorSanitizer:|runtime error:", text)
                and run["command"] == [str(actual_bundle / "payload" / (name + suffix))] and
                run["cwd"] == str(actual_execution),
                "native assertions or actual test binary differ")
    for index, row in enumerate(result["cli_runs"]):
        run = row["process"]
        verify_process(execution, run, 180)
        require(run["command"] == [str(actual_bundle / "payload" / build_report["cli"]), "single",
                                   str(actual_execution / f"single-{index}.json"), source, *FIXTURE] and
                run["cwd"] == str(actual_execution)
                and row["binary_sha256"] == build_report["files"][build_report["cli"]]["sha256"], "actual CLI invocation or binary differs")
        require(row["result"] == single_result((execution / f"single-{index}.json").read_bytes(), source, build_report["native_definition_sha256"]),
                "CLI identity/result differs from its raw native output")
    require((execution / "single-0.json").read_bytes() == (execution / "single-1.json").read_bytes()
            and result.get("repeated_cli_bytes_equal") is True, "repeated native fixture differs")
    expected = binding(build_report, digest(execution / EXECUTION))
    require(read(execution / "binding.json") == expected, "ordinary-checkout binding differs from actual qualified bytes")
    return {"schema": "cybersand.material-closure-004.reciprocal-review.v1", "status": "passed", "source_commit": source,
            "platform": target, "build_manifest_sha256": digest(bundle / MANIFEST), "execution_sha256": digest(execution / EXECUTION),
            "build_context": build_report["build_context"], "execution_context": consumer,
            "binding": expected, "binding_sha256": digest(execution / "binding.json"), "strict_tests": list(TESTS),
            "cli_payload": str((bundle / "payload" / build_report["cli"]).resolve()),
            "cli_payload_relative": "payload/" + build_report["cli"],
            "original_generator_changed": False, "reciprocal_research_acceptance": False, "physical_owner_acceptance": False}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("build", "execute", "verify"))
    parser.add_argument("--source-sha", required=True)
    parser.add_argument("--platform", choices=("linux", "windows"))
    parser.add_argument("--compiler")
    parser.add_argument("--toolchain-archive", type=Path)
    parser.add_argument("--bundle", type=Path)
    parser.add_argument("--execution", type=Path)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    output = args.output.resolve()
    if args.command == "build":
        require(args.platform and args.compiler, "build requires explicit platform and compiler")
        value = build(args.source_sha, args.platform, args.compiler, output,
                      args.toolchain_archive.resolve(strict=True) if args.toolchain_archive else None)
    else:
        require(args.bundle, "actual build bundle required")
        bundle = args.bundle.resolve(strict=True)
        if args.command == "execute":
            value = execute(args.source_sha, bundle, output)
        else:
            require(args.execution and not output.exists(), "independent execution and fresh output required")
            value = verify(args.source_sha, bundle, args.execution.resolve(strict=True))
            write(output, value)
    print(json.dumps({key: value[key] for key in ("schema", "status", "source_commit", "platform")}))


if __name__ == "__main__":
    main()
