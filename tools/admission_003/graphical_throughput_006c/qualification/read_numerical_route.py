#!/usr/bin/env python3
"""Independently replay exact-source original standalone numerical observers."""
from __future__ import annotations

import argparse
import hashlib
import importlib
import importlib.util
import json
from pathlib import Path, PureWindowsPath
import sys

from original_routes import BASELINE, NUMERICAL_ROUTES, git, load_originals, protected_inputs
from read_mature_phases import require, strict_json

PRODUCTION = ("main.gd", "exact_material_upload.gd", "palette_material_domain_certificate.gd",
              "vapour_source_certificate.gd", "emission_presentation_reuse.gd")
STAGED_BASE = ("scripts/material_appearance_lut.gd", "scripts/palette_shader_selector.gd",
               "scripts/palette_material_domain_variant.gd", "shaders/material_palette.gdshader")
STAGED_CACHE = (*STAGED_BASE, "scripts/palette_presentation_cache.gd", "tests/probe_foundation_palette_prepass.gd",
                "tests/hdr_framebuffer_readback.gd")
STAGED = {
    "emission": ("scripts/material_appearance_lut.gd", "shaders/material_emission.gdshader",
                 "tests/probe_foundation_emission_hotpath.gd", "tests/hdr_framebuffer_readback.gd"),
    "cache": STAGED_CACHE,
    "sampling": (*STAGED_CACHE, "tests/probe_foundation_palette_sampling.gd"),
    "history": (*STAGED_CACHE, "shaders/material_vapour_trail.gdshader", "tests/probe_foundation_viewport_history.gd"),
    "full-history": (*STAGED_CACHE, "tests/probe_foundation_palette_full_history.gd", "tests/full_crossfade_reference.gd",
                     "tests/probe_foundation_palette_crossfade.gd", "tests/probe_foundation_palette_crossfade_reference.gd"),
    "body": STAGED_CACHE,
}


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def relative(root, value):
    name = PureWindowsPath(value)
    require(not name.is_absolute() and not name.anchor and ".." not in name.parts, "Bounded artifact path required")
    path = root.joinpath(*name.parts)
    require(path.resolve().is_relative_to(root.resolve()) and not path.is_symlink(), "Artifact escaped its owned root")
    return path


def checked_log(directory, process, timeout, graphical, canonical):
    path = relative(directory, process["log"])
    require(process["log"] == canonical and path == directory / canonical
            and path.is_file() and sha(path) == process["log_sha256"],
            "Actual original process log must be the canonical log consumed by its reader")
    require(process["natural_completion"] is True and process["returncode"] == 0 and process["status"] == "passed"
            and not process["diagnostic_error"] and process.get("capture_error") is None
            and process.get("launch_error") is None and process["timeout_seconds"] == timeout
            and 0 < process["seconds"] <= timeout and process["execution_policy"]["scale"] == 1.0,
            "Original numerical process or unchanged watchdog did not complete naturally")
    text = path.read_text(encoding="utf-8-sig")
    require("SCRIPT ERROR:" not in text and "\nERROR:" not in text, "Original numerical process reported an error")
    if graphical:
        command = process["command"]
        require("--headless" not in command and "--rendering-driver" in command
                and command[command.index("--rendering-driver") + 1] == "opengl3_angle"
                and "ANGLE (" in text and not process.get("skip_messages"), "Actual original Windows ANGLE draw is required")
    return path, text


def source_module(root, name, source):
    relative_name = "tools/ci/" + name + ".py"
    path = root / relative_name
    require(path.read_bytes() == git(root, "show", source + ":" + relative_name)
            == git(root, "show", BASELINE + ":" + relative_name), "Original numerical reader source changed")
    module = importlib.import_module(name)
    require(Path(module.__file__).resolve() == path.resolve(), "Original reader imported from another root")
    return module, sha(path)


