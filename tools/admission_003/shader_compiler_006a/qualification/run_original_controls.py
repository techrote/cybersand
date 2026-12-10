#!/usr/bin/env python3
"""Run the original affected cases with the unchanged published B runtimes.

This shader-only donor observer keeps the original fixtures, case runner,
watchdogs and numerical readers. It does not manufacture fresh native build
provenance. The original scoped campaign remains a separate registration.
"""
from __future__ import annotations

import argparse
from collections import Counter
import hashlib
import json
import math
import os
from pathlib import Path, PureWindowsPath
import re
import struct
import subprocess
import sys
import time
import zlib

ROOT = Path(__file__).resolve().parents[4]
HERE = Path(__file__).resolve().parent
BASELINE = "cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f"
BASELINE_TREE = "907bb921f42375afae6b2b909019b5682c7a3ecc"
GROUPS = ("main", "source-controls", "render-controls", "region-render-controls")
REGIONAL_READER = "tools/admission_003/completion_002/qualification/static_region_readback.py"
RESEALABLE = ("MASK7_VARIANT_SHA256", "GENERIC_VARIANT_SHA256")
ORIGINAL_INPUTS = (
    "tools/ci/run_godot_regressions.py",
    "tools/ci/run_windows_godot_regressions.py",
    "tools/ci/execution_policy.py",
    "tools/admission_003/completion_002/qualification/isolated_cli.py",
    "tools/admission_003/completion_002/qualification/owner_cache_custody.py",
    "tools/ci/godot_timeout_diagnostics.py",
    "tools/admission_003/completion_002/qualification/run_candidate_controls.py",
    REGIONAL_READER,
    "tools/ci/probe_foundation_display_split.py",
    "tools/ci/probe_foundation_full_history_cold.py",
    "tools/ci/probe_foundation_full_history_visual.py",
    "tools/ci/probe_foundation_full_history_natural.py",
    "godot/tests/support/ci_execution_policy.json",
    "godot/tests/support/ci_execution_policy.gd",
    "godot/tests/test_cumulative_mechanical_workbench.gd",
    "godot/tests/test_palette_shader_compile_bounds.gd",
    "godot/tests/test_palette_rendering_contract.gd",
    "godot/tests/test_palette_full_history_variant.gd",
    "godot/tests/test_palette_fragment_source_contract.gd",
    "godot/tests/test_presentation_material_domain.gd",
    "godot/tests/test_palette_material_domain.gd",
    "godot/tests/test_palette_static_region_cache.gd",
    "godot/tests/test_palette_static_region_prefix.gd",
    "godot/tests/probe_foundation_full_history_cold.gd",
    "godot/tests/probe_foundation_palette_full_history.gd",
    "godot/tests/full_crossfade_reference.gd",
    "godot/tests/probe_foundation_palette_crossfade.gd",
    "godot/tests/probe_foundation_palette_crossfade_reference.gd",
    "godot/tests/probe_foundation_full_history_natural.gd",
    "godot/tests/hdr_framebuffer_readback.gd",
    "godot/tests/probe_foundation_palette_sampling.gd",
    "godot/tests/probe_foundation_palette_prepass.gd",
    "godot/tests/probe_foundation_palette_hotpath.gd",
    "godot/tests/probe_foundation_emission_hotpath.gd",
    "godot/tests/probe_foundation_viewport_history.gd",
    "godot/tests/probe_foundation_particle_bounds.gd",
    "godot/tests/probe_palette_static_region.gd",
    "godot/tests/probe_palette_static_region_domain.gd",
    "godot/tests/probe_palette_static_region_prefix.gd",
    "godot/tests/test_palette_material_domain_render.gd",
    "godot/tests/test_palette_side_alpha_transport_render.gd",
    "tools/play/compare_pace003_palette_atlas.py",
    "godot/tests/play_pace003_palette_atlas.gd",
    "godot/tests/play_palette_shader_atlas_probe.gd",
)
PUBLISHED_INPUTS = (
    "godot/addons/cybersand_native/runtime-provenance.json",
    "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll",
    "godot/addons/godot-rapier2d/runtime-provenance.windows.json",
    "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll",
    "godot/third_party/rapier2d.lock.json",
    "third_party/godot-runtime.lock.json",
)
MAIN_MARKER = "CUMULATIVE_MECHANICAL_WORKBENCH "
MAIN_CAPTURES = ("cumulative-mechanical-authoring", "cumulative-mechanical-fragments")
POLICY_SHA256 = "9eaec2e6318073bff7cfbac209d2d959a751b85ffd63cb94c147e9be237516dc"
SOURCE_MARKERS = {
    "test_palette_shader_compile_bounds": ("PALETTE_COMPILE_BOUNDS_RESULT ", "assertions", 34),
    "test_palette_rendering_contract": ("PALETTE_RENDERING_CONTRACT_TEST ", "checks", 12),
    "test_palette_full_history_variant": ("PALETTE_FULL_HISTORY_VARIANT_TEST ", "checks", 139),
    "test_palette_fragment_source_contract": ("PALETTE_FRAGMENT_SOURCE_CONTRACT ", "checks", 32),
    "test_palette_material_domain": ("PALETTE_MATERIAL_DOMAIN_RESULT ", "checks", 686),
    "test_palette_static_region_cache": ("PALETTE_STATIC_REGION_RESULT ", "checks", 54),
    "test_palette_static_region_prefix": ("PALETTE_STATIC_REGION_PREFIX_RESULT ", "checks", 86),
}


