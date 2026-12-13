#!/usr/bin/env python3
"""Summarize retained native scenario censuses without promoting presence to proof."""
from __future__ import annotations

import csv
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LAB = ROOT / "docs/operations/material-interaction-gameplay-laboratory-001"


def family(material: int, kernel: str) -> str:
    if material in (0, 10):
        return "Empty or reserved"
    if material >= 167:
        return "Megaflora"
    if 161 <= material <= 166:
        return "Artistic and living laboratory mechanisms"
    if material == 15 or 157 <= material <= 160:
        return "Cellular critters"
    if material in (11, 18, 19) or 150 <= material <= 156:
        return "Legacy flora and spores"
    if 141 <= material <= 149:
        return "Programmable and signalling matter"
    if material in (135, 136, 137):
        return "Resin and sorption"
    if material in (4, 6, 22, 34, 132, 133):
        return "Gases, steam and ignition"
    if material in (3, 8, 9, 12, 16, 20, 21, 24, 30, 32, 33, 36, 37):
        return "Liquids and discrete phase materials"
    if material in (2, 13, 14, 23, 25, 26, 27, 29, 134, 138, 139, 140):
        return "Granular matter and movable Stone"
    if material in (5, 17):
        return "Sources and propelled cells"
    if kernel == "Combustible":
        return "Combustible structures"
    return "Fixed architectural and geological matter"


def main() -> None:
    path = LAB / "catalogue-inventory.csv"
    rows = list(csv.DictReader(path.open(encoding="utf-8", newline="")))
    expected_ids = list(range(198))
    if [int(row["id"]) for row in rows] != expected_ids:
        raise ValueError("Expected the independently inspected 198-slot catalogue")
    files = [
        "physical-native-v1.json", "physical-native-v2.json",
        "reactive-native-observations.json",
        "living-native-v3-intervention.json", "living-native-v3-control.json",
    ]
    evidence = []
    scenes: dict[str, dict] = {}
    for filename in files:
        source = LAB / "evidence" / filename
        raw = source.read_bytes()
        report = json.loads(raw)
        evidence.append({"file": "evidence/" + filename,
                         "sha256": hashlib.sha256(raw).hexdigest()})
        for trial in report["trials"]:
            scene = trial.get("scene", trial.get("id", trial.get("scenario_id")))
            # The final Sorting Works is recipe2. Earlier route failures stay
            # in its historical evidence, not in this current-recipe census.
            if filename == "physical-native-v1.json" and scene != "mig001_flooded_quarry":
                continue
            initial = {int(k): int(v) for k, v in trial["samples"][0]["counts"].items()}
            entry = scenes.setdefault(scene, {"initial_counts": initial,
                                              "present_at_frontiers": set(),
                                              "population_changed": set(),
                                              "completed_trials": 0,
                                              "evidence_files": set()})
            if entry["initial_counts"] != initial:
                raise ValueError("Starting material population differs for " + scene)
            entry["completed_trials"] += 1
            entry["evidence_files"].add("evidence/" + filename)
            for sample in trial["samples"]:
                counts = {int(k): int(v) for k, v in sample["counts"].items()}
                entry["present_at_frontiers"].update(k for k, v in counts.items() if v > 0)
                entry["population_changed"].update(
                    k for k in set(initial) | set(counts)
                    if counts.get(k, 0) != initial.get(k, 0))
    groups: dict[str, dict] = {}
    new_fields = ["family", "observed_initial_scenes", "observed_frontier_scenes",
                  "population_changed_in_scenes"]
    for row in rows:
        material = int(row["id"])
        group = family(material, row["kernel_name"])
        initial_scenes = sorted(k for k, v in scenes.items()
                                if v["initial_counts"].get(material, 0) > 0)
        observed_scenes = sorted(k for k, v in scenes.items()
                                 if material in v["present_at_frontiers"])
        changed_scenes = sorted(k for k, v in scenes.items()
                                if material in v["population_changed"])
        row.update(family=group, observed_initial_scenes=";".join(initial_scenes),
                   observed_frontier_scenes=";".join(observed_scenes),
                   population_changed_in_scenes=";".join(changed_scenes),
                   lab_runtime_interaction_status=("empty_or_reserved" if material in (0, 10)
                       else "native_scenario_presence_observed" if observed_scenes
                       else "not_observed_in_these_six_scenarios"))
        if material in (0, 10):
            continue
        g = groups.setdefault(group, {"valid_nonempty_ids": [], "initially_present_ids": [],
                                      "observed_at_frontier_ids": [], "unobserved_ids": []})
        g["valid_nonempty_ids"].append(material)
        if initial_scenes:
            g["initially_present_ids"].append(material)
        g["observed_at_frontier_ids" if observed_scenes else "unobserved_ids"].append(material)
    fields = [k for k in rows[0] if k not in new_fields] + new_fields
    with path.open("w", encoding="utf-8", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=fields, lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)
    serial_scenes = {}
    for name, value in sorted(scenes.items()):
        serial_scenes[name] = {k: sorted(v) if isinstance(v, set) else v for k, v in value.items()}
    result = {
        "schema": "cybersand-material-gameplay-census-coverage-v1",
        "catalogue": {"allocated_slots": 198, "reserved_id": 10,
                      "valid_including_empty": 197, "valid_nonempty": 196},
        "scope": "Presence and population changes in retained native diagnostic observations of the six authored environments. Application framebuffer evidence is separate.",
        "not_claimed": ["individual behavior qualification from presence",
                        "a causal reaction from population change alone",
                        "complete pairwise coverage", "unobserved capabilities are absent"],
        "population_change_caveat": "Explicit PAINT interventions can remove or add materials; a changed census is not by itself evidence of a simulated reaction.",
        "quarry_source_note": "Physical provider revisions changed Sorting Works geometry and metadata. Quarry geometry remains the originally observed recipe; its retained native censuses are identified by their original source hash.",
        "source_records": evidence, "families": groups, "scenes": serial_scenes,
    }
    (LAB / "coverage-register.json").write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"scenes": len(scenes), "families": len(groups),
                      "native_trials_in_current_census": sum(v["completed_trials"] for v in scenes.values()),
                      "nonempty_initial_ids": sum(len(v["initially_present_ids"]) for v in groups.values()),
                      "nonempty_observed_ids": sum(len(v["observed_at_frontier_ids"]) for v in groups.values()),
                      "nonempty_unobserved_ids": sum(len(v["unobserved_ids"]) for v in groups.values())}))


if __name__ == "__main__":
    main()
