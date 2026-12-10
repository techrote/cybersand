#!/usr/bin/env python3
"""Independent strict finite-HDR readback for separate B/pair prototype arms.

All raw RGBA32F words recovered by the original HDR encoder must be finite and
byte exact, including signed zero. No PNG or relaxed numerical fallback exists.
This reader reports actual first-return/whole-graph costs without granting an
original startup or original numerical qualification result.
"""
from __future__ import annotations

import argparse
from array import array
import hashlib
import json
import math
from pathlib import Path, PureWindowsPath
import statistics
import struct
import sys

import run_pair as producer


def require(value: bool, message: str) -> None:
    if not value:
        raise ValueError(message)


def strict_loads(text: str) -> dict:
    def pairs(rows):
        result = {}
        for key, value in rows:
            require(key not in result, "Duplicated JSON key: " + str(key))
            result[key] = value
        return result
    def finite_float(value):
        converted = float(value)
        require(math.isfinite(converted), "Exponent-overflow JSON float")
        return converted
    return json.loads(text, object_pairs_hook=pairs, parse_float=finite_float,
                      parse_constant=lambda text: (_ for _ in ()).throw(ValueError("Nonfinite JSON: " + text)))


def strict_json(path: Path) -> dict:
    return strict_loads(path.read_text(encoding="utf-8"))


def owned_file(root: Path, relative: str) -> Path:
    path = (root / relative).resolve(strict=True)
    require(path.is_relative_to(root.resolve()) and not (root / relative).is_symlink(), "Frame escaped owned output")
    return path


def frame(root: Path, record: dict) -> tuple[bytes, array]:
    require(record.get("valid") is True and record.get("format") == 11, "Expected original lossless RGBA32F readback")
    width, height = record.get("size", [0, 0])
    require(type(width) is int and type(height) is int and 0 < width <= 8192 and 0 < height <= 4096, "Invalid frame extent")
    data = owned_file(root, record["path"]).read_bytes()
    require(len(data) == width * height * 16 == record.get("bytes")
            and producer.sha(data) == record.get("sha256"), "Raw framebuffer custody differs")
    words = array("I")
    words.frombytes(data)
    if sys.byteorder != "little": words.byteswap()
    require(all((value & 0x7F800000) != 0x7F800000 for value in words), "Nonfinite original or candidate HDR component")
    return data, words


