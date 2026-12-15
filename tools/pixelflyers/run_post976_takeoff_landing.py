#!/usr/bin/env python3
"""Bound and verify an actual-host calm takeoff and controlled landing witness."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import time

from gate_records import reject_errors

TEST = "tests/pixelflyers/test_post976_takeoff_landing.gd"
SOURCES = (TEST, "tests/pixelflyers/test_flight_workbench.gd", "scripts/main.gd",
           "scripts/shared_workbench.gd", "scripts/physical_actor_session.gd",
           "scripts/pixelflyers/aircraft_rig.gd", "scripts/pixelflyers/catalogue.gd",
           "scripts/pixelflyers/flight_model.gd", "scripts/pixelflyers/input.gd",
           "scripts/pixelflyers/workbench_flight.gd")
PREFIX = "PIXELFLYERS_TAKEOFF_LANDING_RESULT "


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def main(args):
    source = os.environ.get("CYBERSAND_SOURCE_REVISION", "")
    if re.fullmatch(r"[0-9a-f]{40}", source) is None:
        raise ValueError("CYBERSAND_SOURCE_REVISION must identify the exact caller source commit")
    args.output.mkdir(parents=True, exist_ok=False)
    native_name = ("cybersand_native.windows.x86_64.dll" if os.name == "nt"
                   else "libcybersand_native.linux.x86_64.so")
    native = args.project/"addons/cybersand_native/bin"/native_name
    native_before = sha(native)
    before = {name: sha(args.project/name) for name in SOURCES}
    log = args.output/"takeoff-landing.log"
    receipt_path = args.output/"receipt.json"
    environment = os.environ | {"PIXELFLYERS_WORKBENCH_EVIDENCE": str(receipt_path.resolve())}
    command = [str(args.godot.resolve()), "--headless", "--path", str(args.project.resolve()),
               "--audio-driver", "Dummy", "--script", "res://"+TEST, "--", "--pixelflyers"]
    begun = time.monotonic()
    result = {"passed": False, "source_commit": source, "native_sha256": native_before,
              "source_sha256": before, "engine_sha256": sha(args.godot), "command": command}
    try:
        with log.open("w", encoding="utf-8") as stream:
            process = subprocess.run(command, stdout=stream, stderr=subprocess.STDOUT,
                                     env=environment, timeout=180)
        result["exit_code"] = process.returncode
        text = log.read_text(encoding="utf-8", errors="replace")
        receipt = json.loads(receipt_path.read_text(encoding="utf-8"))
        result["witnesses"] = receipt.get("witnesses", {})
        records = [json.loads(line[len(PREFIX):]) for line in text.splitlines() if line.startswith(PREFIX)]
        if len(records) != 1 or records[0] != receipt:
            raise ValueError("Exactly one terminal completion record must match the retained receipt")
        reject_errors(text)
        if process.returncode or receipt.get("passed") is not True or receipt.get("failures") != [] \
                or receipt.get("complete") is not True or receipt.get("checks", 0) < 100:
            raise ValueError("Actual takeoff/landing assertions failed; original adverse evidence retained")
        if receipt.get("source_commit") != source or receipt.get("native_sha256_start") != native_before \
                or receipt.get("native_sha256") != native_before or sha(native) != native_before:
            raise ValueError("Caller source or executing native runtime identity changed")
        if {name: sha(args.project/name) for name in SOURCES} != before:
            raise ValueError("Source changed during actual flight")
        version = receipt.get("context", {}).get("version", {})
        if [version.get(key) for key in ("major", "minor", "patch")] != [4, 7, 0] \
                or version.get("status") != "stable":
            raise ValueError("Authoritative witness requires pinned Godot 4.7 stable")
        witnesses = receipt["witnesses"]
        if set(witnesses) != {"grounded_before_takeoff", "takeoff", "touchdown", "landed"}:
            raise ValueError("A required physical flight phase is absent")
        for label in ("grounded_before_takeoff", "landed"):
            witness = witnesses[label]
            if witness.get("contact_confirmed") is not True or witness.get("stable_steps", 0) < 60 \
                    or not witness.get("first_contact", {}).get("contacts") \
                    or witness.get("first_contact", {}).get("contact_impulse", 0) <= 1e-6:
                raise ValueError("Actual native ground contact and stable support are required: "+label)
        if witnesses["takeoff"].get("passed") is not True \
                or witnesses["takeoff"].get("stable_hold_steps", 0) < 90 \
                or witnesses["takeoff"].get("airborne_steps", 0) < 90:
            raise ValueError("Force-driven takeoff and a sustained airborne hold were not observed")
        touchdown = witnesses["touchdown"]
        if touchdown.get("contact_confirmed") is not True or not touchdown.get("contact", {}).get("contacts") \
                or touchdown.get("contact", {}).get("contact_impulse", 0) <= 1e-6 \
                or not 0 <= touchdown.get("preceding_speed", -1) < 16:
            raise ValueError("Actual controlled touchdown was not observed")
        trace = receipt.get("trace", [])
        ticks = [row["physical_tick"] for row in trace]
        if len(trace) < 210 or any(right <= left for left, right in zip(ticks, ticks[1:])):
            raise ValueError("Completed physical trajectory is missing or reordered")
        if receipt.get("maximum_clearance", 0) < 80 or receipt.get("maximum_wind", 1) >= 1e-6:
            raise ValueError("Calm-air airborne reference conditions were not maintained")
        if not any(event.get("key") == "W" and event.get("pressed") is True for event in receipt.get("events", [])):
            raise ValueError("Ordinary player thrust input is absent")
        result["passed"] = True
        result["physical_samples"] = len(trace)
        result["maximum_clearance"] = receipt["maximum_clearance"]
        result["maximum_tilt"] = receipt["maximum_tilt"]
        result["unobserved_steps"] = receipt["unobserved_steps"]
    except Exception as error:
        result["error"] = f"{type(error).__name__}: {error}"
        if log.exists():
            print(log.read_text(encoding="utf-8", errors="replace")[-16384:])
    finally:
        result["wall_seconds"] = time.monotonic()-begun
        result["scope"] = ("Actual Main/native/Rapier calm Wisp departure, airborne hold and controlled pad arrival. "
                           "Only ordinary P/W keys and bounded feedback after authored initial setup. "
                           "Headless focus predicate only; no screenshot, fixed-wing, damage-recovery or owner hardware claim.")
        if log.exists():
            result["log_sha256"] = sha(log)
        if receipt_path.exists():
            result["receipt_sha256"] = sha(receipt_path)
        (args.output/"verified.json").write_text(json.dumps(result, indent=2)+"\n", encoding="utf-8")
    print(json.dumps({key: value for key, value in result.items() if key != "witnesses"}))
    return 0 if result["passed"] else 1


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("godot", "project", "output"):
        parser.add_argument("--"+name, type=Path, required=True)
    raise SystemExit(main(parser.parse_args()))