def require(value, message):
    if not value:
        raise ValueError(message)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def git(*args):
    return subprocess.check_output(["git", "-C", str(ROOT), *args], timeout=300)


def observer_identity():
    prefix = "tools/admission_003/shader_compiler_006a/qualification/"
    require(not git("ls-files", "--others", "--exclude-standard", "--", prefix).strip(),
            "Untracked qualification observer source")
    paths = git("ls-files", "-z", "--", prefix).decode().split("\0")
    result = {}
    for path in paths:
        if not path:
            continue
        data = (ROOT / path).read_bytes()
        require(data == git("show", "HEAD:" + path), "Uncommitted qualification observer: " + path)
        result[path] = {"sha256": sha(data), "bytes": len(data)}
    require(prefix + "run_original_controls.py" in result and prefix + "original-registration.json" in result,
            "Qualification observer source registration incomplete")
    return result


def normalize_regional(data):
    """Only the two existing literal source identities may be resealed."""
    text = data.decode("utf-8")
    values = {}
    for name in RESEALABLE:
        pattern = rf'(?m)^{name} = "([0-9a-f]{{64}})"$'
        matches = re.findall(pattern, text)
        require(len(matches) == 1, "Missing/duplicated regional source identity: " + name)
        values[name] = matches[0]
        text = re.sub(pattern, name + ' = "SOURCE_IDENTITY"', text)
    return text.encode("utf-8"), values


def original_registration(expected_source):
    require(re.fullmatch(r"[0-9a-f]{40}", expected_source), "Expected source must be a full Git commit")
    require(git("rev-parse", "HEAD").decode().strip() == expected_source, "Checkout differs from expected source")
    require(git("rev-parse", BASELINE + "^{tree}").decode().strip() == BASELINE_TREE, "Published B tree differs")
    git("merge-base", "--is-ancestor", BASELINE, expected_source)
    document = strict_json((HERE / "original-registration.json").read_text())
    require(document.get("baseline") == BASELINE and document.get("baseline_tree") == BASELINE_TREE,
            "Original registration baseline differs")
    require(set(document.get("inputs", {})) == set(ORIGINAL_INPUTS), "Original registration inventory differs")
    observations = {}
    for path in ORIGINAL_INPUTS:
        baseline = git("show", BASELINE + ":" + path)
        require(sha(baseline) == document["inputs"][path], "Original registered input differs: " + path)
        current = (ROOT / path).read_bytes()
        require(current == git("show", "HEAD:" + path), "Uncommitted original reader/fixture: " + path)
        row = {"baseline_sha256": sha(baseline), "executed_sha256": sha(current)}
        if path == REGIONAL_READER:
            old_code, old_values = normalize_regional(baseline)
            new_code, new_values = normalize_regional(current)
            require(old_code == new_code, "Original regional predicates changed")
            row.update(source_only_reseal=old_values != new_values, baseline_identities=old_values,
                       executed_identities=new_values, substantive_source_sha256=sha(new_code))
        else:
            require(current == baseline, "Original fixture/reader changed: " + path)
        observations[path] = row
    for path in PUBLISHED_INPUTS:
        require(git("show", "HEAD:" + path) == git("show", BASELINE + ":" + path),
                "Published B runtime or dependency changed: " + path)
    return {"baseline": BASELINE, "baseline_tree": BASELINE_TREE, "original_inputs": observations,
            "original_Main_internal_deadline_seconds": 60, "original_Main_outer_watchdog_seconds": 600,
            "original_full_history_cold_watchdog_seconds": 90,
            "runtime_policy": "Exact published B native and Rapier bytes; original build identity retained"}


