#!/usr/bin/env python3
"""Replay only original final-build timing packets; never compile or execute tests."""
from __future__ import annotations
import argparse
from copy import deepcopy
import hashlib
import json
import math
from pathlib import Path
import re
import shlex
import subprocess
import sys
import tempfile

SOURCE = "ef21476c230d19fe900cec103e13ecbc981e5f1a"
TREE = "872a12562e6bbe7749a3e180b9ad407815046397"
RUN = "47014910818"
PROJECT = "/home/runner/work/cybersand/cybersand"
TEMP = "/home/runner/work/_temp"
DEPENDENCY = TEMP + "/godot-cpp"
PACKETS = {"linux": 15677720063, "windows": 15676745540}
MAX_BYTES = 8 * 1024 * 1024

def require(condition, code):
    if not condition:
        raise ValueError(code)

def sha(data):
    return hashlib.sha256(data).hexdigest()

def original(root, name):
    relative = Path(name)
    require(not relative.is_absolute() and ".." not in relative.parts, "unsafe_original_path")
    path = root / relative
    require(not any(item.is_symlink() for item in [path, *path.parents]
                    if item == root or root in item.parents), "linked_original")
    require(path.is_file() and path.resolve().is_relative_to(root.resolve()), "missing_original")
    require(path.stat().st_size <= MAX_BYTES, "original_size_bound")
    data = path.read_bytes()
    require(len(data) <= MAX_BYTES, "original_size_bound")
    return data

def finite_positive(value):
    return type(value) in (int, float) and math.isfinite(value) and value > 0

def source_identity(value, target):
    require(isinstance(value, dict) and value.get("commit") == SOURCE and value.get("tree") == TREE
            and value.get("run_id") == RUN and value.get("run_attempt") == "1"
            and value.get("job") == target + "-build"
            and "tracked_delta_sha256" in value and value["tracked_delta_sha256"] is None,
            "original_source_identity")

def natural(receipt):
    require(isinstance(receipt, dict) and receipt.get("status") == "passed"
            and type(receipt.get("returncode")) is int and receipt["returncode"] == 0
            and receipt.get("complete") is True and receipt.get("natural_completion") is True
            and receipt.get("timed_out") is False and finite_positive(receipt.get("elapsed_seconds"))
            and not any(receipt.get(key) for key in
                ("error", "cleanup_error", "surviving_descendants", "terminated_descendants")),
            "original_process_outcome")

def capacity(record, target, selector):
    source_identity(record.get("source"), target)
    maximum = 4 if target == "linux" else 2
    require(record.get("schema") == "cybersand-native-build-capacity-v1" and record.get("target") == target
            and type(record.get("maximum_admitted_jobs")) is int and record["maximum_admitted_jobs"] == maximum
            and type(record.get("selected_scons_jobs")) is int, "capacity_registration")
    jobs, reason = selector(record["host"], maximum)
    require((jobs, reason) == (record["selected_scons_jobs"], record.get("reason")), "capacity_reduction")
    return jobs

def command_inputs(source, target):
    builder = "tools/build_native_extension" + ("_windows" if target == "windows" else "") + ".sh"
    text = original(source, builder).decode("utf-8")
    names = re.findall(r'"\$project_root/([^"]+\.cpp)"', text)
    require(len(names) == len(set(names)) == 16, "source_translation_unit_inventory")
    compiler = "/usr/bin/g++-13" if target == "linux" else TEMP + "/llvm-mingw/bin/x86_64-w64-mingw32-g++"
    flags = (["-std=c++20", "-O3", "-DNDEBUG", "-fPIC", "-shared", "-pthread", "-fno-math-errno"]
             if target == "linux" else
             ["-std=c++20", "-O3", "-DNDEBUG", "-DWINDOWS_ENABLED", "-shared", "-pthread", "-Wno-c++11-narrowing"])
    prefix = [compiler, *flags, "-ffile-prefix-map=" + PROJECT + "=.",
              "-ffile-prefix-map=" + DEPENDENCY + "=godot-cpp",
              "-I" + PROJECT + "/native/include", "-I" + DEPENDENCY + "/include",
              "-I" + DEPENDENCY + "/gen/include", "-I" + DEPENDENCY + "/gdextension"]
    inputs = [PROJECT + "/" + name for name in names]
    hashes = {path: sha(original(source, name)) for path, name in zip(inputs, names)}
    library = DEPENDENCY + "/bin/libgodot-cpp." + target + ".template_debug.x86_64.a"
    tail = [library, *(["-Wl,--build-id=sha1"] if target == "linux" else ["-Wl,--no-undefined", "-static"]), "-o"]
    return prefix, inputs, hashes, library, tail

