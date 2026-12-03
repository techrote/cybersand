#!/usr/bin/env python3
"""Exact-source graphical qualification for all thirteen botanical landscapes.

The runtime custody, pinned engine and source-verification contracts are shared
with the retained Materials Lab evaluator. This adds no publication authority.
"""
from __future__ import annotations
import argparse
import json
import math
import os
from pathlib import Path
import platform
import struct
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/ci"))
import run_material_audition_qualification as custody

SCENES = (
    "megaflora002-redwood-forest", "megaflora002-tree-sanctuary",
    "megaflora002-temperate-woodland", "megaflora002-tropical-megaforest",
    "megaflora002-prehistoric-understory", "megaflora002-overgrown-cloister",
    "megaflora002-wetland-mosaic", "megaflora002-shoreline-kelp",
    "megaflora002-fungal-undercity", "megaflora002-alien-biosphere",
    "megaflora002-lantern-grotto", "megaflora002-megatransect",
    "megaflora002-recovery-nursery",
)
TARGETS = {scene: 4096 if index < 4 else 2048 for index, scene in enumerate(SCENES)}
TIMEOUTS = {scene: 1200 if scene == "megaflora002-megatransect" else
            600 if index < 4 else 480 for index, scene in enumerate(SCENES)}
EXTENTS = dict(zip(SCENES, ((2048,1024), (1024,1024), (1024,1024), (2048,1024),
    (2048,1024), (2048,1024), (2048,1024), (2048,1024), (2048,1024),
    (2048,1024), (1024,1024), (8192,1024), (1024,512))))
SCRIPT_INPUTS = {
    "megaflora_app_sha256": "godot/tests/test_megaflora_app.gd",
    "megaflora002_app_sha256": "godot/tests/test_megaflora002_app.gd",
    **{name: "godot/scripts/" + name for name in (
        "megaflora_starts.gd", "megaflora_help.gd", "material_renaissance_help.gd",
        "workbench_material_audition_scenes.gd", "material_appearance_lut.gd",
        "megaflora002_starts.gd", "megaflora002_woody_starts.gd",
        "megaflora002_colony_starts.gd", "megaflora002_fungal_starts.gd")},
}


def integer(value, minimum=0):
    return type(value) is int and value >= minimum


def census(value):
    counts, extent = value.get("counts", []), value.get("extent", [])
    custody.require(len(counts) == 198 and all(integer(n) for n in counts) and counts[10] == 0,
                    "Census must preserve every allocated identity and its invalid hole")
    custody.require(len(extent) == 2 and all(integer(n, 1) for n in extent) and
                    sum(counts) == extent[0] * extent[1] and
                    value.get("megaflora_cells") == sum(counts[167:198]), "Incomplete native census")
    return counts


