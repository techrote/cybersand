"""Experiment-only COFF option registration and original-command verification.

The routine dependency builder is only queried in its explicit dry-run mode.
It still validates the original pins and supplies the exact SCons invocation.
The experimental entry point adds one C++ option; complete command plans and
actual verbose execution must retain every other original argument.
"""
from __future__ import annotations

import argparse
import json
import math
import os
import subprocess
from pathlib import Path
import shlex

import coff_reproducibility_probe as probe
import execution_policy
import godot_cpp_compile_pair as dependency
import native_compile_pair as pair
import performance_history
import run_timed_command

ROOT = Path(__file__).resolve().parents[2]
WRAPPER = ".ci-renaissance-coff-SConstruct.py"
WRAPPER_SOURCE = "tools/ci/godot_cpp_coff_sconstruct.py"
EXPECTED_OBJECTS = 1089
EXPECTED_GENERATED = 2135


def registration(expected: str, output: Path, workspace: Path, archive: Path) -> dict:
    result = probe.configuration(expected, output, archive)
    # Unlike the tiny fixture, the full dependency consumes C/C++ and Windows
    # headers. Bind their unpacked bytes alongside CRT and built-in headers.
    llvm = Path(os.environ["LLVM_MINGW_ROOT"]).resolve(strict=True)
    for relative in ("include", "x86_64-w64-mingw32/include"):
        directory = llvm / relative
        if not directory.is_dir():
            raise ValueError("Pinned full dependency toolchain headers are unavailable")
        result["toolchain_inputs"].update({str(path.relative_to(llvm)): pair.digest(path)
            for path in sorted(directory.rglob("*")) if path.is_file()})
    for name in ("tools/ci/godot_cpp_coff_experiment.py", WRAPPER_SOURCE,
                 "tools/build_pinned_godot_cpp.sh", "tools/requirements-build.txt"):
        result["build_inputs"][name] = pair.digest(ROOT / name)
    result.update(workspace_root=str(workspace), project_root=str(ROOT), wrapper=WRAPPER,
                  expected_objects=EXPECTED_OBJECTS, expected_generated_inputs=EXPECTED_GENERATED,
                  mode="prospective-original-compilation", postprocessing="none",
                  logging_override="verbose=yes", scons_version="4.10.1")
    if pair.query(os.environ["SCONS_PYTHON"], "-c", "import SCons; print(SCons.__version__)") != "4.10.1":
        raise ValueError("COFF experiment requires the unchanged pinned SCons version")
    return result


def routine_command(source: Path, jobs: int, baseline: dict) -> list[str]:
    if type(jobs) is not int or jobs not in (2, 4):
        raise ValueError("Only the registered two/four-job settings are applicable")
    environment = baseline["environment"]
    return [environment["SCONS_PYTHON"], "-m", "SCons", "-C", str(source),
            "platform=windows", "arch=x86_64", "target=template_debug", "api_version=4.7",
            "debug_symbols=no", f"-j{jobs}", "use_mingw=yes", "use_llvm=no",
            "mingw_prefix=" + environment["LLVM_MINGW_ROOT"]]


def commands(source: Path, jobs: int, baseline: dict) -> dict[str, list[str]]:
    original = routine_command(source, jobs, baseline)
    candidate = [*original, "-f", WRAPPER, "verbose=yes"]
    project = Path(baseline["coff_reproducible"]["project_root"])
    return {"registered": ["bash", str(project / "tools/build_pinned_godot_cpp.sh"), "windows"],
            "control": [*original, "--dry-run", "verbose=yes"],
            "option": [*candidate, "--dry-run"], "execution": candidate}