def modules():
    for path in (ROOT / "tools/ci", ROOT / "tools/admission_003/completion_002/qualification"):
        if str(path) not in sys.path:
            sys.path.insert(0, str(path))
    import run_candidate_controls as scoped
    return scoped, scoped.runner, scoped.windows


def run_observed_case(scoped, runner, godot, case, directory, role, environment, profile, source):
    """Read owned caches at Popen; retain the original supervisor and clock."""
    import owner_cache_custody
    original = subprocess.Popen
    observed = []
    def launch(*arguments, **keywords):
        command = arguments[0] if arguments else keywords.get("args")
        if isinstance(command, (list, tuple)):
            command = [str(value) for value in command]
        value = owner_cache_custody.observe(command, keywords.get("env", environment), profile,
            cwd=keywords.get("cwd"), source=source["commit"], tree=source["tree"])
        seal = owner_cache_custody.write_seal(directory / ("child-" + str(len(observed) + 1).zfill(3) + "-cache-before.json"), value)
        observed.append({"seal": seal, "launch": value.get("launch"), "command": command})
        return original(*arguments, **keywords)
    subprocess.Popen = launch
    try:
        record, failed = runner.run_case(str(godot), case, directory, role, env=environment)
    finally:
        subprocess.Popen = original
    return record, failed, observed


def strict_json(raw):
    def pairs(values):
        result = {}
        for key, value in values:
            require(key not in result, "Duplicate JSON key: " + key)
            result[key] = value
        return result
    def invalid(value):
        raise ValueError("Nonfinite JSON number: " + value)
    return json.loads(raw, object_pairs_hook=pairs, parse_constant=invalid)


def json_rows(raw, marker):
    return [strict_json(line[len(marker):])
            for line in raw.splitlines() if line.startswith(marker)]


def validate_process(process, raw, timeout):
    require(process.get("status") == "passed" and process.get("natural_completion") is True
            and process.get("returncode") == 0 and process.get("timeout_kind") is None
            and not process.get("skip_messages") and process.get("diagnostic_error") is False,
            "Original natural zero-exit/timeout/skip predicate failed")
    seconds = process.get("seconds")
    require(type(seconds) in (float, int) and math.isfinite(seconds) and 0 <= seconds <= timeout,
            "Invalid process elapsed time")
    require(process.get("timeout_seconds") == timeout and process.get("execution_policy", {}).get("scale") == 1.0,
            "Original case watchdog or scale changed")
    require(process.get("execution_policy", {}).get("sha256") == POLICY_SHA256,
            "Original execution policy identity changed")
    require(process.get("log_sha256") == sha(raw), "Original raw process log changed")


