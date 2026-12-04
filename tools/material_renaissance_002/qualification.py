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
RAMCACHE_MARKER = "MATERIAL_RENAISSANCE_002_RAMCACHE_RESULT"
RAMCACHE_SCHEMA = "cybersand.material-renaissance-002.ramcache-execution"
RAMCACHE_TEST = "godot/tests/material_renaissance_002_ramcache_test.gd"
RAMCACHE_SOURCES = (
    "godot/scripts/persistent_area_cache.gd", "godot/scripts/persistent_area_store.gd",
    "godot/scripts/persistent_area_clock.gd", "godot/scripts/microscenario_contract.gd",
    "godot/tests/fixtures/persistent_area_native_fixture.gd",
    "godot/tests/material_renaissance_ramcache_test.gd", RAMCACHE_TEST,
)
legacy.NATIVE_TESTS += ("material_renaissance002_artistic_tests", "material_renaissance002_living_tests")
legacy.PRESENTATION_ATLAS = "material-id-slots-000-197.png"
legacy.PRESENTATION_SIZE = (576, 408)
legacy.PRESENTATION_MARKER = re.compile(
    r"^MATERIAL_PRESENTATION_RENDER: actual pixels passed \([^\n]*all 198 ID slots,[^\n]*\)$", re.M)
native_build = legacy.native_build
native_run = legacy.native_run
execute_presentation = legacy.execute_presentation
verify_presentation = legacy.verify_presentation


def _ramcache_digest(value: object, digits: int = 64) -> bool:
    return isinstance(value, str) and re.fullmatch(r"[0-9a-f]{%d}" % digits, value) is not None


def _ramcache_samples(samples: object) -> dict[int, dict]:
    custody.require(isinstance(samples, list) and len(samples) == 6 and
                    all(isinstance(row, dict) for row in samples) and
                    [row.get("material") for row in samples] == list(range(161, 167)),
                    "RAMCACHE requires each experimental identity exactly once in native observations")
    for row in samples:
        custody.require(all(type(row.get(key)) is int for key in
                            ("material", "x", "y", "state_a", "state_b", "temperature", "count", "total_state_a")) and
                        0 <= row["x"] < 512 and 0 <= row["y"] < 512 and
                        0 <= row["state_a"] <= 65535 and 0 <= row["state_b"] <= 255 and
                        -32768 <= row["temperature"] <= 32767 and
                        0 < row["count"] <= 512 * 512 and
                        row["state_a"] <= row["total_state_a"] <= row["count"] * 65535,
                        "RAMCACHE compact-state observation is missing or outside its native bounds")
    by_id = {row["material"]: row for row in samples}
    custody.require(by_id[161]["count"] == 1 and by_id[162]["count"] == 1 and
                    by_id[163]["count"] == 1 and by_id[164]["count"] == 1 and
                    by_id[165]["count"] == 24 and by_id[166]["count"] == 40,
                    "RAMCACHE observations do not describe the bounded six-identity fixture")
    custody.require(by_id[162]["state_a"] == by_id[162]["total_state_a"] == 1 and
                    by_id[163]["state_a"] > 0 and 0 < by_id[163]["state_b"] < 96 and
                    0 < by_id[164]["state_a"] < 96 and
                    by_id[165]["state_a"] == 0 and by_id[165]["state_b"] == 128 and
                    1 < by_id[166]["state_a"] < 96 and by_id[166]["state_b"] & 128 != 0,
                    "RAMCACHE lacks an occupied pore, cure age, spent construction, remembered bit or paid packet")
    return by_id


