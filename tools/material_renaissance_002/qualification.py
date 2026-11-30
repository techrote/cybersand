#!/usr/bin/env python3
"""Source-bound successor qualification retaining every predecessor gate.

The original four-scene/RAMCACHE receipt remains checked by its original
verifier. A separately authenticated six-scene gallery receipt is included in
the successor inventory, including fresh-extraction Windows execution.
"""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import platform
import re
import struct
import subprocess

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("mr001_qualification", ROOT / "tools/material_renaissance/qualification.py")
assert _spec and _spec.loader
legacy = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(legacy)
custody = legacy.custody
audition_package = legacy.audition_package
LABORATORY_SCENES = (
    "mr002-capillary-orchard", "mr002-crystal-garden", "mr002-foam-foundry",
    "mr002-boundary-atelier", "mr002-nutrient-conservatory", "mr002-remembering-arbor",
)
SCENES = legacy.SCENES + LABORATORY_SCENES
MARKER = "MATERIAL_RENAISSANCE_002_RESULT"
SCHEMA = "cybersand.material-renaissance-002.gallery-execution"
legacy.NATIVE_TESTS += ("material_renaissance002_artistic_tests", "material_renaissance002_living_tests")
legacy.PRESENTATION_ATLAS = "material-id-slots-000-166.png"
legacy.PRESENTATION_MARKER = re.compile(
    r"^MATERIAL_PRESENTATION_RENDER: actual pixels passed \([^\n]*all 167 ID slots,[^\n]*\)$", re.M)
native_build = legacy.native_build
native_run = legacy.native_run
execute_presentation = legacy.execute_presentation
verify_presentation = legacy.verify_presentation


def verify_gallery_completion(directory: Path, value: dict, candidate: dict, graphical: bool) -> None:
    custody.require(value.get("native_backend") is True and value.get("owner_acceptance") == "PENDING",
                    "Gallery requires actual native ownership and pending physical acceptance")
    custody.require(value.get("source_identity", {}).get("native_sha256") == candidate["native_sha256"],
                    "Gallery native readback belongs to another runtime")
    custody.require(value.get("test_sha256") == candidate["execution_inputs"]["godot/tests/material_renaissance_002_test.gd"],
                    "Gallery executed a different test source")
    witnesses = value.get("native_material_witnesses", [])
    custody.require(len(witnesses) == len(LABORATORY_SCENES) and
                    {w.get("scene") for w in witnesses} == set(LABORATORY_SCENES) and
                    all(w.get("ordinary_workbench") is True and w.get("native_ticks", 0) >= 1024 for w in witnesses),
                    "All six gallery starts require 1024 real native ticks in ordinary Workbench")
    boundary = next(w for w in witnesses if w["scene"] == "mr002-boundary-atelier")
    custody.require(boundary.get("recipe_readback") == {
        "160,419": 145, "192,419": 164, "193,419": 0,
        "210,299": 164, "366,299": 164, "139,404": 140},
        "Gallery lacks native paid-construction endpoint, inhibition and consumed-feed witnesses")
    if not graphical:
        return
    custody.require(value.get("display") not in (None, "", "headless"), "Headless gallery cannot count as graphical")
    for key, suffix in (("frames", ""), ("comparison_frames", "-before")):
        frames = value.get(key, [])
        expected = {name + suffix for name in LABORATORY_SCENES}
        custody.require(len(frames) == len(expected) and {f.get("name") for f in frames} == expected,
                        "Gallery requires all six actual before and after framebuffers")
        for frame in frames:
            custody.require(frame.get("file") == frame["name"] + ".png", "Unsafe gallery frame path")
            path = directory / "frames" / frame["file"]
            header = path.read_bytes()[:24]
            custody.require(len(header) == 24 and header[:8] == b"\x89PNG\r\n\x1a\n" and header[12:16] == b"IHDR",
                            "Gallery framebuffer is not PNG")
            width, height = struct.unpack(">II", header[16:24])
            custody.require((width, height) == (frame.get("width"), frame.get("height")) and width >= 400 and
                            height >= 300 and custody.sha(path) == frame.get("sha256"), "Gallery framebuffer changed")


