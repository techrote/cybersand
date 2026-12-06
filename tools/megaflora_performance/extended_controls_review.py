#!/usr/bin/env python3
"""Independently verify separately budgeted largest-forest control observations."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path

import compare
import delivery_contract as custody
import extended_controls as protocol
import extended_window
import maturity_witness
import recovery_protocols_review as recovery_review
import review
import timing


def require(condition, message):
    if not condition:
        raise ValueError("extended controls review: " + message)


def inspect(path, repository, apparatus_ref):
    report = json.loads(path.read_text())
    base = path.parent
    reg = report["registration"]
    population = reg.get("population", protocol.ORIGINAL_POPULATION)
    expected_workers = protocol.required_workers(population)
    selected_apparatus = protocol.apparatus(population)
    require(report["schema"] == protocol.schema("comparison", population)
            and report["status"] == "executed-pending-independent-review"
            and report["control"] == protocol.CONTROL
            and reg == protocol.registration(reg["workers"], reg["blocks"], population)
            and reg["blocks"] in (1, 2), "extended registration differs")
    controller = json.loads((base / "execution-inputs.json").read_text())
    require(controller["report_sha256"] == compare.digest(path) and controller["apparatus_ref"] == apparatus_ref,
            "extended controller identity differs")
    require(controller["candidate_source"] == report["candidate"] and controller["control_source"] == protocol.CONTROL,
            "extended controller source join differs")
    expected_controller_inputs = {selected_apparatus.as_posix(), "native/bench/megaflora_scale.cpp",
            *["tools/megaflora_performance/" + name for name in
              ("extended_controls.py", "extended_controls_review.py", "extended_window.py", "recovery_protocols.py",
               "maturity_witness.py", "compare.py", "timing.py")]}
    require(len(controller["execution_inputs"]) == len(expected_controller_inputs)
            and {entry["path"] for entry in controller["execution_inputs"]} == expected_controller_inputs,
            "extended controller input population differs")
    for entry in controller["execution_inputs"]:
        raw = (base / "execution-inputs" / entry["path"]).read_bytes()
        require(len(raw) == entry["bytes"] and hashlib.sha256(raw).hexdigest() == entry["sha256"]
                and raw == custody.git(repository, "show", apparatus_ref + ":" + entry["path"]), "controller bytes differ from committed observer")
    sources = report["source_inputs"]
    app = selected_apparatus.as_posix()
    original = "native/bench/megaflora_scale.cpp"
    app_sha = hashlib.sha256(custody.git(repository, "show", apparatus_ref + ":" + app)).hexdigest()
    parent = custody.git(repository, "show", protocol.CONTROL + ":" + original)
    dependency = {original: hashlib.sha256(parent).hexdigest()}
    require(sources["apparatus_path"] == app and sources["apparatus_sha256"] == app_sha
            and report["additional_apparatus_inputs"] == dependency, "original apparatus dependency changed")
    for role, source in (("control", protocol.CONTROL), ("candidate", report["candidate"])):
        row, build = sources[role], report["builds"][role]
        expected = review.committed_inputs(repository, source)
        require(row["commit"] == source and row["dirty"] is False and row["inputs"] == expected
                and row["native_inputs_sha256"] == hashlib.sha256(json.dumps(expected, sort_keys=True).encode()).hexdigest()
                and row["tree"] == custody.git(repository, "rev-parse", source + "^{tree}").decode().strip(), "source-bound native inputs differ")
        require(custody.git(repository, "show", source + ":" + original) == parent, "candidate changes original scale apparatus")
        require(build["source"] == row and build["apparatus"] == app and build["apparatus_sha256"] == app_sha
                and build["additional_apparatus_inputs"] == dependency
                and len(build["processes"]) == len(compare.CORE) + 1
                and all(custody.successful(p) for p in build["processes"]), "extended build custody differs")
        for process in build["processes"]:
            require(compare.digest(base / "build" / role / Path(process["log"]).name) == process["log_sha256"], "original build log changed")
        staged = base / "sources" / role
        require(compare.native_inputs(staged) == expected and (staged / original).read_bytes() == parent
                and compare.digest(staged / app) == app_sha, "retained compiled source snapshot differs")
    for key in ("compiler", "flags", "sanitizers", "static_msvc_runtime"):
        require(report["builds"]["control"][key] == report["builds"]["candidate"][key], "matched compiler configuration changed")
    require([g["workers"] for g in report["groups"]] == reg["workers"], "worker group missing or duplicated")
    groups, complete_control, complete_candidate = [], 0, 0
    for group in report["groups"]:
        workers = group["workers"]
        expected_order = [role for block in range(reg["blocks"]) for role in
                          (("control", "candidate", "candidate", "control") if block % 2 == 0 else
                           ("candidate", "control", "control", "candidate"))]
        require([r["role"] for r in group["runs"]] == expected_order
                and [r["sequence"] for r in group["runs"]] == list(range(len(expected_order))), "balanced extended population changed")
        rebuilt, work, descriptions = [], [], []
        for run in group["runs"]:
            role, sequence = run["role"], run["sequence"]
            expected_path = f"runs/w{workers}/{sequence}-{role}/{protocol.CASE}"
            require(run["directory"] == expected_path, "extended directory differs")
            directory = base / expected_path
            process = run["process"]
            require(process["command"][2:] == [sources[role]["commit"], str(workers)]
                    and process["command"][0] == recovery_review.linked_output(report["builds"][role])
                    and process["timeout_seconds"] == 4200
                    and compare.digest(base / f"w{workers}-{sequence}-{role}.log") == process["log_sha256"], "native execution identity differs")
            executable = base / "build" / role / Path(process["command"][0]).name
            require(compare.digest(executable) == report["builds"][role]["binary_sha256"], "native executable bytes differ")
            native_reg = json.loads((directory.parent / "supplementary-contract.json").read_text())
            namespace = "material-closure-004" if population == protocol.ORIGINAL_POPULATION else "megaflora-008"
            expected_native_reg = {"schema": f"cybersand.{namespace}.extended-control.v1", "case": protocol.CASE,
                    "ticks": 32768, "workers": workers, "original_native_budget_seconds": 600,
                    "supplementary_native_budget_seconds": 3600, "original_requirement_changed": False,
                    "owner_adjudication_required": True}
            if population == protocol.COMPLETE_POPULATION:
                expected_native_reg["registered_workers"] = expected_workers
            require(native_reg == expected_native_reg, "native registration differs")
            inventory = recovery_review.inventory(directory, "raw-inventory.json")
            require(set(inventory) == {"ticks.csv", "snapshots.jsonl", "events.jsonl"}, "original raw output population differs")
            result = extended_window.analyze_extended(directory)
            # The directory changes when an archive is independently extracted;
            # compare every scientific field and keep that path contextual only.
            reported = {k: v for k, v in run["result"].items() if k != "directory"}
            require({k: v for k, v in result.items() if k != "directory"} == reported, "summary differs from raw integer timing reduction")
            summary = result.get("summary", {})
            if summary:
                require(summary["source_label"] == sources[role]["commit"] and summary["case"] == protocol.CASE
                        and summary["configured_workers"] == workers and summary["planned_ticks"] == 32768
                        and summary["width"] == 8192 and summary["height"] == 1024 and summary["native_budget_seconds"] == 3600,
                        "native workload or identity changed")
            rows = maturity_witness.work_rows(directory)
            complete = bool(result.get("complete") and custody.successful(process))
            if complete:
                require(len(rows) == 32768, "complete execution lacks full semantic interval")
                complete_control += role == "control"
                complete_candidate += role == "candidate"
            work.append(maturity_witness.semantic_rows(rows))
            rebuilt.append({**run, "result": result})
            descriptions.append({"role": role, "sequence": sequence, "complete": complete,
                                 "completed_ticks": len(rows), "native_seconds": result.get("all", {}).get("native_seconds"),
                                 "observed_workers": sorted({int(row["observed_workers"]) for row in rows}),
                                 "all": result.get("all"), "active": result.get("active"), "rest": result.get("rest"),
                                 "process_wall_seconds": process["wall_seconds"],
                                 "peak_process_rss_bytes": process.get("peak_process_rss_bytes")})
        comparison = timing.compare_group(rebuilt)
        exact = all(len(rows) == 32768 and rows == work[0] for rows in work)
        require(not comparison["qualified_comparison"] or exact, "complete extended work differs")
        candidates_under_original_budget = all(r["complete"] and r["native_seconds"] <= 600 for r in descriptions if r["role"] == "candidate")
        groups.append({"workers": workers, "complete_semantic_work_equal": exact,
                       "candidate_absolute_600_second_feasibility": candidates_under_original_budget,
                       "comparison": comparison, "runs": descriptions})
    complete = all(g["comparison"]["qualified_comparison"] for g in groups)
    return {"schema": protocol.schema("summary", population),
            "status": "PASS-SUPPLEMENT-ORIGINAL-CENSORING-RETAINED" if complete else "INCOMPLETE-ORIGINAL-CENSORING-RETAINED",
            "candidate_source": report["candidate"], "control_source": protocol.CONTROL,
            "reviewer_source_sha256": compare.digest(Path(__file__)),
            "apparatus_ref": apparatus_ref, "report_sha256": compare.digest(path), "hardware": report["hardware"],
            "registration": reg, "groups": groups, "completed_control_processes": complete_control,
            "completed_candidate_processes": complete_candidate, "all_extended_groups_complete": complete,
            "required_worker_population_complete": reg["workers"] == expected_workers,
            "candidate_absolute_600_second_feasibility": all(
                group["candidate_absolute_600_second_feasibility"] for group in groups),
            "original_requirement_identity": "matched-botanical-forest-8192x1024",
            "historical_original_requirement_outcome": "FAIL", "original_requirement_changed": False,
            "owner_adjudication_required": True, "original_600_second_control_results_replaced": False,
            "full_literal_equality_from_this_comparison": False, "physical_owner_acceptance": False}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--report", type=Path, required=True)
    parser.add_argument("--repository", type=Path, default=compare.ROOT)
    parser.add_argument("--apparatus-ref", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    require(not args.output.exists(), "independent output must be new")
    result = inspect(args.report.resolve(strict=True), args.repository.resolve(strict=True), args.apparatus_ref)
    compare.write(args.output, result)
    print(json.dumps({key: result[key] for key in ("status", "completed_control_processes", "original_requirement_changed")}))


if __name__ == "__main__":
    main()
