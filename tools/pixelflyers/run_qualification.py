#!/usr/bin/env python3
"""Run bounded real Godot witnesses; retain logs and source/runtime identities."""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import time
from gate_records import application_result

# Keep the complete bounded host terminal record visible as timing evidence grows.
MAX_CONSOLE_RECORD_CHARS = 262144

SUITES = [
    ("pixelflyers/test_aerogenesis_water_rendered.gd",180),
    ("pixelflyers/test_glider_launch.gd",240),
    ("pixelflyers/test_spatial_rig_samples.gd",120),
    ("pixelflyers/test_flight_sources.gd",120),
    ("pixelflyers/test_airframe_coupled_destruction.gd",180),
    ("pixelflyers/test_weather_population.gd",180),
    ("pixelflyers/test_aerogenesis_continuity.gd",180),
    ("pixelflyers/test_atmosphere_runtime.gd",120),
    ("pixelflyers/test_weather_continuity.gd",120),
    ("pixelflyers/test_weather_view.gd",120),
    ("pixelflyers/test_flight_model.gd",120),
    ("pixelflyers/test_flight_physics.gd",180),
    ("pixelflyers/test_catalogue_flight.gd",180),
    ("pixelflyers/test_aircraft_structure.gd",90),
    ("pixelflyers/test_aircraft_native_coupling.gd",120),
    ("pixelflyers/test_flight_mass_transition.gd",120),
    ("pixelflyers/test_drop_weight.gd",120),
    ("pixelflyers/test_world_persistence.gd",120),
    ("pixelflyers/test_flight_routes.gd",120),
    ("pixelflyers/test_aircraft_hydromechanics.gd",180),
    ("pixelflyers/test_material_flight.gd",120),
    ("pixelflyers/test_payload_environment.gd",90),
    ("pixelflyers/test_lab_apparatus.gd",60),
    ("pixelflyers/test_flight_lab_panel.gd",90),
    ("pixelflyers/test_aircraft_integration.gd",120),
    ("test_workbench_fleet_session.gd",90),
    ("test_workbench_presentation_coherence.gd",90),
    ("test_physical_flight_physics.gd",120),
]


# Additional current-main witnesses for the shared owners changed by recovery.
# Kept distinct from the unchanged original 29-process PixelFlyers population.
POST976_PRESERVATION_SUITES = [
    ("test_pixelboats_hydromechanics.gd", 180),
    ("test_workbench_pending_roster_bounds.gd", 90),
    ("test_rapier_native_roster_lifetime.gd", 90),
    ("test_physical_flight_profile.gd", 90),
    ("test_physical_flight_session.gd", 120),
    ("test_physical_flight_selection.gd", 120),
    ("test_play_input010_arcadelander.gd", 300),
]

# New physical coverage is additional to both the historical 29 and the seven
# current-owner preservation cases, so neither population can be substituted.
POST976_AIRCRAFT_SUITES = [
    ("pixelflyers/test_post976_rigid_actor_contact.gd", 120),
]


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def run(args: argparse.Namespace) -> dict:
    args.output.mkdir(parents=True,exist_ok=True)
    suites = SUITES + ([("pixelflyers/test_flight_workbench.gd",900)] if args.include_host else [])
    if args.include_post976_preservation:
        suites += POST976_PRESERVATION_SUITES
    if args.include_post976_aircraft:
        suites += POST976_AIRCRAFT_SUITES
    native = args.project / "addons/cybersand_native/bin" / ("cybersand_native.windows.x86_64.dll" if os.name=="nt" else "libcybersand_native.linux.x86_64.so")
    receipt = {"schema":"pixelflyers-executed-gates-v1","source_commit":os.environ.get("CYBERSAND_SOURCE_REVISION","unprovided"),"native_sha256":sha(native),"godot_version":subprocess.check_output([str(args.godot),"--version"],text=True,timeout=30).strip(),"platform":os.name,"scope":"actual Godot/Rapier/native tests; workflow records extracted-package custody; no physical Windows acceptance","cases":[]}
    for suite,timeout in suites:
        path = args.project / "tests" / suite
        if not path.is_file():
            receipt["cases"].append({"suite":suite,"passed":False,"reason":"required test missing"})
            continue
        log = args.output / (suite.replace("/","-").removesuffix(".gd")+".log")
        begun = time.monotonic()
        command = [str(args.godot),"--headless","--path",str(args.project),"--script","res://tests/"+suite]
        if suite in ["pixelflyers/test_flight_workbench.gd", "pixelflyers/test_aerogenesis_continuity.gd", "pixelflyers/test_airframe_coupled_destruction.gd", "pixelflyers/test_aerogenesis_water_rendered.gd", "pixelflyers/test_post976_rigid_actor_contact.gd"]:
            command += ["--", "--pixelflyers"]
        elif suite == "pixelflyers/test_glider_launch.gd":
            command += ["--", "--pixelflyers", "--pixelflyers-environment=thermal_frontier", "--pixelflyers-aircraft=pxf_zephyr"]
        try:
            with log.open("w",encoding="utf-8") as stream:
                process = subprocess.run(command,stdout=stream,stderr=subprocess.STDOUT,timeout=timeout)
            text = log.read_text(encoding="utf-8",errors="replace")
            result = {"suite":suite,"passed":process.returncode==0 and "SCRIPT ERROR" not in text and "Parse Error" not in text,"exit_code":process.returncode,"wall_seconds":round(time.monotonic()-begun,6),"test_sha256":sha(path),"log_sha256":sha(log)}
            try:
                completion = application_result(suite,text)
                result["executed_assertions"] = completion.get("checks",completion.get("assertions",0))
                terminal = json.dumps(completion,separators=(",",":"))
                if len(terminal)<=MAX_CONSOLE_RECORD_CHARS:
                    print("PIXELFLYERS_SUITE_COMPLETION "+suite+" "+terminal,flush=True)
            except ValueError as error:
                result["passed"] = False
                result["reason"] = str(error)
        except subprocess.TimeoutExpired:
            result = {"suite":suite,"passed":False,"reason":"bounded deadline exceeded","wall_seconds":round(time.monotonic()-begun,6),"log_sha256":sha(log)}
        receipt["cases"].append(result)
        print(json.dumps(result),flush=True)
        if not result["passed"] and log.is_file():
            print("PIXELFLYERS_FAILURE_LOG "+suite,flush=True)
            print(log.read_text(encoding="utf-8",errors="replace")[-MAX_CONSOLE_RECORD_CHARS:],flush=True)
        (args.output/"qualification.json").write_text(json.dumps(receipt,indent=2)+"\n",encoding="utf-8")
    receipt["passed"] = all(case["passed"] for case in receipt["cases"])
    (args.output/"qualification.json").write_text(json.dumps(receipt,indent=2)+"\n",encoding="utf-8")
    return receipt


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot",type=Path,required=True)
    parser.add_argument("--project",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    parser.add_argument("--include-host",action="store_true")
    parser.add_argument("--include-post976-preservation",action="store_true")
    parser.add_argument("--include-post976-aircraft",action="store_true")
    args=parser.parse_args()
    args.godot=args.godot.resolve();args.project=args.project.resolve();args.output=args.output.resolve()
    raise SystemExit(0 if run(args)["passed"] else 1)
