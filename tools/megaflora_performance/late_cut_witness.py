#!/usr/bin/env python3
"""Execute one preregistered late-cut functional population, without timing admission."""
from __future__ import annotations

import argparse
import csv
import gzip
import hashlib
import io
import json
from pathlib import Path
import shutil
import subprocess
import zipfile

import compare
import timing

SOURCE = "58186571629d0eba0cd9616b14b04b60921c77a5"
CONTROL = "867b31fcb3bee9a7b092e74641e30053fe1bb27a"
APPARATUS = Path("native/bench/megaflora_late_cut_witness.cpp")
ORIGINAL = Path("native/bench/megaflora_scale.cpp")
PLAN = Path("docs/audits/material-renaissance-admission-closure-003/science/late-cut-observer/registration.json")
CONTROLLER = Path("tools/megaflora_performance/late_cut_witness.py")
CASE = "botanical-rested-cut-recovery-2048x1024"
POINTS = (0, 8191, 8293, 32767, 32768, 32769, 33458, 33459, 49152)
ORDER = (("control", 1), ("candidate", 1), ("candidate", 4), ("control", 4))


def require(value, message):
    if not value:
        raise ValueError("late-cut observer: " + message)


def raw(path):
    return path.read_bytes() if path.is_file() else gzip.decompress(path.with_suffix(path.suffix + ".gz").read_bytes())


def rows(data):
    reader = csv.DictReader(io.StringIO(data.decode()))
    require(reader.fieldnames and len(reader.fieldnames) == len(set(reader.fieldnames)), "duplicate CSV fields")
    result = list(reader)
    require(all(set(r) == set(reader.fieldnames) for r in result), "malformed CSV row")
    return result


def semantic(work):
    return [{k: v for k, v in r.items() if k not in ("native_ns", "observed_workers")} for r in work]


def biological(census):
    return {k: v for k, v in census.items() if k not in ("owned_storage_estimate_bytes", "reservation_estimate_bytes")}