def helper(record, root, target, prefix, inputs, hashes, library, tail, outer_log):
    require(record.get("schema") == "cybersand-native-compile-v1" and record.get("status") == "passed"
            and type(record.get("returncode")) is int and record["returncode"] == 0
            and record.get("complete") is True and record.get("signal") is None
            and type(record.get("jobs")) is int and record["jobs"] == 2
            and type(record.get("peak_compiler_processes")) is int and 1 <= record["peak_compiler_processes"] <= 2
            and finite_positive(record.get("elapsed_seconds"))
            and not any(record.get(key) for key in ("cleanup_error", "surviving_descendants", "terminated_descendants"))
            and record.get("source_commit") == SOURCE and record.get("run_id") == RUN
            and record.get("run_attempt") == "1", "helper_outcome_or_identity")
    command = record.get("original_command")
    require(isinstance(command, list) and all(isinstance(value, str) for value in command)
            and command[:-1] == [*prefix, *inputs, *tail], "original_compiler_arguments")
    output = command[-1]
    pattern = (re.escape(TEMP) + r"/\.libcybersand_native\.linux\.x86_64\.so\.partial\.[A-Za-z0-9]{6}"
               if target == "linux" else re.escape(TEMP) +
               r"/\.cybersand_native\.windows\.x86_64\.dll\.partial\.[A-Za-z0-9]{6}/cybersand_native\.windows\.x86_64\.dll")
    require(re.fullmatch(pattern, output) is not None, "atomic_output_identity")
    label = ("Linux" if target == "linux" else "Windows") + " GDExtension build command:"
    announced = [shlex.split(line[len(label):]) for line in outer_log.decode("utf-8").splitlines()
                 if line.startswith(label)]
    require(announced == [command], "outer_helper_command_binding")
    require(record.get("source_sha256") == hashes, "original_translation_unit_hashes")
    archives = record.get("archives_sha256")
    require(isinstance(archives, dict) and set(archives) == {library}
            and re.fullmatch(r"[a-f0-9]{64}", str(archives[library])), "recorded_dependency_archive_identity")
    records = record.get("records")
    require(isinstance(records, list) and len(records) == 17, "helper_command_inventory")
    require([(row.get("phase"), row.get("index")) for row in records] ==
            [("compile", index) for index in range(16)] + [("link", -1)], "helper_command_order")
    objects = []
    for index, row in enumerate(records):
        require(type(row.get("index")) is int and type(row.get("returncode")) is int and row["returncode"] == 0
                and row.get("cancelled") is False and finite_positive(row.get("elapsed_seconds")), "helper_child_outcome")
        actual = row.get("command")
        require(isinstance(actual, list) and all(isinstance(value, str) for value in actual), "helper_child_arguments")
        if index < 16:
            require(len(actual) == len(prefix) + 4 and actual[:-1] == [*prefix, "-c", inputs[index], "-o"],
                    "helper_compile_arguments")
            object_path = Path(actual[-1])
            require(object_path.is_absolute() and object_path.name == f"{index:03d}-{Path(inputs[index]).stem}.o",
                    "helper_object_identity")
            objects.append(actual[-1])
        else:
            require(len(objects) == len(set(objects)) == 16 and actual == [*prefix, *objects, *tail, output],
                    "helper_link_order")
        name = f"compile-{index:03d}.log" if index < 16 else "link.log"
        require(row.get("log") == name and row.get("log_sha256") == sha(original(root, name)), "helper_original_log")
    require(re.fullmatch(r"[a-f0-9]{64}", str(record.get("output_sha256"))) is not None, "recorded_runtime_hash")
    return {"jobs": record["jobs"], "peak_compiler_processes": record["peak_compiler_processes"],
            "elapsed_seconds": record["elapsed_seconds"], "compile_commands": 16, "link_commands": 1,
            "original_command": command, "source_sha256": hashes, "archives_sha256_recorded": archives,
            "runtime_sha256_recorded": record["output_sha256"],
            "runtime_and_archive_binary_readback": "not-in-these-timing-packets"}