def parse_commands(log: bytes, baseline: dict) -> dict:
    """Keep argument ordering and duplicate-output sensitivity in all commands."""
    driver = baseline["compiler"]["components"]["driver"]["path"]
    prefix = Path(baseline["environment"]["LLVM_MINGW_ROOT"]) / "bin"
    ar = str(prefix / "x86_64-w64-mingw32-gcc-ar")
    ranlib = str(prefix / "x86_64-w64-mingw32-ranlib")
    compiles, other, noncommands = {}, [], []
    for line in log.decode("utf-8").splitlines():
        # SCons prints the full actual argv in verbose mode. No shell wrapper
        # or alternate executable is admitted as a compiler command.
        if line.startswith((driver + " ", ar + " ", ranlib + " ")):
            arguments = shlex.split(line)
            if arguments[0] == driver:
                if arguments.count("-o") != 1 or arguments.count("-c") != 1:
                    raise ValueError("Expected exactly one output and compile action")
                output = arguments[arguments.index("-o") + 1]
                path = Path(output)
                if path.is_absolute() or ".." in path.parts or path.suffix != ".o" or output in compiles:
                    raise ValueError("Unexpected, redirected or duplicate object output")
                compiles[output] = arguments
            else:
                other.append(arguments)
        else:
            if line.startswith(str(prefix) + "/"):
                raise ValueError("Unexpected toolchain action in the registered command plan")
            noncommands.append(line)
    if (len(compiles) != EXPECTED_OBJECTS or len(other) != 2
            or [command[0] for command in other] != [ar, ranlib]):
        raise ValueError("Incomplete original compile/archive command population")
    return {"compiles": compiles, "archive_commands": other, "other_lines": noncommands}


def compare_plans(control: bytes, option: bytes, baseline: dict) -> dict:
    original, candidate = parse_commands(control, baseline), parse_commands(option, baseline)
    if (set(original["compiles"]) != set(candidate["compiles"])
            or original["archive_commands"] != candidate["archive_commands"]
            or original["other_lines"] != candidate["other_lines"]):
        raise ValueError("The option changed original graph, archive ordering or noncompiler actions")
    for name, arguments in original["compiles"].items():
        changed = candidate["compiles"][name]
        if (probe.OPTION in arguments or changed.count(probe.OPTION) != 1
                or [item for item in changed if item != probe.OPTION] != arguments):
            raise ValueError("The option changed another original compiler argument")
    return {"status": "passed", "complete": True, "objects": len(original["compiles"]),
            "archive_commands": len(original["archive_commands"]), "added_option": probe.OPTION,
            "all_other_arguments_preserved": True,
            "control_log_sha256": probe.sha(control), "option_log_sha256": probe.sha(option)}


def expected_source(index: int, jobs: int, baseline: dict) -> Path:
    return Path(baseline["coff_reproducible"]["workspace_root"]) / f"{index}-jobs{jobs}"


def prepare(source: Path, arm: Path, index: int, jobs: int, baseline: dict) -> tuple[list[str], dict]:
    if source != expected_source(index, jobs, baseline):
        raise ValueError("Experimental source root differs from the registered fresh arm")
    wrapper = (ROOT / WRAPPER_SOURCE).read_bytes()
    if probe.sha(wrapper) != baseline["coff_reproducible"]["build_inputs"][WRAPPER_SOURCE]:
        raise ValueError("Experimental entry point changed after registration")
    with (source / WRAPPER).open("xb") as output:
        output.write(wrapper)
    directory = arm / "command-plans"
    directory.mkdir()
    (directory / WRAPPER).write_bytes(wrapper)
    plan = {"schema": "ci-renaissance-coff-command-plans-v1", "status": "incomplete", "complete": False,
            "source_root": str(source), "wrapper_sha256": probe.sha(wrapper), "commands": {}}
    pair.write(directory / "plans.json", plan)
    planned = commands(source, jobs, baseline)
    for mode in ("registered", "control", "option"):
        environment = {"GODOT_CPP_ROOT": str(source), "SCONS_JOBS": str(jobs),
                       **probe.EFFECTIVE_ENVIRONMENT}
        if mode == "registered":
            environment["CYBERSAND_DRY_RUN"] = "1"
        with pair.environment(environment):
            receipt = run_timed_command.run(planned[mode], label=f"coff-plan-{index}-{mode}",
                output_dir=directory / mode, root=ROOT,
                timeout_seconds=execution_policy.watchdog_seconds("operation_seconds"))
        plan["commands"][mode] = receipt
        pair.write(directory / "plans.json", plan)
        if not pair.natural_success(receipt):
            raise ValueError("Original registered command-plan validation did not complete naturally")
    registered = (directory / "registered/command.log").read_bytes()
    validate_routine_query(registered, source, jobs, baseline)
    plan.update(compare_plans((directory / "control/command.log").read_bytes(),
                              (directory / "option/command.log").read_bytes(), baseline))
    pair.write(directory / "plans.json", plan)
    # Dry-run planning cannot populate the build that will be measured.
    if list(source.rglob("*.o")) or (source / "bin").exists() or (source / "gen").exists():
        raise ValueError("A command plan unexpectedly produced generated or compiled build inputs")
    return planned["execution"], plan