def verify_gallery(directory: Path, candidate: dict, graphical: bool, godot_digest: str | None = None) -> dict:
    report = json.loads((directory / "execution.json").read_text(encoding="utf-8"))
    custody.require(report.get("schema") == SCHEMA and report.get("status") == "passed" and
                    report.get("graphical") is graphical and report.get("platform") == candidate["platform"],
                    "Missing successful target-platform gallery execution")
    custody.require(all(report.get(k) == candidate[k] for k in ("source_commit", "source_tree", "native_sha256")) and
                    report.get("candidate_sha256") == hashlib.sha256(custody.canonical(candidate)).hexdigest(),
                    "Gallery source/candidate identity changed")
    custody.require(report.get("godot_version") == custody.VERSION and
                    re.fullmatch(r"[0-9a-f]{64}", str(report.get("godot_sha256", ""))) is not None and
                    (godot_digest is None or report["godot_sha256"] == godot_digest), "Gallery engine identity changed")
    legacy.verify_inventory(directory, report.get("files_sha256"))
    receipt = json.loads((directory / "gallery.receipt.json").read_text(encoding="utf-8"))
    log = directory / "gallery.log"
    text = log.read_text(encoding="utf-8", errors="replace")
    custody.require(receipt == report.get("process") and receipt.get("status") == "passed" and
                    type(receipt.get("exit_code")) is int and receipt["exit_code"] == 0 and
                    receipt.get("log_sha256") == custody.sha(log) and not custody.ERRORS.search(text) and
                    not re.search(r"SHADER ERROR|Shader compilation failed", text), "Gallery process failed or changed")
    value = custody.completion(text, MARKER)
    custody.require(value == receipt.get("completion"), "Gallery completion changed")
    verify_gallery_completion(directory, value, candidate, graphical)
    return report


def execute_gallery(root: Path, candidate_directory: Path, godot: Path, evidence: Path,
                    graphical: bool, inherited_environment: dict | None = None) -> dict:
    target = "windows" if os.name == "nt" else "linux"
    candidate = custody.verify(root, candidate_directory, target)
    custody.require(not evidence.exists(), "Gallery evidence is immutable; choose a new directory")
    custody.require(subprocess.check_output([str(godot), "--version"], text=True, timeout=30).strip() == custody.VERSION,
                    "Gallery requires the exact repository Godot pin")
    runtime = root / custody.RUNTIMES[target]
    custody.require(custody.sha(runtime) == candidate["native_sha256"], "Gallery installed runtime differs from candidate")
    evidence.mkdir(parents=True)
    environment = dict(inherited_environment or os.environ)
    environment.update(APPDATA=str(evidence / "userdata"), XDG_DATA_HOME=str(evidence / "userdata"),
                       CYBERSAND_SOURCE_REVISION=candidate["source_commit"],
                       MATERIAL_RENAISSANCE_002_EVIDENCE_DIR=str(evidence / "frames"))
    for key in ("MATERIAL_LAB_CACHED_ONLY", "MATERIAL_LAB_SKIP_COMPILE"):
        environment.pop(key, None)
    command = [str(godot), "--audio-driver", "Dummy", "--path", str(root / "godot")]
    command += ["--rendering-method", "gl_compatibility", "--max-fps", "30"] if graphical else ["--headless"]
    if graphical and target == "windows": command += ["--rendering-driver", "opengl3_angle"]
    command += ["--script", "res://tests/material_renaissance_002_test.gd"]
    report = {"schema": SCHEMA, "status": "running", "platform": target, "platform_detail": platform.platform(),
              "graphical": graphical, **{k: candidate[k] for k in ("source_commit", "source_tree", "native_sha256")},
              "candidate_sha256": custody.sha(candidate_directory / custody.MANIFEST),
              "godot_version": custody.VERSION, "godot_sha256": custody.sha(godot)}
    try:
        report["process"] = custody.run_process(command, evidence / "gallery.log", environment, 1800, MARKER)
        verify_gallery_completion(evidence, report["process"]["completion"], candidate, graphical)
        custody.verify(root, candidate_directory, target)
        custody.require(custody.sha(runtime) == candidate["native_sha256"], "Gallery runtime changed during execution")
        report["status"] = "passed"
    except BaseException as error:
        report.update(status="failed", error=str(error))
        raise
    finally:
        report["files_sha256"] = legacy.inventory(evidence)
        custody.write(evidence / "execution.json", report)
    return verify_gallery(evidence, candidate, graphical, custody.sha(godot))


