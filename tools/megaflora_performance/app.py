"""Additional source-bound ordinary Workbench mature, cut and live-edit proof.

The original thirteen scenes and native timing gates remain unchanged. This
separate graphical diagnostic records its actual cut tick and observed repair;
it never substitutes for the historical 8192-tick pre-cut-rest requirement.
"""
from __future__ import annotations

import argparse
import importlib.util
import json
import math
import os
from pathlib import Path
import struct
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
# Other retained tools also have a module named qualification. Load the exact
# botanical validator rather than accepting whichever module was imported first.
_spec = importlib.util.spec_from_file_location("megaflora_performance_botanical_qualification",
                                             ROOT / "tools/megaflora002/qualification.py")
assert _spec is not None and _spec.loader is not None
botanical = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(botanical)
custody = botanical.custody
FIXTURE = "godot/tests/fixtures/megaflora_performance_rest_cut.json"
SCRIPT = "godot/tests/test_megaflora_performance_app.gd"
ORIGINAL_RECIPE = ("docs/operations/megaflora/evidence/botanical-costs/run46812216516-e098bbf6/"
                   "original/wake-observer/botanical-rested-cut-recovery-2048x1024/seed-recipe.rects")
ORIGINAL_RECIPE_SHA256 = "e7bc61611d28a096f6f63e08641e9d5c75e1919bb34cc56b78fdaf852f1655fa"
FRAME_ORDER = ("performance-settled", "performance-cut", "performance-recovered",
               "performance-live-edit", "performance-reopened")
FRAMES = set(FRAME_ORDER)
SCRIPT_INPUTS = {**botanical.SCRIPT_INPUTS, "performance_app_sha256": SCRIPT,
                 "performance_fixture_sha256": FIXTURE}


def fixture(root: Path) -> dict:
    value = json.loads((root / FIXTURE).read_text(encoding="utf-8"))
    custody.require(value.get("original_recipe_repository_commit") == "867b31fcb3bee9a7b092e74641e30053fe1bb27a",
                    "The original immutable recipe authority is required")
    custody.require(value.get("original_recipe_path") == ORIGINAL_RECIPE and
                    value.get("original_recipe_sha256") == ORIGINAL_RECIPE_SHA256,
                    "The exact registered long-cut recipe identity is required")
    raw = custody.git(root, "show", value["original_recipe_repository_commit"] + ":" + ORIGINAL_RECIPE)
    import hashlib
    rows = [[int(number) for number in line.split()] for line in raw.decode().splitlines() if line.strip()]
    custody.require(hashlib.sha256(raw).hexdigest() == value.get("original_recipe_sha256") and
                    rows[0] == [2048, 1024, len(rows) - 1] and value.get("rectangles") == rows[1:] and
                    value.get("extent") == [2048, 1024] and value.get("cut_rectangle") == [256, 789, 1536, 3] and
                    value.get("minimum_growth_ticks") == 32768 and value.get("literal_rest_steps") == 257 and
                    value.get("maximum_response_steps") == 4096 and value.get("consecutive_response_rest_steps") == 32,
                    "Original recipe, diagnostic horizons or cut geometry changed")
    return value


def idle(row: dict) -> bool:
    return all(row.get(key) == 0 for key in ("visited_cells", "scheduled_jobs", "eligible_cores", "moves"))


