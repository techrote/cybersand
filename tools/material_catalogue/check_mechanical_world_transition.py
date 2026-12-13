#!/usr/bin/env python3
"""Build and compare immutable ordinary-World sources for the scoped M4 join.

This diagnostic source comparison does not select or publish a native runtime.
The pre-existing compatibility lock and immutable source commits remain inputs.
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
import pathlib
import shutil
import subprocess
import tarfile
import time

ROOT = pathlib.Path(__file__).resolve().parents[2]
OLD = "44a31859e10d270505d17a78d099d6088328581c"
NEW = "b13c59f570351268f42ed8d13c952d6d4fc101f4"
OLD_WORLD = "9cdc78a8f14122c68f1d0357d75bf9b40dcb62c9ca563b6f33de2f5a0ddbda10"
NEW_WORLD = "e1fb45acdacad861800e66efb2b37a6a10396823c99ad23fe80d5e13716938bf"
SOURCES = ("world.cpp", "material_rules.cpp", "scheduler_geometry.cpp", "settled_world_discovery.cpp")


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def git(*args: str) -> bytes:
    return subprocess.check_output(["git", "-C", str(ROOT), *args])


def run(command: list[str], cwd: pathlib.Path, log: pathlib.Path) -> dict:
    start = time.time_ns()
    with log.open("wb") as stream:
        result = subprocess.run(command, cwd=cwd, stdout=stream, stderr=subprocess.STDOUT, timeout=600)
    outcome = {"command": command, "cwd": str(cwd), "exit_code": result.returncode,
               "started_unix_ns": start, "finished_unix_ns": time.time_ns(),
               "log": log.name, "log_bytes": log.stat().st_size,
               "log_sha256": digest(log.read_bytes()), "natural_completion": True}
    log.with_suffix(log.suffix + ".process.json").write_text(json.dumps(outcome, indent=2) + "\n")
    if result.returncode:
        raise RuntimeError(f"process failed: {log}")
    return outcome


def check(output: pathlib.Path, compiler: str) -> dict:
    output.mkdir(parents=True, exist_ok=False)
    receipt = {"schema": "cybersand.material-world-transition.v1", "baseline_commit": OLD,
               "candidate_commit": NEW, "runtime_publication": False,
               "claim": "bounded ordinary World traces, intended Acid scheduling correction, no wholesale material cutover",
               "sources": [], "processes": [], "results": {}}
    fixture = git("show", NEW + ":native/tests/test_object_shard_chemistry.cpp")
    (output / "legacy_chemistry.cpp").write_bytes(fixture)
    probe = pathlib.Path(__file__).with_name("world_transition_probe.cpp")
    shutil.copyfile(probe, output / probe.name)
    receipt["fixture_sha256"] = {"legacy_chemistry.cpp": digest(fixture), probe.name: digest(probe.read_bytes())}
    receipt["compiler"] = subprocess.check_output([compiler, "--version"], text=True).splitlines()[0]
    for label, commit, expected in (("baseline", OLD, OLD_WORLD), ("candidate", NEW, NEW_WORLD)):
        tree = output / label
        tree.mkdir()
        archive = git("archive", "--format=tar", commit, "native/include", "native/src")
        with tarfile.open(fileobj=io.BytesIO(archive)) as bundle:
            bundle.extractall(tree, filter="data")
        actual = digest((tree / "native/src/world.cpp").read_bytes().replace(b"\r\n", b"\n"))
        if actual != expected:
            raise RuntimeError(f"{label} World identity mismatch")
        inventory = [{"path": p.relative_to(tree).as_posix(), "bytes": p.stat().st_size,
                      "sha256": digest(p.read_bytes())} for p in sorted((tree / "native").rglob("*")) if p.is_file()]
        receipt["sources"].append({"label": label, "commit": commit, "world_lf_sha256": actual,
                                   "native_inventory": inventory})
        flags = [compiler, "-std=c++20", "-O2", "-pthread", "-I" + str(tree / "native/include")]
        objects = []
        for source in SOURCES:
            obj = tree / (source + ".o")
            command = flags + ["-c", str(tree / "native/src" / source), "-o", str(obj)]
            receipt["processes"].append(run(command, tree, output / f"{label}-build-{source}.log"))
            objects.append(str(obj))
        for kind, name in (("chemistry", "legacy_chemistry.cpp"), ("acid", probe.name)):
            executable = tree / kind
            command = flags + ["-DOBJECTSHARD_BASELINE_ORACLE", str(output / name), *objects, "-o", str(executable)]
            receipt["processes"].append(run(command, tree, output / f"{label}-link-{kind}.log"))
            receipt["processes"].append(run([str(executable)], tree, output / f"{label}-{kind}.log"))
    old_chem = json.loads((output / "baseline-chemistry.log").read_text())
    new_chem = json.loads((output / "candidate-chemistry.log").read_text())
    if len(old_chem["fixtures"]) != 16 or old_chem != new_chem:
        raise RuntimeError("original complete chemistry trace parity failed")
    receipt["results"]["legacy_chemistry"] = {"fixtures": 16, "equal": True,
                                               "ticks_each_source": sum(f["ticks"] for f in old_chem["fixtures"]),
                                               "original_fixture_checks_each_source": old_chem["checks"],
                                               "traces": old_chem["fixtures"]}
    old_rows = [json.loads(line) for line in (output / "baseline-acid.log").read_text().splitlines()]
    new_rows = [json.loads(line) for line in (output / "candidate-acid.log").read_text().splitlines()]
    if len(old_rows) != 48 or len(new_rows) != 48:
        raise RuntimeError("missing ordinary World Acid/negative controls")
    corrected, inert, cases = 0, 0, []
    for before, after in zip(old_rows, new_rows):
        key = {k: before[k] for k in ("route", "workers", "location", "recipe", "x", "y")}
        if any(after[k] != v for k, v in key.items()) or len(after["steps"]) != 128 or len(before["steps"]) != 128:
            raise RuntimeError("control identity/trace length mismatch")
        if before["recipe"] != 0:
            if before != after:
                raise RuntimeError(f"inert or non-susceptible control changed: {key}")
            inert += 1
        else:
            if after["steps"][-1][1:4] != [0, 1, 48]:
                raise RuntimeError(f"Acid failed actual target/strength accounting: {key}")
            if any(row[2] != 1 or row[1] not in (0, 1) or row[3] != (72 if row[1] else 48) for row in after["steps"]):
                raise RuntimeError(f"Acid transition duplicated/lost source or consumed wrong strength: {key}")
            if any(row[7] for row in after["steps"][-16:]):
                raise RuntimeError(f"completed reaction retained unnecessary late work: {key}")
            if before["steps"][-1][1] == 1:
                if any(row[7] for row in before["steps"][-16:]):
                    raise RuntimeError(f"baseline stalled witness did not settle: {key}")
                corrected += 1
        cases.append({**key, "equal_trace": before == after,
                      "baseline_final_wood": before["steps"][-1][1],
                      "candidate_final_wood": after["steps"][-1][1],
                      "candidate_target_consumed_tick": next((r[0] for r in after["steps"] if r[1] == 0), None),
                      "candidate_late_visited_cells": sum(r[7] for r in after["steps"][-16:])})
    if not corrected or inert != 36:
        raise RuntimeError("missing actual historical stalled-Acid or unchanged negative witness")
    receipt["results"]["acid_scheduling"] = {"cases": cases, "corrected_stalled_cases": corrected,
                                              "positive_cases": 12, "unchanged_negative_cases": inert,
                                              "ordinary_ticks_each_source": 48 * 128,
                                              "step_columns": ["tick", "wood", "acid", "acid_strength", "tuples_fnv64", "ledger_fnv64", "physical_hash", "visited", "moved", "active_chunks", "active_blocks", "scheduled_cores"]}
    receipt["accepted"] = True
    (output / "receipt.json").write_text(json.dumps(receipt, indent=2) + "\n")
    return receipt


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=pathlib.Path, required=True)
    parser.add_argument("--compiler", default="g++")
    args = parser.parse_args()
    result = check(args.output.resolve(), args.compiler)
    print(json.dumps({"accepted": result["accepted"], "output": str(args.output),
                      "chemistry_fixtures": 16, "acid": {k: v for k, v in result["results"]["acid_scheduling"].items() if k != "cases"}}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