def telemetry(data, receipt, target, strict_json):
    lines = data.splitlines()
    require(len(lines) == 1, "timing_telemetry_population")
    row = strict_json(lines[0])
    source_identity(row.get("source"), target)
    require(row.get("schema") == "execution-performance-v1" and row.get("phase") == "native-command"
            and row.get("fixture") == receipt["label"] and row.get("result") == "passed"
            and row.get("natural_completion") is True and row.get("watchdog_reached") is False
            and finite_positive(row.get("wall_seconds")) and row["wall_seconds"] == receipt["elapsed_seconds"]
            and row.get("watchdog_seconds") == receipt["timeout_seconds"]
            and row.get("raw_log") == "command.log" and row.get("execution_policy") == receipt["execution_policy"]
            and row.get("resources") == receipt["resources"] and isinstance(row.get("host"), dict),
            "timing_telemetry_contradiction")
    return {"sha256": sha(data), "host": row["host"], "resources": row["resources"],
            "resource_scope": "Original telemetry scope; never a compiler-tree peak inference"}

def replay(source, work, strict_json, selector, policy):
    result = {"schema": "ci-renaissance-original-build-timing-replay-v1", "status": "passed",
              "source": SOURCE, "tree": TREE, "run_id": RUN, "run_attempt": "1",
              "fresh_compilation_or_behavioural_execution": False, "platforms": {}}
    for target, artifact in PACKETS.items():
        root = work / str(artifact)
        receipt_bytes = original(root, "capacity-" + target + ".json")
        cap = strict_json(receipt_bytes)
        jobs = capacity(cap, target, selector)
        phases = {}
        for phase in ("godot-cpp", "extension"):
            name = phase + "-" + target
            directory = root / name
            data = original(directory, "receipt.json")
            receipt = strict_json(data)
            natural(receipt)
            source_identity(receipt.get("source"), target)
            expected = (["tools/build_pinned_godot_cpp.sh", target] if phase == "godot-cpp" else
                        ["tools/build_native_extension" + ("_windows" if target == "windows" else "") + ".sh"])
            require(receipt.get("schema") == "execution-command-v1" and receipt.get("label") == name
                    and receipt.get("command") == expected and receipt.get("log") == "command.log"
                    and receipt.get("execution_policy") == policy
                    and receipt.get("timeout_seconds") == policy["watchdogs"]["native_compile_seconds"],
                    "outer_command_policy")
            log = original(directory, "command.log")
            require(receipt.get("log_sha256") == sha(log), "outer_original_log")
            phases[phase] = {"receipt_sha256": sha(data), "receipt": receipt}
            phases[phase]["telemetry"] = telemetry(original(directory, "performance.jsonl"), receipt, target, strict_json)
            if phase == "godot-cpp":
                announced = [shlex.split(line.split(":", 1)[1]) for line in log.decode("utf-8").splitlines()
                             if line.startswith("Pinned godot-cpp " + target + " build command:")]
                expected_command = [TEMP + "/scons/bin/python", "-m", "SCons", "-C", DEPENDENCY,
                    "platform=" + target, "arch=x86_64", "target=template_debug", "api_version=4.7",
                    "debug_symbols=no", "-j" + str(jobs)]
                if target == "windows":
                    expected_command += ["use_mingw=yes", "use_llvm=no", "mingw_prefix=" + TEMP + "/llvm-mingw"]
                require(announced == [expected_command], "selected_actual_scons_command")
            else:
                prefix, inputs, hashes, library, tail = command_inputs(source, target)
                original_helper = original(directory / "compilation", "compilation.json")
                parsed_helper = strict_json(original_helper)
                phases[phase]["helper"] = helper(parsed_helper, directory / "compilation", target,
                                                prefix, inputs, hashes, library, tail, log)
                require(parsed_helper["elapsed_seconds"] <= receipt["elapsed_seconds"], "nested_command_timing")
                phases[phase]["helper_receipt_sha256"] = sha(original_helper)
        result["platforms"][target] = {"artifact_id": artifact, "capacity_sha256": sha(receipt_bytes),
                                       "capacity": cap, "phases": phases}
    return result