def validate_readback(directory: Path, value: dict, candidate: dict) -> None:
    custody.require(value.get("ok") is True and integer(value.get("checks"), 1) and
                    value.get("failures") == [] and value.get("native_backend") is True,
                    "Botanical Workbench did not complete all actual native checks")
    custody.require(value.get("physical_owner_acceptance") is False and value.get("disposition") == "Draft/HOLD",
                    "Hosted execution cannot accept or promote the candidate")
    observed = value.get("source_identity", {})
    custody.require(observed.get("source_sha") == candidate["source_commit"] and
                    observed.get("native_sha256") == observed.get("expected_native_sha256") == candidate["native_sha256"] and
                    observed.get("selected_scenes") == "", "Source/runtime mismatch or partial scene selection")
    custody.require(value.get("godot") == observed.get("godot") == "4.7-stable (official)" and
                    value.get("display") == observed.get("display") and value.get("display") not in (None, "", "headless") and
                    observed.get("os") == {"linux": "Linux", "windows": "Windows"}[candidate["platform"]],
                    "Qualification requires the pinned engine and an actual target-OS display")
    for key, path in SCRIPT_INPUTS.items():
        custody.require(observed.get(key) == candidate["execution_inputs"].get(path), "Executed source differs: " + path)
    direct = value.get("direct_native_smoke", {})
    before, after = direct.get("before", []), direct.get("after", [])
    custody.require(direct.get("ticks") == 96 and direct.get("native_backend") == "CyberNativeCellWorld" and
                    len(before) == len(after) == 198 and
                    all(integer(n) for n in before + after) and
                    all(before[i] == 1 and after[i] > 1 for i in range(167, 198)) and
                    direct.get("water_before") == direct.get("water_after") and integer(direct.get("water_before"), 1),
                    "All thirty-one adapter endpoints require real paid growth and equal Water")
    landscapes = value.get("landscapes", [])
    custody.require(len(landscapes) == len(SCENES) and {w.get("scene") for w in landscapes} == set(SCENES),
                    "All thirteen ordinary Workbench landscapes are required")
    by_scene = {w["scene"]: w for w in landscapes}
    for scene, witness in by_scene.items():
        first, last = witness.get("first_tick"), witness.get("last_tick")
        custody.require(witness.get("ordinary_workbench") is True and
                        witness.get("native_backend") == "CyberNativeCellWorld" and
                        integer(first) and integer(last) and last - first >= TARGETS[scene] and
                        witness.get("target_semantic_ticks") == TARGETS[scene] and
                        integer(witness.get("world_generation"), 1) and integer(witness.get("seed_edits"), 1),
                        "Incomplete native landscape playback: " + scene)
        a, b = witness.get("counts_before", {}), witness.get("counts_after", {})
        census(a); census(b)
        custody.require(a["extent"] == b["extent"] == witness.get("extent") == list(EXTENTS[scene]) and
                        0 < a["megaflora_cells"] <= witness["seed_edits"] and
                        b["megaflora_cells"] > a["megaflora_cells"], "Landscape lacks seed-only growth: " + scene)
    transitions = value.get("authored_transitions", [])
    custody.require(len(transitions) == len(SCENES) + 1 and
                    {w.get("scene") for w in transitions} == set(SCENES) | {"megaflora-authored-reopen"},
                    "Authored save/reopen or scene installation acknowledgement missing")
    for transition in transitions:
        custody.require(all(integer(transition.get(key), 1) for key in
                            ("previous_generation", "world_generation", "request_serial", "applied_request_serial")) and
                        transition["world_generation"] > transition["previous_generation"] and
                        transition["request_serial"] == transition["applied_request_serial"] and
                        transition.get("request_applied") is True and integer(transition.get("native_tick")),
                        "Authored replacement lacks the exact native receipt")
        if transition["scene"] in by_scene:
            w = by_scene[transition["scene"]]
            custody.require(transition["world_generation"] == w["world_generation"] and
                            transition["native_tick"] == w["first_tick"], "Playback changed its installed native world")
    for key, suffix in (("frames", ""), ("comparison_frames", "-before")):
        frames = value.get(key, [])
        custody.require(len(frames) == len(SCENES) and {f.get("name") for f in frames} ==
                        {scene + suffix for scene in SCENES}, "Incomplete actual framebuffer gallery")
        for frame in frames:
            name = frame["name"]
            custody.require(frame.get("file") == name + ".png", "Frame path escaped its evidence directory")
            path = directory / frame["file"]
            custody.require(path.is_file() and not path.is_symlink() and custody.sha(path) == frame.get("sha256"),
                            "Framebuffer bytes changed: " + name)
            raw = path.read_bytes()
            custody.require(raw[:8] == b"\x89PNG\r\n\x1a\n" and raw[12:16] == b"IHDR" and len(raw) > 1000, "Missing real PNG")
            width, height = struct.unpack(">II", raw[16:24])
            custody.require(width == frame.get("width") and height == frame.get("height") and width >= 400 and height >= 300,
                            "Incomplete framebuffer dimensions")
            scene = name[:-7] if suffix else name
            w, receipt = by_scene[scene], frame.get("publication_witness", {})
            expected_tick = w["first_tick"] if suffix else w["last_tick"]
            custody.require(receipt.get("world_generation") == receipt.get("uploaded_world_generation") == w["world_generation"] and
                            receipt.get("native_tick") == expected_tick and integer(receipt.get("native_revision")) and
                            integer(receipt.get("uploaded_revision")) and receipt["uploaded_revision"] >= receipt["native_revision"] and
                            integer(receipt.get("render_serial"), 1), "Framebuffer belongs to a stale native world/revision")
    before_images = {row["name"][:-7]: row["sha256"] for row in value["comparison_frames"]}
    custody.require(all(row["sha256"] != before_images[row["name"]] for row in value["frames"]),
                    "Before/after graphical frames are identical")
    observations = value.get("workbench_frame_observations", [])
    custody.require(len(observations) == len(SCENES) and {w.get("scene") for w in observations} == set(SCENES),
                    "Missing ordinary Play observations")
    for row in observations:
        custody.require(row.get("completed_window") is True and row.get("physical_owner_acceptance") is False and
                        row.get("target_semantic_ticks") == TARGETS[row["scene"]] and
                        row.get("timeout_seconds") == TIMEOUTS[row["scene"]] and
                        integer(row.get("semantic_ticks"), TARGETS[row["scene"]]) and integer(row.get("frames"), 1) and
                        all(isinstance(row.get(k), (int, float)) and math.isfinite(row[k]) and row[k] > 0 for k in
                            ("elapsed_seconds", "semantic_ticks_per_second", "frame_ms_p50", "frame_ms_p95", "frame_ms_max")),
                        "Incomplete application timing window")
        custody.require(row["elapsed_seconds"] <= TIMEOUTS[row["scene"]] + 30,
                        "Application exceeded its bounded capture watchdog")


