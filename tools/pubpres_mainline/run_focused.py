#!/usr/bin/env python3
"""Production-path spawn/profile and rendered retained-endpoint regression gates."""
from __future__ import annotations
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import common
import workshop_visibility

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/pubpres_final_recovery"))
from identity import driver_identity
from run_campaign import source_identity
from retained_runtime import validate_runtime
from run_regressions import stage_source, run, terminal_json
from run_focus import ENGINE_SHA256

CASES = (
    ("test_transport_profiles", "TRANSPORT_PROFILES: preset/roundtrip/inheritance/pair/minimum/extreme/invalid-preservation passed", False),
    ("test_transport_profile_reuse", "PUBPRES_TRANSPORT_REUSE_RESULT ", False),
    ("test_microscenarios", "MICROSCENARIOS:", False),
    ("test_ambient_perception", "AMBIENT_PERCEPTION ", False),
    ("test_ambient_publication_owner", "AMBIENT_PUBLICATION_OWNER ", False),
    ("verify_pubpres_owner_gameplay_rotation", "PUBPRES_OWNER_GAMEPLAY_ROTATION_OK", False),
    ("test_workbench_retained_water_hold", "PUBPRES_RETAINED_WATER_HOLD_RESULT ", False),
    ("test_workbench_retained_water_hold_native", "PUBPRES_RETAINED_WATER_NATIVE_RESULT ", True),
    ("test_workbench_continuous_actor_pick", "PUBPRES_CONTINUOUS_ACTOR_PICK_RESULT ", True),
    ("test_workbench_running_workshop", "WORKBENCH_WORKSHOP_VISIBILITY_RESULT ", True),
)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ("runtime", "engine", "output"):
        parser.add_argument("--" + key, required=True, type=Path)
    parser.add_argument("--source", type=Path, default=ROOT)
    args = parser.parse_args()
    root, engine, output = args.source.resolve(), args.engine.resolve(), args.output.resolve()
    common.require(root == ROOT and not output.exists(), "Use the exact committed helper and fresh evidence")
    source = source_identity(root)
    native = validate_runtime(root, source, args.runtime.resolve(), False)
    platform = common.platform_name()
    common.require(common.digest(engine) == ENGINE_SHA256[platform], "Official4.7 engine bytes differ")
    output.mkdir(parents=True)
    project = stage_source(root, source["source_commit"], output)
    common.install_runtime(root, args.runtime.resolve(), project, platform)
    shutil.copyfile(root / common.RAPIER[platform], project / common.RAPIER[platform].removeprefix("godot/"))
    loaded = common.observed_runtime(root, args.runtime.resolve(), project, platform)
    authored = {path.relative_to(project).as_posix(): common.digest(path) for path in project.rglob("*") if path.is_file()}
    report = {"schema": "pubpres-mainline-focused-v1", "source": source, "driver": driver_identity(),
              "native": native, "loaded_runtime": loaded, "engine_sha256": common.digest(engine),
              "selectors": common.SELECTORS, "outcomes": [], "complete": False,
              "physical_acceptance": "HOLD", "staged_input_files_sha256": authored,
              "scope": "Original transport/native and Ambient semantics, immutable owner/material ordering, mutation/concurrency controls, actual bounded recorder, historical retained endpoint and current foreground actor visibility; no physical monitor claim."}
    report["actor_presentation_coverage"] = {
        "ordinary_completed_physics": ["test_workbench_running_workshop"],
        "historical_material_history": ["test_workbench_retained_water_hold", "test_workbench_retained_water_hold_native",
                                        "test_workbench_continuous_actor_pick"],
    }
    def save(): common.write_json(output / "SUMMARY.json", report)
    save()
    clean = {key: value for key, value in os.environ.items() if not key.startswith(("CYBERSAND_", "WB_COMBINED_"))}
    for test, marker, graphical in (("import", "", False), *CASES):
        folder = output / test
        profile = output / (test + "-profile")
        profile.mkdir()
        env = common.selected_environment(dict(clean, APPDATA=str(profile), LOCALAPPDATA=str(profile),
            XDG_DATA_HOME=str(profile), XDG_CONFIG_HOME=str(profile), XDG_CACHE_HOME=str(profile),
            CYBERSAND_SOURCE_REVISION=source["source_commit"], CYBERSAND_RETAINED_WATER_NATIVE_OUTPUT=str(folder / "receipt.json"),
            CYBERSAND_WORKSHOP_VISIBILITY_OUTPUT=str(folder / "receipt.json"),
            CYBERSAND_WATER_COMPOSITION_OUTPUT=str(folder / "receipt.json")))
        command = [str(engine), "--path", str(project), "--audio-driver", "Dummy", "--render-thread", "safe"]
        if graphical:
            command += ["--rendering-method", "gl_compatibility", "--rendering-driver", "opengl3_angle" if platform == "windows" else "opengl3"]
        else:
            command += ["--headless"]
        command += ["--editor", "--import", "--quit"] if test == "import" else ["--script", "res://tests/" + test + ".gd"]
        row = run(command, env, folder, 600)
        row.update(test=test, graphical=graphical, valid=False)
        report["outcomes"].append(row)
        text = (folder / "stdout.log").read_text(encoding="utf-8", errors="replace")
        try:
            common.require(row["returncode"] == 0 and not row["timed_out"] and "ERROR:" not in text, "Owned fixture process failed")
            if "RESULT " in marker or test in ("test_ambient_perception", "test_ambient_publication_owner"):
                row["result"] = terminal_json(text, marker)
            elif marker:
                common.require(text.count(marker) == 1, "Original completion marker absent or repeated")
                if test == "test_microscenarios":
                    match = re.search(r"MICROSCENARIOS: (\d+) assertions; (\d+) failures", text)
                    common.require(match is not None and int(match[1]) > 0 and int(match[2]) == 0, "MicroScenario original assertions failed")
            if test == "test_ambient_perception":
                result = row["result"]
                native_evidence = result.get("evidence", {}).get("native", {})
                decisions = native_evidence.get("composed_decisions", [])
                common.require(result.get("failures") == [] and result.get("checks", 0) >= 130
                               and result.get("physical_trajectory_evidence") is False
                               and len(decisions) == 8
                               and native_evidence.get("native_tick", 0) > 0
                               and native_evidence.get("native_revision", 0) > 0
                               and native_evidence.get("sensor", {}).get("sample_tick") == native_evidence.get("native_tick")
                               and [value.get("actors") for value in native_evidence.get("benchmarks", [])] == [1, 4, 8]
                               and all(value.get("native_tick", 0) > 0
                                       and value.get("material_tick") == value.get("native_tick")
                                       for value in decisions),
                               "Original Ambient native material and complete composed-decision population must pass")
            elif test == "test_ambient_publication_owner":
                result = row["result"]
                evidence = result.get("evidence", {})
                final_owner = evidence.get("final", {})
                common.require(result.get("failures") == [] and result.get("checks", 0) >= 49
                               and evidence.get("native_simulation_executed") is False
                               and final_owner.get("available") is True
                               and final_owner.get("world_generation") == 5
                               and final_owner.get("owner_snapshot_serial") == 20
                               and final_owner.get("current_tick") == 2
                               and final_owner.get("sample_tick") == 2
                               and final_owner.get("publication_serial") == 3
                               and final_owner.get("cache_bytes") == 8192
                               and final_owner.get("owner_refusal") == ""
                               and final_owner.get("material_refusal") == "",
                               "Ambient owner/material ordering and refusal controls must complete without fabricated simulation")
            if test == "test_workbench_running_workshop":
                receipt = json.loads((folder / "receipt.json").read_bytes())
                common.require(row["result"] == receipt, "Workshop terminal/receipt differ")
                workshop_visibility.validate(receipt, source=source["source_commit"], engine=common.digest(engine),
                                            platform="Windows" if platform == "windows" else "X11", project=project)
                row.update(receipt=receipt, receipt_sha256=common.digest(folder / "receipt.json"))
            elif test == "test_workbench_continuous_actor_pick":
                receipt = json.loads((folder / "receipt.json").read_bytes())
                common.require(receipt.get("schema") == "pubpres-continuous-actor-pick-v1"
                               and receipt.get("source_revision") == source["source_commit"]
                               and receipt.get("engine_sha256") == common.digest(engine)
                               and receipt.get("failures") == [] and receipt.get("checks", 0) >= 22
                               and receipt.get("display") == ("Windows" if platform == "windows" else "X11")
                               and receipt.get("selected_owner_readback") == {"flight_pacing": True, "coupling_clock": True, "empty_effects": True},
                               "Mounted continuous actor picking receipt differs")
                common.require(receipt.get("input_hashes"), "Mounted picking source inventory is absent")
                for name, expected in receipt["input_hashes"].items():
                    common.require(name.startswith("res://") and common.digest(project / name.removeprefix("res://")) == expected,
                                   "Mounted continuous picking source input differs")
                records = receipt.get("records", [])
                labels = ["visible_continuous_edge", "opaque_member_pixel", "foreign_owner", "restored_original_owner"]
                baseline = receipt.get("input_physical_step", -1)
                common.require(type(baseline) is int and baseline > 0
                               and receipt.get("input_manual_steps") == baseline
                               and receipt.get("final_input_physical_step") == baseline
                               and receipt.get("final_input_manual_steps") == baseline,
                               "Real native/Rapier contact must precede mouse input without changing its completion count")
                common.require(len(records) == 5 and [value.get("label") for value in records[:4]] == labels
                               and [value.get("selected") for value in records[:4]] == [4, 0, 0, 4]
                               and [value.get("expected") for value in records[:4]] == [4, 0, 0, 4]
                               and all(value.get("physical_step") == baseline for value in records[:4]),
                               "All continuous mouse selection and refusal controls must execute without physical credits")
                for index, record in enumerate(records[:4]):
                    common.require(record.get("mask_session") == record.get("session", -2) + (1 if index == 2 else 0)
                                   and all(record.get(key, 0) > 0 for key in ("session", "epoch", "world")),
                                   "Mounted picking owner adversary identity differs")
                common.require(records[4].get("framebuffer") == "continuous-pick.png"
                               and common.digest(folder / "continuous-pick.png") == records[4].get("sha256"),
                               "Mounted continuous picking framebuffer is absent or changed")
                row.update(receipt=receipt, receipt_sha256=common.digest(folder / "receipt.json"))
            elif graphical:
                receipt = json.loads((folder / "receipt.json").read_bytes())
                common.require(receipt.get("schema") == "pubpres-retained-water-native-v1"
                               and receipt.get("source_revision") == source["source_commit"]
                               and receipt.get("engine_sha256") == common.digest(engine)
                               and receipt.get("failures") == [] and receipt.get("checks", 0) >= 45
                               and receipt.get("display") in ("Windows", "X11")
                               and receipt.get("selected_owner_readback") == {"flight_pacing": True, "coupling_clock": True, "empty_effects": True},
                               "Mounted retained endpoint receipt differs")
                for name, expected in receipt["input_hashes"].items():
                    common.require(name.startswith("res://") and common.digest(project / name.removeprefix("res://")) == expected,
                                   "Mounted retained endpoint source input differs")
                images = receipt.get("framebuffer_files_sha256", {})
                common.require(set(images) == {"held.png", "expired.png", "hidden-control.png", "restored.png"},
                               "Mounted retained endpoint framebuffer controls are incomplete")
                for name, expected in images.items():
                    common.require(common.digest(folder / name) == expected, "Mounted framebuffer control changed: " + name)
                probes = receipt.get("probes", [])
                common.require(len(probes) == 2 and [value.get("label") for value in probes] == ["held", "expired"]
                               and probes[0].get("selected") is True and probes[0].get("source") == "held"
                               and probes[1].get("selected") is False and probes[1].get("hold_age_usec", 0) >= 100000
                               and str(probes[1].get("reason", "")).startswith("hold_expired:"),
                               "Both unexpired and nonrenewable expired graphical probes must execute")
                row.update(receipt=receipt, receipt_sha256=common.digest(folder / "receipt.json"))
            row["valid"] = True
        except Exception as error:
            row["failure"] = str(error)
        save()
        if test == "import" and not row["valid"]:
            break
    report["source_mutations"] = [name for name, expected in authored.items()
        if name not in {".godot/global_script_class_cache.cfg", ".godot/extension_list.cfg"}
        and (not (project / name).is_file() or common.digest(project / name) != expected)]
    report["complete"] = len(report["outcomes"]) == len(CASES) + 1 and all(row["valid"] for row in report["outcomes"]) and not report["source_mutations"]
    save()
    print(json.dumps({"complete": report["complete"], "failed": [r["test"] for r in report["outcomes"] if not r["valid"]]}))
    return 0 if report["complete"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