def validate_routine_query(log: bytes, source: Path, jobs: int, baseline: dict) -> None:
    marker = "Pinned godot-cpp windows build command:"
    rows = [line[len(marker):].strip() for line in log.decode("utf-8").splitlines() if line.startswith(marker)]
    if len(rows) != 1 or shlex.split(rows[0]) != routine_command(source, jobs, baseline):
        raise ValueError("The validated routine dependency invocation differs from registration")


def receipt_from_original(root: Path, relative: str, registered: dict, command: list[str],
                          label: str, baseline: dict, timeout_key: str) -> bytes:
    receipt = performance_history.strict_json(probe.original_bytes(root, relative + "/receipt.json"))
    log = probe.original_bytes(root, relative + "/command.log")
    if (not isinstance(receipt, dict) or receipt != registered or not pair.natural_success(receipt)
            or receipt.get("schema") != "execution-command-v1" or receipt.get("command") != command
            or receipt.get("label") != label or receipt.get("source") != baseline["execution_source"]
            or receipt.get("log_sha256") != probe.sha(log)
            or receipt.get("execution_policy") != baseline["coff_reproducible"]["execution_policy"]
            or type(receipt.get("timeout_seconds")) not in (int, float)
            or receipt["timeout_seconds"] != baseline["coff_reproducible"]["execution_policy"]["watchdogs"][timeout_key]):
        raise ValueError("Original command receipt, outcome, source, watchdog or log contradicts registration")
    return log


