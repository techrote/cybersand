#!/usr/bin/env python3
"""Independent raw-member reduction of the exact final-source residency replay."""
from pathlib import Path
import argparse
import hashlib
import json
import statistics
import subprocess
import sys

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--repository", type=Path, required=True)
parser.add_argument("--artifact-directory", type=Path, required=True)
parser.add_argument("--output", type=Path, required=True)
ARGS = parser.parse_args()
ROOT = ARGS.repository.resolve(strict=True)
sys.path.insert(0, str(ROOT / "tools/megaflora_performance"))
import delivery_contract as custody

BASE = ARGS.artifact_directory.resolve(strict=True)
ARTIFACT = 15701101501
FINAL = "58186571629d0eba0cd9616b14b04b60921c77a5"
CONTROL = "ccfc0dac42e7d14ebc0644d18e1b44c5dd48ef6c"
OBSERVER = "8db3506bf5664fe7c1dae20c7f0edd73734cb42e"
LOCAL_OBSERVER = "b5a8690b16f20be5041be2cd7c09a19776165352"
TREE = "87e07d77c40b2ac2539e12b7a77b7b36a6dbe85b"
PROBE_SHA = "53669e5dbb38eb2229d2520aaac6b771b2aa84b6938349bba83d72cb9e3c63b6"
ORDER = ("control", "candidate", "candidate", "control")
PHASES = ("ordinary-resident", "botanical-resident", "cleared-live-world", "world-destroyed")


def require(value, reason):
    if not value:
        raise ValueError(reason)


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT)


