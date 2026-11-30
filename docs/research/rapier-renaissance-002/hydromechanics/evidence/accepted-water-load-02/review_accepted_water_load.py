#!/usr/bin/env python3
"""Reduce one accepted application journal record against the legacy load model.

This is a source-based explanation, not component instrumentation or a new run.
It preserves the original journal line and labels the required Water-face state
as an assumption because the application journal does not capture those cells.
"""
from __future__ import annotations
import argparse, datetime, hashlib, json, pathlib, re, struct, subprocess

MAIN = "2e8d81dd9510657e537e52a6e9e493e9576bf89c"
HERE = pathlib.Path(__file__).resolve().parent
PATHS = ["godot/native_extension/cyber_native_cell_world.cpp",
         "godot/native_extension/workbench_granular_coupling.inc",
         "godot/scripts/physical_actor_catalog.gd", "godot/scripts/physical_actor_rig.gd",
         "godot/scripts/workbench_physics_bridge.gd", "godot/scripts/workbench_water_comparison_scenes.gd",
         "native/src/world_wave.inc", "native/src/world.cpp", "native/include/cybersand/material.hpp"]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=pathlib.Path, default=HERE.parents[2])
    parser.add_argument("--journal", type=pathlib.Path, required=True)
    parser.add_argument("--step", type=int, required=True)
    parser.add_argument("--output", type=pathlib.Path, required=True)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=False)
    selected = None
    with args.journal.open("rb") as stream:
        for line in stream:
            try:
                value = json.loads(line)
            except json.JSONDecodeError:
                continue
            if value.get("event") == "sample" and value.get("cycle") == 0 and value.get("row", {}).get("step") == args.step:
                selected = line
                break
    if selected is None:
        raise ValueError("The requested original application record was not found")
    record = json.loads(selected)
    sources = {path: subprocess.check_output(["git", "show", MAIN + ":" + path], cwd=args.repo) for path in PATHS}
    text = {pathlib.Path(path).name: data.decode() for path, data in sources.items()}
    native = text["cyber_native_cell_world.cpp"]
    boundary = float(re.search(r'kBodyBoundaryPressureImpulse = ([\d.]+);', native)[1])
    contact = float(re.search(r'kBodyPixelContactImpulse = ([\d.]+);', native)[1])
    gameplay = native.split("void CyberNativeCellWorld::select_gameplay_water", 1)[1].split("Dictionary CyberNativeCellWorld::gameplay_water_options", 1)[0]
    substeps = int(re.search(r'wave.substeps = (\d+);', gameplay)[1])
    barrel = text["physical_actor_catalog.gd"].split("if rig_id == PASSIVE_BARREL:", 1)[1].split("if not has_rig", 1)[0]
    size = re.search(r'"size":Vector2\(([\d.]+),([\d.]+)\)', barrel)
    width, height = float(size[1]), float(size[2])
    density = float(re.search(r'\{"water", MaterialState::Liquid, ([\d\']+),', text["material.hpp"])[1].replace("'", ""))
    expected_boundary = width * boundary * density / 1000
    expected_contacts = width * substeps * contact * density / 1000
    expected = expected_boundary + expected_contacts
    binary32 = struct.unpack("f", struct.pack("f", expected))[0]
    row = record["row"]
    response = row["native_response"]
    checks = [
        {"id": "accepted_associated_response", "passed": response["accepted"] and response["associated_with_observed_snapshot"]},
        {"id": "four_bodies", "passed": len(response["bodies"]) == 4 and len(row["body_states"]) == 4},
        {"id": "source_records_top_water_load", "passed": "press_body(body, 0, 1," in text["world_wave.inc"]},
        {"id": "source_explicitly_wakes_nonzero_response", "passed": "BODY_STATE_SLEEPING, false" in text["workbench_physics_bridge.gd"]},
    ]
    for body in response["bodies"]:
        checks.append({"id": "body_" + str(body["id"]) + "_response_matches_closed_form_binary32_with_json_precision",
                       "passed": body["impulse"][0] == 0.0 and abs(body["impulse"][1] - binary32) < 1e-12
                                 and struct.pack("f", body["impulse"][1]) == struct.pack("f", binary32)
                                 and body["torque"] == 0.0
                                 and body["correction"] == [0.0, 0.0] and body["age"] == 0})
    for body in row["body_states"]:
        checks.append({"id": "body_" + str(body["slot"]) + "_reported_awake", "passed": body["reported_sleeping"] is False})
    result = {"schema": "rr002.accepted-water-load-review.v1", "classification": "independent source derivation and existing application record reduction",
        "source_commit": MAIN, "recorded_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "original_journal": str(args.journal), "selected_step": args.step,
        "original_line_sha256": hashlib.sha256(selected).hexdigest(),
        "source_sha256": {path: hashlib.sha256(data).hexdigest() for path, data in sources.items()},
        "apparatus_sha256": hashlib.sha256(pathlib.Path(__file__).read_bytes()).hexdigest(),
        "source_values": {"barrel_width": width, "barrel_height": height, "water_density": density,
                          "boundary_gain": boundary, "contact_gain": contact, "wave_substeps": substeps},
        "conditional_prediction": {"boundary_downward_impulse": expected_boundary,
                                   "wave_contact_downward_impulse": expected_contacts,
                                   "combined_downward_impulse": expected, "combined_binary32": binary32},
        "comparison_precision": "Godot journal decimal formatting rounds binary64 text; require the same reconstructed binary32 and absolute decimal error below1e-12",
        "assumptions_not_instrumented_here": ["All eight top faces touch full Water",
            "Wet side loading cancels and the bottom abuts the hard basin floor rather than Water",
            "Other recorded displacement/contact/spray terms have no net impulse in this state"],
        "observed": {"step": row["step"], "native_contacts": row["native_contacts"],
                     "native_displaced": row["native_displaced"], "native_unresolved": row["native_unresolved"],
                     "body_states": row["body_states"], "native_response": response},
        "interpretation": "The source-derived legacy boundary/contact load exactly matches all four recorded total impulses; individual components require a diagnostic capture. Repeated accepted nonzero loads explicitly wake the bodies. This is not donor Archimedean buoyancy or a demonstrated Rapier sleeping defect.",
        "assertions": len(checks), "all_passed": all(c["passed"] for c in checks), "checks": checks}
    (args.output / "accepted-water-load-review.json").write_text(json.dumps(result, indent=2, sort_keys=True) + "\n")
    (args.output / "original-journal-line.jsonl").write_bytes(selected)
    (args.output / "review_accepted_water_load.py").write_bytes(pathlib.Path(__file__).read_bytes())
    print(json.dumps({"assertions": len(checks), "all_passed": result["all_passed"], "prediction": result["conditional_prediction"]}))
    return 0 if result["all_passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