def verify_ramcache_completion(value: dict, candidate: dict) -> None:
    """Require actual compact-state retention and an uninterrupted control."""
    custody.require(isinstance(value, dict) and value.get("schema") == "cybersand.material-renaissance-002.ramcache" and
                    type(value.get("schema_version")) is int and value["schema_version"] == 1 and
                    value.get("status") == "passed" and type(value.get("checks")) is int and value["checks"] > 0 and
                    value.get("failures") == [] and value.get("native_backend") is True,
                    "Missing successful actual-native successor RAMCACHE completion")
    custody.require(candidate.get("platform") in ("linux", "windows") and
                    value.get("os") == {"linux": "Linux", "windows": "Windows"}[candidate["platform"]] and
                    value.get("display") == "headless" and value.get("godot") == "4.7-stable (official)" and
                    type(value.get("configured_workers")) is int and value["configured_workers"] == 1 and
                    value.get("extent") == [512, 512] and value.get("material_ids") == list(range(161, 167)),
                    "RAMCACHE changed its actual platform, engine, worker scope, extent or material identities")
    custody.require(_ramcache_digest(candidate.get("native_sha256")) and
                    value.get("native_sha256") == candidate["native_sha256"] and
                    value.get("expected_native_sha256") == candidate["native_sha256"],
                    "RAMCACHE native owner differs from the authenticated candidate")
    inputs = candidate.get("execution_inputs", {})
    custody.require(isinstance(inputs, dict) and all(_ramcache_digest(inputs.get(name)) for name in RAMCACHE_SOURCES),
                    "Candidate omits a RAMCACHE probe/helper source fingerprint")
    expected_sources = {"res://" + name.removeprefix("godot/"): inputs[name] for name in RAMCACHE_SOURCES}
    custody.require(value.get("test_sha256") == inputs[RAMCACHE_TEST] and value.get("sources") == expected_sources,
                    "RAMCACHE executed another probe/helper source or omitted its source readback")
    events = value.get("events")
    custody.require(isinstance(events, list) and len(events) == 5 and all(isinstance(row, dict) for row in events) and
                    [row.get("stage") for row in events] == ["HOT", "HOT", "HOT", "WARM", "CONTINUATION"],
                    "RAMCACHE requires the exact HOT/HOT/HOT/WARM/CONTINUATION sequence")
    for row, area, completed in zip(events[:3], ("b", "a", "b"), (0, 17, 0)):
        active = row.get("active", {})
        identity = active.get("identity", {}) if isinstance(active, dict) else {}
        custody.require(row.get("area") == area and isinstance(active, dict) and isinstance(identity, dict) and
                        active.get("active") is True and active.get("failed") is False and
                        type(active.get("handle")) is int and active["handle"] > 0 and
                        type(active.get("completed_tick")) is int and active["completed_tick"] == completed and
                        identity.get("area_id") == area and identity.get("runtime_sha256") == candidate["native_sha256"] and
                        _ramcache_digest(identity.get("authored_source_sha256")) and _ramcache_digest(row.get("physical_sha256")),
                        "RAMCACHE HOT event lacks its actual source-bound active owner")
        before, after = row.get("before_counters", {}), row.get("after_counters", {})
        custody.require(isinstance(before, dict) and isinstance(after, dict) and
                        all(type(before.get(key)) is int and before[key] >= 0 and
                            type(after.get(key)) is int and after[key] == before[key]
                            for key in ("source_constructions", "native_restorations", "captures")) and
                        type(before.get("hot_activations")) is int and before["hot_activations"] >= 0 and
                        type(after.get("hot_activations")) is int and after["hot_activations"] == before["hot_activations"] + 1,
                        "RAMCACHE HOT handoff rebuilt, restored, captured or lacked an actual activation")
    custody.require(events[0]["physical_sha256"] == events[2]["physical_sha256"] and
                    events[0]["active"]["handle"] == events[2]["active"]["handle"] and
                    events[0]["active"]["handle"] != events[1]["active"]["handle"] and
                    events[0]["physical_sha256"] != events[1]["physical_sha256"],
                    "RAMCACHE HOT return changed B or failed to retain a distinct evolved A")
    warm, continued = events[3:]
    source = events[1]["active"]["identity"]["authored_source_sha256"]
    custody.require(warm.get("native_sha256") == candidate["native_sha256"] and warm.get("source_sha256") == source and
                    all(row["active"]["identity"]["authored_source_sha256"] == source for row in events[:3]) and
                    type(warm.get("completed_tick")) is int and warm["completed_tick"] == 17 and
                    warm.get("capsule_sha256") == events[1]["physical_sha256"] and
                    _ramcache_digest(warm.get("physical_hash"), 16) and
                    type(warm.get("old_handle")) is int and warm["old_handle"] == events[1]["active"]["handle"] and
                    type(warm.get("fresh_handle")) is int and warm["fresh_handle"] > 0 and
                    warm["fresh_handle"] not in (warm["old_handle"], events[0]["active"]["handle"]),
                    "RAMCACHE WARM event lacks exact retained A bytes, source or a fresh native handle")
    retained_samples = _ramcache_samples(warm.get("samples"))
    custody.require(type(continued.get("ticks")) is int and continued["ticks"] == 32 and
                    type(continued.get("completed_tick")) is int and continued["completed_tick"] == 49 and
                    continued.get("byte_exact") is True and
                    continued.get("control") == "uninterrupted authored-start native owner" and
                    _ramcache_digest(continued.get("capsule_sha256")) and
                    continued["capsule_sha256"] == continued.get("control_sha256") and
                    continued["capsule_sha256"] != warm["capsule_sha256"] and
                    _ramcache_digest(continued.get("physical_hash"), 16) and
                    continued.get("evolved_samples") == warm["samples"],
                    "RAMCACHE continuation is missing, unchanged or not byte-exact against its uninterrupted control")
    continued_samples = _ramcache_samples(continued.get("samples"))
    custody.require(retained_samples[163]["state_b"] == 17 and continued_samples[163]["state_b"] == 49 and
                    continued_samples[164]["state_a"] < retained_samples[164]["state_a"] and
                    continued_samples[166]["state_a"] < retained_samples[166]["state_a"] and
                    continued_samples[165]["total_state_a"] == 0,
                    "RAMCACHE continuation lacks real cure, construction, transport or settled memory progress")