def validate(directory: Path, value: dict, candidate: dict, authored: dict) -> None:
    require = custody.require
    require(value.get("schema") == "cybersand.megaflora-performance.app.v1" and value.get("ok") is True and
            botanical.integer(value.get("checks"), 1) and value.get("failures") == [] and value.get("native_backend") is True,
            "Actual ordinary native Workbench checks did not complete")
    require(value.get("physical_owner_acceptance") is False and value.get("disposition") == "Draft/HOLD",
            "Hosted execution cannot accept the owner's physical machine")
    identity = value.get("source_identity", {})
    require(identity.get("source_sha") == candidate["source_commit"] and
            identity.get("native_sha256") == identity.get("expected_native_sha256") == candidate["native_sha256"] and
            identity.get("godot") == "4.7-stable (official)" and identity.get("display") not in (None, "", "headless") and
            identity.get("os") == {"linux": "Linux", "windows": "Windows"}[candidate["platform"]],
            "Source, runtime, engine or actual target display differs")
    for key, path in SCRIPT_INPUTS.items():
        require(identity.get(key) == candidate["execution_inputs"].get(path), "Executed input differs: " + path)
    result = value.get("performance", {})
    require(result.get("recipe") == authored and result.get("natural_shutdown") is True,
            "Recipe or ordinary shutdown acknowledgement differs")
    generation = result.get("generation")
    require(botanical.integer(generation, 1), "Native generation is absent")
    transitions = value.get("authored_transitions", [])
    require(len(transitions) == 2 and {row.get("scene") for row in transitions} ==
            {"performance-rested-cut", "performance-authored-reopen"}, "Missing ordinary replacement receipts")
    installed = {row["scene"]: row for row in transitions}
    for row in transitions:
        require(all(botanical.integer(row.get(key), 1) for key in
                    ("previous_generation", "world_generation", "request_serial", "applied_request_serial")) and
                row["world_generation"] > row["previous_generation"] and
                row["request_serial"] == row["applied_request_serial"] and row.get("request_applied") is True and
                botanical.integer(row.get("native_tick")), "Unacknowledged native replacement")
    require(installed["performance-rested-cut"]["world_generation"] == generation and
            installed["performance-authored-reopen"]["previous_generation"] == generation,
            "Replacement generations do not describe this specimen")
    for name in ("seed_census", "mature_census", "recovered_census", "live_edit_census", "reopened_census"):
        census = result.get(name, {})
        botanical.census(census)
        require(census.get("extent") == [2048, 1024], "Diagnostic World extent changed")
    require(0 < result["seed_census"]["megaflora_cells"] < result["mature_census"]["megaflora_cells"] and
            result["reopened_census"]["megaflora_cells"] == result["seed_census"]["megaflora_cells"],
            "Grown forest or authored-start reopening missing")
    samples = value.get("samples", [])
    require(0 < len(samples) <= 100000, "Missing or unbounded application observations")
    for row in samples:
        require(all(botanical.integer(row.get(key)) for key in
                    ("tick", "visited_cells", "scheduled_jobs", "eligible_cores", "moves", "world_generation")) and
                row["world_generation"] == generation and
                type(row.get("native_ms")) in (int, float) and math.isfinite(row["native_ms"]) and row["native_ms"] >= 0 and
                type(row.get("acknowledgement_ms")) in (int, float) and
                math.isfinite(row["acknowledgement_ms"]) and row["acknowledgement_ms"] >= 0,
                "Invalid native observation")
    phases = {name: [row for row in samples if row.get("phase") == name]
              for name in ("mature-before-cut", "damage-response", "mature-after-cut")}
    for name in ("mature-before-cut", "mature-after-cut"):
        rows = phases[name]
        require(len(rows) == 257 and all(idle(row) for row in rows) and
                all(b["tick"] == a["tick"] + 1 for a, b in zip(rows, rows[1:])),
                "A complete literal rest window across epoch rollover is required: " + name)
    before, response, after = (phases[name] for name in ("mature-before-cut", "damage-response", "mature-after-cut"))
    require(before[0]["tick"] >= 32768 and result.get("cut_tick") == before[-1]["tick"] and
            1 <= len(response) <= 4096 and result.get("response_steps") == len(response) and
            response[0]["tick"] == result["cut_tick"] + 1 and
            all(b["tick"] == a["tick"] + 1 for a, b in zip(response, response[1:])) and
            len(response) >= 32 and all(idle(row) for row in response[-32:]) and
            any(row["visited_cells"] > 0 for row in response) and result.get("local_wake_observed") is True and
            after[0]["tick"] == response[-1]["tick"] + 1,
            "Cut timing, actual wake or complete return to rest differs")
    first, erased, recovered = (result.get(key, []) for key in
                               ("cut_before_materials", "cut_erased_materials", "cut_recovered_materials"))
    require(len(first) == len(erased) == len(recovered) == 4608 and
            all(botanical.integer(n) and n < 198 and n != 10 for n in first + erased + recovered),
            "Full cut-plane material observations are required")
    flora = lambda n: 167 <= n <= 197
    require(all(b == (0 if flora(a) else a) for a, b in zip(first, erased)) and
            result.get("cut_cells") == sum(map(flora, first)) > 0,
            "Ordinary PAINT did not remove precisely the selected living tissue")
    require(result.get("regrown_cut_cells") == sum(flora(a) and flora(b) for a, b in zip(first, recovered)),
            "Observed cut-plane recolonisation is inconsistent")
    require(botanical.integer(result.get("live_edit_tick")) and result["live_edit_tick"] > after[-1]["tick"],
            "Live editing did not advance the ordinary World")
    require(result.get("live_edit_before_materials") == [0] * 25 and result.get("live_edit_cells") == 13 and
            result["live_edit_census"]["counts"][2] == result["recovered_census"]["counts"][2] + 13 and
            result["reopened_census"]["counts"][2] == result["seed_census"]["counts"][2] + 13,
            "Ordinary live Sand paint or its authored reopening has no actual material effect")
    windows = value.get("play_windows", [])
    require(len(windows) == 1 and windows[0].get("phase") == "growth" and
            windows[0].get("requested_ticks") == 32768 and windows[0].get("completed_ticks", -1) >= 32768 and
            windows[0].get("timeout_seconds") == 1800 and 0 < windows[0].get("elapsed_seconds", 0) <= 1830,
            "The additional application growth window is incomplete")
    window = windows[0]
    require(botanical.integer(window.get("first_tick")) and botanical.integer(window.get("last_tick")) and
            window["first_tick"] == installed["performance-rested-cut"]["native_tick"] and
            window["last_tick"] - window["first_tick"] == window["completed_ticks"] and
            before[0]["tick"] == window["last_tick"] + 1 and botanical.integer(window.get("frames"), 1),
            "Growth, literal rest and installed World timelines differ")
    frames = value.get("frames", [])
    require(tuple(row.get("name") for row in frames) == FRAME_ORDER,
            "Missing settled, cut, response, live-edit or reopened framebuffer")
    for row in frames:
        require(row.get("file") == row["name"] + ".png", "Framebuffer path escaped its directory")
        path = directory / row["file"]
        require(path.is_file() and not path.is_symlink() and custody.sha(path) == row.get("sha256"), "Framebuffer changed")
        raw = path.read_bytes()
        require(raw[:8] == b"\x89PNG\r\n\x1a\n" and raw[12:16] == b"IHDR" and len(raw) > 1000,
                "Actual graphical PNG missing")
        width, height = struct.unpack(">II", raw[16:24])
        require(width == row.get("width") and height == row.get("height") and width >= 400 and height >= 300,
                "Framebuffer dimensions differ")
        witness = row.get("publication_witness", {})
        require(botanical.integer(witness.get("world_generation"), 1) and
                botanical.integer(witness.get("uploaded_world_generation"), 1) and
                witness["world_generation"] == witness.get("uploaded_world_generation") and
                botanical.integer(witness.get("native_revision")) and
                botanical.integer(witness.get("uploaded_revision")) and botanical.integer(witness.get("native_tick")) and
                witness.get("uploaded_revision", -1) >= witness["native_revision"] and
                botanical.integer(witness.get("render_serial"), 1), "Stale graphical publication")
        expected_tick = {"performance-settled": result["cut_tick"], "performance-cut": result["cut_tick"],
                         "performance-recovered": after[-1]["tick"], "performance-live-edit": result["live_edit_tick"],
                         "performance-reopened": installed["performance-authored-reopen"]["native_tick"]}[row["name"]]
        expected_generation = (installed["performance-authored-reopen"]["world_generation"]
                               if row["name"] == "performance-reopened" else generation)
        require(witness.get("native_tick") == expected_tick and witness["world_generation"] == expected_generation,
                "Framebuffer belongs to another observation phase")
    frames_by_name = {row["name"]: row["publication_witness"] for row in frames}
    require(frames_by_name["performance-cut"]["native_revision"] >
            frames_by_name["performance-settled"]["native_revision"], "Erasure has no new native publication revision")
    for previous, current in zip(frames, frames[1:]):
        a, b = previous["publication_witness"], current["publication_witness"]
        if a["world_generation"] == b["world_generation"]:
            require(all(b[key] >= a[key] for key in ("native_tick", "native_revision", "uploaded_revision", "render_serial")),
                    "Graphical publication regresses within the same native World")