def inventory(directory):
    custody.require(not any(p.is_symlink() for p in directory.rglob("*")), "Evidence cannot contain symlinks")
    return {str(p.relative_to(directory)).replace("\\", "/"): custody.sha(p)
            for p in sorted(directory.rglob("*")) if p.is_file() and
            "userdata" not in p.relative_to(directory).parts and p.name != "execution.json"}


def verify_execution(directory: Path, candidate: dict, engine_sha: str) -> dict:
    report = json.loads((directory / "execution.json").read_text())
    custody.require(report.get("status") == "passed" and report.get("graphical") is True and
                    report.get("godot_sha256") == engine_sha and report.get("godot_version") == custody.VERSION and
                    all(report.get(k) == candidate[k] for k in ("source_commit", "source_tree", "native_sha256", "platform")),
                    "Botanical execution belongs to a different source, engine or runtime")
    custody.require(report.get("files_sha256") == inventory(directory), "Botanical execution evidence changed")
    value = json.loads((directory / "frames/megaflora-app-readback.json").read_text())
    validate_readback(directory / "frames", value, candidate)
    custody.require(report.get("completion") == value and len(report.get("cases", [])) == 2 and
                    all(row.get("status") == "passed" and row.get("exit_code") == 0 for row in report["cases"]),
                    "Graphical completion differs from its actual process")
    return report


def execute(root: Path, candidate_directory: Path, godot: Path, evidence: Path, *,
            project: Path | None = None) -> dict:
    root, candidate_directory, godot, evidence = (p.resolve() for p in (root, candidate_directory, godot, evidence))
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
    report = {"schema": "cybersand.megaflora002.graphical-execution.v1", "status": "running", "graphical": True,
              **{k: candidate[k] for k in ("source_commit", "source_tree", "native_sha256", "platform")},
              "godot_version": version, "godot_sha256": custody.sha(godot), "platform_detail": platform.platform(),
              "physical_owner_acceptance": False, "disposition": "Draft/HOLD", "cases": []}
    command = [str(godot), "--audio-driver", "Dummy", "--path", str(selected_project)]
    try:
        report["cases"].append(custody.run_process(command + ["--headless", "--editor", "--import", "--quit"],
                               evidence / "import.log", environment, 900))
        graphical = ["--rendering-method", "gl_compatibility", "--max-fps", "30"]
        if target == "windows": graphical += ["--rendering-driver", "opengl3_angle"]
        result = custody.run_process(command + graphical + ["--script", "res://tests/test_megaflora002_app.gd"],
                                     evidence / "app.log", environment, 7200, "MEGAFLORA_APP_RESULT")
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
        report["files_sha256"] = inventory(evidence)
        custody.write(evidence / "execution.json", report)
    return verify_execution(evidence, candidate, custody.sha(godot))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("run", "verify"))
    parser.add_argument("--root", type=Path, default=ROOT)
    for name in ("candidate", "godot", "evidence"):
        parser.add_argument("--" + name, required=True, type=Path)
    args = parser.parse_args()
    if args.command == "run": result = execute(args.root, args.candidate, args.godot, args.evidence)
    else: result = verify_execution(args.evidence, custody.verify(args.root, args.candidate), custody.sha(args.godot))
    print(json.dumps({"status": result["status"], "source_commit": result["source_commit"], "scenes": len(SCENES)}))


if __name__ == "__main__":
    main()