def verify_ramcache(directory: Path, candidate: dict, godot_digest: str | None = None) -> dict:
    report = json.loads((directory / "execution.json").read_text(encoding="utf-8"))
    custody.require(report.get("schema") == RAMCACHE_SCHEMA and report.get("status") == "passed" and
                    report.get("graphical") is False and report.get("platform") == candidate["platform"] and
                    all(report.get(key) == candidate[key] for key in ("source_commit", "source_tree", "native_sha256")) and
                    report.get("candidate_sha256") == hashlib.sha256(custody.canonical(candidate)).hexdigest(),
                    "RAMCACHE execution belongs to another source, candidate or target platform")
    custody.require(report.get("godot_version") == custody.VERSION and _ramcache_digest(report.get("godot_sha256")) and
                    (godot_digest is None or report["godot_sha256"] == godot_digest),
                    "RAMCACHE execution belongs to another pinned engine")
    inventory = report.get("files_sha256")
    custody.require(isinstance(inventory, dict) and {"ramcache.log", "ramcache.receipt.json", "readback.json"} <= set(inventory),
                    "RAMCACHE inventory omits an original process or native readback artifact")
    legacy.verify_inventory(directory, inventory)
    custody.require(inventory == legacy.inventory(directory), "RAMCACHE evidence inventory is incomplete or changed")
    receipt = json.loads((directory / "ramcache.receipt.json").read_text(encoding="utf-8"))
    log = directory / "ramcache.log"
    text = log.read_text(encoding="utf-8", errors="replace")
    command = receipt.get("command", [])
    custody.require(receipt == report.get("process") and receipt.get("status") == "passed" and
                    type(receipt.get("exit_code")) is int and receipt["exit_code"] == 0 and
                    receipt.get("log_sha256") == custody.sha(log) and not custody.ERRORS.search(text) and
                    isinstance(command, list) and all(isinstance(arg, str) for arg in command) and
                    "--headless" in command and command.count("--script") == 1 and
                    command[-2:] == ["--script", "res://" + RAMCACHE_TEST.removeprefix("godot/")],
                    "RAMCACHE original process failed, changed or executed another script")
    value = custody.completion(text, RAMCACHE_MARKER)
    custody.require(value == receipt.get("completion") and
                    json.loads((directory / "readback.json").read_text(encoding="utf-8")) == value,
                    "RAMCACHE original process and native readback disagree")
    verify_ramcache_completion(value, candidate)
    return report