def execute(root: Path, candidate_directory: Path, godot: Path, evidence: Path, *,
            project: Path | None = None) -> dict:
    root, candidate_directory, godot, evidence = (p.resolve() for p in (root, candidate_directory, godot, evidence))
    target = "windows" if os.name == "nt" else "linux"
    candidate = custody.verify(root, candidate_directory, target)
    selected_project = project.resolve() if project is not None else root / "godot"
    if project is not None:
        custody.verify_project_inputs(selected_project, candidate)
    authored = fixture(root)
    custody.require(not evidence.exists(), "Keep original observations; use a new evidence directory")
    version = subprocess.check_output([str(godot), "--version"], text=True, timeout=30).strip()
    custody.require(version == custody.VERSION, "Use the exact pinned Godot engine")
    custody.require(custody.sha(selected_project / custody.RUNTIMES[target].removeprefix("godot/")) == candidate["native_sha256"], "Installed runtime differs")
    evidence.mkdir(parents=True)
    environment = dict(os.environ)
    environment.pop("MEGAFLORA_APP_SCENES", None)
    environment.update(MEGAFLORA_APP_EVIDENCE_DIR=str(evidence / "frames"),
                       MEGAFLORA_EXPECTED_NATIVE_SHA256=candidate["native_sha256"], MEGAFLORA_SOURCE_SHA=candidate["source_commit"],
                       APPDATA=str(evidence / "userdata"), LOCALAPPDATA=str(evidence / "userdata"),
                       XDG_DATA_HOME=str(evidence / "userdata"), XDG_CONFIG_HOME=str(evidence / "userdata"))
    report = {"schema": "cybersand.megaflora-performance.app-execution.v1", "status": "running", "cases": [],
              **{key: candidate[key] for key in ("source_commit", "source_tree", "native_sha256", "platform")},
              "godot_sha256": custody.sha(godot), "godot_version": version, "graphical": True,
              "physical_owner_acceptance": False, "disposition": "Draft/HOLD"}
    command = [str(godot), "--audio-driver", "Dummy", "--path", str(selected_project)]
    try:
        report["cases"].append(custody.run_process(command + ["--headless", "--editor", "--import", "--quit"],
                                                  evidence / "import.log", environment, 900))
        graphical = ["--rendering-method", "gl_compatibility", "--max-fps", "30"]
        if target == "windows": graphical += ["--rendering-driver", "opengl3_angle"]
        result = custody.run_process(command + graphical + ["--script", "res://tests/test_megaflora_performance_app.gd"],
                                     evidence / "app.log", environment, 3600, "MEGAFLORA_PERFORMANCE_APP_RESULT")
        report["cases"].append(result)
        report["completion"] = result["completion"]
        validate(evidence / "frames", report["completion"], candidate, authored)
        custody.verify(root, candidate_directory, target)
        if project is not None:
            custody.verify_project_inputs(selected_project, candidate, after_import=True)
        custody.require(custody.sha(selected_project / custody.RUNTIMES[target].removeprefix("godot/")) == candidate["native_sha256"], "Runtime changed")
        report["status"] = "passed"
    except BaseException as error:
        report.update(status="failed", error=str(error))
        raise
    finally:
        report["files_sha256"] = botanical.inventory(evidence)
        custody.write(evidence / "execution.json", report)
    return report


