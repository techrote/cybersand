#!/usr/bin/env python3
"""Independent raw-vector and finite-frame reader for the new component experiment."""
from __future__ import annotations

import argparse
import array
import hashlib
import json
import math
from pathlib import Path
import struct
import subprocess
import sys

BASELINE = "cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f"
BASELINE_TREE = "907bb921f42375afae6b2b909019b5682c7a3ecc"
BASELINE_SHADER = "884200e385a08a6d89e54e55fe48f970ff5cfa7d30e3df7e317d080c77abc673"
ORIGINAL_FILES = {
    "scripts/material_appearance_lut.gd": "99f4fc315141d3fdf2767207ab54cae3380abee832f2cba284211ca883038cee",
    "scripts/palette_material_domain_variant.gd": "fc8fa8b3b3a85904bedf17aec7052c8697382c68dd3fa8c52474f3c49b57c863",
    "scripts/palette_presentation_cache.gd": "7968539edd3febdf1ce078b75070e8332e17ba5429d957b477d4e8faf28e94fa",
    "scripts/palette_shader_selector.gd": "2bf569bbc1755e352129bfb0a56fa4bee57045a3bcd4c2406ab167d0dc878ddb",
    "shaders/material_palette.gdshader": BASELINE_SHADER,
    "tests/full_crossfade_reference.gd": "04968873ff4017c94b5a990a30c968f3a1530cc4be8ff30e62e853e1a61734df",
    "tests/hdr_framebuffer_readback.gd": "4a9446afb5a48bd4f7a7a5a2a4e65693cb04ae2210c02f030446cb127f16d476",
    "tests/probe_foundation_full_history_natural.gd": "d8360487f2e55d1c31e0eb3a178a16aed8822506655726e867ea11f79048c7ac",
    "tests/probe_foundation_palette_crossfade.gd": "ba09a30d652ceede35e5480bb4cc6ec5be6a5ecaa79d4aa46c3144926b60b7df",
    "tests/probe_foundation_palette_crossfade_reference.gd": "e025da4687be7cec8c8159ccadbf9dfd18fac65a1fa465a098bb824b1e71591c",
    "tests/probe_foundation_palette_full_history.gd": "47fb9cac641152f8ca9a4e57377983cba193da3cf01e664c0b94d5771ff72b6d",
    "tests/probe_foundation_palette_prepass.gd": "1e195cdff5b8c7dae33ebec6555ccdc801405797effc832fd077aa5ef64096ed",
}
WINDOWS_ARCHIVE_SHA512 = "41645a908eb3181d6f2d1201ed7b6d6f095f6a23aaed8903d5d255277cc8d142814f3e6817f865b3cac142c39b8aff99280091d3bbdaa301517730b3ba0522b9"
WINDOWS_CONSOLE_SHA256 = "d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c"
WINDOWS_RUNTIME_SHA256 = "b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8"
LINUX_EXE_SHA256 = "f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75"
LINUX_ARCHIVE_SHA256 = "0b1a6c54c2c619c12e169fe9241edda4b81080b519451cec2984bf0d2c6cb73c"
EXTRA_FIXTURES = "tools/admission_003/shader_compiler_006a/execution/execution_fixtures.gd"
EXTRA_INPUT_HASHES = {
    "legacy-plant-cells": {"current": "8671f575e3fdf3413441668e75278a39b313c77956f507d6bef940a9e50f6bd7",
                           "previous": "d7e4e2546d77f99fd1f1260f49877a886aa5ec7d029f6f1cd858a88066c76961"},
    "corrosion-panels": {"current": "085ada16fcce35d69a7ae0278ef0611364208bf8c594256b4689c3ab3ad90aae",
                         "previous": "6d5dfcdb9d3181c13b8898caaa7e67d69ca039fe5a7bb9283d0e1d822d343c16"},
}
REQUEST_KEYS = {"schema", "candidate", "kind", "scene", "history", "driver", "output", "programs", "control_sha256",
                "output_size", "input_size", "order", "samples_per_block", "warmup_frames", "source_pin", "registry"}


def require(value, reason):
    if not value: raise ValueError(reason)


def sha(raw): return hashlib.sha256(raw).hexdigest()


def parse(raw):
    def pairs(items):
        result = {}
        for key, value in items:
            require(key not in result, "duplicate JSON key")
            result[key] = value
        return result
    def number(value):
        parsed = float(value)
        require(math.isfinite(parsed), "nonfinite JSON number")
        return parsed
    return json.loads(raw, object_pairs_hook=pairs, parse_float=number,
                      parse_constant=lambda value: (_ for _ in ()).throw(ValueError("nonfinite JSON constant")))