def png_identity(path):
    data = path.read_bytes()
    require(data[:8] == b"\x89PNG\r\n\x1a\n", "Capture is not a PNG")
    offset, dimensions, ended = 8, None, False
    while offset < len(data):
        require(offset + 12 <= len(data), "Truncated PNG chunk")
        size = struct.unpack(">I", data[offset:offset + 4])[0]
        kind = data[offset + 4:offset + 8]
        end = offset + 8 + size
        require(end + 4 <= len(data), "Truncated PNG payload")
        require(zlib.crc32(data[offset + 4:end]) & 0xFFFFFFFF == struct.unpack(">I", data[end:end + 4])[0],
                "PNG chunk checksum differs")
        if kind == b"IHDR":
            require(dimensions is None and size == 13, "Missing/duplicated PNG header")
            dimensions = list(struct.unpack(">II", data[offset + 8:offset + 16]))
        offset = end + 4
        if kind == b"IEND":
            require(size == 0 and offset == len(data), "Unexpected PNG trailing bytes")
            ended = True
    require(ended and dimensions == [1920, 1080], "Original Main capture dimensions differ")
    return {"sha256": sha(data), "bytes": len(data), "size": dimensions}


def validate_main(raw_bytes, process, ready, source, native_sha, domain, capture_root, palette_bytes=None):
    scoped, _, _ = modules()
    validate_process(process, raw_bytes, 600.0)
    command = process.get("command", [])
    require(len(command) == 11 and command[1:6] == ["--rendering-method", "gl_compatibility", "--audio-driver", "Dummy", "--path"]
            and command[7:] == ["--rendering-driver", "opengl3_angle", "--script", "res://tests/test_cumulative_mechanical_workbench.gd"]
            and process.get("name") == "test_cumulative_mechanical_workbench" and process.get("requires_display") is True,
            "Original complete Main process descriptor differs")
    raw = raw_bytes.decode("utf-8", errors="strict")
    rows = json_rows(raw, MAIN_MARKER)
    require(len(rows) == 1, "Missing/duplicated original Main completion")
    result = rows[0]
    require(result.get("ok") is True and result.get("failures") == [] and result.get("checks") == 125,
            "Original 125-assertion Main population incomplete or failed")
    require(result.get("display") == "Windows" and result.get("platform") == "Windows"
            and result.get("engine") == "4.7-stable (official)" and result.get("renderer") == "gl_compatibility"
            and result.get("native_sha256") == native_sha, "Actual original Main platform/runtime differs")
    require(ready.get("source") == source and ready.get("rendering_driver") == "opengl3_angle"
            and ready.get("root_hdr_2d") is True and ready.get("scene_path") == "res://main.tscn",
            "Actual Main source/backend/HDR identity differs")
    strict_ready_rows = json_rows(raw, "WORKBENCH_LAUNCH_READY ")
    ready_rows = scoped.validate_readiness_log(raw, ready, domain, "main")
    require(strict_ready_rows == ready_rows, "Readiness JSON interpretation differs")
    if palette_bytes is None:
        palette_bytes = (ROOT / "godot/shaders/material_palette.gdshader").read_bytes()
    source_sha = sha(palette_bytes)
    ordinary_sha = sha(b"#define CYBER_BOUNDED_CROSSFADE\n" + palette_bytes)
    for row in ready_rows:
        require(row.get("source") == source and row.get("rendering_driver") == "opengl3_angle"
                and row.get("root_hdr_2d") is True, "Raw READY source/backend/HDR identity differs")
        variant = row.get("palette_shader", {})
        require(variant.get("source_bound") is True and variant.get("source_file_bound") is True
                and variant.get("source_sha256") == variant.get("source_file_sha256") == source_sha
                and variant.get("source_path") == "res://shaders/material_palette.gdshader"
                and variant.get("full_history_transport") is False,
                "Actual Main shader source/contract custody differs")
        if domain == "off":
            require(variant.get("variant_sha256") == ordinary_sha and variant.get("absent_material_families") == 0,
                    "Complete domain-OFF program bytes differ")
    captures = result.get("captures", [])
    require([row.get("specimen") for row in captures] == list(MAIN_CAPTURES), "Original Main captures missing or duplicated")
    observed = []
    for row, name in zip(captures, MAIN_CAPTURES):
        require(row.get("saved") is True and row.get("width") == 1920 and row.get("height") == 1080
                and PureWindowsPath(row.get("path", "")).name == name + ".png", "Original capture receipt differs")
        path = capture_root / (name + ".png")
        require(path.is_file() and not path.is_symlink(), "Original Main capture missing")
        observed.append({"specimen": name, **png_identity(path)})
    return {"terminal": result, "ready_rows": ready_rows, "captures": observed,
            "original_Main60_natural_pass": True, "process_seconds": process["seconds"],
            "timing_scope": "Complete original process; its unchanged internal Main startup predicate is 60 seconds"}