def self_test(source_dir, strict_json, selector):
    """Adverse controls for untrusted original receipt decisions; no process execution."""
    passed = 0
    def refuses(call):
        nonlocal passed
        try:
            call()
        except (ValueError, TypeError, KeyError):
            passed += 1
        else:
            raise AssertionError("adverse_control_was_accepted")
    good = {"status": "passed", "returncode": 0, "complete": True, "natural_completion": True,
            "timed_out": False, "elapsed_seconds": 1.0}
    natural(good)
    for key, value in (("returncode", True), ("returncode", 19), ("timed_out", True),
                       ("natural_completion", False), ("complete", False), ("elapsed_seconds", float("nan")),
                       ("elapsed_seconds", 0), ("cleanup_error", "failure"), ("surviving_descendants", [{"pid": 1}])):
        bad = {**good, key: value}
        refuses(lambda bad=bad: natural(bad))
    refuses(lambda: strict_json(b'{"returncode":19,"returncode":0}'))
    source = {"commit": SOURCE, "tree": TREE, "run_id": RUN, "run_attempt": "1",
              "job": "linux-build", "tracked_delta_sha256": None}
    source_identity(source, "linux")
    for key, value in (("commit", "0" * 40), ("tree", "0" * 40), ("run_attempt", "2"),
                       ("run_id", 1), ("job", "windows-build"), ("tracked_delta_sha256", "1" * 64)):
        refuses(lambda key=key, value=value: source_identity({**source, key: value}, "linux"))
    sample_receipt = {**good, "label": "extension-linux", "timeout_seconds": 300,
                      "execution_policy": {"synthetic-control": True},
                      "resources": {"scope": "direct_process_only", "available": False}}
    observation = {"schema": "execution-performance-v1", "phase": "native-command", "source": source,
                   "fixture": sample_receipt["label"], "result": "passed", "natural_completion": True,
                   "watchdog_reached": False, "wall_seconds": 1.0, "watchdog_seconds": 300,
                   "raw_log": "command.log", "execution_policy": sample_receipt["execution_policy"],
                   "resources": sample_receipt["resources"], "host": {"synthetic-control": True}}
    encoded = (json.dumps(observation) + "\n").encode()
    telemetry(encoded, sample_receipt, "linux", strict_json)
    refuses(lambda: telemetry(encoded + encoded, sample_receipt, "linux", strict_json))
    for key, value in (("wall_seconds", True), ("natural_completion", False)):
        changed = (json.dumps({**observation, key: value}) + "\n").encode()
        refuses(lambda changed=changed: telemetry(changed, sample_receipt, "linux", strict_json))
    host = {"platform": "linux", "runner_environment": "github-hosted", "github_actions": True,
            "logical_cpus": 4, "affinity_cpus": 4, "available_memory_bytes": 8 * 1024 ** 3,
            "cgroup": {"complete": True, "observed_hierarchy_nodes": 1,
                       "cpu_quota_capacity": None, "memory_headroom_bytes": None}}
    cap = {"schema": "cybersand-native-build-capacity-v1", "source": source, "target": "linux",
           "maximum_admitted_jobs": 4, "selected_scons_jobs": 4, "host": host,
           "reason": "reviewed-four-worker-resource-floor-observed"}
    require(capacity(cap, "linux", selector) == 4, "positive_capacity_control")
    refuses(lambda: capacity({**cap, "selected_scons_jobs": 2}, "linux", selector))
    low = deepcopy(cap); low["host"]["cgroup"]["cpu_quota_capacity"] = 2
    refuses(lambda: capacity(low, "linux", selector))
    prefix, inputs, hashes, library, tail = command_inputs(source_dir, "linux")
    output = TEMP + "/.libcybersand_native.linux.x86_64.so.partial.Abc123"
    command = [*prefix, *inputs, *tail, output]
    objects = [f"/tmp/cybersand-native-compile-fixture/{index:03d}-{Path(name).stem}.o"
               for index, name in enumerate(inputs)]
    commands = [[*prefix, "-c", name, "-o", obj] for name, obj in zip(inputs, objects)]
    commands += [[*prefix, *objects, *tail, output]]
    records = [{"phase": "compile" if index < 16 else "link", "index": index if index < 16 else -1,
                "command": values, "returncode": 0, "elapsed_seconds": 0.1, "cancelled": False,
                "log": f"compile-{index:03d}.log" if index < 16 else "link.log", "log_sha256": sha(b"")}
               for index, values in enumerate(commands)]
    record = {"schema": "cybersand-native-compile-v1", "status": "passed", "returncode": 0,
              "complete": True, "signal": None, "jobs": 2, "peak_compiler_processes": 2,
              "elapsed_seconds": 1.0, "source_commit": SOURCE, "run_id": RUN, "run_attempt": "1",
              "original_command": command, "source_sha256": hashes, "archives_sha256": {library: "a" * 64},
              "records": records, "output_sha256": "b" * 64}
    outer_log = ("Linux GDExtension build command: " + shlex.join(command) + "\n").encode()
    with tempfile.TemporaryDirectory() as temporary:
        directory = Path(temporary)
        for row in records:
            (directory / row["log"]).write_bytes(b"")
        def verify(row, log=outer_log):
            return helper(row, directory, "linux", prefix, inputs, hashes, library, tail, log)
        verify(record)
        bad_rows = []
        bad = deepcopy(record); bad["records"] = bad["records"][:-1]; bad_rows.append(bad)
        bad = deepcopy(record); bad["records"][0]["returncode"] = True; bad_rows.append(bad)
        bad = deepcopy(record); bad["records"][0]["cancelled"] = True; bad_rows.append(bad)
        bad = deepcopy(record); bad["source_sha256"][inputs[0]] = "c" * 64; bad_rows.append(bad)
        bad = deepcopy(record); bad["records"][-1]["command"][len(prefix):len(prefix)+2] = objects[1::-1]; bad_rows.append(bad)
        bad = deepcopy(record); bad["original_command"][1] = "-std=c++17"; bad_rows.append(bad)
        bad = deepcopy(record); bad["run_attempt"] = "2"; bad_rows.append(bad)
        for bad in bad_rows:
            refuses(lambda bad=bad: verify(bad))
        refuses(lambda: verify(record, outer_log + outer_log))
        (directory / records[0]["log"]).write_bytes(b"changed original log\n")
        refuses(lambda: verify(record))
    print(json.dumps({"status": "passed", "adverse_subcontrols": passed, "fresh_builds": 0}, sort_keys=True))

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-dir", required=True, type=Path)
    parser.add_argument("--work-root", type=Path)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    source = args.source_dir.resolve()
    def git(*values):
        return subprocess.run(["git", "-C", str(source), *values], capture_output=True,
                              text=True, check=True, timeout=30).stdout.strip()
    require(git("rev-parse", "HEAD") == SOURCE and git("rev-parse", "HEAD^{tree}") == TREE
            and not git("status", "--porcelain", "--untracked-files=no"), "frozen_verifier_identity")
    sys.path.insert(0, str(source / "tools/ci"))
    from performance_history import strict_json
    from native_build_capacity import select_jobs
    from execution_policy import validate_policy
    if args.self_test:
        self_test(source, strict_json, select_jobs)
        return 0
    require(args.work_root is not None and args.output is not None and not args.output.exists(), "new_output_required")
    policy_name = "godot/tests/support/ci_execution_policy.json"
    policy_bytes = original(source, policy_name)
    policy = {**validate_policy(strict_json(policy_bytes), "1"), "path": policy_name, "sha256": sha(policy_bytes)}
    try:
        report = replay(source, args.work_root, strict_json, select_jobs, policy)
    except Exception as error:
        report = {"schema": "ci-renaissance-original-build-timing-replay-v1", "status": "failed",
                  "fresh_compilation_or_behavioural_execution": False, "failure_type": type(error).__name__}
        if isinstance(error, ValueError) and re.fullmatch(r"[a-z_]{3,80}", str(error)):
            report["failure_code"] = str(error)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_bytes((json.dumps(report, indent=2, sort_keys=True, allow_nan=False) + "\n").encode("utf-8"))
    print(json.dumps(report, sort_keys=True, allow_nan=False))
    return 0 if report["status"] == "passed" else 1

if __name__ == "__main__":
    raise SystemExit(main())
