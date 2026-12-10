#!/usr/bin/env python3
"""Replay copied Step/gallery observations without treating them as acceptance."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess


def require(ok, why):
    if not ok:
        raise ValueError(why)


def read(root, evidence):
    plan = json.loads((evidence / "plan.json").read_text())
    require(plan["order"] == ["B", "C", "C", "B"], "Balanced order differs")
    arms = []
    image_hashes = set()
    for ordinal, arm in enumerate(plan["order"]):
        path = evidence / f"{ordinal:02d}-{arm}" / "result.json"
        data = json.loads(path.read_text())
        process = json.loads((path.parent / "process/process.json").read_text())
        require(data["source"] == plan["baseline" if arm == "B" else "candidate"], "Source drift")
        require(len(data["rows"]) == 257 and data["checks"] == 778
                and not data["failures"] and data["natural_shutdown"]
                and data["source_unchanged"], "Incomplete observation")
        require(process["returncode"] == 0 and process["script_errors"] == 0
                and process["engine_errors"] == 0, "Process failure")
        require(data["native_sha256"] == "4972dd5a2addc801bf7fe35f35e168ca23aa9aa5bbe3e8faa56d1849d560bf0c"
                and data["engine"]["hash"] == "5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88"
                and data["display"] != "headless", "Original runtime or graphical display differs")
        require(hashlib.sha256((path.parent / "process/process.log").read_bytes()).hexdigest()
                == process["log_sha256"], "Process log changed")
        for name, digest in data["source_sha256"].items():
            if name == "res://tests/probe_step_gallery_boundary_006c.gd":
                require(digest == plan["observer_sha256"], "Observer drift")
                continue
            gitpath = "godot/" + name.removeprefix("res://")
            original = subprocess.run(["git", "show", data["source"] + ":" + gitpath],
                                      cwd=root, capture_output=True)
            require((digest == "absent" and original.returncode != 0)
                    or (original.returncode == 0 and hashlib.sha256(original.stdout).hexdigest() == digest),
                    "Executed source hash differs: " + name)
        for name in ("scripts/simulation_worker.gd", "scripts/shared_workbench.gd",
                     "tests/material_renaissance_002_test.gd", "tests/test_workbench_step_material_completion.gd"):
            raw = subprocess.check_output(["git", "show", plan["baseline"] + ":godot/" + name], cwd=root)
            require(data["source_sha256"]["res://" + name] == hashlib.sha256(raw).hexdigest(),
                    "Original authority or fixture changed")
        false_rows = []
        current_ticket_rows = []
        for index, row in enumerate(data["rows"]):
            require(row["index"] == index and row["before_tick"] == index
                    and row["tick"] == index + 1 and row["snapshot_tick"] == index + 1,
                    "Exact one-tick work differs")
            require(row["host_paused"] is True and row["step_pending"] is False
                    and row["uploaded_generation"] == row["generation"]
                    and row["uploaded_revision"] == row["revision"] == row["simulation_revision"],
                    "Completed authoritative image fence differs")
            require(row["gallery_boundary"] == (row["host_paused"] and row["paint_paused"]),
                    "Original gallery predicate differs")
            if not row["gallery_boundary"]:
                false_rows.append(row)
                proof = row["completion_ready"]
                if proof:
                    require(proof["publication_serial"] == row["snapshot_serial"]
                            and proof["tick"] == row["tick"] and proof["generation"] == row["generation"],
                            "Present completion ticket belongs to another publication")
                    require(row["disposition"]["state"] == "completed"
                            and row["disposition"]["reason"] == "healthy_publication", "Completion disposition differs")
                    current_ticket_rows.append(row)
        require(len(false_rows) == data["gallery_predicate_false_count"], "False count differs")
        require(data["before_images"]["image_sha256"] == data["after_images"]["image_sha256"],
                "Static image changed")
        image_hashes.add(data["before_images"]["image_sha256"])
        require(data["eventual_pause"]["paint_paused"] and data["eventual_pause"]["tick"] == 257,
                "Eventual original pause introduces new native work")
        arms.append({"ordinal": ordinal, "source_arm": arm, "source": data["source"],
                     "checks": data["checks"], "steps": len(data["rows"]),
                     "gallery_predicate_false_count": len(false_rows),
                     "false_rows_with_current_completion_ticket": len(current_ticket_rows),
                     "false_rows_without_current_completion_ticket": len(false_rows) - len(current_ticket_rows),
                     "terminal_predicate": data["terminal_boundary"]["gallery_boundary"],
                     "eventual_pause": data["eventual_pause"],
                     "first_false_witness": false_rows[0] if false_rows else None,
                     "result_sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
                     "process": process, "source_sha256": data["source_sha256"]})
    require(len(image_hashes) == 1, "Different static input between sources")
    missing_tickets = sum(x["false_rows_without_current_completion_ticket"] for x in arms)
    return {"schema": "cybersand.006c.parent-step-gallery-review.v1",
            "status": "REPRODUCED_ON_BASELINE_AND_CANDIDATE", "original_acceptance": False,
            "performance_claim": False, "checks": sum(x["checks"] for x in arms),
            "steps": sum(x["steps"] for x in arms), "observer_sha256": plan["observer_sha256"],
            "arms": arms,
            "inference": "The original immediate gallery predicate can be false after an acknowledged exact Step on untouched B and on 006C while the authoritative material image is present. This establishes a preexisting interface window. Hosted original failure lacks instantaneous booleans, so exact causal identity is not proven.",
            "ticket_scope": f"{missing_tickets} false-predicate observations lack a current completion ticket. Their retained older dispositions are not evidence for the current Step; no pathway or cause is assigned to those rows.",
            "authority_preserved": "Worker, Shared Workbench, original Step and original gallery files equal B; no new native calls or acknowledgement/pause/scheduling modifications.",
            "dependency_owner": "006B / combined 007", "production_correction_in_this_mission": False}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, required=True)
    parser.add_argument("--evidence", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    result = read(args.root, args.evidence)
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps({"status": result["status"], "checks": result["checks"], "steps": result["steps"]}))
