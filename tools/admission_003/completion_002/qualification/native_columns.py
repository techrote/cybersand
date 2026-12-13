#!/usr/bin/env python3
"""Execute the additive exact-column proof at its honest checked-out source."""
from __future__ import annotations

import argparse
from collections import Counter
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / "tools/ci"))
ANCESTOR = "1957805834dbd07361e5f68b9ee78f3041d9aa9e"
INTEGRATION_BRANCH = "codex/admission-003-completion-003-wave-integration"
PRINCIPAL_BRANCH = "integration/cumulative-foundation-performance-closure-002"
TARGET = "test_wave_column_invalidation"
FIXTURE = "native/tests/" + TARGET + ".cpp"
SOURCE_PINS = {
    "native/src/world.cpp": "3288381112cd4ca8e9d89a560e1727935f1b6c08b3960390a4dae40b730f5d58",
    "native/src/world_wave.inc": "29122ed96b1c0d263ae69f8482ca1155175bdee5190a51d9108fa3ef1343e1e1",
    FIXTURE: "cb261ba28d9f369dc03387f6071dfe8372b50e4870d6370812ccc3e8cfcf1cf2",
}
WORKERS = (1, 4, 12)
BUILD_SECONDS = 3600
CASE_SECONDS = 600
SNAPSHOT_SECONDS = 180
MODES = {"normal": ("normal", "column-literal"), "asan-ubsan": ("asan",), "tsan": ("tsan",)}
FIELDS = {"size", "wet", "stage", "tick", "physical", "state", "content", "water",
          "ballistic", "chunks", "storage_bytes", "falling_cells", "falling_units",
          "contacts", "impulse_x", "impulse_y", "selected_cores"}


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def remaining(deadline):
    seconds = deadline - time.monotonic()
    require(seconds > 0, "Source snapshot deadline elapsed")
    return seconds


def git_output(deadline, *args):
    value = subprocess.check_output(["git", *args], cwd=ROOT, timeout=remaining(deadline))
    remaining(deadline)
    return value


def git(deadline, *args):
    return git_output(deadline, *args).decode().strip()


def write(path, value):
    temporary = path.with_suffix(path.suffix + ".tmp")
    temporary.write_text(json.dumps(value, indent=2) + "\n", encoding="utf-8")
    temporary.replace(path)


def snapshot(expected_source):
    from coverage_inventory import untracked_source
    deadline = time.monotonic() + SNAPSHOT_SECONDS
    require(re.fullmatch(r"[0-9a-f]{40}", expected_source), "Full expected source required")
    # The original source scanner has its own two 60-second Git bounds. Run it
    # first, then give every other operation only this snapshot's remainder.
    require(not untracked_source(ROOT), "Untracked or ignored source could affect compilation")
    remaining(deadline)
    require(git(deadline, "rev-parse", "HEAD") == expected_source, "Actual checkout differs from requested source")
    git_output(deadline, "merge-base", "--is-ancestor", ANCESTOR, "HEAD")
    require(not git(deadline, "status", "--porcelain", "--untracked-files=all"), "Source checkout changed")
    paths = git_output(deadline, "ls-files", "-z", "--",
        "native/include", "native/src", FIXTURE, "tools/simulation_qualification/build.py",
        Path(__file__).relative_to(ROOT).as_posix()).split(b"\0")
    inputs = {}
    for name in paths:
        if not name:
            continue
        relative = name.decode()
        path = ROOT / relative
        require(path.is_file() and not path.is_symlink() and path.resolve() == path,
                "Input absent or linked: " + relative)
        raw = path.read_bytes()
        committed = git_output(deadline, "show", expected_source + ":" + relative)
        require(raw == committed, "Input differs from retained source: " + relative)
        inputs[relative] = hashlib.sha256(raw).hexdigest()
    require(all(inputs.get(p) == h for p, h in SOURCE_PINS.items()), "Reviewed native or fixture bytes differ")
    require("tools/simulation_qualification/build.py" in inputs, "Source-owned builder missing")
    identity = {"source": expected_source, "tree": git(deadline, "rev-parse", "HEAD^{tree}"), "inputs": inputs}
    remaining(deadline)
    return identity