def execute_ramcache(root: Path, candidate_directory: Path, godot: Path, evidence: Path,
                     inherited_environment: dict | None = None) -> dict:
    target = "windows" if os.name == "nt" else "linux"
    candidate = custody.verify(root, candidate_directory, target)
    custody.require(not evidence.exists(), "RAMCACHE evidence is immutable; choose a new directory")
    custody.require(subprocess.check_output([str(godot), "--version"], text=True, timeout=30).strip() == custody.VERSION,
                    "RAMCACHE requires the exact repository Godot pin")
    runtime = root / custody.RUNTIMES[target]
    custody.require(custody.sha(runtime) == candidate["native_sha256"], "RAMCACHE installed runtime differs from candidate")
    evidence.mkdir(parents=True)
    environment = dict(inherited_environment or os.environ)
    environment.update(APPDATA=str(evidence / "userdata"), XDG_DATA_HOME=str(evidence / "userdata"),
                       CYBERSAND_SOURCE_REVISION=candidate["source_commit"],
                       MATERIAL_RENAISSANCE_EXPECTED_NATIVE_SHA256=candidate["native_sha256"],
                       MATERIAL_RENAISSANCE_002_RAMCACHE_EVIDENCE_DIR=str(evidence))
    for key in ("MATERIAL_LAB_CACHED_ONLY", "MATERIAL_LAB_SKIP_COMPILE"):
        environment.pop(key, None)
    command = [str(godot), "--headless", "--audio-driver", "Dummy", "--path", str(root / "godot"),
               "--script", "res://" + RAMCACHE_TEST.removeprefix("godot/")]
    report = {"schema": RAMCACHE_SCHEMA, "status": "running", "platform": target,
              "platform_detail": platform.platform(), "graphical": False,
              **{key: candidate[key] for key in ("source_commit", "source_tree", "native_sha256")},
              "candidate_sha256": custody.sha(candidate_directory / custody.MANIFEST),
              "godot_version": custody.VERSION, "godot_sha256": custody.sha(godot)}
    try:
        report["process"] = custody.run_process(command, evidence / "ramcache.log", environment, 300, RAMCACHE_MARKER)
        value = report["process"]["completion"]
        verify_ramcache_completion(value, candidate)
        custody.require(json.loads((evidence / "readback.json").read_text(encoding="utf-8")) == value,
                        "RAMCACHE native readback differs from the original process completion")
        custody.verify(root, candidate_directory, target)
        custody.require(custody.sha(runtime) == candidate["native_sha256"], "RAMCACHE runtime changed during execution")
        report["status"] = "passed"
    except BaseException as error:
        report.update(status="failed", error=str(error))
        raise
    finally:
        report["files_sha256"] = legacy.inventory(evidence)
        custody.write(evidence / "execution.json", report)
    return verify_ramcache(evidence, candidate, custody.sha(godot))