def verify_execution(directory: Path, candidate: dict, graphical: bool, godot_digest: str | None = None) -> dict:
    report = legacy.verify_execution(directory, candidate, graphical, godot_digest)
    verify_gallery(directory / "laboratory", candidate, graphical, godot_digest)
    custody.require(report.get("laboratory_sha256") == custody.sha(directory / "laboratory/execution.json"),
                    "Successor receipt omitted or changed its gallery")
    return report


def execute_scene(root: Path, candidate_directory: Path, godot: Path, evidence: Path,
                  graphical: bool = False, inherited_environment: dict | None = None) -> dict:
    root, candidate_directory, godot, evidence = (p.resolve() for p in (root, candidate_directory, godot, evidence))
    report = legacy.execute_scene(root, candidate_directory, godot, evidence, graphical, inherited_environment)
    execute_gallery(root, candidate_directory, godot, evidence / "laboratory", graphical, inherited_environment)
    report["laboratory_sha256"] = custody.sha(evidence / "laboratory/execution.json")
    report["files_sha256"] = legacy.inventory(evidence)
    custody.write(evidence / "execution.json", report)
    return verify_execution(evidence, custody.verify(root, candidate_directory), graphical, custody.sha(godot))


def execute(root: Path, candidate: Path, godot: Path, evidence: Path, graphical: bool = False) -> dict:
    custody.require(not evidence.exists(), "Choose a new complete qualification directory")
    evidence.mkdir(parents=True)
    custody.execute(root, candidate, godot, evidence / "audition", graphical=graphical)
    scenes = execute_scene(root, candidate, godot, evidence / "renaissance", graphical)
    report = {"schema": "cybersand.material-renaissance-002.qualification", "status": "passed",
              "source_commit": scenes["source_commit"], "graphical": graphical,
              "audition_sha256": custody.sha(evidence / "audition/execution.json"),
              "renaissance_sha256": custody.sha(evidence / "renaissance/execution.json")}
    custody.write(evidence / "qualification.json", report)
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("record", "verify", "run", "gallery", "presentation", "native-build", "native-run"))
    parser.add_argument("--root", type=Path, default=ROOT)
    for name in ("candidate", "runtime", "toolchain", "godot", "evidence", "output", "suite"):
        parser.add_argument("--" + name, type=Path)
    parser.add_argument("--platform", choices=("linux", "windows"))
    parser.add_argument("--graphical", action="store_true")
    parser.add_argument("--compiler", default="g++")
    parser.add_argument("--sanitizers", action="store_true")
    args = parser.parse_args()
    if args.command == "record":
        custody.require(args.platform and args.runtime and args.candidate, "Record requires platform, runtime, candidate")
        result = custody.record(args.root, args.platform, args.runtime, args.candidate, args.toolchain)
    elif args.command == "verify":
        custody.require(args.candidate is not None, "Verify requires candidate")
        result = custody.verify(args.root, args.candidate, args.platform)
    elif args.command in ("run", "gallery", "presentation"):
        custody.require(args.candidate and args.godot and args.evidence, "Execution requires candidate, Godot and evidence")
        if args.command == "presentation": result = execute_presentation(args.root, args.candidate, args.godot, args.evidence)
        elif args.command == "gallery": result = execute_gallery(args.root.resolve(), args.candidate.resolve(), args.godot.resolve(), args.evidence.resolve(), args.graphical)
        else: result = execute(args.root, args.candidate, args.godot, args.evidence, args.graphical)
    elif args.command == "native-build":
        custody.require(args.output and args.platform, "Native build requires output and platform")
        result = native_build(args.root, args.output, args.compiler, args.platform, args.sanitizers)
    else:
        custody.require(args.suite and args.evidence, "Native execution requires suite and evidence")
        result = native_run(args.root, args.suite, args.evidence)
    print(json.dumps({"status": result["status"], "source_commit": result["source_commit"]}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