def expected_sequence():
    events = {8: ("before_unknown_then_deferred", "after_unknown_before_tick"),
              24: ("before_deferred_then_unknown", "after_unknown"),
              40: ("before_partial_selection", "partial_selection"),
              48: ("full_reentry",), 56: ("body_mask_entered",),
              64: ("body_mask_retired",),
              72: ("before_unknown_then_deferred", "after_unknown_before_tick"),
              88: ("water_oil_entry",), 112: ("cleared_reconstructed",)}
    rows = []
    for size in (32, 64, 128, 256):
        full = [-size // 16, -size // 16, 3 * size // 16 - 1, 3 * size // 16 - 1]
        partial = [1, 1 - size // 16, size // 8 - 2, 3 * size // 16 - 2]
        for wet in (0, 1):
            selected = full
            rows.append((size, wet, "constructed", 0, selected))
            for tick in range(144):
                for stage in events.get(tick, ()):
                    if stage == "partial_selection":
                        selected = partial
                    elif stage in ("full_reentry", "cleared_reconstructed"):
                        selected = full
                    rows.append((size, wet, stage, 0 if tick == 112 else tick, selected))
                rows.append((size, wet, "tick", tick + 1 if tick < 112 else tick - 111, selected))
    return rows


def unique_object(pairs):
    result = {}
    for key, value in pairs:
        require(key not in result, "Duplicate JSON field")
        result[key] = value
    return result


def population(raw, stderr, returncode):
    require(returncode == 0, "Original additive fixture did not exit successfully")
    require(not stderr, "Fixture emitted diagnostic or sanitizer stderr")
    def nonfinite(value):
        raise RuntimeError("Nonfinite JSON value: " + value)
    rows = [json.loads(line, object_pairs_hook=unique_object, parse_constant=nonfinite)
            for line in raw.decode("utf-8").splitlines()]
    expected = expected_sequence()
    require(len(rows) == len(expected) == 1264, "Incomplete or extra fixture population")
    for index, (row, target) in enumerate(zip(rows, expected)):
        require(isinstance(row, dict) and set(row) == FIELDS, "Fixture field inventory differs")
        require(all(type(row[k]) is int for k in FIELDS - {"stage", "selected_cores"}),
                "Noninteger scientific field")
        require(isinstance(row["selected_cores"], list) and len(row["selected_cores"]) == 4
                and all(type(v) is int for v in row["selected_cores"]), "Malformed selected-core receipt")
        require((row["size"], row["wet"], row["stage"], row["tick"], row["selected_cores"]) == target,
                "Original event, tick, selection or row order differs at " + str(index))
        require(all(0 <= row[k] < 2 ** 64 for k in ("physical", "state", "content")),
                "Hash is outside its unsigned64 representation")
        require(all(row[k] >= 0 for k in ("water", "ballistic", "chunks", "storage_bytes",
                    "falling_cells", "falling_units", "contacts")), "Negative population or storage")
    require(Counter((r["size"], r["wet"]) for r in rows) ==
            Counter({(s, w): 158 for s in (32, 64, 128, 256) for w in (0, 1)}), "Scene counts differ")
    return rows


def expected_flags(mode):
    flags = ["-std=c++20", "-pthread", "-Wall", "-Wextra", "-I" + str(ROOT / "native/include")]
    if mode in ("normal", "column-literal"):
        flags += ["-O2", "-g1"]
        if mode == "column-literal":
            flags += ["-DCYBERSAND_WAVE_VERIFY_NOWET"]
    else:
        require(mode in ("asan", "tsan"), "Unknown column proof build mode")
        flags += ["-O1", "-g1", "-fno-omit-frame-pointer",
                  "-fsanitize=" + ("address,undefined" if mode == "asan" else "thread")]
        flags += ["-D" + name for name in ("CYBERSAND_WAVE_VERIFY_EMPTY_DERIVED",
                  "CYBERSAND_EPOCH_CLEAR_VERIFY", "CYBERSAND_VERIFY_ACTIVITY_SUMMARIES",
                  "CYBERSAND_VERIFY_RESIDENT_ORDER")]
    return flags


def validate_build(manifest, source, mode):
    require(manifest.get("status") == "passed" and manifest.get("source_commit") == source
            and manifest.get("harness_commit") == source, "Source-owned compilation failed or changed identity")
    require(manifest.get("targets") == [TARGET] and manifest.get("mode") == mode
            and manifest.get("target_platform") == "linux" and not manifest.get("source_worktree_status"),
            "Build target, mode, platform or working tree differs")
    flags = manifest.get("flags", [])
    require(flags == expected_flags(mode), "Original source-owned compiler flags differ")
    require("-DCYBERSAND_WAVE_COLUMN_OBSERVER" not in flags, "Diagnostic observer cannot qualify production")
    nowet = "-DCYBERSAND_WAVE_VERIFY_NOWET"
    require((nowet in flags) == (mode == "column-literal"), "Production/literal Wave selection differs")
    if mode in ("asan", "tsan"):
        require("-fsanitize=" + ("address,undefined" if mode == "asan" else "thread") in flags,
                "Requested sanitizer instrumentation is absent")
    require(len(manifest.get("commands", [])) == 7, "Core or fixture compilation inventory differs")
    require(all(command[0] == "g++-13" and command[1:1 + len(flags)] == flags
                for command in manifest["commands"]), "Compiler command does not carry its recorded flags")
    require(manifest.get("source_inputs", {}).get("harness:" + FIXTURE) == SOURCE_PINS[FIXTURE],
            "Compiled fixture hash differs")


def termination(returncode, elapsed, watchdog):
    timed_out = returncode == 124 or (returncode == 137 and elapsed >= watchdog)
    if timed_out:
        kind = "watchdog_timeout"
    elif returncode == 137 or returncode < 0:
        kind = "external_kill_or_signal"
    elif returncode == 0:
        kind = "natural_success"
    else:
        kind = "failed_exit"
    return {"timed_out": timed_out, "natural_completion": returncode == 0,
            "termination": kind}


def execute(command, seconds, output, name):
    log, err = output / (name + ".stdout"), output / (name + ".stderr")
    start = time.monotonic()
    with log.open("wb") as stdout, err.open("wb") as stderr:
        result = subprocess.run(["timeout", "--kill-after=10", str(seconds), *map(str, command)],
            cwd=ROOT, stdout=stdout, stderr=stderr, check=False)
    elapsed = time.monotonic() - start
    return {"command": list(map(str, command)), "returncode": result.returncode,
        "seconds": elapsed, "watchdog_seconds": seconds,
        **termination(result.returncode, elapsed, seconds),
        "stdout": log.name, "stderr": err.name, "stdout_sha256": sha(log), "stderr_sha256": sha(err)}


def validate_route(expected_source, environment=None):
    env = os.environ if environment is None else environment
    require(re.fullmatch(r"[0-9a-f]{40}", expected_source), "Full expected source required")
    require(env.get("GITHUB_REPOSITORY") == "techrote/cybersand", "Repository differs")
    require(env.get("GITHUB_EVENT_NAME") in ("push", "workflow_dispatch"), "Workflow route differs")
    require(env.get("GITHUB_REF") in ("refs/heads/" + INTEGRATION_BRANCH,
            "refs/heads/" + PRINCIPAL_BRANCH), "Unregistered qualification branch")
    require(env.get("GITHUB_SHA") == expected_source, "Actual provider source differs")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--mode", choices=MODES, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    validate_route(args.expected_source)
    output = args.output.resolve()
    require(not output.is_relative_to(ROOT), "Evidence cannot modify the tested source checkout")
    output.mkdir(parents=True, exist_ok=False)
    result = {"schema": "cybersand.admission003.column-proof.v1", "status": "running",
        "source": args.expected_source, "mode": args.mode,
        "run_id": os.environ.get("GITHUB_RUN_ID"), "attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
        "job": os.environ.get("GITHUB_JOB"), "workflow_ref": os.environ.get("GITHUB_WORKFLOW_REF"),
        "builds": {}, "cases": [], "runtime_publication": False, "physical_acceptance": False,
        "original_spill_or_application_acceptance": False,
        "scope": "Additive1264-row column proof; original scientific populations and rejecting spill aggregate remain independent"}
    receipt = output / "column-proof.json"
    def save():
        write(receipt, result)
    save()
    try:
        before = snapshot(args.expected_source)
        result["identity"] = before
        compiler = subprocess.check_output(["g++-13", "--version"], cwd=ROOT, timeout=60).decode()
        require(re.search(r"^g\+\+-13 .*\b13\.3\.0\b", compiler), "Pinned GCC13.3.0 required")
        result["compiler"] = compiler
        parsed = {}
        for mode in MODES[args.mode]:
            build = output / mode
            command = [sys.executable, ROOT / "tools/simulation_qualification/build.py", "--cxx", "g++-13",
                "--target-platform", "linux", "--mode", mode, "--out", build, "--targets", TARGET]
            row = execute(command, BUILD_SECONDS, output, "build-" + mode)
            result["builds"][mode] = row
            save()
            if row["returncode"] != 0:
                continue
            manifest = json.loads((build / "build.json").read_text())
            validate_build(manifest, args.expected_source, mode)
            binary = build / TARGET
            require(sha(binary) == manifest["executables"][TARGET], "Built binary hash differs")
            row.update(manifest_sha256=sha(build / "build.json"), binary_sha256=sha(binary), flags=manifest["flags"])
            for workers in WORKERS:
                require(sha(binary) == row["binary_sha256"], "Compiled binary changed before execution")
                case = execute([binary, workers], CASE_SECONDS, output, mode + "-" + str(workers))
                case.update(mode=mode, workers=workers, binary_sha256=sha(binary))
                require(case["binary_sha256"] == row["binary_sha256"], "Compiled binary changed during execution")
                try:
                    parsed[mode, workers] = population((output / case["stdout"]).read_bytes(),
                        (output / case["stderr"]).read_bytes(), case["returncode"])
                    case["status"] = "passed"
                except Exception as error:
                    case.update(status="failed", error=type(error).__name__ + ": " + str(error))
                result["cases"].append(case)
                save()
                require(snapshot(args.expected_source) == before, "Source changed during qualification")
        require(set(result["builds"]) == set(MODES[args.mode]) and
                all(r["returncode"] == 0 for r in result["builds"].values()), "A required build failed")
        require(len(result["cases"]) == len(MODES[args.mode]) * len(WORKERS) and
                all(r["status"] == "passed" for r in result["cases"]), "A required complete case failed")
        for mode in MODES[args.mode]:
            require(all(parsed[mode, w] == parsed[mode, 1] for w in WORKERS), "Worker-count determinism differs")
        if args.mode == "normal":
            literal_flags = [f for f in result["builds"]["column-literal"]["flags"]
                             if f != "-DCYBERSAND_WAVE_VERIFY_NOWET"]
            require(literal_flags == result["builds"]["normal"]["flags"], "Literal flags differ beyond NOWET")
            require(all(parsed["normal", w] == parsed["column-literal", w] for w in WORKERS),
                    "Any physical/state/content/quantity/body/core/storage field differs from literal")
            result["all1264_rows_exact_against_literal_at_all_workers"] = True
        result["inputs_after"] = snapshot(args.expected_source)
        require(result["inputs_after"] == before, "Final source identity differs")
        result["status"] = "passed"
    except Exception as error:
        result.update(status="failed", error=type(error).__name__ + ": " + str(error))
    save()
    print(json.dumps({k: result.get(k) for k in ("source", "mode", "status", "error")}, indent=2))
    return 0 if result["status"] == "passed" else 1


if __name__ == "__main__":
    raise SystemExit(main())