def staged_sources(original, result, root, source, field, population):
    inputs = result[field]
    require(isinstance(inputs, dict) and set(inputs) == set(STAGED[population]),
            "Complete exact original staged-file population is required")
    for name, digest in inputs.items():
        path = relative(original / "standalone-project/godot", name)
        require(path.is_file() and sha(path) == digest
                == hashlib.sha256(git(root, "show", source + ":godot/" + name)).hexdigest(),
                "Exact staged original shader/helper/fixture bytes differ: " + name)
    project = original / "standalone-project/godot/project.godot"
    expected_project = ('config_version=5\n[application]\nconfig/name="Foundation palette diagnostic"\n'
                        '[display]\nwindow/size/viewport_width=960\nwindow/size/viewport_height=540\n'
                        '[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
    require(project.read_text(encoding="utf-8") == expected_project,
            "Original generated standalone viewport/renderer project differs")
    return inputs


def display(original, value, root, source, route):
    module, reader_sha = source_module(root, "probe_foundation_display_split", source)
    kind = route.removeprefix("display-")
    require(value["status"] == "completed" and value["standalone_palette"] is True and value["palette_only"] is True
            and value["smoke_only"] is False and not value["source_drift"] and not value["standalone_source_drift"]
            and value[kind + "_probe"] is True
            and all(value[name + "_probe"] is (name == kind) for name in ("cache", "emission", "sampling", "history", "particle")),
            "Original standalone numerical population or source drift differs")
    require([case["directory"] for case in value["cases"]] == ["import", kind + "-smoke", kind],
            "Original import/smoke/full population is incomplete")
    inputs = staged_sources(original, value, root, source, "standalone_inputs", kind)
    if kind == "emission":
        frozen = original / "f4-emission.gdshader"
        record = value["frozen_shaders"]["F4_emission"]
        require(record["source_commit"] == module.F4 and sha(frozen) == record["sha256"]
                == hashlib.sha256(git(root, "show", module.F4 + ":godot/shaders/material_emission.gdshader")).hexdigest(),
                "Exact frozen emission reference differs")
    if kind == "sampling":
        frozen = original / "p3-palette.gdshader"
        record = value["frozen_shaders"]["P3_palette"]
        prefix = b"#define CYBER_BOUNDED_CROSSFADE\n"
        require(record["source_commit"] == module.P3 and sha(frozen) == record["sha256"]
                == hashlib.sha256(git(root, "show", module.P3 + ":godot/shaders/material_palette.gdshader")).hexdigest()
                and record["bounded_sha256"] == hashlib.sha256(prefix + frozen.read_bytes()).hexdigest()
                and value["candidate_bounded_sha256"] == hashlib.sha256(prefix +
                    (original / "standalone-project/godot/shaders/material_palette.gdshader").read_bytes()).hexdigest(),
                "Exact original sampling reference/variant differs")
    if kind == "history":
        main = original / "selected-main.txt"
        require(main.read_bytes() == git(root, "show", source + ":godot/scripts/main.gd")
                and value["history_sources"] == {"main": sha(main), "palette": inputs["shaders/material_palette.gdshader"],
                    "vapour": inputs["shaders/material_vapour_trail.gdshader"]}, "Original current-draw history source differs")
    footer_name = {"emission": "FOUNDATION_EMISSION_HOTPATH", "cache": "FOUNDATION_PALETTE_PREPASS",
                   "sampling": "FOUNDATION_PALETTE_SAMPLING", "history": "FOUNDATION_VIEWPORT_HISTORY"}[kind]
    probe = {"emission": "probe_foundation_emission_hotpath", "cache": "probe_foundation_palette_prepass",
             "sampling": "probe_foundation_palette_sampling", "history": "probe_foundation_viewport_history"}[kind]
    cases = []
    for index, entry in enumerate(value["cases"]):
        folder = relative(original, entry["directory"])
        process = entry["receipt"]
        smoke = index == 1
        timeout = 180 if smoke else 1200
        path, raw = checked_log(folder, process, timeout, index > 0, "import.log" if index == 0 else probe + ".log")
        row = {"population": entry["directory"], "natural_completion": True, "case_seconds": process["seconds"],
               "original_timeout_seconds": timeout, "log_sha256": sha(path)}
        if index:
            command = process["command"]
            smoke_flag = "--foundation-" + kind + "-smoke"
            require(command[command.index("--script") + 1] == "res://tests/" + probe + ".gd"
                    and (smoke_flag in command) is smoke, "Original smoke/full fixture command differs")
            if kind in ("emission", "cache"):
                okay = getattr(module, kind + "_complete")(folder, smoke)
            elif kind == "sampling":
                okay = module.sampling_complete(folder, smoke, inputs["shaders/material_palette.gdshader"],
                    value["candidate_bounded_sha256"], value["frozen_shaders"]["P3_palette"]["bounded_sha256"])
            else:
                okay = module.history_complete(folder, smoke, value["history_sources"])
            require(okay is True, "Original complete numerical row reader refused " + entry["directory"])
            footers = [strict_json(line[len(footer_name) + 1:]) for line in raw.splitlines() if line.startswith(footer_name + " ")]
            rows = [strict_json(line[len(footer_name) + 5:]) for line in raw.splitlines() if line.startswith(footer_name + "_ROW ")]
            require(len(footers) == 1 and rows, "Actual original numerical footer/rows are missing")
            row.update(summary=footers[0], rows=rows, original_validator_pass=True)
        cases.append(row)
    return {"original_reader_sha256": reader_sha, "inputs": inputs, "cases": cases,
            "raw_framebuffer_bytes_independently_replayed": False,
            "scope": "Independently reran the unchanged original lossless-HDR row validator on full raw logs and exact staged shader/helper/fixture bytes. Original numerical tolerances and adverse controls are retained. Logs do not export the framebuffer byte tape used by the separate new-helper controls."}


def full_history(original, value, root, source):
    module, reader_sha = source_module(root, "probe_foundation_full_history_visual", source)
    source_module(root, "probe_foundation_display_split", source)
    require(value["status"] == "passed" and value["errors"] == [] and value["source_drift"] == []
            and value["focused_watchdogs"] == {"smoke": 600, "full": 1200}, "Original full-history scope/outcome differs")
    inputs = staged_sources(original, value, root, source, "inputs", "full-history")
    frozen = original / "frozen-p3-palette.gdshader"
    require(value["reference"] == {"source": module.REFERENCE, "sha256": module.REFERENCE_SHA256}
            and sha(frozen) == module.REFERENCE_SHA256
            and frozen.read_bytes() == git(root, "show", module.REFERENCE + ":godot/shaders/material_palette.gdshader"),
            "Full-history frozen reference differs")
    variant = hashlib.sha256(module.TRANSPORT_PREFIX +
        (original / "standalone-project/godot/shaders/material_palette.gdshader").read_bytes()).hexdigest()
    require(variant == value["expected_variant_sha256"], "Original full-history explicit variant differs")
    populations = [("smoke-opaque", True, False, False), ("smoke-transparent", True, True, False),
                   ("full-opaque", False, False, False), ("full-transparent", False, True, False),
                   ("full1080-row-wrap", False, False, True)]
    require([row["name"] for row in value["cases"]] == [row[0] for row in populations], "Five full-history populations required")
    cases = []
    for entry, (name, smoke, transparent, wide) in zip(value["cases"], populations):
        timeout = 600 if smoke else 1200
        path, raw = checked_log(original / name, entry["process"], timeout, True, "probe_foundation_palette_full_history.log")
        command = entry["process"]["command"]
        require(command[command.index("--script") + 1] == "res://" + module.PROBE
                and ("--foundation-full-history-smoke" in command) is smoke
                and ("--foundation-full-history-transparent" in command) is transparent
                and ("--foundation-full-history-wide" in command) is wide,
                "Original full-history population command differs")
        require(sha(path) == entry["log_sha256"], "Original full-history raw log differs")
        result = module.validate(raw, inputs, smoke, transparent, wide, variant)
        require(result == entry["result"], "Original full-history retained numerical result differs from replay")
        cases.append({"population": name, "case_seconds": entry["process"]["seconds"], "original_timeout_seconds": timeout,
                      "log_sha256": sha(path), "original_validator_pass": True, **result})
    require(sum(len(row["rows"]) for row in cases) == 106, "Complete original 106-row population required")
    return {"original_reader_sha256": reader_sha, "inputs": inputs, "cases": cases, "rows": 106,
            "first_and_steady_comparisons": 212, "raw_framebuffer_bytes_independently_replayed": False,
            "scope": "Original full-history first/steady/adverse lossless-HDR row validators, all five unchanged populations. Separate framebuffer byte exports are not supplied by this original observer."}


def body_controls(original, value, root, source, outer):
    observer_source = "e3361ce07abc0ca9dcdfe9936e969357ced93865"
    observer_path = "tools/admission_003/completion_004/performance/run_original_body_controls.py"
    observer_sha = "d6b2b65e71b8196a11ffe27bbdec6a2823d3c77301427a93aef2c7fddc8d2414"
    original_source = "95ae6500b9df9450da575e2ef7f484b4f4e69304"
    fixture_path = "godot/tests/probe_body_zero_rotation.gd"
    fixture_sha = "da8048bc5b8fa41e57c0a107f21161a0f7b5f5b57715e81ee076a35c8b9f779a"
    reader_path = "tools/admission_003/completion_003/presentation/run_body_zero_controls.py"
    reader_sha = "daf4baa2ab379004ed813ba073a445b4f029548e350aea92079b76e41ae52848"
    reference_source = "c877383205797aab4408250f6c942867d93e702b"
    reference_sha = "8f8c6021b259f9e5eddf2ddbd463796951cf8d13f5295e5b2d8da7b934a67349"
    require(value["schema"] == "cybersand.completion004.original-body-controls.v1" and value["status"] == "passed"
            and value["errors"] == [] and value["source"] == outer["source"]
            and all(value[key] is False for key in ("application_qualification", "native_qualification", "physical_acceptance", "performance_qualified"))
            and value["observer_fixture_separate_from_application_source"] is True,
            "Original body shader observer source or scope differs")
    launcher = original.parent / "frozen-body-observer" / observer_path
    frozen_bytes = git(root, "show", observer_source + ":" + observer_path)
    require(hashlib.sha256(frozen_bytes).hexdigest() == observer_sha
            and value["observer"] == {"source": observer_source, "path": observer_path, "sha256": observer_sha},
            "Reviewed frozen original23 forwarding observer differs")
    command = outer["process"]["command"]
    require(tuple(PureWindowsPath(command[1]).parts[-6:]) ==
            ("frozen-body-observer", "tools", "admission_003", "completion_004", "performance", "run_original_body_controls.py")
            and command[command.index("--observer-source") + 1] == observer_source
            and command[command.index("--expected-source") + 1] == source,
            "Actual exact-source frozen forwarding command differs")
    if launcher.exists():
        require(launcher.read_bytes() == frozen_bytes, "Retained frozen forwarding bytes differ")
    else:
        # The reviewed campaign deliberately excludes the detached observer
        # worktree from upload. Authenticate its exact Git blob and the actual
        # launch/self-hash receipts; do not call it an exported source file.
        workflow = git(root, "show", source + ":.github/workflows/admission-003-graphical-throughput-006c.yml")
        require(b"!build/006c-original-${{ matrix.route }}/frozen-body-observer/" in workflow,
                "Missing forwarding source has no explicit recorded upload exclusion")
    require(value["original_observer"] == {"source": original_source, "fixture": fixture_path, "fixture_sha256": fixture_sha,
        "reader": reader_path, "reader_sha256": reader_sha, "reference_source": reference_source, "reference_sha256": reference_sha},
        "Original23 fixture, reader or reference origin differs")
    fixture = original / "standalone-project" / fixture_path
    reader = original / "historical-observer" / reader_path
    reference = original / "frozen-e-palette.gdshader"
    for path, commit, relative_name, expected in ((fixture, original_source, fixture_path, fixture_sha),
        (reader, original_source, reader_path, reader_sha),
        (reference, reference_source, "godot/shaders/material_palette.gdshader", reference_sha)):
        require(sha(path) == expected and path.read_bytes() == git(root, "show", commit + ":" + relative_name),
                "Exact frozen original body input bytes differ")
    inputs = staged_sources(original, value, root, source, "production_inputs", "body")
    palette = (original / "standalone-project/godot/shaders/material_palette.gdshader").read_bytes()
    shader_sha = hashlib.sha256(palette).hexdigest()
    variant_sha = hashlib.sha256(b"#define CYBER_BOUNDED_CROSSFADE\n" + palette).hexdigest()
    require(value["shader_sha256"] == shader_sha and value["variant_sha256"] == variant_sha,
            "Original23 exact complete shader variant differs")
    presentation_root = root / "tools/admission_003/completion_002/presentation"
    sys.path.insert(0, str(presentation_root))
    dependency = presentation_root / "readback_region.py"
    dependency_relative = dependency.relative_to(root).as_posix()
    require(dependency.read_bytes() == git(root, "show", source + ":" + dependency_relative)
            == git(root, "show", BASELINE + ":" + dependency_relative), "Original23 strict JSON dependency changed")
    spec = importlib.util.spec_from_file_location("independent_frozen_original23_reader", reader)
    require(spec is not None and spec.loader is not None, "Original23 reader could not load")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    require(Path(importlib.import_module("readback_region").__file__).resolve() == dependency.resolve(),
            "Original23 strict reader imported another source owner")
    require(len(module.NAMES) == 23 and len(module.INVISIBLE) == 5 and value["registered_rows"] == list(module.NAMES),
            "Complete original23 registration differs")
    runner = load_originals(root)[0]
    plan = [runner.Case("import", ("--editor", "--quit"), 1200.0, 3.0),
            runner.Case("probe_body_zero_rotation", ("--rendering-driver", "opengl3_angle", "--script",
                        "res://tests/probe_body_zero_rotation.gd"), 1200.0, 240.0, requires_display=True)]
    require(value["original_case_descriptors"] == [runner.case_dict(case) for case in plan]
            and len(value["cases"]) == 2, "Original body import/complete graphical descriptors differ")
    cases = []
    for index, (entry, case) in enumerate(zip(value["cases"], plan)):
        require(entry["case"] == runner.case_dict(case) and entry["failed"] is False, "Original body case failed or changed")
        folder = original / f"{index:02d}-{case.name}"
        path, _raw = checked_log(folder, entry["process"], 1200, index == 1, case.name + ".log")
        require(sha(path) == entry["log_sha256"], "Original23 process raw log differs")
        row = {"population": case.name, "case_seconds": entry["process"]["seconds"],
               "original_timeout_seconds": 1200, "log_sha256": sha(path)}
        if index:
            result = module.read_controls(path, expected_shader=shader_sha, expected_variant=variant_sha)
            require(result == value["readback"], "Original23 retained result differs from independent exact reader replay")
            row.update(original_validator_pass=True, readback=result)
        cases.append(row)
    return {"original_reader_sha256": reader_sha, "original_fixture_sha256": fixture_sha, "inputs": inputs,
            "frozen_forwarder": {"source": observer_source, "sha256": observer_sha,
                "bytes_retained_in_original_artifact": launcher.exists(),
                "verification": "Exact independently recovered Git blob, source-pinned launch preflight, actual command and original observer self-hash; detached worktree explicitly excluded by upload workflow"},
            "cases": cases, "rows": 23, "first_and_steady_comparisons": 46, "visible_adverse_controls": 18,
            "raw_framebuffer_bytes_independently_replayed": False, "native_simulation_qualification": False,
            "scope": "Original23 standalone body shader float32-bit, signed-zero/subnormal, finite, first/steady exact-HDR and live-input adverse controls. Actual moving native/Rapier Main observations remain a separate, adverse performance population."}


def replay(directory, root, source):
    receipt_path = directory / "numerical-observer.json"
    receipt = strict_json(receipt_path.read_bytes())
    route = receipt["route"]
    require(route in NUMERICAL_ROUTES and (route.startswith("display-") or route in ("full-history-visual", "live-body-original23")),
            "This reader handles original standalone display/full-history/body populations only")
    require(receipt["schema"] == "cybersand.006c.original-numerical-observer.v1" and receipt["status"] == "passed"
            and receipt["errors"] == [] and receipt["full_application_qualification"] is False
            and receipt["complete_backend_suite"] is False and receipt["physical_owner_acceptance"] is False,
            "Actual standalone numerical observer did not complete in the expected scope")
    require(receipt["source"]["commit"] == source and receipt["source"]["tree"] == git(root, "rev-parse", source + "^{tree}").decode().strip()
            and receipt["original_inputs"] == protected_inputs(root), "Original source/registration/fixture custody differs")
    for name in PRODUCTION:
        path = "godot/scripts/" + name
        require(receipt["source"]["inputs"].get(path) == hashlib.sha256(git(root, "show", source + ":" + path)).hexdigest(),
                "Executed production source differs: " + name)
    request = git(root, "show", source + ":.github/admission-003-graphical-throughput-006c-request.json")
    requested = strict_json(request)
    require(receipt["request_sha256"] == hashlib.sha256(request).hexdigest() and route in requested["routes"]
            and receipt["requested_application_configuration"] == requested["configuration"]
            and receipt["original_selection"] == NUMERICAL_ROUTES[route], "Numerical source-pinned selection differs")
    observer = "tools/admission_003/graphical_throughput_006c/qualification/run_numerical.py"
    require(receipt["observer_sha256"] == hashlib.sha256(git(root, "show", source + ":" + observer)).hexdigest(),
            "Executed numerical observer source differs")
    require(receipt["host"]["platform"].startswith("Windows")
            and receipt["runtime"]["runtime_source_commit"] == "5feaf97c9bde0525b360bbb3f25a978d75aaddc6"
            and receipt["runtime"]["cybersand_runtime"]["sha256"] == "de886329ced1d4728801e4c025f9f70e869a610158820ffcbf9a36e752ce4b26"
            and receipt["runtime"]["rapier_runtime"]["sha256"] == "8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22"
            and receipt["rapier_source_commit"] == "ec3755372b78ab6929c86492b8e2a9eeeb3cfe52", "Original actual platform/runtime custody differs")
    outer = receipt["process"]
    require(outer["natural_completion"] is True and outer["timed_out"] is False and outer["returncode"] == 0
            and outer["outer_seconds"] == NUMERICAL_ROUTES[route]["outer_seconds"]
            and 0 < outer["seconds"] <= outer["outer_seconds"] and sha(relative(directory, outer["log"])) == outer["log_sha256"],
            "Original numerical supervisor failed or exhausted its unchanged budget")
    original_path = relative(directory, receipt["original_receipt"]["path"])
    require(sha(original_path) == receipt["original_receipt"]["sha256"], "Original numerical receipt digest differs")
    original = original_path.parent
    value = strict_json(original_path.read_bytes())
    body = route == "live-body-original23"
    identity = value["source"] if body else {"commit": value["source_commit"], "tree": value["source_tree"]}
    engine = value["engine"] if body else value["godot_identity"]
    require(identity["commit"] == source and identity["tree"] == receipt["source"]["tree"]
            and engine["version"] == "4.7.stable.official.5b4e0cb0f", "Original numerical app/engine identity differs")
    engine_lock = strict_json(git(root, "show", BASELINE + ":tools/pubpres_final_frame_budget/engine.lock.json"))["official_reference"]
    require(all(engine[actual] == engine_lock[expected] for actual, expected in (
        ("version", "version"), ("archive_sha512", "sha512"), ("console_sha256", "console_sha256"),
        ("runtime_sha256", "gui_sha256"))), "Original official 4.7 archive/executable pins differ")
    load_originals(root)
    if body:
        result = body_controls(original, value, root, source, receipt)
    elif route.startswith("display-"):
        result = display(original, value, root, source, route)
    else:
        result = full_history(original, value, root, source)
    return {"schema": "cybersand.006c.independent-original-numerical.v1", "status": "PASS", "route": route,
            "source": source, "tree": receipt["source"]["tree"], "run": receipt["run_id"], "host": receipt["host"],
            "independent_reader_sha256": sha(Path(__file__)), "observer_receipt_sha256": sha(receipt_path),
            "original_receipt_sha256": sha(original_path), "outer_seconds": outer["seconds"],
            "application_qualification": False, "physical_gpu_acceptance": False, "full_backend_suite": False, **result}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--source-root", type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    result = replay(args.directory.resolve(), args.source_root.resolve(), args.expected_source)
    args.output.write_text(json.dumps(result, indent=2, allow_nan=False) + "\n")
    print(json.dumps({"status": result["status"], "route": result["route"], "populations": len(result["cases"]),
                      "rows": result.get("rows", sum(len(case.get("rows", [])) for case in result["cases"]))}))