def verify_gallery_completion(directory: Path, value: dict, candidate: dict, graphical: bool) -> None:
    custody.require(value.get("native_backend") is True and value.get("owner_acceptance") == "PENDING",
                    "Gallery requires actual native ownership and pending physical acceptance")
    identity = value.get("source_identity")
    custody.require(isinstance(identity, dict) and identity.get("native_sha256") == candidate["native_sha256"],
                    "Gallery native readback belongs to another runtime")
    custody.require(candidate.get("platform") in ("linux", "windows") and
                    identity.get("os") == {"linux": "Linux", "windows": "Windows"}[candidate["platform"]] and
                    value.get("godot") == identity.get("godot") == "4.7-stable (official)" and
                    isinstance(value.get("display"), str) and bool(value["display"]) and
                    identity.get("display") == value["display"] and
                    (value["display"] != "headless" if graphical else value["display"] == "headless"),
                    "Gallery native readback changed its actual platform, engine or display mode")
    custody.require(value.get("test_sha256") == candidate["execution_inputs"]["godot/tests/material_renaissance_002_test.gd"],
                    "Gallery executed a different test source")
    witnesses = value.get("native_material_witnesses", [])
    custody.require(len(witnesses) == len(LABORATORY_SCENES) and
                    {w.get("scene") for w in witnesses} == set(LABORATORY_SCENES) and
                    all(w.get("ordinary_workbench") is True and
                        all(type(w.get(k)) is int for k in ("native_ticks", "first_tick", "last_tick", "world_generation")) and
                        w["first_tick"] >= 0 and w["native_ticks"] == w["last_tick"] - w["first_tick"] and
                        w["native_ticks"] >= 1024 for w in witnesses),
                    "All six gallery starts require 1024 real native ticks in ordinary Workbench")
    transitions = value.get("authored_transitions", [])
    expected_transitions = set(LABORATORY_SCENES) | {"laboratory-authored-reopen"}
    custody.require(len(transitions) == len(expected_transitions) and
                    {t.get("scene") for t in transitions} == expected_transitions,
                    "Each authored reopen and gallery load requires its native replacement receipt")
    for transition in transitions:
        custody.require(all(type(transition.get(k)) is int for k in
                            ("previous_generation", "world_generation", "request_serial", "applied_request_serial", "native_tick")) and
                        transition["world_generation"] > transition["previous_generation"] > 0 and
                        transition["request_serial"] == transition["applied_request_serial"] > 0 and
                        transition.get("request_applied") is True and transition["native_tick"] >= 0,
                        "Authored replacement must acknowledge the exact request in a newer native generation")
    by_scene = {w["scene"]: w for w in witnesses}
    for transition in transitions:
        if transition["scene"] in by_scene:
            witness = by_scene[transition["scene"]]
            custody.require(transition["world_generation"] == witness["world_generation"] and
                            transition["native_tick"] == witness["first_tick"],
                            "Gallery playback does not belong to its acknowledged authored native start")
    boundary = next(w for w in witnesses if w["scene"] == "mr002-boundary-atelier")
    custody.require(boundary.get("recipe_readback") == {
        "160,419": 145, "192,419": 164, "193,419": 0,
        "210,299": 164, "366,299": 164, "139,404": 140},
        "Gallery lacks native paid-construction endpoint, inhibition and consumed-feed witnesses")
    def counts(scene: str, region: str, bounds: list[int], identities: tuple[int, ...]) -> tuple[dict, dict]:
        phases = by_scene[scene].get("material_id_counts", {})
        result = []
        for phase in ("before", "after"):
            entry = phases.get(phase, {}).get(region, {})
            totals = entry.get("counts", {})
            custody.require(entry.get("region") == bounds and set(totals) == {str(i) for i in identities} and
                            all(type(n) is int and n >= 0 for n in totals.values()) and
                            sum(totals.values()) <= bounds[2] * bounds[3],
                            "Gallery recipe census is missing, outside its native region, or invalid")
            result.append(totals)
        return result[0], result[1]

    initial, final = counts("mr002-crystal-garden", "seeded", [26, 46, 132, 220], (122, 161))
    custody.require(initial["122"] == 1 and sum(initial.values()) == 132 * 220 and
                    final["122"] > initial["122"] and final["161"] < initial["161"] and
                    sum(final.values()) == sum(initial.values()),
                    "Crystal garden must convert finite solution into additional real Quartz")
    initial, final = counts("mr002-crystal-garden", "unseeded", [354, 46, 132, 220], (122, 161))
    custody.require(initial["122"] == 0 and initial["161"] == 132 * 220 and final == initial,
                    "Crystal garden requires its unchanged unseeded control")
    initial, final = counts("mr002-foam-foundry", "oil_bowl", [26, 278, 216, 204], (16, 135, 136, 137, 163))
    custody.require(initial["163"] > 0 and initial["16"] > 0 and
                    initial["135"] + initial["136"] + initial["137"] == 0 and
                    final["163"] == 0 and final["136"] > initial["163"] and
                    final["16"] + final["135"] + final["136"] == initial["16"],
                    "Foam foundry requires expanded and cured products with actual Oil accounting")
    fed_first, fed_last = counts("mr002-nutrient-conservatory", "fed", [10, 10, 492, 277], (139, 140, 150, 154, 155, 166))
    unfed_first, unfed_last = counts("mr002-nutrient-conservatory", "unfed", [10, 289, 492, 213], (139, 140, 150, 154, 155, 166))
    flora = ("150", "154", "155")
    custody.require(all(fed_first[i] == unfed_first[i] == 1 and fed_last[i] > 1 and unfed_last[i] > 1 for i in flora) and
                    fed_first["139"] == 3 and fed_first["140"] == 0 and fed_last["139"] == 0 and fed_last["140"] == 3 and
                    unfed_first["139"] == unfed_first["140"] == unfed_last["139"] == unfed_last["140"] == 0 and
                    sum(fed_last[i] for i in flora) > sum(unfed_last[i] for i in flora),
                    "Conservatory requires matched flora, consumed finite feed, waste and additional paid growth")
    if not graphical:
        return
    custody.require(value.get("display") not in (None, "", "headless"), "Headless gallery cannot count as graphical")
    for key, suffix in (("frames", ""), ("comparison_frames", "-before")):
        frames = value.get(key, [])
        expected = {name + suffix for name in LABORATORY_SCENES}
        custody.require(len(frames) == len(expected) and {f.get("name") for f in frames} == expected,
                        "Gallery requires all six actual before and after framebuffers")
        for frame in frames:
            scene = frame["name"][:-len(suffix)] if suffix else frame["name"]
            witness = by_scene[scene]
            publication = frame.get("publication_witness", {})
            custody.require(all(type(publication.get(k)) is int for k in
                                ("world_generation", "native_revision", "native_tick", "uploaded_world_generation", "uploaded_revision", "render_serial")) and
                            publication["world_generation"] == publication["uploaded_world_generation"] == witness["world_generation"] and
                            publication["uploaded_revision"] >= publication["native_revision"] >= 0 and
                            publication["native_tick"] == witness["first_tick" if suffix else "last_tick"] and
                            publication["render_serial"] > 0,
                            "Gallery framebuffer must publish the current paused native World and revision")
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
    command = receipt.get("command")
    custody.require(isinstance(command, list) and len(command) >= 8 and
                    all(isinstance(argument, str) and bool(argument) for argument in command),
                    "Gallery original process omitted its executable, project or arguments")
    mode = (["--rendering-method", "gl_compatibility", "--max-fps", "30"]
            if graphical else ["--headless"])
    if graphical and candidate["platform"] == "windows":
        mode += ["--rendering-driver", "opengl3_angle"]
    custody.require(command[1:] == ["--audio-driver", "Dummy", "--path", command[4]] + mode +
                    ["--script", "res://tests/material_renaissance_002_test.gd"],
                    "Gallery original process changed its registered script, renderer or display mode")
    value = custody.completion(text, MARKER)
    custody.require(value == receipt.get("completion"), "Gallery completion changed")
    verify_gallery_completion(directory, value, candidate, graphical)
    ramcache_manifest = directory / "ramcache/execution.json"
    custody.require(ramcache_manifest.is_file() and report.get("ramcache_sha256") == custody.sha(ramcache_manifest),
                    "Gallery omitted or changed its successor RAMCACHE qualification")
    verify_ramcache(directory / "ramcache", candidate, report["godot_sha256"])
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
        execute_ramcache(root, candidate_directory, godot, evidence / "ramcache", inherited_environment)
        report["ramcache_sha256"] = custody.sha(evidence / "ramcache/execution.json")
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
