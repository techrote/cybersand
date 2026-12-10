#!/usr/bin/env python3
"""Replay ordinary original observer artifacts using exact registered readers."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path, PureWindowsPath
import re
import struct

from original_routes import BASELINE, ROUTES, git, load_originals, protected_inputs, select
from read_mature_phases import strict_json, require
from run_originals import validate_case

PRODUCTION = ("main.gd", "exact_material_upload.gd", "palette_material_domain_certificate.gd",
              "vapour_source_certificate.gd", "emission_presentation_reuse.gd")
ORIGINAL_TERMINALS = {
    "test_workbench_water_composition_native": ("PUBPRES_WATER_COMPOSITION_NATIVE_RESULT", "checks", 213, False),
    "test_paint_capture_slice": ("PAINT_CAPTURE_SLICE", "checks", 95, False),
    "test_workbench_presentation_submission": ("ACTUAL_SUBMISSION_RESULT", "checks", 12, False),
    "test_workbench_presentation_member_history": ("PUBPRES_MEMBER_HISTORY_RESULT", "checks", 23, False),
    "test_palette_shader_compile_bounds": ("PALETTE_COMPILE_BOUNDS_RESULT", "assertions", 34, False),
    "test_palette_rendering_contract": ("PALETTE_RENDERING_CONTRACT_TEST", "checks", 12, False),
    "test_palette_full_history_variant": ("PALETTE_FULL_HISTORY_VARIANT_TEST", "checks", 139, False),
    "test_palette_fragment_source_contract": ("PALETTE_FRAGMENT_SOURCE_CONTRACT", "checks", 32, False),
    "test_palette_material_domain": ("PALETTE_MATERIAL_DOMAIN_RESULT", "checks", 686, False),
    "test_palette_static_region_cache": ("PALETTE_STATIC_REGION_RESULT", "checks", 54, False),
    "test_full_image_ring_publication": ("FULL_IMAGE_RING_RESULT", "checks", 475, True),
    "test_full_image_ring_main_recovery": ("FULL_IMAGE_RING_MAIN_RESULT", "checks", 32, True),
    "test_material_deadline_main_history": ("MATERIAL_DEADLINE_MAIN_RESULT", "checks", 46, True),
    "test_material_steps_main_history": ("MATERIAL_STEPS_MAIN_RESULT", "checks", 32, True),
    "test_palette_static_region_prefix": ("PALETTE_STATIC_REGION_PREFIX_RESULT", "checks", 86, False),
}


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def side_transport(text, root, source):
    def terminal(prefix):
        rows = [strict_json(line[len(prefix) + 1:]) for line in text.splitlines() if line.startswith(prefix + " ")]
        require(len(rows) == 1, "One complete original transport footer required")
        return rows[0]
    alpha, rgb = terminal("PALETTE_SIDE_ALPHA_TRANSPORT"), terminal("PALETTE_SIDE_RGB_TRANSPORT")
    palette = git(root, "show", source + ":godot/shaders/material_palette.gdshader")
    start = palette.index(b"float material_side_rgb_component(")
    finish = palette.index(b"vec4 material_side_colour(", start)
    require(alpha["failures"] == 0 and alpha["mismatches"] == [] and alpha["values"] == 5127
            and alpha["production_sha256"] == hashlib.sha256(palette).hexdigest()
            and alpha["functions_sha256"] == hashlib.sha256(palette[start:finish]).hexdigest()
            and alpha["driver"] == "opengl3_angle" and alpha["adapter"].startswith("ANGLE ("),
            "Complete original actual alpha transport or source identity differs")
    expected = [0x0, 0x80000000, 0x3f800000, 0xbf800000, 0x40846000, 0xc0846000,
                0x40500000, 0x3f538000, 0x3e59a000, 0x3e88a000, 0x3e95e000, 0x3f52e000,
                0x3f63c000, 0x477fe000, 0xc77fe000, 0x38800000, 0x33800000, 0x0, 0x34000000,
                0xb4000000, 0x3f800000, 0x3f804000, 0xbf800000, 0xbf804000, 0x38800000, 0x387f8000]
    require(rgb["failures"] == 0 and len(rgb["values"]) == len(expected)
            and all(row["expected_bits"] == row["observed_bits"] == bits
                    for row, bits in zip(rgb["values"], expected)),
            "Complete original RGB ties/signed-zero/subnormal/finite/HDR transport differs")
    return {"alpha": alpha, "rgb": rgb, "alpha_values": 5127, "rgb_values": 26,
            "raw_framebuffer_bytes_independently_replayed": False,
            "scope": "Original actual graphics transport footer and complete exported RGB bit rows; separate raw framebuffer tape was not exported by this fixture"}


def architecture_evidence(directory, source):
    base = directory / "architecture-context/architecture/collaborative"
    paths = ("flagships/flagships-native.json", "flagships/flagships-render.json",
             "gameplay/architecture-gameplay.json", "gameplay/architecture-gameplay-reopen.json")
    reports = [strict_json((base / name).read_bytes()) for name in paths]
    for value, count in zip(reports, (446, 40, 126, 66)):
        require(value["source_revision"] == source and value["godot"] == "4.7-stable (official)"
                and value["checks"] == count and value["failures"] in (0, []),
                "Original architecture report source, population or outcome differs")
    native, rendered, gameplay, reopened = reports
    ids = {"orbital-fabrication", "terraced-arcology", "monumental-viaduct", "biomechanical-vault"}
    require(len(native["examples"]) == 4 and {row["id"] for row in native["examples"]} == ids
            and all(row["all_tasks_completed"] is True for row in native["examples"]),
            "All four original authored native flagship populations are required")
    require(rendered["passed"] is True and rendered["display"] == "Windows" and len(rendered["renders"]) == 12
            and {(row["id"], row["view"]) for row in rendered["renders"]}
            == {(name, view) for name in ids for view in ("whole", "district-upper", "district-lower")},
            "All twelve original whole/district graphical captures are required")
    images = []
    def record_png(path, expected_digest=None, expected_size=None):
        require(path.is_file() and not path.is_symlink() and path.resolve().is_relative_to(base.resolve()),
                "Original architecture PNG is missing or escapes its artifact")
        data = path.read_bytes()
        require(data[:8] == b"\x89PNG\r\n\x1a\n" and data[12:16] == b"IHDR", "Original architecture PNG bytes invalid")
        digest = hashlib.sha256(data).hexdigest()
        size = list(struct.unpack(">II", data[16:24]))
        require(expected_digest is None or expected_digest == digest, "Original architecture capture hash differs")
        require(expected_size is None or expected_size == size, "Original architecture capture dimensions differ")
        images.append({"path": path.relative_to(base).as_posix(), "bytes": len(data), "sha256": digest, "pixels": size})
    for row in rendered["renders"]:
        require(Path(row["image"]).name == row["image"] and row["rendering_driver"] == "opengl3_angle"
                and row["rendering_method"] == "gl_compatibility" and row["display"] == "Windows"
                and row["native_source_revision"] == source, "Original architecture rendering/source scope differs")
        record_png(base / "flagships" / row["image"], row["image_sha256"], row["pixels"])
    tick_source = "CyberSimulationWorker.take_latest_snapshot(0).tick_index"
    for value in (gameplay, reopened):
        require(value["passed"] is True and value["display"] == "Windows" and value["native_tick_source"] == tick_source
                and len(value["attempts"]) == 4 and {row["id"] for row in value["attempts"]} == ids,
                "Original four-route gameplay/reopen population is incomplete")
    require(reopened["route_report_sha256"] == sha(base / paths[2]) and reopened["route_source_revision"] == source,
            "Original reopening did not consume the exact prior authored gameplay report")
    for row in gameplay["attempts"]:
        require(row["status"] == "completed" and row["actor_fault"] == "" and row["worker_failed"] is False
                and row["workbench_frame_error"] == "" and row["native_ticks"] > 0 and row["actor_ticks"] > 0,
                "Original authored gameplay did not naturally complete")
        record_png(base / "gameplay" / (row["id"] + "-actual-workbench.png"))
    require(all(row["fresh_commands_accepted"] is True and row["native_ticks"] > 0 for row in reopened["attempts"]),
            "Original reopening failed fresh native commands")
    return {"status": "PASS", "report_sha256": {name: sha(base / name) for name in paths},
            "checks": [446, 40, 126, 66], "captures": images,
            "original_routes": [{"id": row["id"], "native_ticks": row["native_ticks"], "actor_ticks": row["actor_ticks"]}
                                for row in gameplay["attempts"]],
            "reopen_routes": [{"id": row["id"], "native_ticks": row["native_ticks"], "actor_ticks": row["actor_ticks"]}
                              for row in reopened["attempts"]],
            "scope": "Original authored native, graphical, actor and reopen evidence; original native_source_revision labels projected application data, while the separate runtime receipt retains genuine compiled source"}


def external_profile_evidence(directory, value, root):
    custody = value.get("profile_custody", {})
    if not custody.get("external_owned_root"):
        require(value["status"] != "passed", "A passing Material Lab route must retain its external authoring profiles")
        return {"status": "NOT_PRESENT_IN_OLD_OBSERVER", "original_failure_retained": True}
    require(custody["created_new_empty"] is True and custody["copy_after_all_original_children_return"] is True
            and custody["archived"] is True and custody["cleanup_completed"] is True,
            "Original authoring profile custody or retirement is incomplete")
    external = PureWindowsPath(custody["path"])
    source_root = PureWindowsPath(custody["source_root"])
    require(external.is_absolute() and source_root.is_absolute() and not external.is_relative_to(source_root),
            "Original authoring response root must be outside the source checkout")
    require(custody["manifest"] == "material-lab-profile-evidence.json", "Known profile manifest required")
    path = directory / custody["manifest"]
    require(path.is_file() and not path.is_symlink() and sha(path) == custody["manifest_sha256"],
            "Copied original authoring evidence manifest differs")
    manifest = strict_json(path.read_bytes())
    require(manifest["schema"] == "cybersand.006c.material-lab-profile-evidence.v1"
            and manifest["original_profile_root"] == custody["path"]
            and manifest["retained_root"] == "material-lab-profile-evidence", "Profile evidence scope differs")
    retained = directory / manifest["retained_root"]
    require(retained.is_dir() and not retained.is_symlink(), "Actual retained authoring evidence is missing")
    names = set()
    for row in manifest["files"]:
        name = Path(row["path"])
        require(not name.is_absolute() and ".." not in name.parts and str(name) not in names,
                "Unique bounded authoring evidence paths required")
        names.add(str(name))
        artifact = retained / name
        require(artifact.is_file() and not artifact.is_symlink() and artifact.resolve().is_relative_to(retained.resolve())
                and artifact.stat().st_size == row["bytes"] and sha(artifact) == row["sha256"],
                "Original profile artifact bytes differ: " + str(name))
    actual = {str(path.relative_to(retained)) for path in retained.rglob("*") if path.is_file()}
    require(names == actual and len(names) == custody["files"]
            and sum(row["bytes"] for row in manifest["files"]) == manifest["total_bytes"] == custody["bytes"],
            "Original profile retention population differs")
    expected_keys = {"APPDATA", "LOCALAPPDATA", "TEMP", "TMP", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"}
    for row in value["cases"]:
        require(set(row["profile_roots"]) == expected_keys
                and all(PureWindowsPath(path).is_relative_to(external) for path in row["profile_roots"].values()),
                "Original child did not execute inside the owned external profile")
    toolchain = value["material_lab_toolchain"]
    original_workflow = git(root, "show", BASELINE + ":.github/workflows/gdextension.yml")
    original_compiler = r"C:\mingw64\bin\g++.exe"
    expected_environment = {"CYBERSAND_LAB_CXX": original_compiler}
    require(original_workflow.decode().splitlines().count("      CYBERSAND_LAB_CXX: '" + original_compiler + "'") == 1
            and toolchain["source_workflow_sha256"] == hashlib.sha256(original_workflow).hexdigest()
            and toolchain["original_environment"] == expected_environment
            and PureWindowsPath(toolchain["resolved_path"]) == PureWindowsPath(original_compiler)
            and re.fullmatch("[0-9a-f]{64}", toolchain["executable_sha256"])
            and toolchain["version_command"] == [original_compiler, "--version"]
            and toolchain["version_returncode"] == 0 and "g++" in toolchain["version_stdout"]
            and all(row["original_execution_environment"] == expected_environment for row in value["cases"]),
            "Exact original Windows Material Lab toolchain selection was not restored")
    return {"status": "PASS", "manifest_sha256": sha(path), "files": len(names), "bytes": manifest["total_bytes"],
            "external_original_profile": str(external), "cleanup_completed": True,
            "all_manifest_files_present": True,
            "hidden_path_components": sorted(name for name in names if any(part.startswith(".") for part in Path(name).parts)),
            "compiler": toolchain, "scope": "All copied original user:// evidence verified; executable response remained external until all original children retired"}


def replay(directory, root, source):
    value = strict_json((directory / "original-observer.json").read_bytes())
    route = value["route"]
    require(route in ROUTES and ROUTES[route].get("group") != "mature" and route != "focused-megaflora",
            "Use the complete Mature reader for graphical botanical routes")
    require(value["schema"] == "cybersand.006c.original-observer.v1" and value["original_acceptance_fixture"] is True
            and value["full_campaign_qualification"] is False and value["physical_owner_acceptance"] is False,
            "Known original artifact scope required")
    require(value["source"]["commit"] == source and value["source"]["tree"] ==
            git(root, "rev-parse", source + "^{tree}").decode().strip(), "Exact requested source/tree differs")
    request_bytes = git(root, "show", source + ":.github/admission-003-graphical-throughput-006c-request.json")
    request = strict_json(request_bytes)
    require(value["configuration_source"]["sha256"] == hashlib.sha256(request_bytes).hexdigest()
            and route in request["routes"] and value["configuration"] == request["configuration"],
            "Executed route/configuration differs from the committed hosted request")
    require(value["original_inputs"] == protected_inputs(root), "Original source/registration/predicates changed")
    for name in PRODUCTION:
        path = "godot/scripts/" + name
        require(value["source"]["inputs"].get(path) == hashlib.sha256(git(root, "show", source + ":" + path)).hexdigest(),
                "Executed production input differs: " + name)
    for name, digest in value["observer"].items():
        path = "tools/admission_003/graphical_throughput_006c/qualification/" + name
        require(hashlib.sha256(git(root, "show", source + ":" + path)).hexdigest() == digest, "Executed observer differs")
    require(value["runtime"]["runtime_source_commit"] == "5feaf97c9bde0525b360bbb3f25a978d75aaddc6"
            and value["runtime"]["cybersand_runtime"]["sha256"] == "de886329ced1d4728801e4c025f9f70e869a610158820ffcbf9a36e752ce4b26"
            and value["rapier_source_commit"] == "ec3755372b78ab6929c86492b8e2a9eeeb3cfe52"
            and value["engine"]["version"] == "4.7.stable.official.5b4e0cb0f"
            and value["host"]["platform"].startswith("Windows"), "Actual Windows/engine/native/Rapier custody differs")
    originals = load_originals(root)
    runner = originals[0]
    cases = select(route, "windows", originals)
    plan = [runner.case_dict(case) for case in cases]
    require(value["plan"] == plan and len(value["cases"]) == len(cases) + 1
            and [r["case"] for r in value["cases"][1:]] == plan and value["cases"][0]["case"]["name"] == "import",
            "All original exact descriptors must actually execute once")
    rows = []
    for index, item in enumerate(value["cases"]):
        process = item["process"]
        relative = Path(item["relative_directory"])
        require(not relative.is_absolute() and ".." not in relative.parts, "Bounded process directory required")
        folder = directory / relative
        path = folder / process["log"]
        require(path.is_file() and not path.is_symlink() and path.resolve().is_relative_to(directory.resolve())
                and sha(path) == item["log_sha256"] == process["log_sha256"], "Actual raw log custody differs")
        natural = (not item["failed"] and process["natural_completion"] is True and process["returncode"] == 0
                   and process["status"] == "passed" and not process["diagnostic_error"]
                   and process.get("capture_error") is None and process.get("launch_error") is None
                   and 0 < process["seconds"] <= item["case"]["timeout_seconds"])
        row = {"name": item["case"]["name"], "status": "PASS" if natural else "FAIL",
               "original_registration":item["case"], "actual_command":process["command"],
               "case_seconds": process["seconds"], "original_watchdog_seconds": item["case"]["timeout_seconds"],
               "log_sha256": sha(path), "natural_completion": process["natural_completion"], "returncode": process["returncode"],
               "process_status": process["status"], "timeout_kind": process.get("timeout_kind"),
               "diagnostic_seconds": process.get("diagnostic_seconds"), "diagnostic_error": process.get("diagnostic_error")}
        text = path.read_text(encoding="utf-8-sig")
        row["error_lines"] = [line for line in text.splitlines() if line.startswith(("ERROR:", "SCRIPT ERROR:"))]
        if natural:
            require("SCRIPT ERROR:" not in text and "\nERROR:" not in text, "Original process reported an error")
        if index:
            case = cases[index - 1]
            if "--script" in case.flags:
                script = case.flags[case.flags.index("--script") + 1]
                require(script.startswith("res://"), "Original fixture path differs")
                fixture_path = "godot/" + script.removeprefix("res://")
                original_digest = hashlib.sha256(git(root, "show", BASELINE + ":" + fixture_path)).hexdigest()
                require(value["source"]["inputs"].get(fixture_path) == original_digest
                        and hashlib.sha256(git(root, "show", source + ":" + fixture_path)).hexdigest() == original_digest,
                        "Executed original fixture source changed")
                row["original_fixture_sha256"] = original_digest
            if case.requires_display:
                require("--headless" not in process["command"] and not process.get("skip_messages"), "Skipped original graphical work")
        if index and natural:
            row["original_reader"] = validate_case(case, process, text, folder, source, "windows", ROUTES[route], originals)
            if case.name == "test_palette_side_alpha_transport_render":
                row["original_transport"] = side_transport(text, root, source)
            if case.name in ORIGINAL_TERMINALS:
                prefix, field, count, complete = ORIGINAL_TERMINALS[case.name]
                terminals = [strict_json(line[len(prefix) + 1:]) for line in text.splitlines()
                             if line.startswith(prefix + " ")]
                require(len(terminals) == 1 and terminals[0].get(field) == count
                        and terminals[0].get("failures") in (0, [])
                        and (not complete or terminals[0].get("complete") is True),
                        "Complete original terminal population differs: " + case.name)
                row.update({field: count, "original_terminal": terminals[0]})
            for legacy_name, footer, count in (
                ("test_workbench_presentation_history", "WORKBENCH_PRESENTATION_HISTORY 17 checks; 0 failures", 17),
                ("test_presentation_material_domain", "MATERIAL_DOMAIN_BINDING checks=20 failures=0", 20),
                ("test_architecture_flagships_native", "ARCHITECTURE_FLAGSHIPS_NATIVE: 446 checks, 0 failures", 446),
                ("test_architecture_flagships_render", "ARCHITECTURE_FLAGSHIPS_RENDER: 40 checks, 0 failures", 40),
                ("test_architecture_gameplay", "ARCHITECTURE_GAMEPLAY: 126 checks, 0 failures", 126),
                ("test_architecture_gameplay_reopen", "ARCHITECTURE_GAMEPLAY_REOPEN: 66 checks, 0 failures", 66),
            ):
                if case.name == legacy_name:
                    require(text.splitlines().count(footer) == 1, "Complete original terminal is missing: " + case.name)
                    row.update(checks=count, original_terminal=footer)
            if case.name == "test_workbench_wave":
                terminals = [strict_json(line.split(" ", 1)[1]) for line in text.splitlines()
                             if line.startswith("WORKBENCH_WAVE_RESULT ")]
                require(len(terminals) == 1 and terminals[0]["failures"] == 0 and terminals[0]["failure_details"] == [],
                        "Original Wave terminal failed or missing")
                row.update(assertions=terminals[0]["assertions"], native_ticks=terminals[0]["native_ticks"])
            if case.name == "test_liquid_default_resource_lifetime":
                footer = "LIQUID_DEFAULT_RESOURCE_LIFETIME: 11 assertions; 0 failures"
                require(text.splitlines().count(footer) == 1, "Original liquid lifetime terminal missing")
                row["assertions"] = 11
            if case.name == "test_material_lab_ui":
                footers = [line for line in text.splitlines() if line.startswith("MATERIAL_LAB_UI: ")]
                require(len(footers) == 1 and footers[0].startswith("MATERIAL_LAB_UI: 234 assertions; 0 failures; artifacts="),
                        "Complete original Material Lab UI terminal is missing")
                row.update(assertions=234, original_terminal=footers[0])
            if case.name == "test_material_lab_world":
                footer = "Materials Lab World UI: 204 checks, 0 failures"
                require(text.splitlines().count(footer) == 1, "Complete original Material Lab world terminal is missing")
                row.update(checks=204, original_terminal=footer)
            if case.name == "test_material_lab_workbench_integration":
                footer = "MAT_WB_INTEGRATION checks=97 failures=0 complete=true"
                require(text.splitlines().count(footer) == 1, "Complete original Material Lab integration terminal is missing")
                terminals = [strict_json(line.split(" ", 1)[1]) for line in text.splitlines()
                             if line.startswith("MAT_WB_EVIDENCE ")]
                require(len(terminals) == 1 and terminals[0]["checks"] == 97 and terminals[0]["complete"] is True
                        and terminals[0]["errors"] == [] and terminals[0]["failures"] == 0
                        and terminals[0]["source_identity"]["native_sha256"] == value["runtime"]["cybersand_runtime"]["sha256"]
                        and terminals[0]["source_identity"]["test_sha256"] == row["original_fixture_sha256"],
                        "Original Material Lab integration evidence is incomplete or has different source/runtime")
                row.update(checks=97, original_terminal=footer,
                           native_material_witnesses=terminals[0]["native_material_witnesses"],
                           author_flow_complete=True)
            if route == "main":
                terminals = [strict_json(line.split(" ", 1)[1]) for line in text.splitlines()
                             if line.startswith("CUMULATIVE_MECHANICAL_WORKBENCH ")]
                require(len(terminals) == 1 and terminals[0]["ok"] is True and terminals[0]["failures"] == []
                        and terminals[0]["display"] == "Windows" and terminals[0]["engine"] == "4.7-stable (official)",
                        "Complete original mechanical Main terminal required")
                terminal = terminals[0]
                require(terminal["native_sha256"] == value["runtime"]["cybersand_runtime"]["sha256"], "Main native bytes differ")
                capture_rows = []
                require([x["specimen"] for x in terminal["captures"]] == ["cumulative-mechanical-authoring", "cumulative-mechanical-fragments"],
                        "Original Main capture population differs")
                for frame in terminal["captures"]:
                    name = frame["specimen"] + ".png"
                    files = list(folder.rglob(name))
                    require(frame["saved"] is True and len(files) == 1, "Actual original Main capture missing")
                    data = files[0].read_bytes()
                    require(data[:8] == b"\x89PNG\r\n\x1a\n" and data[12:16] == b"IHDR"
                            and struct.unpack(">II", data[16:24]) == (frame["width"], frame["height"]) == (1920, 1080),
                            "Original Main full-size PNG differs")
                    capture_rows.append({"name": name, "bytes": len(data), "sha256": hashlib.sha256(data).hexdigest()})
                row.update(checks=terminal["checks"], captures=capture_rows, original_records=terminal["records"])
        if index:
            resource = process.get("process_tree_resources", {})
            row["sampled_process_tree"] = {k: resource.get(k) for k in ("available", "observed_cpu_seconds",
                "peak_observed_tree_rss_bytes", "sample_count", "observation_errors", "sample_interval_seconds")}
            rows.append(row)
    result = {"schema": "cybersand.006c.independent-original-route.v1", "route": route,
              "independent_reader_sha256":sha(Path(__file__)),
              "status": "PASS" if value["status"] == "passed" and value["completed"] and not value["errors"]
              and all(x["status"] == "PASS" for x in rows) else "FAIL",
              "source": source, "tree": value["source"]["tree"], "run": value["run_id"], "host": value["host"],
              "receipt_sha256": sha(directory / "original-observer.json"), "configuration": value["configuration"],
              "cases": rows, "original_case_count": len(cases), "original_acceptance_fixture": True,
              "full_campaign_acceptance": False, "same_host_speedup_claim": False, "physical_gpu_acceptance": False}
    if route == "material-lab":
        result["profile_evidence"] = external_profile_evidence(directory, value, root)
    if route == "architecture" and result["status"] == "PASS":
        result["retained_architecture"] = architecture_evidence(directory, source)
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--source-root", type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    result = replay(args.directory.resolve(), args.source_root.resolve(), args.expected_source)
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps({k: result[k] for k in ("route", "status", "original_case_count")}))
    raise SystemExit(result["status"] != "PASS")
