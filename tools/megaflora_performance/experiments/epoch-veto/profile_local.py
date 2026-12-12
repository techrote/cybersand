#!/usr/bin/env python3
"""Source-bound census/phase diagnosis; none of its times are acceptance evidence."""
from __future__ import annotations

import argparse
import csv
import hashlib
import json
from pathlib import Path
import shutil
import sys

EXPERIMENT = Path(__file__).resolve().parent
sys.path.insert(0, str(EXPERIMENT.parents[1]))
import compare
import timing

CONTROL = "58186571629d0eba0cd9616b14b04b60921c77a5"
CANDIDATE = "e76bd45b56dfd42594252638b9358fa65fd9a254"
APPARATUS = Path("native/bench/botanical_epoch_census_profile.cpp")
INCLUDE = Path("native/bench/megaflora_scale_profile.cpp")
CASES = ("botanical-forest-512x512", "botanical-fungal-512x512", "botanical-fungal-1024x1024")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    output = args.output.resolve()
    if output.exists():
        raise ValueError("Choose a new immutable diagnostic output")
    output.mkdir(parents=True)
    sources = compare.stage_sources(output, CONTROL, compare.ROOT, EXPERIMENT / "census_profile.cpp",
                                    candidate_ref=CANDIDATE, apparatus_path=APPARATUS)
    included = (compare.ROOT / INCLUDE).read_bytes()
    include_digest = hashlib.sha256(included).hexdigest()
    for role in ("control", "candidate"):
        (output / "sources" / role / INCLUDE).write_bytes(included)
    report = dict(schema="cybersand.botanical-epoch-veto.diagnostic.v1", status="running",
                  source_inputs=sources, included_apparatus={INCLUDE.as_posix(): include_digest},
                  hardware=timing.cpu(), builds={}, runs=[], cases=list(CASES), workers=1,
                  source_script_sha256=compare.digest(Path(__file__)),
                  timings_are_production_acceptance_evidence=False,
                  original_admission_requirements_replaced=False, physical_owner_acceptance=False)
    compare.write(output / "report.json", report)
    binaries = {}
    try:
        for role in ("control", "candidate"):
            binaries[role], report["builds"][role] = compare.build(
                output, role, shutil.which("g++"), False,
                ["CYBERSAND_NATIVE_WORK_PROFILE", "CYBERSAND_BOTANICAL_WORK_CENSUS",
                 "CYBERSAND_BOTANICAL_NOOP_CENSUS"], sources[role], apparatus=APPARATUS,
                binary_name="botanical-epoch-census-profile")
            if compare.digest(output / "sources" / role / INCLUDE) != include_digest:
                raise ValueError("Included diagnostic apparatus changed during compilation")
            compare.write(output / "report.json", report)
            print("built", role, report["builds"][role]["binary_sha256"], flush=True)
        for case in CASES:
            references = []
            for role in ("control", "candidate"):
                destination = output / "runs" / case / role
                destination.parent.mkdir(parents=True, exist_ok=True)
                log = output / (case + "-" + role + ".log")
                process = compare.execute([str(binaries[role]), str(destination), "--case", case,
                                           "--profile", "botanical", "--workers", "1", "--seconds", "600",
                                           "--source-label", sources[role]["commit"], "--no-captures"],
                                          log, output, timeout=1800, measure_memory=True)
                directory = destination / case
                observed = timing.analyze(directory)
                rows = list(csv.DictReader((directory / "ticks.csv").open()))
                active = [row for row in rows if int(row["visited_cells"]) or int(row["active_blocks_after"])]
                profile = {key: sum(int(row[key]) for row in active)
                           for key in active[0] if key.startswith(("work_", "botanical_cache_"))}
                ledger = [{key: value for key, value in row.items()
                           if key not in ("native_ns", "observed_workers") and
                           not key.startswith(("work_", "botanical_cache_"))} for row in rows]
                references.append(ledger)
                census_lines = [line.removeprefix("MEGAFLORA_WORK_CENSUS ") for line in log.read_text().splitlines()
                                if line.startswith("MEGAFLORA_WORK_CENSUS ")]
                if process["returncode"] != 0 or not observed["complete"] or len(census_lines) != 1:
                    raise ValueError("Diagnostic workload did not complete")
                census = json.loads(census_lines[0])
                if census["overflow"]:
                    raise ValueError("Diagnostic census overflow")
                timing.seal(directory)
                report["runs"].append(dict(case=case, role=role, process=process, result=observed,
                                           active_profile_totals=profile, botanical_work=census))
                compare.write(output / "report.json", report)
                print("completed", case, role, "visits", census["counts"]["visits"], flush=True)
            if references[0] != references[1]:
                raise ValueError("Diagnostic sources changed deterministic per-tick work")
        report["status"] = "passed"
    except BaseException as error:
        report.update(status="failed", error=str(error))
        raise
    finally:
        compare.write(output / "report.json", report)


if __name__ == "__main__":
    main()