def verify_archive_preflight(record: dict, output: Path, baseline: dict) -> None:
    """Authenticate the original tiny producer/negative control, not its summary."""
    original = performance_history.strict_json(probe.original_bytes(output, "archive-format-preflight/preflight.json"))
    if (original != record.get("archive_format_preflight") or not isinstance(original, dict)
            or original.get("schema") != "ci-renaissance-actual-archive-format-preflight-v1"
            or original.get("status") != "passed" or original.get("complete") is not True
            or original.get("duplicate_content_rejected") is not True
            or original.get("source") != baseline["execution_source"]):
        raise ValueError("Missing, failed or contradictory original archive-format preflight")
    registered = Path(baseline["coff_reproducible"]["output_root"]) / "archive-format-preflight"
    directory = output / "archive-format-preflight"
    components = baseline["compiler"]["components"]
    compiler = components["driver"]["path"]
    archiver = str(Path(baseline["environment"]["LLVM_MINGW_ROOT"]) / "bin/x86_64-w64-mingw32-gcc-ar")
    actual_ar = original.get("archiver", {})
    if (original.get("compiler") != components["driver"] or not probe.valid_tool_identity(actual_ar)
            or actual_ar.get("path") != archiver
            or any(actual_ar.get(key) != components["llvm-ar"].get(key) for key in ("sha256", "size"))):
        raise ValueError("Original archive-format tools contradict the pinned configuration")
    sources, objects, paths, planned = {}, {}, [], []
    for index in range(3):
        source_name = f"{index}/archive_format_fixture.cpp"
        object_name = f"{index}/" + probe.OBJECT_NAMES[index]
        source = probe.original_bytes(directory, source_name)
        if source != f'extern "C" int archive_fixture_{index}() {{ return {index + 1}; }}\n'.encode():
            raise ValueError("Original archive-format fixture source changed")
        sources[source_name] = probe.sha(source)
        objects[object_name] = probe.sha(probe.original_bytes(directory, object_name))
        paths.append(str(registered / object_name))
        planned.append((f"compile-{index}", [compiler, "-c", "-O0", str(registered / source_name), "-o", paths[-1]]))
    planned.extend((("archive-positive", [archiver, "rcs", str(registered / "actual-compiler-archive.a"), *paths]),
                    ("archive-negative", [archiver, "qc", str(registered / "duplicate-first-object.a"), paths[0], paths[0], paths[2]])))
    if (sources != original.get("source_files") or objects != original.get("objects")
            or not isinstance(original.get("commands"), list) or len(original["commands"]) != len(planned)):
        raise ValueError("Original archive-format input/command inventory is incomplete")
    for receipt, (label, command) in zip(original["commands"], planned):
        receipt_from_original(directory, label, receipt, command, label, baseline, "operation_seconds")
    positive = probe.original_bytes(directory, "actual-compiler-archive.a")
    negative = probe.original_bytes(directory, "duplicate-first-object.a")
    members = dependency.archive_member_contents(probe.ArchiveBuffer(positive))
    negative_members = dependency.archive_member_contents(probe.ArchiveBuffer(negative))
    intended_negative = [(probe.OBJECT_NAMES[index], objects[f"{index}/" + probe.OBJECT_NAMES[index]])
                         for index in (0, 0, 2)]
    if (original.get("archive_sha256") != probe.sha(positive) or original.get("archive_bytes") != len(positive)
            or original.get("negative_archive_sha256") != probe.sha(negative)
            or original.get("negative_archive_bytes") != len(negative)
            or original.get("archive_member_contents") != members
            or [row["name"] for row in members] != list(probe.OBJECT_NAMES)
            or not dependency.member_content_matches(objects, members)
            or [(row["name"], row["sha256"]) for row in negative_members] != intended_negative
            or dependency.member_content_matches(objects, negative_members)):
        raise ValueError("Original archive-format payload or substitution sensitivity is invalid")