def validate_source_control(name, raw):
    if name == "test_presentation_material_domain":
        require([re.fullmatch(r"MATERIAL_DOMAIN_BINDING checks=(\d+) failures=(\d+)", line).groups()
                 for line in raw.splitlines() if line.startswith("MATERIAL_DOMAIN_BINDING ")] == [("20", "0")],
                "Original immutable-binding assertion population differs")
        return {"assertions": 20, "failures": 0}
    if name not in SOURCE_MARKERS:
        return None
    marker, key, count = SOURCE_MARKERS[name]
    rows = json_rows(raw, marker)
    require(len(rows) == 1 and rows[0].get(key) == count and rows[0].get("failures") in ([], 0),
            "Original source assertion population differs: " + name)
    return rows[0]


def validate_retained(raw):
    """Replay the original B crosswalk's additional R8/RG8 binding controls."""
    rows = json_rows(raw, "PALETTE_MATERIAL_DOMAIN_RETAINED_RENDER_ROW ")
    footers = json_rows(raw, "PALETTE_MATERIAL_DOMAIN_RETAINED_RENDER_RESULT ")
    require(len(footers) == 1, "Missing/duplicated retained-binding completion")
    footer = footers[0]
    require(footer.get("failures") == 0 and all(footer.get(key) == 2 for key in
            ("rows", "exact_rows", "adverse_rows", "retained_rows")), "Retained R8/RG8 population incomplete")
    require(len(rows) == 2 and [row.get("channels") for row in rows] == [1, 2]
            and all(row.get("exact") is True and row.get("adverse_control_differs") is True
                    and row.get("retained") is True for row in rows), "Retained R8/RG8 controls failed")
    return {"summary": footer, "rows": rows}


