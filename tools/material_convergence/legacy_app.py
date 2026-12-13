#!/usr/bin/env python3
"""Execute every original botanical scene with its unchanged application bounds.

The private validator reuses the complete source/runtime/readback contracts of
Megaflora II while retaining a separate, explicit ten-scene/twenty-frame registry.
No predecessor receipt or source-only check supplies current graphical evidence.
"""
from __future__ import annotations

import argparse
from importlib.util import module_from_spec, spec_from_file_location
import json
import os
from pathlib import Path
import platform
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = "godot/tests/test_material_convergence_legacy_app.gd"
SCHEMA = "cybersand.material-convergence.legacy-graphical-execution.v1"
PROCESS_TIMEOUT = 1800
SCENES = (
    "megaflora-young-woodland", "megaflora-forest-succession",
    "megaflora-scrubland", "megaflora-reed-marsh", "megaflora-mangrove-bank",
    "megaflora-kelp-forest", "megaflora-fungal-cavern", "megaflora-alien-garden",
    "megaflora-burned-landscape", "megaflora-recovering-landscape",
)
TARGETS = {scene: {"megaflora-young-woodland": 1024, "megaflora-forest-succession": 4096,
    "megaflora-kelp-forest": 2048, "megaflora-fungal-cavern": 2048}.get(scene, 512) for scene in SCENES}
TIMEOUTS = {scene: 480 if scene == "megaflora-forest-succession" else 240 for scene in SCENES}
EXTENTS = {scene: (2048, 1024) if scene == "megaflora-forest-succession" else
    (1024, 1024) if scene == "megaflora-alien-garden" else (1024, 512) for scene in SCENES}
FRAMES = tuple(scene + suffix for scene in SCENES for suffix in ("-before", ""))

_spec = spec_from_file_location("material_convergence_legacy_botanical_validator",
                                ROOT / "tools/megaflora002/qualification.py")
assert _spec is not None and _spec.loader is not None
botanical = module_from_spec(_spec)
_spec.loader.exec_module(botanical)
custody = botanical.custody
botanical.SCENES, botanical.TARGETS = SCENES, TARGETS
botanical.TIMEOUTS, botanical.EXTENTS = TIMEOUTS, EXTENTS
botanical.SCRIPT_INPUTS = {key: value for key, value in botanical.SCRIPT_INPUTS.items()
                         if not key.startswith("megaflora002")}
botanical.SCRIPT_INPUTS["legacy_convergence_app_sha256"] = SCRIPT
_validate_common = botanical.validate_readback


def validate_readback(directory: Path, value: dict, candidate: dict) -> None:
    _validate_common(directory, value, candidate)
    actual = {path.relative_to(directory).as_posix() for path in directory.rglob("*.png")}
    custody.require(actual == {name + ".png" for name in FRAMES},
                    "Legacy scene captures differ from the exact twenty-frame registry")


botanical.validate_readback = validate_readback


def verify_execution(directory: Path, candidate: dict, engine_sha: str) -> dict:
    report = botanical.verify_execution(directory, candidate, engine_sha)
    custody.require(report.get("schema") == SCHEMA and report.get("script") == SCRIPT and
                    report.get("required_frames") == list(FRAMES), "Legacy execution contract changed")
    process = report["cases"][1]
    custody.require(process.get("timeout_seconds") == PROCESS_TIMEOUT and
                    process.get("command", [])[-2:] == ["--script", "res://" + SCRIPT.removeprefix("godot/")],
                    "Original legacy process target or 1800-second bound changed")
    return report


def execute(root: Path, candidate_directory: Path, godot: Path, evidence: Path, *,
            project: Path | None = None) -> dict:
    root, candidate_directory, godot, evidence = (path.resolve() for path in
                                                (root, candidate_directory, godot, evidence))
    target = "windows" if os.name == "nt" else "linux"
    candidate = custody.verify(root, candidate_directory, target)
    selected_project = project.resolve() if project is not None else root / "godot"
    if project is not None:
        custody.verify_project_inputs(selected_project, candidate)
    custody.require(not evidence.exists(), "Evidence is immutable; use a new directory")
    version = subprocess.check_output([str(godot), "--version"], text=True, timeout=30).strip()
    custody.require(version == custody.VERSION, "Use the exact pinned Godot engine")
    runtime = selected_project / custody.RUNTIMES[target].removeprefix("godot/")
    custody.require(custody.sha(runtime) == candidate["native_sha256"], "Installed runtime differs from candidate")
    evidence.mkdir(parents=True)
    environment = dict(os.environ)
    for key in ("MEGAFLORA_APP_SCENES", "MATERIAL_LAB_CACHED_ONLY", "MATERIAL_LAB_SKIP_COMPILE"):
        environment.pop(key, None)
    environment.update(MEGAFLORA_APP_EVIDENCE_DIR=str(evidence / "frames"),
                       MEGAFLORA_EXPECTED_NATIVE_SHA256=candidate["native_sha256"],
                       MEGAFLORA_SOURCE_SHA=candidate["source_commit"],
                       APPDATA=str(evidence / "userdata"), LOCALAPPDATA=str(evidence / "userdata"),
                       XDG_DATA_HOME=str(evidence / "userdata"), XDG_CONFIG_HOME=str(evidence / "userdata"))
    report = {"schema": SCHEMA, "status": "running", "graphical": True, "script": SCRIPT,
              "required_frames": list(FRAMES),
              **{key: candidate[key] for key in ("source_commit", "source_tree", "native_sha256", "platform")},
              "godot_version": version, "godot_sha256": custody.sha(godot), "platform_detail": platform.platform(),
              "physical_owner_acceptance": False, "disposition": "Draft/HOLD", "cases": []}
    command = [str(godot), "--audio-driver", "Dummy", "--path", str(selected_project)]
    try:
        report["cases"].append(custody.run_process(command + ["--headless", "--editor", "--import", "--quit"],
                               evidence / "import.log", environment, 900))
        # The original ten-scene invocation had no artificial frame cap.
        # Keep its presentation cadence while selecting the supported renderer.
        graphical = ["--rendering-method", "gl_compatibility"]
        if target == "windows":
            graphical += ["--rendering-driver", "opengl3_angle"]
        result = custody.run_process(command + graphical + ["--script", "res://" + SCRIPT.removeprefix("godot/")],
                                     evidence / "app.log", environment, PROCESS_TIMEOUT, "MEGAFLORA_APP_RESULT")
        report["cases"].append(result)
        report["completion"] = result["completion"]
        validate_readback(evidence / "frames", result["completion"], candidate)
        custody.verify(root, candidate_directory, target)
        if project is not None:
            custody.verify_project_inputs(selected_project, candidate, after_import=True)
        custody.require(custody.sha(runtime) == candidate["native_sha256"], "Runtime changed during execution")
        report["status"] = "passed"
    except BaseException as error:
        report.update(status="failed", error=str(error))
        raise
    finally:
        report["files_sha256"] = botanical.inventory(evidence)
        custody.write(evidence / "execution.json", report)
    return verify_execution(evidence, candidate, custody.sha(godot))


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("run", "verify"))
    parser.add_argument("--root", type=Path, default=ROOT)
    for name in ("candidate", "godot", "evidence"):
        parser.add_argument("--" + name, required=True, type=Path)
    args = parser.parse_args()
    result = execute(args.root, args.candidate, args.godot, args.evidence) if args.command == "run" else \
        verify_execution(args.evidence, custody.verify(args.root, args.candidate), custody.sha(args.godot))
    print(json.dumps({"status": result["status"], "source_commit": result["source_commit"], "scenes": len(SCENES)}))


if __name__ == "__main__":
    main()
