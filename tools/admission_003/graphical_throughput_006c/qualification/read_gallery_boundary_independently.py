#!/usr/bin/env python3
"""Independent replay of the frozen ordinary Step/gallery boundary diagnostic."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import subprocess

B = "cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f"
C = "a230893d240f0994f1eb0e0621688e40d21341d7"
PROBE = "05fbb4cd14d161139ed33a9873eda6dba7bc59c6b9f3917c14c96c47fd737cb5"
NATIVE = "4972dd5a2addc801bf7fe35f35e168ca23aa9aa5bbe3e8faa56d1849d560bf0c"
PROTECTED = {
    "scripts/simulation_worker.gd": "03481a9e2a1cf2f8cf7c451b8912dd16409aaeb83edbec4d2ce6f3e8031ac4e7",
    "scripts/shared_workbench.gd": "1f28dda04fc3fd331a6cf1020049fcc331ba509b220df6243ff329ccdf9d3ae3",
    "tests/material_renaissance_002_test.gd": "e33ba973dd55030cf9c45ddbb45686549162a2e5fb1b97db300ab43fe0d0a917",
    "tests/test_workbench_step_material_completion.gd": "3bf92bdc00692c30e3bf7dec29ecb90b6adb942e8be50c4c981b8ced471175f5",
}
EXTRA = ("scripts/main.gd", "scripts/vapour_source_certificate.gd", "scripts/exact_material_upload.gd",
         "scripts/emission_presentation_reuse.gd", "tests/probe_step_gallery_boundary_006c.gd")


def need(value, message):
    if not value:
        raise ValueError(message)


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def git_bytes(root, source, path):
    result = subprocess.run(["git", "show", source + ":godot/" + path], cwd=root, capture_output=True)
    return result.stdout if result.returncode == 0 else None


def replay(root, evidence):
    plan = json.loads((evidence / "plan.json").read_text())
    need(plan["baseline"] == B and plan["candidate"] == C and plan["order"] == ["B", "C", "C", "B"]
         and plan["observer_sha256"] == PROBE and plan["steps_per_process"] == 257, "Unknown diagnostic source or population")
    probe = git_bytes(root, C, "tests/probe_step_gallery_boundary_006c.gd")
    need(probe is not None and hashlib.sha256(probe).hexdigest() == PROBE, "Frozen probe source unavailable")
    launches = json.loads((evidence / "launches.json").read_text())
    need(len(launches) == 4, "Launch population differs")
    arm_results = []
    image_identities = []
    last_end = 0
    for ordinal, arm in enumerate(plan["order"]):
        folder = evidence / f"{ordinal:02d}-{arm}"
        source = B if arm == "B" else C
        data = json.loads((folder / "result.json").read_text())
        launch = json.loads((folder / "launch.json").read_text())
        process = json.loads((folder / "process/process.json").read_text())
        log = (folder / "process/process.log").read_bytes()
        whole_launch = launches[ordinal]
        need(all(whole_launch[k] == v for k, v in launch.items()), "Launch receipts disagree")
        need(whole_launch["returncode"] == 0 and last_end <= whole_launch["started_epoch"] < whole_launch["completed_epoch"],
             "Runs overlap or fail")
        last_end = whole_launch["completed_epoch"]
        need(launch["arm"] == arm and launch["source"] == source and data["source"] == source, "Source arm differs")
        selectors = launch["selectors"]
        for name in ("CYBERSAND_EXACT_MATERIAL_UPLOAD", "CYBERSAND_EXPERIMENTAL_EMISSION_REUSE",
                     "CYBERSAND_VAPOUR_NATIVE_SCAN", "CYBERSAND_EMISSION_REUSE_TRACE"):
            need(selectors[name] == ("0" if arm == "B" else "1"), "Source-arm selector differs")
        need(selectors["CYBERSAND_PALETTE_STATIC_REGION_CACHE"] == "0" and selectors["CYBERSAND_SOURCE_REVISION"] == source,
             "Regional default or source selector differs")
        need(data["schema"] == "cybersand.006c.step-gallery-boundary.v1" and data["original_acceptance"] is False
             and data["natural_shutdown"] is True and data["source_unchanged"] is True
             and data["checks"] == 778 and data["failures"] == [] and data["steps"] == 257 and len(data["rows"]) == 257,
             "Incomplete or misclassified diagnostic")
        need(data["native_sha256"] == NATIVE and data["engine"]["hash"] == "5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88"
             and data["engine"]["string"] == "4.7-stable (official)" and data["display"] == "X11", "Runtime differs")
        need(process["returncode"] == 0 and process["script_errors"] == process["engine_errors"] == 0
             and process["physical_gpu"] is False and process["log_bytes"] == len(log)
             and process["log_sha256"] == hashlib.sha256(log).hexdigest(), "Process evidence differs")
        need(log.count(b"Godot Engine v4.7.stable.official.5b4e0cb0f - https://godotengine.org") == 1
             and b"llvmpipe" in log and b"SCRIPT ERROR:" not in log and b"ERROR:" not in log, "Actual graphical runtime log differs")
        need(process["command"] == launch["command"][launch["command"].index("--") + 1:]
             and "--headless" not in process["command"], "Executed command differs")
        terminals = [json.loads(line[len("STEP_GALLERY_BOUNDARY_006C "):]) for line in log.decode().splitlines()
                     if line.startswith("STEP_GALLERY_BOUNDARY_006C ")]
        need(len(terminals) == 1, "Terminal missing or duplicated")
        need(all(terminals[0][key] == data[key] for key in ("checks", "failures", "steps", "gallery_predicate_false_count", "terminal_boundary")),
             "Stdout and artifact terminal differ")
        hashes = data["source_sha256"]
        need(set(hashes) == {"res://" + p for p in (*PROTECTED, *EXTRA)}, "Executed source inventory differs")
        for path, expected in PROTECTED.items():
            need(hashes["res://" + path] == expected, "Protected executed source differs")
            for commit in (B, C):
                need(hashlib.sha256(git_bytes(root, commit, path)).hexdigest() == expected, "Protected Git source differs")
        for path in EXTRA:
            if path.endswith("probe_step_gallery_boundary_006c.gd"):
                need(hashes["res://" + path] == PROBE, "External diagnostic differs")
                continue
            content = git_bytes(root, source, path)
            need(hashes["res://" + path] == ("absent" if content is None else hashlib.sha256(content).hexdigest()), "Production source differs")
        false_rows = []
        joined = 0
        previous_time = 0
        for i, row in enumerate(data["rows"]):
            need(row["index"] == row["before_tick"] == i and row["tick"] == row["snapshot_tick"] == i + 1,
                 "Exact native Step count differs")
            need(row["host_paused"] is True and row["step_pending"] is False and row["generation"] == row["uploaded_generation"] == 3
                 and row["revision"] == row["simulation_revision"] == row["uploaded_revision"] == 3 and row["uploaded_serial"] == 3,
                 "Authoritative generation/revision fence differs")
            need(previous_time < row["time_usec"] and 0 < row["native_started_usec"] <= row["native_completed_usec"] <= row["time_usec"],
                 "Native completion or observation ordering differs")
            previous_time = row["time_usec"]
            need(row["gallery_boundary"] == (row["host_paused"] and row["paint_paused"]), "Original predicate differs")
            if row["gallery_boundary"]:
                continue
            false_rows.append(row)
            need(row["paint_paused"] is False and row["snapshot_paused"] is False, "False-boundary witness differs")
            ticket = row["completion_ready"]
            if ticket:
                need(ticket["generation"] == row["generation"] and ticket["publication_serial"] == row["snapshot_serial"]
                     and ticket["tick"] == row["tick"] and ticket["serial"] == i + 1,
                     "Current ticket does not join the acknowledged publication")
                need(row["disposition"]["state"] == "completed" and row["disposition"]["reason"] == "healthy_publication"
                     and row["disposition"]["serial"] == ticket["serial"], "Joined completion disposition differs")
                joined += 1
        need(data["terminal_boundary"] == data["rows"][-1] and len(false_rows) == data["gallery_predicate_false_count"], "Boundary summary differs")
        for label, tick in (("before_images", 0), ("after_images", 257)):
            image = data[label]
            need(image["tick"] == tick and image["generation"] == image["uploaded_generation"] == 3
                 and image["render_serial"] == image["uploaded_serial"] == 3
                 and image["image_sha256"] == image["current_sha256"] and image["step_pending"] is False,
                 "Material-image endpoint differs")
            image_identities.append((image["image_sha256"], image["current_sha256"], image["previous_sha256"]))
        need(data["eventual_pause"]["paint_paused"] is True and data["eventual_pause"]["tick"] == 257, "Diagnostic pause executes additional work")
        arm_results.append({"ordinal": ordinal, "arm": arm, "source": source, "checks": 778, "steps": 257,
                            "false_predicates": len(false_rows), "joined_current_tickets": joined,
                            "without_current_ticket": len(false_rows) - joined,
                            "eventual_pause": data["eventual_pause"], "terminal_boundary": data["terminal_boundary"],
                            "result_sha256": digest(folder / "result.json"), "launch_sha256": digest(folder / "launch.json"),
                            "process_sha256": digest(folder / "process/process.json"), "log_sha256": process["log_sha256"]})
    need(len(set(image_identities)) == 1, "Static material histories differ between sources")
    return {"schema": "cybersand.006c.independent-step-gallery-review.v1", "status": "REPRODUCED_ON_UNTOUCHED_B_AND_C",
            "checks": 3112, "native_steps": 1028, "original_acceptance": False, "performance_claim": False,
            "protected_sources": PROTECTED, "observer_sha256": PROBE, "native_sha256": NATIVE,
            "arms": arm_results, "total_false_predicates": sum(x["false_predicates"] for x in arm_results),
            "current_ticket_false_rows": sum(x["joined_current_tickets"] for x in arm_results),
            "no_current_ticket_false_rows": sum(x["without_current_ticket"] for x in arm_results),
            "shared_image_histories": image_identities[0],
            "scope": "Read-only 512x512 static ordinary Workbench. All Steps retain original publication authority. CPU material-image digests exist at endpoints; original image-current fences are asserted per Step. This diagnostic does not perform per-Step GPU readbacks or compare full physical 8-byte Cells.",
            "causal_limit": "A compatible original immediate paused-boundary window exists twice on untouched B and twice on C. The hosted default failure did not record its instantaneous Boolean values; this does not prove identical hosted causation or repair the failed acceptance result.",
            "ticket_limit": "Eleven false-predicate rows lack a current completion-ready ticket. Their retained older dispositions are not assigned to the current Step; pathway/cause remains unknown.",
            "dependency_owner": "006B / combined 007; no acknowledgement, pause, native scheduling or original assertion modification in 006C"}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, required=True)
    parser.add_argument("--evidence", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    result = replay(args.root.resolve(), args.evidence.resolve())
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps({k: result[k] for k in ("status", "native_steps", "total_false_predicates", "current_ticket_false_rows", "no_current_ticket_false_rows")}))