def relative(root, name):
    path = Path(name)
    require(not path.is_absolute() and ".." not in path.parts and name == path.as_posix(), "unowned relative path")
    result = root / name
    require(not result.is_symlink(), "symlink artifact refused")
    return result


def stats(values):
    require(values and all(isinstance(v, (int, float)) and not isinstance(v, bool) and math.isfinite(v) and v >= 0 for v in values), "invalid timing vector")
    ordered = sorted(values)
    count = len(values)
    return {"count": count, "p50": (ordered[(count - 1) // 2] + ordered[count // 2]) / 2,
            "p95": ordered[math.ceil(count * .95) - 1], "p99": ordered[math.ceil(count * .99) - 1],
            "min": ordered[0], "max": ordered[-1], "mean": sum(values) / count,
            "sum": sum(values)}


def interval_boundary(observation):
    require(observation.get("interval_boundary") == "frame_post_draw_to_frame_post_draw_v2",
            "consecutive post-draw boundary registration required; original mixed-boundary records remain diagnostic")
    require(all(block.get("begin_boundary") == "frame_post_draw" for block in observation["blocks"]),
            "every block must start at the registered post-draw timestamp")


def read_frame(root, entry, rgba=True, input_size=(176, 96)):
    require(set(entry) == {"path", "sha256", "bytes", "format", "size"}, "raw framebuffer metadata fields")
    raw = relative(root, entry["path"]).read_bytes()
    require(len(raw) == entry["bytes"] and sha(raw) == entry["sha256"], "raw framebuffer identity mismatch")
    if rgba:
        require(entry["size"] == [1920, 1080] and entry["format"] == 11 and len(raw) == 1920 * 1080 * 16,
                "original finite RGBA32F lossless HDR representation required")
        values = array.array("f")
        values.frombytes(raw)
        if sys.byteorder != "little": values.byteswap()
        require(all(math.isfinite(v) for v in values), "nonfinite raw HDR component")
    else:
        require(entry["size"] == list(input_size) and entry["format"] == 3 and len(raw) == input_size[0] * input_size[1] * 2,
                "original RG8 current/previous input representation")
    return raw


def first_difference(a, b, current, input_size=(176, 96)):
    if a == b: return None
    byte_index = next(index for index, (x, y) in enumerate(zip(a, b, strict=True)) if x != y)
    component = byte_index // 4
    pixel, channel = divmod(component, 4)
    y, x = divmod(pixel, 1920)
    width, height = input_size
    world_x, world_y = min(width - 1, x * width // 1920), min(height - 1, y * height // 1080)
    return {"pixel": [x, y], "channel": ["r", "g", "b", "a"][channel],
            "B": struct.unpack_from("<f", a, component * 4)[0], "C": struct.unpack_from("<f", b, component * 4)[0],
            "world_cell_estimate": [world_x, world_y], "current_material_id": current[(world_y * width + world_x) * 2],
            "mapping_scope": "registered fixed full-view mapping, nearest cell estimate; operation cause still requires diagnosis"}


def read(directory: Path, *, repo: Path, expected_source: str) -> dict:
    require(isinstance(expected_source, str) and len(expected_source) == 40
            and all(char in "0123456789abcdef" for char in expected_source), "external exact source pin required")
    def committed(commit, name):
        require(not Path(name).is_absolute() and ".." not in Path(name).parts, "committed source relative path")
        return subprocess.check_output(["git", "-C", str(repo), "show", commit + ":" + name], timeout=60)
    subprocess.run(["git", "-C", str(repo), "merge-base", "--is-ancestor", BASELINE, expected_source], check=True, timeout=60)
    stage = parse((directory / "stage.json").read_bytes())
    process = parse((directory / "process.json").read_bytes())
    request_raw = (directory / "request.json").read_bytes()
    request = parse(request_raw)
    require(set(request) == REQUEST_KEYS and request["schema"] == "cybersand.006a.steady-palette-request.v1", "request schema")
    require(request["scene"] in {"water", "botanical", "botanical-large", "mechanical", "workbench", "body-coverage-control",
                                 "legacy-plant-cells", "corrosion-panels"}
            and request["history"] in {"ordinary", "full-grid", "full-raster"}
            and request["driver"] in {"opengl3", "opengl3_angle"}, "registered scene/history/driver")
    require(request["driver"] != "opengl3" or request["history"] == "ordinary", "native control domain")
    require(request["scene"] not in {"body-coverage-control", "botanical-large"} or request["history"] == "ordinary", "separate direct-only companion")
    require(request["input_size"] == ([2048, 1024] if request["scene"] == "botanical-large" else [176, 96]), "original fixture input size")
    require(stage["schema"] == "cybersand.006a.steady-palette-stage.v1" and stage["baseline"] == BASELINE
            and stage["baseline_tree"] == BASELINE_TREE and stage["request"] == request
            and stage["request_sha256"] == sha(request_raw), "stage/request source join")
    require(stage["source_pin"] == request["source_pin"] and stage["expected_source"] == request["source_pin"], "explicit source pin required")
    require(request["source_pin"] == expected_source, "external/provider source pin differs")
    require(request["output_size"] == [1920, 1080] and request["order"] == ["B", "C", "C", "B"]
            and request["samples_per_block"] == 128 and request["warmup_frames"] == 24, "registered full-HD ABBA population")
    project = directory / "project"
    require(sha((project / "project.godot").read_bytes()) == stage["project_sha256"], "project configuration identity")
    expected_files = set(ORIGINAL_FILES) | {"diagnostic/probe_steady_palette.gd", "diagnostic/pair_adapter.gd", "diagnostic/execution_fixtures.gd"} | {
        "diagnostic/candidate-" + str(index) + ".gdshader" for index in range(len(request["programs"]))}
    require(set(stage["files"]) == expected_files, "complete original/diagnostic source inventory")
    for name, identity in stage["files"].items():
        raw = relative(project, name).read_bytes()
        require(sha(raw) == identity["sha256"] and len(raw) == identity["bytes"], "staged source drift: " + name)
        if name in ORIGINAL_FILES:
            require(identity["source"] == BASELINE and sha(raw) == ORIGINAL_FILES[name], "original fixture/reader bytes changed: " + name)
        else:
            require(identity["source"] == request["source_pin"], "diagnostic source pin differs")
    baseline = (project / "shaders/material_palette.gdshader").read_bytes()
    require(sha(baseline) == BASELINE_SHADER, "original B canonical shader")
    prefix = b"" if request["driver"] == "opengl3" else b"#define CYBER_BOUNDED_CROSSFADE\n" + (
        b"#define CYBER_FULL_HISTORY_TRANSPORT\n" if request["history"] != "ordinary" else b"")
    require(sha(prefix + baseline) == request["control_sha256"], "complete-domain original B control")
    registry = request["registry"]["registry"]
    registry_raw = (directory / "candidate-registry.json").read_bytes()
    require(sha(registry_raw) == request["registry"]["sha256"] and parse(registry_raw) == registry, "exact staged registry identity")
    require(registry_raw == committed(expected_source, request["registry"]["path"]), "registry must match externally pinned source")
    require(registry["baseline_commit"] == BASELINE and registry["baseline_shader_sha256"] == BASELINE_SHADER, "registry baseline join")
    registered = registry["candidates"][request["candidate"]]
    require(registered["kind"] == request["kind"] and len(request["programs"]) == (1 if request["kind"] == "single" else 2), "complete candidate programme count")
    for observed, expected in zip(request["programs"], registered["programs"], strict=True):
        require(observed["arm"] == expected["arm"] and observed["canonical_sha256"] == expected["shader_sha256"], "registered programme identity")
        require(observed["path"].startswith("res://diagnostic/"), "owned candidate source")
        raw = relative(project, observed["path"][6:]).read_bytes()
        require(raw.startswith(prefix) and sha(raw) == observed["sha256"] and sha(raw[len(prefix):]) == expected["shader_sha256"], "actual prefixed programme bytes")
    require(process["schema"] == "cybersand.006a.steady-palette-process.v1", "process schema")
    require(0 < process["child_timeout_seconds"] <= 1200, "new bounded component deadline")
    for name, deadline in (("import", 180), ("application", process["child_timeout_seconds"])):
        child = process[name]
        require(child["exit_code"] == 0 and not child["timed_out"] and child["tree_closed"]
                and not child["had_survivors"] and child["completed_before_watchdog"]
                and child["timeout_seconds"] == deadline and 0 <= child["natural_process_seconds"] < deadline,
                "naturally closed owned " + name + " process")
        require(sha(relative(directory, child["log"]).read_bytes()) == child["log_sha256"], "owned log identity")
    require(process["engine_sha256"] == process["engine_sha256_after"], "engine binary drift")
    require(not process["engine"].get("supplementary", False), "supplementary engine cannot qualify hosted execution")
    identity = process["engine"]
    if "console_sha256" in identity:
        require(identity["archive_sha512"] == WINDOWS_ARCHIVE_SHA512
                and identity["version"] == "4.7.stable.official.5b4e0cb0f"
                and identity["console_sha256"] == process["engine_sha256"] == WINDOWS_CONSOLE_SHA256
                and identity["runtime_sha256"] == process["runtime_sha256_after"] == WINDOWS_RUNTIME_SHA256,
                "original Windows engine archive/console/runtime identity")
    else:
        require(request["driver"] == "opengl3" and identity["archive_sha256"] == LINUX_ARCHIVE_SHA256
                and identity["executable_sha256"] == process["engine_sha256"] == LINUX_EXE_SHA256,
                "original native Linux engine identity")
    for census in process["cache_before_application"]["roots"]:
        require(not census["files"], "engine cache not empty before application")
    for source, digest in stage["observer_inputs"].items():
        require(process["observer_inputs_after"].get(source) == digest, "imported source changed")
    for source, digest in process["observer_inputs_before"].items():
        require(process["observer_inputs_after"].get(source) == digest, "observer changed during execution")
    for source, digest in stage["explicit_source_inputs"].items():
        if source.endswith(".gd"):
            require(digest == stage["files"]["diagnostic/" + Path(source).name]["sha256"], "producer/fixture source seal")
        else:
            require(process["observer_inputs_after"].get(source) == digest,
                    "explicit observer source seal")
    source_union = {}
    for inventory in (stage["observer_inputs"], stage["explicit_source_inputs"], process["observer_inputs_before"], process["observer_inputs_after"]):
        for name, digest in inventory.items():
            require(name not in source_union or source_union[name] == digest, "conflicting observer source identities")
            source_union[name] = digest
    base = "tools/admission_003/shader_compiler_006a/qualification/steady_state/"
    required = {base + name for name in ("run_steady_palette.py", "read_steady_palette.py", "probe_steady_palette.gd")}
    required |= {registered["constructor"], "tools/admission_003/shader_compiler_006a/draw_pair/run_pair.py",
                 "tools/pubpres_playability_build/process_owner.py", EXTRA_FIXTURES}
    require(required <= set(source_union), "complete critical observer/constructor source inventory")
    for name, digest in source_union.items():
        require(sha(committed(expected_source, name)) == digest, "observer/constructor differs from pinned commit: " + name)
    require(sha(Path(__file__).read_bytes()) == source_union[base + "read_steady_palette.py"], "actual independent reader source pin")
    require((project / "diagnostic/pair_adapter.gd").read_bytes() == committed(expected_source,
            "tools/admission_003/shader_compiler_006a/draw_pair/pair_adapter.gd"), "actual binding adapter source pin")
    require((project / "diagnostic/probe_steady_palette.gd").read_bytes() == committed(expected_source,
            base + "probe_steady_palette.gd"), "actual producer source pin")
    require((project / "diagnostic/execution_fixtures.gd").read_bytes() == committed(expected_source, EXTRA_FIXTURES),
            "additive fixture source pin")
    raw = (directory / "frames/observation.json").read_bytes()
    observation = parse(raw)
    log = (directory / "application.log").read_text(encoding="utf-8", errors="strict")
    marker = "CYBERSAND_006A_STEADY_TERMINAL "
    terminals = [parse(line[len(marker):]) for line in log.splitlines() if line.startswith(marker)]
    require(len(terminals) == 1, "one natural terminal marker")
    terminal = terminals[0]
    require(terminal == {"failures": 0, "blocks": 4, "natural_intervals": 512,
                         "candidate": request["candidate"], "scene": request["scene"], "history": request["history"],
                         "observation_sha256": sha(raw)}, "terminal/raw observation join")
    require(observation["schema"] == "cybersand.006a.steady-palette-observation.v1" and observation["failures"] == 0, "terminal producer checks")
    interval_boundary(observation)
    for key in ("candidate", "scene", "history", "driver", "programs", "output_size", "input_size"):
        require(observation[key] == request[key], "actual/request mismatch: " + key)
    require(observation["control_shader_sha256"] == request["control_sha256"] and observation["readback_control"]["ok"], "original control/HDR self-test")
    require(observation["window_size"] == [1920, 1080] and observation["root_size"] == [1920, 1080], "actual full-HD displayed viewport")
    require(observation["engine"]["hash"] == "5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88"
            and observation["engine"]["major"] == 4 and observation["engine"]["minor"] == 7
            and observation["engine"]["patch"] == 0 and observation["engine"]["status"] == "stable"
            and observation["engine"]["build"] == "official", "actual original Godot4.7")
    frames = directory / "frames"
    require(set(observation["inputs"]) == {"current", "previous"}, "both material histories retained")
    input_bytes = {label: read_frame(frames, entry, False, request["input_size"]) for label, entry in observation["inputs"].items()}
    if request["scene"] in EXTRA_INPUT_HASHES:
        require({label: sha(raw) for label, raw in input_bytes.items()} == EXTRA_INPUT_HASHES[request["scene"]],
                "exact independently reconstructed additive input planes")
    require(observation["fixture"]["scene"] == request["scene"], "explicit fixture scope label")
    require(input_bytes["current"] != input_bytes["previous"], "discriminating previous history")
    require(set(observation["snapshots"]) == {"B_before", "C_before", "B_after", "C_after"}, "before/after full-frame population")
    snapshots = {label: read_frame(frames, entry) for label, entry in observation["snapshots"].items()}
    numerical = {"B_stable": snapshots["B_before"] == snapshots["B_after"],
                 "C_stable": snapshots["C_before"] == snapshots["C_after"],
                 "byte_exact": snapshots["B_before"] == snapshots["C_before"],
                 "first_difference": first_difference(snapshots["B_before"], snapshots["C_before"], input_bytes["current"], request["input_size"])}
    require(all(numerical[key] for key in ("B_stable", "C_stable", "byte_exact")), "finite raw frame difference: " + json.dumps(numerical))
    blocks = observation["blocks"]
    require(len(blocks) == 4, "complete ABBA block population")
    vectors = {"B": [], "C": []}
    viewport_cpu = {"B": {}, "C": {}}
    viewport_gpu = {"B": {}, "C": {}}
    block_summary = []
    previous_end, previous_frame = -1, -1
    for index, block in enumerate(blocks):
        label = request["order"][index]
        require(block["index"] == index and block["arm"] == label and block["warmup_frames"] == 24, "ABBA block identity")
        values = block["interval_usec"]
        require(len(values) == 128 and all(isinstance(v, int) and not isinstance(v, bool) and v > 0 for v in values), "complete positive raw intervals")
        require(block["frame_deltas"] == [1] * 128 and block["natural_draw_delta"] == 128
                and sum(values) == block["end_usec"] - block["begin_usec"], "natural frame/time boundaries")
        require(block["begin_usec"] > previous_end and block["begin_frame"] > previous_frame
                and block["end_frame"] - block["begin_frame"] == 128,
                "strictly ordered, non-overlapping block clocks and frame counters")
        previous_end, previous_frame = block["end_usec"], block["end_frame"]
        before, after = block["binding_before"], block["binding_after"]
        require(before["current_sha256"] == after["current_sha256"] == observation["inputs"]["current"]["sha256"]
                and before["previous_sha256"] == after["previous_sha256"] == observation["inputs"]["previous"]["sha256"], "immutable current/previous inputs")
        require(before["program_sha256"] == after["program_sha256"] and before["lut_sha256"] == after["lut_sha256"], "immutable material programme/LUT")
        expected_graph = ["final"] if request["history"] == "ordinary" else ["final", "combined", "current-side", "previous-side"]
        require([entry["label"] for entry in before["graph"]] == expected_graph
                and [entry["label"] for entry in after["graph"]] == expected_graph, "exact target graph")
        expected_shader = request["control_sha256"] if label == "B" else request["programs"][0]["sha256"]
        for pre, post in zip(before["graph"], after["graph"], strict=True):
            require(pre["same_uniforms"] and post["same_uniforms"] and not pre["control_attached"] and not post["control_attached"], "actual bindings/control separation")
            require(pre["source_sha256"] == post["source_sha256"] == expected_shader, "actual drawable source")
            require(pre["active_mode"] == post["active_mode"] and pre["current_mode"] == pre["active_mode"] and post["current_mode"] == 0, "only registered graph active during block")
            if pre["label"] == "final": require(pre["size"] == [1920, 1080] and pre["active_mode"] == 4, "full-HD actual target active")
            if pre["active_mode"] != 0: require(pre["texture_bound"] and post["texture_bound"], "active texture binding")
        expected_pair = label == "C" and request["kind"] == "pair" and request["driver"] == "opengl3_angle"
        if expected_pair:
            for inventory in (before["pair"], after["pair"]):
                require([item["target"] for item in inventory] == expected_graph, "complete pair target inventory")
                for item in inventory:
                    require(item["drawable_count"] == 2 and item["adjacent"] and item["same_texture"]
                            and item["same_geometry"] and item["same_uniform_values"] and not item["control_material_attached"]
                            and item["component_sha256"] == [spec["sha256"] for spec in request["programs"]],
                            "both complementary drawables retain original bindings and source")
        else:
            require(not before["pair"] and not after["pair"], "single programme requires one original drawable")
        if request["history"] == "ordinary":
            require(not before["cache"]["active"] and not before["cache"]["side_active"], "ordinary regional cache remains OFF")
        else:
            require(before["cache"]["side_active"] and before["cache"]["side_raster"] == (request["history"] == "full-raster"), "actual original history route")
        active = [entry["label"] for entry in before["graph"] if entry["active_mode"] != 0]
        for key, collected in (("viewport_cpu_ms", viewport_cpu), ("viewport_gpu_ms_raw", viewport_gpu)):
            require(len(block[key]) == 128, "complete viewport timing vector")
            for sample in block[key]:
                require(set(sample) == set(active), "viewport timing graph join")
                for target, value in sample.items():
                    require(isinstance(value, (int, float)) and not isinstance(value, bool) and math.isfinite(value) and value >= 0, "finite viewport timing")
                    collected[label].setdefault(target, []).append(value)
        vectors[label].extend(values)
        block_summary.append({"index": index, "arm": label, "natural_frame_usec": stats(values)})
    results = {}
    for label in ("B", "C"):
        require(len(vectors[label]) == 256, "256 untrimmed natural intervals per arm")
        results[label] = {"natural_frame_usec": stats(vectors[label]), "effective_component_fps": 1_000_000 * len(vectors[label]) / sum(vectors[label]),
                          "over_60hz_budget": sum(v > 1_000_000 / 60 for v in vectors[label]),
                          "viewport_cpu_ms": {target: stats(values) for target, values in viewport_cpu[label].items()}}
        if request["driver"] == "opengl3_angle":
            require(observation["gpu_timing"] == "unavailable_on_pinned_ANGLE_GLES_path", "ANGLE GPU timing must be unavailable")
            results[label]["gpu_timing"] = {"available": False, "reason": "Pinned ANGLE GLES route does not issue viewport GPU queries; raw observations retained, not performance values"}
        else:
            observed = any(value > 0 for values in viewport_gpu[label].values() for value in values)
            results[label]["gpu_timing"] = {"available": observed, "milliseconds": {target: stats(values) for target, values in viewport_gpu[label].items()} if observed else {},
                                            "scope": "delayed native viewport query observations; separate from total frame intervals"}
    return {"schema": "cybersand.006a.steady-palette-summary.v1", "passed": True, "source_pin": request["source_pin"],
            "candidate": request["candidate"], "scene": request["scene"], "history": request["history"],
            "fixture": observation["fixture"],
            "driver": observation["driver"], "renderer": observation["renderer"], "vendor": observation["vendor"],
            "output_size": [1920, 1080], "arms": results, "blocks": block_summary, "numerical": numerical,
            "p50_change_percent": 100 * (results["C"]["natural_frame_usec"]["p50"] / results["B"]["natural_frame_usec"]["p50"] - 1),
            "raw_observation_sha256": sha(raw), "vsync_mode": observation["vsync_mode"], "engine_max_fps": observation["engine_max_fps"],
            "interval_boundary": observation["interval_boundary"],
            "tail_limit": "256 intervals per arm: p99 is nearest-rank observation254; only three observations occupy the upper1% tail. No trimming.",
            "cpu_timing": observation["cpu_timing"], "scope": observation["scope"],
            "acceptance": "diagnostic component comparison only; no original numerical, Main, cold-start or physical-GPU gameplay admission"}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--repo", type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    args = parser.parse_args()
    print(json.dumps(read(args.directory, repo=args.repo, expected_source=args.expected_source), indent=2, sort_keys=True, allow_nan=False))


if __name__ == "__main__": main()