def validate_side(raw):
    """Replay the original B crosswalk's alpha-word and RGB-bit expectations."""
    alphas, rgbs = json_rows(raw, "PALETTE_SIDE_ALPHA_TRANSPORT "), json_rows(raw, "PALETTE_SIDE_RGB_TRANSPORT ")
    require(len(alphas) == len(rgbs) == 1, "Missing/duplicated side-transport completion")
    alpha, rgb = alphas[0], rgbs[0]
    palette = (ROOT / "godot/shaders/material_palette.gdshader").read_bytes()
    functions = palette[palette.index(b"float material_side_rgb_component("):palette.index(b"vec4 material_side_colour(")]
    fixture = (ROOT / "godot/tests/test_palette_side_alpha_transport_render.gd").read_text()
    match = re.search(r"var expected: Array\[int\] = \[([^\]]+)\]", fixture)
    require(match is not None, "Original side-transport expected words missing")
    expected = [int(value.strip(), 0) for value in match[1].split(",")]
    values = rgb.get("values", [])
    require(alpha.get("failures") == rgb.get("failures") == 0 and alpha.get("values") == 5127
            and alpha.get("mismatches") == [] and alpha.get("production_sha256") == sha(palette)
            and alpha.get("functions_sha256") == sha(functions) and alpha.get("driver") == "opengl3_angle"
            and len(values) == len(expected) == 26
            and [value.get("expected_bits") for value in values] == expected
            and all(value.get("expected_bits") == value.get("observed_bits") for value in values),
            "Original side-transport precision failed")
    return {"alpha": alpha, "rgb": rgb}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--group", choices=GROUPS, required=True)
    parser.add_argument("--material-domain", choices=("off", "on", "default"), default="off")
    parser.add_argument("--repetitions", type=int, default=1)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    require(1 <= args.repetitions <= 4, "Use one to four explicitly registered process repetitions")
    require(args.group == "main" or args.repetitions == 1, "Only the original Main process is repeated in this observer")
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.006a.original-controls.v1", "status": "running", "errors": [], "cases": [],
              "group": args.group, "material_domain": args.material_domain, "repetitions": args.repetitions,
              "run_id": os.getenv("GITHUB_RUN_ID"), "attempt": os.getenv("GITHUB_RUN_ATTEMPT"),
              "scope": "Affected original cases with exact published B runtimes; no complete campaign or publication credit",
              "shader_cache_coldness": "Each actual process receives seven new profile roots; shared project .godot retained; owned cache inventories sealed at Popen; global driver/GPU coldness unverified",
              "physical_acceptance": False, "full_qualification": False, "runtime_publication": False}
    receipt = out / "original-controls.json"
    def save(): receipt.write_text(json.dumps(report, indent=2, sort_keys=True, allow_nan=False) + "\n")
    save()
    started = time.monotonic()
    try:
        require(sys.platform == "win32", "This observer requires actual Windows")
        report["observer_inputs"] = observer_identity()
        report["original_registration"] = original_registration(args.expected_source)
        scoped, runner, windows = modules()
        with windows.metadata_budget():
            report["source"] = scoped.source_identity(args.expected_source)
            runtime = windows.verify_retained_runtime(ROOT)
            report["runtime"] = runtime
            godot, report["engine"] = windows.prepare_godot(args.godot_archive.resolve())
        cases = scoped.select_cases(args.group, "windows", runner.discover_cases()) * args.repetitions
        report["plan"] = [runner.case_dict(case) for case in cases]
        report["planned_process_repetitions"] = dict(Counter(case.name for case in cases))
        report["planned_processes_including_import"] = len(cases) + 1
        import_case = runner.Case("import", ("--editor", "--quit"), runner.execution_policy.watchdog_seconds("godot_import_seconds"), 3.0)
        native_sha = runtime["cybersand_runtime"]["sha256"]
        for index, case in enumerate([import_case, *cases]):
            directory = out / (str(index).zfill(2) + "-" + case.name)
            directory.mkdir()
            base = {key: value for key, value in os.environ.items() if not key.startswith(("CYBERSAND_", "MEGAFLORA_", "ARCHITECTURE_"))}
            environment = scoped.fresh_environment(out / "profiles", str(index), base)
            environment.update(CYBERSAND_SOURCE_REVISION=args.expected_source, CYBERSAND_CI_WATCHDOG_SCALE="1",
                               GODOT_SILENCE_ROOT_WARNING="1", **scoped.material_domain_environment(args.material_domain))
            # Build identity remains the published native implementation, separate from this shader/application source.
            environment.update(runner.native_qualification_environment(native_sha, runtime["runtime_source_commit"]))
            environment.update(CYBERSAND_PALETTE_STATIC_REGION_CACHE="1" if args.group == "region-render-controls" else "0",
                               CYBERSAND_PALETTE_STATIC_REGION_TRACE="0")
            ready_path = directory / "installed-world.json"
            if args.group == "main" and index:
                environment.update(CYBERSAND_LAUNCH_READY_RECEIPT=str(ready_path), CYBERSAND_LAUNCH_QUIT_AFTER_READY="0",
                                   CYBERSAND_CUMULATIVE_CAPTURE=str(directory / "captures"))
            record, failed, cache_observations = run_observed_case(scoped, runner, godot, case, directory,
                "preflight" if index == 0 else "case", environment, out / "profiles" / str(index), report["source"])
            raw_bytes = (directory / record["log"]).read_bytes()
            entry = {"case": runner.case_dict(case), "process": record, "log_sha256": sha(raw_bytes), "failed": failed,
                     "case_process_repetition": 1 + sum(row["case"]["name"] == case.name for row in report["cases"]),
                     "profile_roots": {key: environment[key] for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME")},
                     "prelaunch_cache_observations": cache_observations}
            report["cases"].append(entry)
            try:
                validate_process(record, raw_bytes, case.timeout)
                engine_observations = [row for row in cache_observations if row.get("launch", {}).get("kind") == "direct_engine"]
                require(len(engine_observations) == 1 and engine_observations[0]["seal"]["complete"] is True,
                        "Owned prelaunch engine cache observation incomplete")
                if index:
                    raw = raw_bytes.decode("utf-8", errors="strict")
                    if args.group == "main":
                        require(ready_path.is_file(), "Original installed-world receipt missing")
                        entry["main"] = validate_main(raw_bytes, record, strict_json(ready_path.read_text(encoding="utf-8")),
                                                      args.expected_source, native_sha, args.material_domain, directory / "captures")
                    if case.name in SOURCE_MARKERS or case.name == "test_presentation_material_domain":
                        entry["source_control"] = validate_source_control(case.name, raw)
                    if case.name in ("test_palette_material_domain_render", *scoped.MASK_CASES):
                        entry["numerical"] = scoped.validate_domain_render(raw, mask_coverage=case.name in scoped.MASK_CASES,
                                                                           batch=scoped.MASK_CASES.get(case.name))
                    if case.name == "test_palette_material_domain_render":
                        entry["retained_binding"] = validate_retained(raw)
                    if case.name == "test_palette_side_alpha_transport_render":
                        entry["side_transport"] = validate_side(raw)
                    if case.name in scoped.REGION_CONTROLS:
                        hashes = {key: runner.sha256(ROOT / path) for key, path in {
                            "shader_sha256": "godot/shaders/material_palette.gdshader", "helper_sha256": "godot/scripts/palette_static_region_cache.gd",
                            "certificate_sha256": "godot/scripts/palette_material_domain_certificate.gd", "fixture_sha256": "godot/tests/probe_palette_static_region.gd",
                            "oracle_sha256": "godot/tests/probe_foundation_palette_prepass.gd", "hdr_reader_sha256": "godot/tests/hdr_framebuffer_readback.gd"}.items()}
                        validator = scoped.static_region_readback.validate_render
                        if case.name in ("test_palette_static_region_cache_domain_render", "test_palette_static_region_prefix_render"):
                            hashes["base_fixture_sha256"] = hashes["fixture_sha256"]
                            hashes["fixture_sha256"] = runner.sha256(ROOT / "godot/tests/probe_palette_static_region_domain.gd")
                            hashes["selector_sha256"] = runner.sha256(ROOT / "godot/scripts/palette_shader_selector.gd")
                            validator = scoped.static_region_readback.validate_domain_render
                        if case.name == "test_palette_static_region_prefix_render":
                            hashes["domain_fixture_sha256"] = hashes["fixture_sha256"]
                            hashes["fixture_sha256"] = runner.sha256(ROOT / "godot/tests/probe_palette_static_region_prefix.gd")
                            validator = scoped.static_region_readback.validate_prefix_render
                        entry["regional_numerical"] = validator(raw, args.expected_source, "windows", hashes, scoped.presentation.hdr_readback_control_complete)
            except Exception as error:
                entry["failed"] = True
                entry["reader_error"] = type(error).__name__ + ": " + str(error)
            save()
            if failed and index == 0:
                break
        with windows.metadata_budget():
            require(scoped.source_identity(args.expected_source) == report["source"], "Source/runtime drifted during execution")
            require(windows.verify_retained_runtime(ROOT) == report["runtime"], "Published runtime changed during execution")
        require(observer_identity() == report["observer_inputs"], "Qualification observer changed during execution")
        require(len(report["cases"]) == len(cases) + 1, "Incomplete original population")
        report["status"] = "failed" if any(row["failed"] for row in report["cases"]) else "passed"
    except Exception as error:
        report["status"] = "failed"
        report["errors"].append(type(error).__name__ + ": " + str(error))
    report["seconds"] = time.monotonic() - started
    save()
    print(json.dumps({"status": report["status"], "group": args.group, "errors": report["errors"]}))
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