def verify_execution(root: Path, directory: Path, candidate: dict, engine_sha: str) -> dict:
    report = json.loads((directory / "execution.json").read_text(encoding="utf-8"))
    custody.require(report.get("status") == "passed" and report.get("graphical") is True and
                    report.get("godot_sha256") == engine_sha and report.get("godot_version") == custody.VERSION and
                    all(report.get(key) == candidate[key] for key in
                        ("source_commit", "source_tree", "native_sha256", "platform")),
                    "Additional application execution has another source, engine or runtime")
    custody.require(report.get("files_sha256") == botanical.inventory(directory), "Application evidence bytes changed")
    value = json.loads((directory / "frames/megaflora-performance-app.json").read_text(encoding="utf-8"))
    validate(directory / "frames", value, candidate, fixture(root))
    custody.require(report.get("completion") == value and len(report.get("cases", [])) == 2 and
                    all(row.get("status") == "passed" and row.get("exit_code") == 0 for row in report["cases"]),
                    "Graphical completion differs from its actual processes")
    imported, graphical = report["cases"]
    prefix = imported.get("command", [])[:5]
    render = ["--rendering-method", "gl_compatibility", "--max-fps", "30"]
    if candidate["platform"] == "windows": render += ["--rendering-driver", "opengl3_angle"]
    custody.require(len(prefix) == 5 and all(isinstance(item, str) and item for item in prefix) and
                    prefix[1:4] == ["--audio-driver", "Dummy", "--path"] and
                    Path(prefix[4].replace("\\", "/")).name == "godot" and
                    imported["command"] == prefix + ["--headless", "--editor", "--import", "--quit"] and
                    graphical.get("command") == prefix + render + ["--script", "res://tests/test_megaflora_performance_app.gd"] and
                    imported.get("timeout_seconds") == 900 and graphical.get("timeout_seconds") == 3600,
                    "Executed engine, project, graphical script or watchdog differs")
    for row, name in ((imported, "import.log"), (graphical, "app.log")):
        log = directory / name
        custody.require(row.get("log_sha256") == custody.sha(log) and
                        not custody.ERRORS.search(log.read_text(encoding="utf-8", errors="replace")),
                        "Actual application process log differs or contains a script failure")
    custody.require(graphical.get("completion") == value and
                    custody.completion((directory / "app.log").read_text(encoding="utf-8"),
                                       "MEGAFLORA_PERFORMANCE_APP_RESULT") == value,
                    "Unique process result, retained readback and validated completion differ")
    return report


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=ROOT)
    for name in ("candidate", "godot", "evidence"):
        parser.add_argument("--" + name, type=Path, required=True)
    args = parser.parse_args()
    report = execute(args.root, args.candidate, args.godot, args.evidence)
    print(json.dumps({"status": report["status"], "source": report["source_commit"], "owner_acceptance": "PENDING"}))


if __name__ == "__main__":
    main()