def exact_pair(left, right):
    result = []
    expected = {f"tick-{tick}.{suffix}" for tick in POINTS for suffix in ("cells", "cyps")}
    for directory in (left, right):
        inventory = json.loads((directory / "snapshot-inventory.json").read_text())
        require(set(inventory) == expected, "literal checkpoint population differs")
    for name in sorted(expected):
        a, b = raw(left / name), raw(right / name)
        require(a == b, "literal source/worker difference: " + name)
        result.append({"name": name, "bytes": len(a), "sha256": hashlib.sha256(a).hexdigest()})
    for name in ("erased-sites.csv", "occupancy.csv", "site-transitions.jsonl", "site-final.csv"):
        require(raw(left / name) == raw(right / name), "erased-site source/worker ledger differs: " + name)
    require(semantic(rows(raw(left / "ticks.csv"))) == semantic(rows(raw(right / "ticks.csv"))), "source/worker work differs")
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--observer-ref", required=True)
    parser.add_argument("--original-native-archive", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--compiler", default="g++")
    args = parser.parse_args()
    root = compare.ROOT
    observer = compare.git("rev-parse", args.observer_ref + "^{commit}")
    require(compare.git("rev-parse", "HEAD") == observer, "observer checkout does not match frozen execution source")
    output = args.output.resolve()
    require(not output.exists(), "output must be new")
    plan = json.loads((root / PLAN).read_text())
    require(plan["candidate_source"] == SOURCE and plan["control_source"] == CONTROL, "registered sources changed")
    require(plan["case"] == CASE and plan["world"] == [2048, 1024] and plan["total_ticks"] == 49152 and plan["cut_before_tick"] == 32768, "registered scientific workload changed")
    require(plan["workers"] == [1, 4] and plan["process_order"] == [list(x) for x in ORDER] and plan["maximum_native_processes"] == 4, "registered population changed")
    require(plan["literal_checkpoint_ticks"] == list(POINTS) and plan["expected_literal_pairs"] == 72, "registered literal checkpoints changed")
    require(plan["functional_process_watchdog_seconds"] == 900 and plan["native_tick_timing_measured"] is False and plan["original_performance_budget_seconds"] == 600, "functional/timing budget distinction changed")
    original_archive = args.original_native_archive.resolve(strict=True)
    require(original_archive.stat().st_size == plan["original_native_comparator"]["archive_bytes"] and compare.digest(original_archive) == plan["original_native_comparator"]["archive_sha256"], "original native comparator archive changed")
    output.mkdir(parents=True)
    inputs = {}
    for name in (APPARATUS, ORIGINAL, CONTROLLER, PLAN, Path("tools/megaflora_performance/compare.py"), Path("tools/megaflora_performance/timing.py")):
        payload = (root / name).read_bytes()
        require(payload == subprocess.check_output(["git", "show", observer + ":" + name.as_posix()], cwd=root), "observer input changed: " + name.as_posix())
        retained = output / "execution-inputs" / name
        retained.parent.mkdir(parents=True, exist_ok=True);retained.write_bytes(payload)
        inputs[name.as_posix()] = {"bytes": len(payload), "sha256": hashlib.sha256(payload).hexdigest()}
    report = {"schema": "cybersand.material-closure-003.late-cut-functional-comparison.v1", "status": "running",
              "observer_source": observer, "observer_tree": compare.git("rev-parse", observer + "^{tree}"),
              "candidate": SOURCE, "control": CONTROL, "registration_sha256": compare.digest(root / PLAN),
              "hardware": timing.cpu(), "execution_inputs": inputs, "builds": {}, "runs": [], "comparisons": [],
              "native_tick_timing_measured": False, "original_admission_changed": False, "physical_owner_acceptance": False,
              "original_native_comparator": plan["original_native_comparator"]}
    compare.write(output / "report.json", report)
    try:
        with zipfile.ZipFile(original_archive) as z:
            native_report = json.loads(z.read("matched/report.json"))
            require(native_report["status"] == "passed" and native_report["source_inputs"]["candidate"]["commit"] == SOURCE and native_report["source_inputs"]["control"]["commit"] == CONTROL, "original native population/source differs")
            original_inputs = (root / ORIGINAL).read_bytes()
            for source in (SOURCE, CONTROL):
                require(original_inputs == subprocess.check_output(["git", "show", source + ":" + ORIGINAL.as_posix()], cwd=root), "included original scale apparatus differs")
            sources = compare.stage_sources(output, CONTROL, root, root / APPARATUS, candidate_ref=SOURCE, apparatus_path=APPARATUS)
            report["source_inputs"] = sources
            report["included_original_apparatus_sha256"] = hashlib.sha256(original_inputs).hexdigest()
            compiler = shutil.which(args.compiler);require(compiler is not None, "compiler unavailable")
            binaries = {}
            for role in ("control", "candidate"):
                require(sources[role]["inputs"] == native_report["source_inputs"][role]["inputs"], "observer native inventory differs from actual original case")
                (output / "sources" / role / ORIGINAL).write_bytes(original_inputs)
                binary, build = compare.build(output, role, compiler, False, [], sources[role], apparatus=APPARATUS, binary_name="late-cut-witness")
                build["included_original_apparatus_sha256"] = report["included_original_apparatus_sha256"]
                compare.write(output / "build" / role / "build.json", build)
                binaries[role] = binary;report["builds"][role] = build
                compare.write(output / "report.json", report)
                print("built", role, build["binary_sha256"], flush=True)
            for sequence, (role, workers) in enumerate(ORDER):
                require(shutil.disk_usage(output).free >= plan["custody"]["minimum_free_before_process_bytes"], "insufficient free space before next bounded process")
                destination = output / "runs" / f"{role}-w{workers}";destination.parent.mkdir(parents=True, exist_ok=True)
                process = compare.execute([str(binaries[role]), str(destination), str(workers), sources[role]["commit"]],
                                          output / f"{sequence}-{role}-w{workers}.log", output, timeout=900, measure_memory=True)
                observation = {"sequence": sequence, "role": role, "workers": workers, "process": process}
                report["runs"].append(observation);compare.write(output / "report.json", report)
                if destination.exists():
                    compare.seal(destination);timing.seal(destination)
                require(process["returncode"] == 0, "native observer failed; original partial evidence retained")
                result = json.loads((destination / "late-cut.json").read_text())
                require(result["source_label"] == sources[role]["commit"] and result["configured_workers"] == workers, "native observation source or worker differs")
                require(result["completed_ticks"] == 49152 and result["cut_before_tick"] == 32768 and result["original_guard_passes"], "original late-cut horizon/guard changed")
                observed = rows(raw(destination / "ticks.csv"))
                require([int(r["tick"]) for r in observed] == list(range(1, 49153)) and all(int(r["native_ns"]) == 0 for r in observed), "functional row population or disabled native timer differs")
                reference_group = next(g for g in native_report["groups"] if g["workers"] == workers)
                reference = next(r for r in reference_group["runs"] if r["role"] == role)
                prefix = f"matched/runs/{CASE}-w{workers}/{reference['sequence']}-{role}/{CASE}/"
                original_rows = rows(gzip.decompress(z.read(prefix + "ticks.csv.gz")))
                require(semantic(observed) == semantic(original_rows), "observer changes actual original per-tick work")
                require(raw(destination / "seed-recipe.rects") == z.read(prefix + "seed-recipe.rects"), "original authored seed recipe changed")
                require(compare.digest(destination / "seed-recipe.rects") == plan["recipe_sha256"], "registered recipe changed")
                original_censuses = [json.loads(s) for s in gzip.decompress(z.read(prefix + "snapshots.jsonl.gz")).decode().splitlines()]
                actual = {c["tick"]: c for c in (json.loads(s) for s in raw(destination / "snapshots.jsonl").decode().splitlines())}
                require(all(biological(c) == biological(actual[c["tick"]]) for c in original_censuses), "observer changes original biological census")
                replay = json.loads((destination / "replay.json").read_text())
                require(replay["continuation_ticks"] == 64 and replay["initial_physical_equal"] and replay["continued_physical_equal"], "original supported Restore check differs")
                observation.update(result=result, original_native_work_equal=True, original_common_census_equal=True,
                                   original_native_reference={"workers": workers, "sequence": reference["sequence"], "role": role},
                                   recipe_sha256=compare.digest(destination / "seed-recipe.rects"))
                compare.write(output / "report.json", report)
                print("complete", role, workers, "occupied", result["erased_sites_with_flora_at_end"], "transitions", result["empty_to_flora_tick_boundary_transitions"], flush=True)
        for workers in (1, 4):
            left, right = (output / "runs" / f"{role}-w{workers}" for role in ("control", "candidate"))
            report["comparisons"].append({"kind": "source", "workers": workers, "literal_pairs": exact_pair(left, right), "site_ledgers_equal": True, "all_work_equal": True})
        for role in ("control", "candidate"):
            left, right = (output / "runs" / f"{role}-w{workers}" for workers in (1, 4))
            report["comparisons"].append({"kind": "worker", "role": role, "literal_pairs": exact_pair(left, right), "site_ledgers_equal": True, "all_work_equal": True})
        report["status"] = "supplementary-functional-population-passed"
    except BaseException as error:
        report.update(status="supplementary-functional-population-failed", error=str(error))
        raise
    finally:
        compare.write(output / "report.json", report)
    print(json.dumps({"status": report["status"], "native_processes": len(report["runs"]),
                      "literal_pairs": sum(len(c["literal_pairs"]) for c in report["comparisons"]), "native_tick_timing_measured": False}))


if __name__ == "__main__":
    main()