def adjudicate(record: dict, output: Path) -> dict:
    """Authenticate original commands and byte inventory before performance."""
    failures = []
    try:
        baseline = record["configuration"]
        registration = baseline["coff_reproducible"]
        source = baseline["execution_source"]
        if (record.get("target") != "windows" or not pair.valid_execution_identity(baseline)
                or not pair.valid_execution_identity(registration) or registration["execution_source"] != source
                or registration["source"] != baseline["source"] or registration.get("option") != probe.OPTION
                or record.get("source") != source["commit"] or record.get("run_id") != source["run_id"]
                or record.get("run_attempt") != source["run_attempt"] or record.get("job") != source.get("job")
                or registration.get("target") != probe.TARGET or registration.get("wrapper") != WRAPPER
                or registration.get("expected_objects") != EXPECTED_OBJECTS
                or registration.get("expected_generated_inputs") != EXPECTED_GENERATED
                or registration.get("postprocessing") != "none" or registration.get("scons_version") != "4.10.1"
                or registration.get("mode") != "prospective-original-compilation" or baseline.get("scons") != "4.10.1"
                or baseline.get("godot_cpp_commit") != pair.PIN
                or registration.get("toolchain_archive", {}).get("sha256") != probe.PIN_SHA256
                or not probe.valid_tool_identity(registration.get("toolchain_archive"))
                or not probe.valid_hash_inventory(registration.get("build_inputs"))
                or not probe.valid_hash_inventory(registration.get("toolchain_inputs"))
                or not isinstance(registration.get("project_root"), str)
                or not Path(registration["project_root"]).is_absolute()
                or not isinstance(registration.get("workspace_root"), str)
                or not Path(registration["workspace_root"]).is_absolute()
                or not isinstance(source.get("job"), str) or not source["job"]
                or registration.get("effective_environment") != probe.EFFECTIVE_ENVIRONMENT
                or registration.get("version") != baseline["compiler"]["version"]
                or registration.get("target") != baseline["compiler"]["target"]
                or "clang version 23.1.0 " not in registration.get("version", "")
                or any(value != baseline["build_inputs"].get(name)
                       for name, value in registration["build_inputs"].items())
                or any(registration["components"].get(left) != baseline["compiler"]["components"].get(right)
                       for left, right in (("driver", "driver"), ("clang", "clang"),
                                           ("linker", "ld.lld"), ("archiver", "llvm-ar")))
                or set(registration.get("components", {})) != {"driver", "clang", "linker", "archiver", "inspector"}
                or not all(probe.valid_tool_identity(value) for value in registration["components"].values())
                or registration.get("logging_override") != "verbose=yes"):
            raise ValueError("Invalid source-bound prospective COFF configuration")
        policy = registration["execution_policy"]
        if (policy.get("scale") != 1 or policy.get("path") != "godot/tests/support/ci_execution_policy.json"
                or policy.get("sha256") != registration["build_inputs"].get(policy.get("path"))
                or any(type(policy.get("watchdogs", {}).get(key)) not in (int, float)
                       or not math.isfinite(policy["watchdogs"][key]) or policy["watchdogs"][key] <= 0
                       for key in ("operation_seconds", "native_compile_seconds"))):
            raise ValueError("Invalid registered finite watchdog policy")
        verify_archive_preflight(record, output, baseline)
        common = dependency.adjudicate(record["arms"], baseline)
        if not common["complete"]:
            raise ValueError("; ".join(common["failures"]))
        for arm in record["arms"]:
            index, jobs = arm["index"], arm["jobs"]
            directory = output / f"{index}-jobs{jobs}"
            plans = performance_history.strict_json(probe.original_bytes(directory, "command-plans/plans.json"))
            source_root = expected_source(index, jobs, baseline)
            planned = commands(source_root, jobs, baseline)
            wrapper = probe.original_bytes(directory, "command-plans/" + WRAPPER)
            if (plans != arm.get("coff_plan") or plans.get("source_root") != str(source_root)
                    or probe.sha(wrapper) != registration["build_inputs"][WRAPPER_SOURCE]
                    or plans.get("wrapper_sha256") != probe.sha(wrapper)
                    or arm["preparation"]["commands"][1] != ["git", "-C", str(source_root), "checkout", "--detach", pair.PIN]):
                raise ValueError("Original plan, fresh source or wrapper identity differs")
            logs = {mode: receipt_from_original(directory, "command-plans/" + mode, plans["commands"][mode],
                    planned[mode], f"coff-plan-{index}-{mode}", baseline, "operation_seconds")
                    for mode in ("registered", "control", "option")}
            validate_routine_query(logs["registered"], source_root, jobs, baseline)
            comparison = compare_plans(logs["control"], logs["option"], baseline)
            if any(plans.get(key) != value for key, value in comparison.items()):
                raise ValueError("Original command-plan conclusion differs from independent reduction")
            actual = receipt_from_original(directory, "execution", arm["receipt"], planned["execution"],
                f"godot-cpp-windows-{index}-jobs{jobs}", baseline, "native_compile_seconds")
            executed, intended = parse_commands(actual, baseline), parse_commands(logs["option"], baseline)
            if (executed["compiles"] != intended["compiles"]
                    or executed["archive_commands"] != intended["archive_commands"]):
                raise ValueError("Actual compile/archive commands differ from the complete registered plan")
            inventory = arm["inventory"]
            if (set(executed["compiles"]) != set(inventory["objects"])
                    or len(inventory["generated_inputs"]) != EXPECTED_GENERATED):
                raise ValueError("Actual object/generated-input inventory differs from the complete pinned graph")
            archive = probe.original_bytes(output, arm["retained_archive"])
            members = dependency.archive_member_contents(probe.ArchiveBuffer(archive))
            if (probe.sha(archive) != inventory["archive_sha256"] or len(archive) != inventory["archive_size"]
                    or members != inventory["archive_member_contents"]
                    or not dependency.member_content_matches(inventory["objects"], members)):
                raise ValueError("Original retained archive/member bytes contradict their inventory")
    except (KeyError, OSError, ValueError, TypeError, AttributeError, IndexError) as error:
        failures.append(f"{type(error).__name__}: {error}")
    return {"status": "passed" if not failures else "failed", "complete": not failures, "failures": failures}


