#!/usr/bin/env python3
"""Execute the actual extracted 010A launcher, configuration and module checks."""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import time

import common as c
import package as pack
import rendering_profile


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--construction", type=Path, required=True)
    args = parser.parse_args()
    c.require(os.name == "nt", "Portable launcher qualification requires actual Windows")
    construction = args.construction.resolve()
    package = construction / "Independent Windows extraction"
    output = construction / "launcher-qualification"
    c.require(not output.exists(), "Preserve previous extracted execution")
    output.mkdir()
    caller = construction / "Unrelated launcher caller"
    caller.mkdir()
    manifest = pack.verify(package)
    c.require(rendering_profile.same(manifest.get("rendering_profile"), rendering_profile.contract(rendering_profile.EVALUATOR_POLICY)), "Package rendering profile differs")
    rendering_profile.validate_profiles(json.loads((package / "profiles.json").read_text(encoding="utf-8")), rendering_profile.EVALUATOR_POLICY)
    report = {"schema": "cybersand-development-baseline010-windows-launcher-v1", "status": "RUNNING",
              "source_commit": manifest["source_commit"], "source_tree": manifest["source_tree"],
              "package_manifest_sha256": c.sha(package / "PACKAGE.json"), "processes": [], "errors": [],
              "actual_windows_execution": True, "physical_acceptance": False,
              "launcher_working_directory": str(caller), "package_directory": str(package),
              "rendering_profile": rendering_profile.contract(rendering_profile.EVALUATOR_POLICY), "rendering_observations": {}}

    def save():
        c.write(output / "WINDOWS-LAUNCHER.json", report)

    def run(name: str, command: list[str], timeout: int = 600, input_text: str = ""):
        env = dict(os.environ)
        for key in list(env):
            if key.casefold() == "psmodulepath":
                del env[key]
        start = time.monotonic()
        process = subprocess.Popen(command, cwd=caller, env=env, stdin=subprocess.PIPE,
                                   stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, encoding="utf-8", errors="replace")
        timed_out = False
        try:
            stdout, stderr = process.communicate(input_text, timeout=timeout)
        except subprocess.TimeoutExpired:
            timed_out = True
            cleanup = subprocess.run(["taskkill.exe", "/PID", str(process.pid), "/T", "/F"],
                                     capture_output=True, text=True, timeout=30)
            (output / (name + ".termination.log")).write_text(cleanup.stdout + cleanup.stderr, encoding="utf-8")
            stdout, stderr = process.communicate(timeout=30)
        (output / (name + ".stdout.log")).write_text(stdout, encoding="utf-8")
        (output / (name + ".stderr.log")).write_text(stderr, encoding="utf-8")
        row = {"name": name, "command": command, "cwd": str(caller), "pid": process.pid,
               "returncode": process.returncode, "timed_out": timed_out, "elapsed_seconds": time.monotonic() - start,
               "stdout_sha256": c.sha(output / (name + ".stdout.log")), "stderr_sha256": c.sha(output / (name + ".stderr.log"))}
        report["processes"].append(row)
        save()
        c.require(not timed_out and process.returncode == 0, "Extracted process failed: " + name)
        c.require(not any(token in stdout + stderr for token in ("SCRIPT ERROR:", "Parse Error:", "FATAL:")),
                  "Extracted process emitted a script/fatal diagnostic: " + name)
        return stdout

    save()
    try:
        version = run("powershell-version", ["powershell.exe", "-NoLogo", "-NoProfile", "-Command", "$PSVersionTable.PSVersion.ToString()"], 60)
        c.require(version.strip().startswith("5.1."), "Ordinary batch launcher must execute under Windows PowerShell 5.1")
        run("initial-verify", ["cmd.exe", "/d", "/c", str(package / "003VERIFY.bat")], 120)
        launches = (("candidate", 2048, "000PLAY.bat"), ("claude-fast-lip", 1024, "007CLAUDE-FAST-LIP.bat"),
                    ("native-slices", 2048, "008NATIVE-PAINT.bat"), ("pixeltanks", 1024, "010PIXELTANKS.bat"),
                    ("pixelboats", 1024, "011PIXELBOATS.bat"))
        for profile, capacity, launcher in launches:
            ready = package / "logs/ordinary-play-ready.json"
            if ready.exists():
                ready.unlink()
            try:
                run("ordinary-" + profile, ["cmd.exe", "/d", "/c", str(package / launcher), "-Smoke"])
                observed = json.loads(ready.read_text(encoding="utf-8-sig"))
                c.write(output / ("ordinary-" + profile + ".ready.json"), observed)
                c.require(observed.get("ok") is True and observed.get("source") == manifest["source_commit"],
                          "Ordinary source/readiness identity differs")
                c.require(observed.get("first_requested_world_drawn") is True and
                          type(observed.get("process_id")) is int and observed["process_id"] > 0,
                          "Ordinary source did not report the actual drawn process")
                c.require(observed.get("native_water_options", {}).get("pressure_gas_compartment_capacity") == capacity,
                          "Actual native capacity differs from explicitly selected profile")
                c.require(observed.get("rendering_driver") == "opengl3_angle" and observed.get("video_adapter"),
                          "Actual rendered Windows adapter missing")
                if profile == "pixeltanks":
                    c.require(observed.get("schema") == "cybersand-pixeltanks-launch-ready-v1" and
                              observed.get("native_sha256") == manifest["runtime"]["native"]["sha256"] and
                              observed.get("scene_path") == "res://pixeltanks.tscn" and observed.get("mechanogenesis") is True,
                              "Actual tank launcher did not install the intended native Mechanogenesis scene")
                    c.require(observed.get("environment") == "amphibious" and
                              observed.get("environment_title") == "Amphibious Transition Laboratory" and
                              observed.get("vehicle") == "amphibian" and observed.get("extent") == [512, 512] and
                              observed.get("native_extent_verified") is True and observed.get("paused") is True and
                              observed.get("completed_draws", 0) >= 2 and observed.get("rapier_initialized") is True,
                              "Tank map, physical extent, vehicle, pause or actual drawing differs from its documented launch")
                else:
                    c.require(observed.get("workbench_installed") is True, "Ordinary Workbench was not installed")
                    rendering = rendering_profile.observations(observed, rendering_profile.EVALUATOR_POLICY)
                    c.require(bool(rendering), "Actual Workbench launcher did not report its rendering policy")
                    report["rendering_observations"][profile] = {
                        "file": "ordinary-" + profile + ".ready.json",
                        "sha256": c.sha(output / ("ordinary-" + profile + ".ready.json")), "observations": rendering}
                if profile == "pixelboats":
                    boat = observed.get("pixelboats", {})
                    c.require(boat.get("scene") == "inlet" and boat.get("model") == "pixelboat_motor" and
                              boat.get("paused") is True and boat.get("pending") is False and boat.get("native_solver") == "wave" and
                              boat.get("applied", {}).get("solver") == "wave" and
                              observed.get("native_water", {}).get("status", {}).get("enabled") is True,
                              "Boat launcher did not install the paused Inlet Runner with acknowledged native Wave settings")
            except Exception as error:
                report["errors"].append("ordinary-" + profile + ": " + type(error).__name__ + ": " + str(error))
                save()
        run("configure", ["powershell.exe", "-NoLogo", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File",
                           str(package / "Launch.ps1"), "-SelectProfile", "-Smoke"], input_text="1\n")
        selected = json.loads((package / "user-data/selection.json").read_text(encoding="utf-8-sig"))
        c.require(selected.get("profile") == "candidate", "Delivered numeric configuration did not persist")
        run("loaded-modules", ["powershell.exe", "-NoLogo", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File",
            str(c.ROOT / "tools/ci/check_windows_package_modules.ps1"), "-Package", str(package),
            "-Evidence", str(output / "loaded-modules.json")], timeout=600)
        run("final-verify", ["cmd.exe", "/d", "/c", str(package / "003VERIFY.bat")], 120)
        pack.verify(package)
        report["immutable_package_unchanged"] = True
    except Exception as error:
        report["errors"].append(type(error).__name__ + ": " + str(error))
    report["status"] = "FAIL" if report["errors"] else "PASS"
    save()
    c.write(construction / "product/WINDOWS-LAUNCHER.json", report)
    print(json.dumps({"status": report["status"], "source_commit": report["source_commit"], "errors": report["errors"]}))
    return int(report["status"] != "PASS")


if __name__ == "__main__":
    raise SystemExit(main())