def main():
    root = BASE / f"residency-{ARTIFACT}/residency"
    archive = BASE / f"residency-{ARTIFACT}.zip"
    require(archive.stat().st_size == 3042773 and digest(archive) ==
            "2e9a24d00e4119a10bb86663074335214009fe6d4aeec3042e5a63cf48af2430", "archive identity differs")
    report = json.loads((root / "replay.json").read_text())
    inventory = json.loads((root / "replay-inventory.json").read_text())
    actual = {p.relative_to(root).as_posix() for p in root.rglob("*") if p.is_file() and p != root / "replay-inventory.json"}
    require(set(inventory) == actual, "complete archive inventory differs")
    for name, row in inventory.items():
        path = root / name
        require(path.stat().st_size == row["bytes"] and digest(path) == row["sha256"], "raw member differs: " + name)
    require(report["status"] == "passed" and report["source_commit"] == FINAL and
            report["observer_commit"] == OBSERVER and report["observer_tree"] == TREE and
            report["source_tree"] == git("rev-parse", FINAL + "^{tree}").decode().strip() and
            report["run_id"] == "47068777381" and report["run_attempt"] == "1" and
            report["phase"] == "residency" and report["original_admission_changed"] is False,
            "source/run/scope identity differs")
    require(git("rev-parse", LOCAL_OBSERVER + "^{tree}").decode().strip() == TREE,
            "verified local-to-hosted complete tree mapping differs")
    for name, expected in report["execution_inputs"].items():
        require(hashlib.sha256(git("show", LOCAL_OBSERVER + ":" + name)).hexdigest() == expected,
                "observer input differs: " + name)
    build = json.loads((root / "source-build-custody.json").read_text())
    for role, source in (("control", CONTROL), ("candidate", FINAL)):
        bound, compiled = build["source_inputs"][role], build["builds"][role]
        inputs = custody.committed_inputs(ROOT, source)
        require(bound["commit"] == source and bound["dirty"] is False and bound["inputs"] == inputs and
                bound["tree"] == git("rev-parse", source + "^{tree}").decode().strip() and compiled["source"] == bound,
                "native source inventory differs: " + role)
        require(compiled["apparatus_sha256"] == PROBE_SHA and compiled["sanitizers"] is False and
                compiled["flags"] == ['-std=c++20', '-O2', '-g0', '-pthread', '-Inative/include', '-Wall', '-Wextra'] and
                len(compiled["processes"]) == 5, "normal build population/configuration differs")
        for name, expected in inputs.items():
            require(digest(root / "build-inputs/sources" / role / name) == expected, "staged native input differs")
        require(digest(root / "build-inputs/sources" / role / "native/bench/botanical_process_residency.cpp") == PROBE_SHA,
                "staged probe differs")
        require(digest(root / "build-inputs/build" / role / "residency") == compiled["binary_sha256"], "native binary differs")
        for process in compiled["processes"]:
            require(process["returncode"] == 0 and digest(root / "build-inputs/build" / role / Path(process["log"]).name)
                    == process["log_sha256"], "compiler execution/log differs")
    reduced, processes, lifetimes = {}, [], 0
    for cohort, generations, botanical, workers in (("sparse", 12, 16, 1), ("full", 16, 512, 4)):
        runs = []
        for index, role in enumerate(ORDER, 1):
            directory = root / f"{cohort}-{index:02d}-{role}"
            process = json.loads((directory / "process.json").read_text())
            require(process["status"] == "passed" and process["returncode"] == 0 and process["exit_kind"] == "natural"
                    and process["wall_timeout_seconds"] == 600, "process failed or watchdog changed")
            require(process["command"][:3] == ["taskset", "-c", "0,1,2,3"] and
                    Path(process["command"][3]).parts[-2:] == (role, "residency") and
                    process["command"][4:] == [str(generations), str(botanical), str(workers)], "execution population differs")
            for name in ("stdout.log", "stderr.log"):
                require((directory / name).stat().st_size == process[name]["bytes"] and
                        digest(directory / name) == process[name]["sha256"], "execution log differs")
            require((directory / "stderr.log").stat().st_size == 0, "unexpected native diagnostics")
            rows = [json.loads(line) for line in (directory / "stdout.log").read_text().splitlines()]
            require(len(rows) == generations * 4 + 1, "lifetime phase count differs")
            for position, row in enumerate(rows):
                generation = (position - 1) // 4 + 1 if position else 0
                phase = PHASES[(position - 1) % 4] if position else "process-baseline"
                require(row["generation"] == generation and row["phase"] == phase and row["configured_workers"] == workers
                        and row["botanical_chunks"] == botanical, "phase configuration/order differs")
                if phase in PHASES[:2]:
                    require(row["resident_chunks"] == 512 and row["observed_workers"] == workers,
                            "extent or supported workers differ")
                if phase == "world-destroyed":
                    require(row["process_threads"] == 1 and row["malloc_mapped_bytes"] == 0 and
                            row["resident_chunks"] == row["storage_estimate_bytes"] == row["reservation_estimate_bytes"] == 0,
                            "World ownership or worker retirement failed")
            runs.append((role, rows)); lifetimes += generations
            processes.append({"cohort": cohort, "role": role, "sequence": index, "lifetimes": generations,
                              "natural_exit": True, "raw_stdout_sha256": digest(directory / "stdout.log")})
        physical = [(r["phase"], r["generation"], r["physical_hash"]) for r in runs[0][1]]
        require(all([(r["phase"], r["generation"], r["physical_hash"]) for r in rows] == physical for _, rows in runs),
                "complete physical hash population differs")
        reduced[cohort] = {}
        for phase in PHASES:
            medians = {role: statistics.median(r["rss_bytes"] for actual, rows in runs if actual == role
                                              for r in rows if r["phase"] == phase) for role in ("control", "candidate")}
            reduced[cohort][phase] = {"median_process_rss_bytes": medians,
                                      "control_minus_candidate_rss_bytes": medians["control"] - medians["candidate"]}
            if phase in PHASES[:2]:
                require(reduced[cohort][phase] == report["result"]["cohorts"][cohort]["rss"][phase], "reported RSS reduction differs")
    require(lifetimes == 112 and len(processes) == 8, "original total population differs")
    cpu = next(line.split(":", 1)[1].strip() for line in (root / "cpuinfo.txt").read_text().splitlines()
               if line.startswith("model name"))
    result = {"schema": "cybersand.material-closure-003.independent-residency-review.v1", "status": "passed",
              "source_commit": FINAL, "observer_commit": OBSERVER, "observer_tree": TREE,
              "local_exact_tree_mapping": LOCAL_OBSERVER, "run_id": 47068777381, "run_attempt": 1,
              "artifact_id": ARTIFACT, "artifact_sha256": digest(archive), "raw_inventory_members": len(inventory),
              "world_lifetimes": lifetimes, "native_processes": processes, "cohorts": reduced, "cpu": cpu,
              "physical_owner_acceptance": False, "application_leak_freedom_claimed": False,
              "scope": "112 original Linux native World lifetimes; actual process RSS differs from native live/reservation estimates and retained free allocator capacity"}
    destination = ARGS.output.resolve()
    require(not destination.exists(), "review output already exists")
    destination.write_text(json.dumps(result, indent=2, sort_keys=True) + "\n")
    print(json.dumps({"status": result["status"], "world_lifetimes": lifetimes, "raw_inventory_members": len(inventory), "cpu": cpu}))


if __name__ == "__main__":
    main()