def preflight_main(argv: list[str] | None = None) -> int:
    """Only source, actual tiny archive format and complete SCons command plans."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--seed-source", type=Path, required=True)
    parser.add_argument("--workspace-root", type=Path, required=True)
    parser.add_argument("--output-dir", type=Path, required=True)
    parser.add_argument("--toolchain-archive", type=Path, required=True)
    args = parser.parse_args(argv)
    output, workspace = args.output_dir.resolve(), args.workspace_root.resolve()
    output.mkdir(parents=True, exist_ok=False)
    record = {"schema": "ci-renaissance-godot-cpp-coff-preflight-v1", "status": "incomplete", "complete": False,
              "source": args.expected_source, "run_id": os.environ.get("GITHUB_RUN_ID"),
              "run_attempt": os.environ.get("GITHUB_RUN_ATTEMPT"), "job": os.environ.get("GITHUB_JOB"),
              "scope": "Source admission, three tiny format objects and 1089-action command-plan validation only",
              "full_dependency_compilation": "not-run", "behavioural_qualification": "not-run",
              "performance_estimate": None}
    pair.write(output / "comparison.json", record)
    try:
        record["preflight"] = dependency.preflight()
        baseline = dependency.configuration("windows", args.expected_source)
        baseline["coff_reproducible"] = registration(args.expected_source, output, workspace, args.toolchain_archive)
        record["configuration"] = baseline
        seed = pair.tracked_source(args.seed_source)
        if seed != {"commit": pair.PIN, "tree": dependency.PIN_TREE, "tracked_status": ""}:
            raise ValueError("Command-plan preflight requires the exact clean pinned dependency")
        record["seed_source"] = seed
        pair.write(output / "registration.json", record)
        record["archive_format_preflight"] = dependency.archive_format_preflight("windows", output, baseline)
        verify_archive_preflight(record, output, baseline)
        workspace.mkdir(parents=True, exist_ok=False)
        source = expected_source(1, 2, baseline)
        arm = output / "1-jobs2"
        arm.mkdir()
        record["preparation"] = dependency.prepare_source(args.seed_source, source, arm / "source-preparation.log")
        _, plans = prepare(source, arm, 1, 2, baseline)
        record["coff_plan"] = plans
        after = dependency.configuration("windows", args.expected_source)
        after["coff_reproducible"] = registration(args.expected_source, output, workspace, args.toolchain_archive)
        record["configuration_after"] = after
        record["dependency_source_after"] = pair.tracked_source(source)
        if after != baseline or record["dependency_source_after"] != seed:
            raise ValueError("Pinned compiler/source configuration changed during preflight")
        record.update(status="passed", complete=True)
    except (KeyError, OSError, ValueError, RuntimeError, subprocess.SubprocessError) as error:
        record.update(status="invalid_apparatus", complete=False, error=f"{type(error).__name__}: {error}")
    finally:
        pair.write(output / "comparison.json", record)
    print(json.dumps({key: record[key] for key in ("schema", "status", "complete", "full_dependency_compilation")}))
    return int(not record["complete"])


if __name__ == "__main__":
    raise SystemExit(preflight_main())