def compare_frame(a_root: Path, a: dict, b_root: Path, b: dict) -> dict:
    require(a.get("size") == b.get("size") and a.get("format") == b.get("format"), "Frame representation differs")
    left, awords = frame(a_root, a)
    right, bwords = frame(b_root, b)
    first = {}
    changed = 0
    if left != right:
        for index, (old, new) in enumerate(zip(awords, bwords)):
            if old != new:
                changed += 1
                if not first:
                    pixel, channel = divmod(index, 4)
                    first = {"pixel": [pixel % a["size"][0], pixel // a["size"][0]],
                             "channel": "RGBA"[channel], "baseline_bits": f"{old:08x}", "candidate_bits": f"{new:08x}",
                             "baseline_value": struct.unpack("<f", struct.pack("<I", old))[0],
                             "candidate_value": struct.unpack("<f", struct.pack("<I", new))[0]}
    return {"exact": left == right, "finite": True, "changed_components": changed,
            "first_difference": first, "baseline_sha256": a["sha256"], "candidate_sha256": b["sha256"]}


def expected_names(smoke: bool) -> list[str]:
    if smoke:
        return ["all256_first", "partition_quad_edges", "current81_previous1_and2", "all256_settled", "all256_swapped_r8"]
    names = ["all256_first"]
    source = []
    for inverse in (False, True):
        for water in range(3):
            for blend in ("0.0", "0.375", "1.0"):
                source.append(f"transition_{str(inverse).lower()}_{water}_{blend}")
    source += ["extrapolation_-0.25", "extrapolation_1.25", "same_identity", "not_temporal", "live_program_0", "live_program_1"]
    for background in ("background", "transparent"):
        names += [name + "_" + background for name in source]
    names += [f"all256_r{channels}_swap{str(swap).lower()}" for channels in (1, 2) for swap in (False, True)]
    names += [f"partition_edges_{phase}" for phase in range(3)]
    names += [f"building81_cross_history_{phase}" for phase in range(2)]
    return names


def validate_arm(repo: Path, directory: Path, expected_source: str) -> dict:
    stage = strict_json(directory / "stage.json")
    process = strict_json(directory / "process.json")
    runtime = strict_json(directory / "frames/runtime.json")
    require(stage.get("baseline") == producer.BASELINE and stage.get("baseline_tree") == producer.BASELINE_TREE,
            "Frozen B identity differs")
    require(stage.get("observer") == expected_source and stage.get("observer_source_pin") == expected_source,
            "Observer is not explicitly source pinned")
    request = stage["request"]
    require(request.get("arm") in {"baseline", "pair", "single"}
            and request.get("domain") in {"native", "complete-bounded"}
            and request.get("mode") in {"direct", "cache", "history-grid", "history-raster"}
            and type(request.get("smoke")) is bool, "Unregistered standalone request")
    require(request["domain"] != "native" or request["driver"] == "opengl3", "Native domain requires the original native driver")
    require(request.get("pair_representation") in {"discard", "guarded", "guarded_zero"}, "Pair source representation is unregistered")
    require(request["pair_representation"] == "discard" or (request["arm"] == "pair" and request["domain"] == "complete-bounded"),
            "Guarded ownership requires an explicit bounded pair arm")
    single = request["arm"] == "single"
    require(((request["mode"], request["domain"], request["driver"]) ==
             ("direct", "complete-bounded", "opengl3_angle") and request.get("single_candidate") in producer.single_program.PROGRAMS)
            if single else request.get("single_candidate") is None,
            "Single-program source or execution domain differs")
    require(producer.sha((directory / "request.json").read_bytes()) == stage["request_sha256"]
            and strict_json(directory / "request.json") == request, "Producer request changed")
    require(producer.sha((directory / "project/project.godot").read_bytes()) == stage["project_sha256"], "Project settings changed")
    paired = request["arm"] == "pair" and request["domain"] == "complete-bounded"
    required_sources = set(producer.FILES) | {"diagnostic/probe_pair.gd", "diagnostic/pair_adapter.gd", "diagnostic/original_domain_plane.gd"}
    if paired: required_sources |= {"diagnostic/draw_building.gdshader", "diagnostic/draw_complement.gdshader"}
    if single: required_sources.add("diagnostic/" + request["single_candidate"] + ".gdshader")
    require(set(stage["files"]) == required_sources, "Staged source population differs")
    for name, record in stage["files"].items():
        data = owned_file(directory / "project", name).read_bytes()
        require(producer.sha(data) == record["sha256"], "Staged source drift: " + name)
        if name in producer.FILES:
            require(data == producer.git(repo, "show", producer.BASELINE + ":godot/" + name), "Original fixture/source bytes changed: " + name)
        if name in {"diagnostic/probe_pair.gd", "diagnostic/pair_adapter.gd"}:
            path = "tools/admission_003/shader_compiler_006a/draw_pair/" + Path(name).name
            require(data == producer.git(repo, "show", expected_source + ":" + path), "Prototype source differs from reviewed commit")
    original_plane, _ = producer.extracted_domain_plane(producer.git(repo, "show", producer.BASELINE + ":godot/tests/test_palette_material_domain_render.gd"))
    require((directory / "project/diagnostic/original_domain_plane.gd").read_bytes() == original_plane,
            "Original all-ID plane function changed")
    baseline_code = producer.git(repo, "show", producer.BASELINE + ":godot/shaders/material_palette.gdshader")
    prefix = b"" if request["domain"] == "native" else producer.BOUNDED + (producer.FULL if request["mode"].startswith("history-") else b"")
    require(request["control_sha256"] == producer.sha(prefix + baseline_code), "Original control program source differs")
    required_programs = set(producer.specimens.ARMS) if paired else ({request["single_candidate"]} if single else set())
    require(set(request["programs"]) == required_programs, "Program population differs")
    for name, record in request["programs"].items():
        if single:
            private = b""
            if name == producer.single_program.PROGRAM:
                producer.git(repo, "merge-base", "--is-ancestor", producer.single_program.PRIVATE_COMMIT, expected_source)
                private = producer.git(repo, "show", producer.single_program.PRIVATE_COMMIT + ":godot/shaders/material_palette.gdshader")
            component, _ = producer.single_program.generate_runtime_shader(baseline_code, private, name)
        else:
            constructor = {"discard": producer.specimens, "guarded": producer.guarded_specimens,
                           "guarded_zero": producer.discard_value_specimens}[request["pair_representation"]]
            component, _ = constructor.generate_runtime_shader(baseline_code, name)
        code = prefix + component
        require(record["path"] == "res://diagnostic/" + name + ".gdshader"
                and producer.sha(code) == record["sha256"]
                and (directory / "project/diagnostic" / (name + ".gdshader")).read_bytes() == code,
                "Diagnostic program does not reconstruct from its exact source inputs")
    for key in ("arm", "mode", "domain", "smoke", "pair_representation", "single_candidate"):
        require(runtime.get(key) == request.get(key), "Runtime request field differs: " + key)
    require(runtime.get("failures") == 0 and runtime.get("baseline_source_sha256") == producer.BASELINE_SHADER,
            "Runtime fixture failed or B source differs")
    require(runtime.get("driver") == request["driver"] and runtime.get("display") != "headless", "Actual graphical backend missing")
    require(runtime.get("schema") == "cybersand.006a.draw-pair-runtime.v1", "Runtime schema differs")
    engine = process.get("engine_identity", {})
    require(engine.get("version") == "4.7.stable.official.5b4e0cb0f", "Original pinned Godot4.7 engine evidence missing")
    require(engine.get("archive_sha512") == "41645a908eb3181d6f2d1201ed7b6d6f095f6a23aaed8903d5d255277cc8d142814f3e6817f865b3cac142c39b8aff99280091d3bbdaa301517730b3ba0522b9"
            and process.get("engine_sha256") == process.get("engine_sha256_after") == engine.get("console_sha256")
            and process.get("runtime_sha256_after") == engine.get("runtime_sha256"), "Pinned engine archive or executable custody differs")
    source_inputs = {}
    groups = [stage.get("explicit_source_inputs", {}), stage.get("observer_inputs", {}), process.get("observer_inputs_before", {}), process.get("observer_inputs_after", {}),
              process.get("import", {}).get("observer_inputs", {}), process.get("application", {}).get("observer_inputs", {})]
    if request["driver"] == "opengl3_angle": groups.append(process.get("emission", {}).get("observer_inputs", {}))
    for group in groups:
        require(group, "Imported helper source inventory is absent")
        for name, digest in group.items():
            require(name not in source_inputs or source_inputs[name] == digest, "Imported source changed between stages")
            require(producer.sha(producer.git(repo, "show", expected_source + ":" + name)) == digest,
                    "Imported helper source differs from pinned observer")
            source_inputs[name] = digest
    require({"tools/ci/run_windows_godot_regressions.py", "tools/ci/run_godot_regressions.py",
             "tools/pubpres_playability_build/process_owner.py", "tools/admission_003/shader_compiler_006a/draw_pair/read_pair.py"}.issubset(source_inputs),
            "Engine/process/reader helper source inventory incomplete")
    source_project = ((PureWindowsPath(request["output"]).parent / "project") if PureWindowsPath(request["output"]).drive
                      else (Path(request["output"]).parent / "project"))
    for key in ("import", "application"):
        child = process.get(key, {})
        require(child.get("exit_code") == 0 and child.get("timed_out") is False
                and child.get("tree_closed") is True and child.get("had_survivors") is False
                and child.get("completed_before_watchdog") is True, "Process did not naturally complete its owned tree: " + key)
        require(producer.sha((directory / child["log"]).read_bytes()) == child["log_sha256"], "Process log changed")
        require(child["timeout_seconds"] == 180 if key == "import" else (type(child["timeout_seconds"]) is int and 0 < child["timeout_seconds"] <= 1200),
                "Recorded diagnostic watchdog differs")
        expected = ([process["engine_path"], "--headless", "--path", str(source_project), "--editor", "--quit"] if key == "import" else
                    [process["engine_path"], "--path", str(source_project), "--rendering-method", "gl_compatibility",
                     "--rendering-driver", request["driver"], "--audio-driver", "Dummy", "--script", "res://diagnostic/probe_pair.gd"])
        require(child["command"] == expected, "Exact standalone process command differs")
        require(0 < child["natural_process_seconds"] < child["timeout_seconds"]
                and child["wall_seconds"] >= child["natural_process_seconds"], "Process timing boundary differs")
    expected_cache_roots = {str(source_project / ".godot" / name) for name in ("shader_cache", "shader_cache_gles3")}
    for census in ("cache_before_import", "cache_before_application"):
        roots = process[census]["roots"]
        require(len(roots) == 2 and {row["path"] for row in roots} == expected_cache_roots
                and not any(row["files"] for row in roots), "Explicit initially empty engine cache census differs")
    log = (directory / process["application"]["log"]).read_text(encoding="utf-8", errors="strict")
    require("Godot Engine v4.7.stable.official.5b4e0cb0f" in log, "Actual engine version marker differs")
    controls = [strict_loads(line.removeprefix("FOUNDATION_HDR_READBACK_CONTROL ")) for line in log.splitlines()
                if line.startswith("FOUNDATION_HDR_READBACK_CONTROL ")]
    require(len(controls) == 1 and controls[0].get("ok") is True and controls[0].get("format") == 11
            and controls[0].get("pixels") == 10 and controls[0].get("differences") == [], "Original HDR self-test missing or failed")
    require(log.index("CYBERSAND_006A_PAIR_RETURN ") < log.index("FOUNDATION_HDR_READBACK_CONTROL "),
            "Reader/prewarm preceded first complete draw")
    logged_rows = [strict_loads(line.removeprefix("CYBERSAND_006A_PAIR_ROW ")) for line in log.splitlines()
                   if line.startswith("CYBERSAND_006A_PAIR_ROW ")]
    logged_terminal = [strict_loads(line.removeprefix("CYBERSAND_006A_PAIR_RESULT ")) for line in log.splitlines()
                       if line.startswith("CYBERSAND_006A_PAIR_RESULT ")]
    require(logged_rows == runtime["rows"] and logged_terminal == [runtime], "Runtime rows/terminal object do not join to raw producer log")
    logged_witnesses = [strict_loads(line.removeprefix("CYBERSAND_006A_PAIR_COUNTER_WITNESS ")) for line in log.splitlines()
                       if line.startswith("CYBERSAND_006A_PAIR_COUNTER_WITNESS ")]
    logged_returns = [strict_loads(line.removeprefix("CYBERSAND_006A_PAIR_RETURN ")) for line in log.splitlines()
                      if line.startswith("CYBERSAND_006A_PAIR_RETURN ")]
    require(len(logged_witnesses) == len(logged_returns) == len(runtime["rows"]), "First-return/counter witness population differs")
    require([row["row"]["name"] for row in runtime["rows"]] == expected_names(request["smoke"]), "Standalone row registration differs")
    expected_programs = ([request["programs"][name]["sha256"] for name in ("draw_building", "draw_complement")]
                         if paired else ([request["programs"][request["single_candidate"]]["sha256"]] if single
                                         else [request["control_sha256"]]))
    require(runtime["expected_drawn_programs"] == expected_programs, "Whole-program source inventory differs")
    for index, row in enumerate(runtime["rows"]):
        require(row["index"] == index and row["natural_draw_delta"] > 0, "Row natural progression differs")
        witness, returned = row["counter_witness"], logged_returns[index]
        require(logged_witnesses[index] == {"row": index, "witness": witness}
                and witness["all_targets_frozen"] is True
                and witness["after_cpu_frame"] > witness["before"]
                and witness["after_cpu_frame"] >= witness["at_return"] >= witness["before"]
                and witness["observed_usec"] >= witness["returned_usec"]
                and witness["after_cpu_frame"] - witness["before"] == row["natural_draw_delta"],
                "Natural counter witness was not observed with the first images frozen")
        require(returned["row"] == index and returned["counter_before"] == witness["before"]
                and returned["counter_at_return"] == witness["at_return"]
                and returned["returned_usec"] == witness["returned_usec"]
                and returned["first_frame_wait_usec"] == row["first_frame_wait_usec"]
                and returned["fixture_first_return_usec"] == runtime["fixture_first_return_usec"],
                "First-return clock moved to the later bookkeeping witness")
        require(len(row["draw_sync_usec"]) == 3
                and all(type(value) is int and value > 0 for value in row["draw_sync_usec"]), "Whole-graph timing population differs")
        require(set(row["first"]) == set(row["steady"]) == {name for name, active in row["active_targets"].items() if active != 0},
                "Active target or first/steady capture omitted")
        graph_keys = {"final"} if request["mode"] == "direct" else {"final", "combined", "current-side", "previous-side"}
        require(set(row["active_targets"]) == graph_keys and row["active_targets"]["final"] == 4
                and all(value in (0, 4) for value in row["active_targets"].values()), "Active target registration differs")
        if paired:
            require([entry["target"] for entry in row["graph"]] == (["final"] if request["mode"] == "direct"
                    else ["final", "combined", "current-side", "previous-side"]), "Complete pair target graph differs")
            for entry in row["graph"]:
                require(entry["drawable_count"] == 2 and entry["adjacent"] and entry["same_texture"]
                        and entry["same_geometry"] and entry["same_uniform_values"] and not entry["control_material_attached"]
                        and entry["component_sha256"] == expected_programs, "Pair graph/source/binding invariant failed")
                require(entry["update_mode"] == row["active_targets"][entry["target"]]
                        and (entry["update_mode"] == 0 or entry["texture_bound"]),
                        "Active target mode or texture retirement differs")
        else:
            require(row["graph"] == [], "Native/specialized/baseline path unexpectedly uses pair")
        if single:
            actual = row["single_inventory"]
            require(actual["shader_sha256"] == expected_programs[0] and actual["drawable_count"] == 1
                    and actual["material_attached"] is True and actual["current_texture_same"] is True
                    and actual["current_uniform_same"] is True and actual["previous_uniform_same"] is True,
                    "Actual single drawable source/publication inventory differs")
            require(actual["world_size_px"] == [176, 96]
                    and actual["world_x_float_bits"] == struct.unpack("<I", struct.pack("<f", 176.0))[0]
                    and actual["result_index"] == (actual["world_x_float_bits"] & 1),
                    "Single-program index input differs from the original fixture uniform")
        else:
            require(row["single_inventory"] == {}, "Single-program inventory attached to a different arm")
        require(set(row["row"]["input_planes"]) == {"current", "previous"}, "Current/previous input population differs")
        for name, plane in row["row"]["input_planes"].items():
            raw = owned_file(directory / "frames", plane["path"]).read_bytes()
            require(plane["format"] in (2, 3) and plane["size"] == [176, 96]
                    and len(raw) == 176 * 96 * (1 if plane["format"] == 2 else 2)
                    and producer.sha(raw) == plane["sha256"] and len(raw) == plane["bytes"], "Immutable input plane custody differs")
            require(plane["sha256"] == row["row"][name + "_sha256"], "Input-plane digest is not bound to the sampled publication")
    return {"stage": stage, "process": process, "runtime": runtime}


def compare(repo: Path, baseline: Path, candidate: Path, expected_source: str) -> dict:
    left = validate_arm(repo, baseline, expected_source)
    right = validate_arm(repo, candidate, expected_source)
    require(left["runtime"]["arm"] == "baseline" and right["runtime"]["arm"] in {"pair", "single"}, "Arm assignment differs")
    candidate_label = right["runtime"]["arm"]
    for key in ("mode", "domain", "smoke", "driver", "godot", "adapter"):
        require(left["runtime"].get(key) == right["runtime"].get(key), "Compared runtime environment differs: " + key)
    require(left["process"]["engine_identity"] == right["process"]["engine_identity"], "Engine identity differs between arms")
    rows, failures = [], []
    for a, b in zip(left["runtime"]["rows"], right["runtime"]["rows"]):
        require(a["row"] == b["row"], "Original fixture parameters/input bytes differ between arms")
        require(a["active_targets"] == b["active_targets"], "Active render graph differs between arms")
        require(a["cache"] == b["cache"], "Original cache/side eligibility or source sharing differs")
        comparisons = []
        for target in a["first"]:
            first = compare_frame(baseline / "frames", a["first"][target], candidate / "frames", b["first"][target])
            steady = compare_frame(baseline / "frames", a["steady"][target], candidate / "frames", b["steady"][target])
            a_stable = a["first"][target]["sha256"] == a["steady"][target]["sha256"]
            b_stable = b["first"][target]["sha256"] == b["steady"][target]["sha256"]
            comparisons.append({"target": target, "first": first, "steady": steady,
                                "baseline_stable": a_stable, "candidate_stable": b_stable})
            if not (first["exact"] and steady["exact"] and a_stable and b_stable):
                failures.append({"row": a["index"], "name": a["row"]["name"], **comparisons[-1]})
        for root, record in ((baseline, a), (candidate, b)):
            for name, item in record["adverse_controls"].items():
                frame(root / "frames", item)
                require(item["sha256"] != record["steady"]["final"]["sha256"], "Adverse control does not differ: " + name)
        require(set(a["adverse_controls"]) == ({"changed_player"} if a["index"] == 0 else set()), "Baseline negative control population differs")
        pair_expected = ({"changed_player", "missing_complement"}
                         if right["runtime"]["arm"] == "pair" and right["runtime"]["domain"] == "complete-bounded"
                         else {"changed_player"})
        require(set(b["adverse_controls"]) == (pair_expected if b["index"] == 0 else set()), "Pair negative control population differs")
        if a["index"] == 0:
            adverse = compare_frame(baseline / "frames", a["adverse_controls"]["changed_player"],
                                    candidate / "frames", b["adverse_controls"]["changed_player"])
            if not adverse["exact"]: failures.append({"row": 0, "name": "changed_player", "comparison": adverse})
        rows.append({"index": a["index"], "name": a["row"]["name"], "comparisons": comparisons,
                     "baseline_draw_sync_usec": a["draw_sync_usec"], "candidate_draw_sync_usec": b["draw_sync_usec"]})
    a_times = [value for row in rows for value in row["baseline_draw_sync_usec"]]
    b_times = [value for row in rows for value in row["candidate_draw_sync_usec"]]
    return {"schema": "cybersand.006a.draw-pair-comparison.v1", "status": "exact" if not failures else "rejected-pixel-difference",
            "observer_source": expected_source, "mode": left["runtime"]["mode"], "domain": left["runtime"]["domain"],
            "candidate_arm": right["runtime"]["arm"], "single_candidate": right["runtime"]["single_candidate"],
            "pair_representation": right["runtime"]["pair_representation"],
            "smoke_only": left["runtime"]["smoke"], "rows": rows, "failures": failures,
            "first_failure": failures[0] if failures else None,
            "fixture_first_return_usec": {"baseline": left["runtime"]["fixture_first_return_usec"], candidate_label: right["runtime"]["fixture_first_return_usec"]},
            "whole_graph_draw_sync_median_usec": {"baseline": statistics.median(a_times), candidate_label: statistics.median(b_times)},
            "emitted_programs": {label: {"status": value["process"].get("emission", {}).get("status", "not-angle"),
                "palette_program_count": value["process"].get("emission", {}).get("palette_program_count"),
                "api_call_count": "not inferred from cache entries"} for label, value in (("baseline", left), (candidate_label, right))},
            "global_driver_cache_coldness": "unverified", "application_admission": False,
            "numerical_scope": "additive standalone strict finite raw equality, not the original registered qualification",
            "timing_scope": "separate fresh arm process first-return; steady force_draw+force_sync includes full active graph, not GPU-only"}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=Path, default=producer.HERE.parents[3])
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--baseline", type=Path, required=True)
    parser.add_argument("--candidate", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    try:
        report = compare(args.repo.resolve(), args.baseline.resolve(), args.candidate.resolve(), args.expected_source)
    except Exception as error:
        report = {"schema": "cybersand.006a.draw-pair-comparison.v1", "status": "invalid-evidence", "error": repr(error), "application_admission": False}
    producer.write_json(args.output, report)
    print(json.dumps({"status": report["status"], "output": str(args.output), "failures": len(report.get("failures", []))}))
    return 0 if report["status"] == "exact" else 1


if __name__ == "__main__":
    raise SystemExit(main())
