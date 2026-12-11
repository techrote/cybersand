#!/usr/bin/env python3
"""Run seven unchanged Windows rendering controls using their original supervisor.

This is a focused numerical/resource control, not physical-GPU gameplay admission.
The caller authenticates and imports the complete cb372 project and retained
5fea/ec375 runtimes before calling this adapter. This adapter independently pins
the critical production/probe/reader bytes, engine and installed runtime bytes.
"""
from __future__ import annotations

import argparse
import hashlib
import importlib
import json
import math
import os
from pathlib import Path
import subprocess
import sys
import time

SOURCE = "cb372da107f94e37d151ad29543889fec035fc38"
TREE = "9d606375f66f302450c3b725839c341a6dc55152"
GODOT_TREE = "b6c50acd27c115ea18d8c56f998c42236b405fb6"
CASES = (
    ("source-off", "test_selective_render_union_007", "off", False, ()),
    ("source-selected", "test_selective_render_union_007", "selected", False, ()),
    ("sampling-selected", "probe_foundation_palette_sampling", "selected", True, ()),
    ("rgba-selected", "probe_palette_rgba_cache_007", "selected", True, ()),
    ("upload-selected", "test_exact_material_upload_006c", "selected", True, ()),
    ("emission-selected", "probe_graphical_006c_emission_reuse", "selected", True, ()),
    ("full-history-wide-selected", "probe_foundation_palette_full_history", "selected", True,
     ("--foundation-full-history-wide",)),
)
AGGREGATE_SECONDS = 5400
EVIDENCE_RESERVE_SECONDS = 120
OPTIONS = ("CYBERSAND_WATER_NEIGHBOUR_REUSE_006A", "CYBERSAND_EXACT_MATERIAL_UPLOAD",
           "CYBERSAND_EXPERIMENTAL_EMISSION_REUSE", "CYBERSAND_PALETTE_RGBA_CACHE")


def require(value, message):
    if not value:
        raise ValueError(message)


def sha256(path):
    digest = hashlib.sha256()
    with Path(path).open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def blob(data):
    return hashlib.sha1(b"blob " + str(len(data)).encode("ascii") + b"\0" + data).hexdigest()


def git(repo, *arguments):
    return subprocess.check_output(["git", *arguments], cwd=repo, timeout=60).decode("utf-8").strip()


def source_state(repo, project, godot, reference, plan):
    require(plan["source_commit"] == SOURCE and plan["source_tree"] == TREE
            and plan["godot_tree"] == GODOT_TREE, "Plan identifies another production source")
    require(git(repo, "rev-parse", "HEAD") == SOURCE
            and git(repo, "rev-parse", SOURCE + "^{tree}") == TREE
            and git(repo, "rev-parse", SOURCE + ":godot") == GODOT_TREE,
            "Checkout HEAD or production commit/tree differs")
    listing = git(repo, "ls-tree", "-r", SOURCE, "--", *plan["source_inputs"])
    objects = {line.split("\t", 1)[1]: line.split("\t", 1)[0].split()[2]
               for line in listing.splitlines()}
    receipts = {}
    for relative, expected_blob in plan["source_inputs"].items():
        require(objects.get(relative) == expected_blob, "Plan blob differs from cb372: " + relative)
        path = (project / relative[6:] if relative.startswith("godot/") else repo / relative)
        data = path.read_bytes()
        require(blob(data) == expected_blob, "Staged input differs from cb372: " + relative)
        receipts[relative] = {"git_blob": expected_blob, "sha256": hashlib.sha256(data).hexdigest(),
                              "bytes": len(data)}
    require(sha256(godot) == plan["engine"]["console_sha256"], "Pinned console engine differs")
    require(sha256(reference) == plan["frozen_reference"]["sha256"], "Frozen P3 bytes differ")
    runtimes = {}
    for name, expected in plan["runtime"].items():
        actual = sha256(project / expected["project_path"])
        require(actual == expected["sha256"], "Retained runtime bytes differ: " + name)
        runtimes[name] = {"sha256": actual, "compiled_source": expected["compiled_source"],
                          "fresh_build": False}
    return {"inputs": receipts, "engine_sha256": sha256(godot),
            "frozen_reference_sha256": sha256(reference), "runtime": runtimes}


def records(raw, marker):
    return [json.loads(line[len(marker):]) for line in raw.splitlines() if line.startswith(marker)]


def footer(raw, marker):
    result = records(raw, marker)
    require(len(result) == 1, "Missing or duplicate terminal record: " + marker)
    return result[0]


def admissible(row):
    # Original full-history/cache quantization bounds, unchanged.
    return (row.get("valid") is True and row.get("max_rgba8_code_delta", 256) <= 1
            and row.get("max_relative_rgb", 1.0) <= 1.0 / 512.0
            and row.get("max_alpha", 1.0) <= 1.0 / 1024.0)


def frame_receipts(value, directory, found):
    if isinstance(value, dict):
        if {"file", "sha256", "bytes", "format", "size"}.issubset(value):
            name = value["file"]
            require(isinstance(name, str) and Path(name).name == name
                    and "/" not in name and "\\" not in name, "Raw frame escaped its directory")
            path = directory / name
            row = {"sha256": sha256(path), "bytes": path.stat().st_size}
            require(row["sha256"] == value["sha256"] and row["bytes"] == value["bytes"],
                    "Raw HDR frame receipt differs: " + name)
            require(name not in found or found[name] == row, "Conflicting raw frame receipt: " + name)
            found[name] = row
        for child in value.values():
            frame_receipts(child, directory, found)
    elif isinstance(value, list):
        for child in value:
            frame_receipts(child, directory, found)


def read_result(label, raw, directory, inputs, plan, sampling, history):
    palette = inputs["shaders/material_palette.gdshader"]
    if label.startswith("source-"):
        result = footer(raw, "SELECTIVE_RENDER_007_RESULT ")
        require(result.get("checks") == 108 and result.get("failures") == 0
                and result.get("palette_sha256") == palette
                and result.get("effective_launch_006a") is (label == "source-selected"),
                "Incomplete source/option/refusal controls")
        return result
    if label == "sampling-selected":
        require(sampling.sampling_complete(
            directory, smoke=False, candidate_sha256=palette,
            variant_sha256=plan["shader_variants"]["selected_bounded"],
            control_sha256=plan["shader_variants"]["selected_frozen_bounded"]),
            "Original full 24-case sampling reader refused the result")
        result = footer(raw, "FOUNDATION_PALETTE_SAMPLING ")
        require(result.get("driver") == "opengl3_angle", "Sampling did not execute ANGLE")
        return result
    if label == "full-history-wide-selected":
        return history.validate(raw, inputs, smoke=False, transparent=False, wide=True,
                                expected_variant=plan["shader_variants"]["selected_full_history"])
    if label == "rgba-selected":
        result = footer(raw, "PALETTE_RGBA007_RESULT ")
        rows = records(raw, "PALETTE_RGBA007_ROW ")
        expected = [f"{kind}_water{water}_blend{blend}"
                    for kind in ("architecture", "catalogue", "botanical")
                    for water in range(3) for blend in ("0.0", "0.375", "1.0")]
        expected += ["live_edit0", "live_edit1", "live_edit2",
                     "angle_domain_31", "angle_domain_7", "wide_capacity_boundary"]
        require(result.get("failures") == 0 and result.get("rows") == len(rows) == 33
                and [row.get("case") for row in rows] == expected
                and result.get("driver") == "opengl3_angle"
                and result.get("palette_sha256") == palette
                and result.get("helper_sha256") == inputs["scripts/palette_presentation_cache.gd"],
                "Compact RGBA population/source/actual driver differs")
        require(all(row.get("metrics", {}).get("valid") is True
                    and row["metrics"].get("exact") is True for row in rows[:-1])
                and admissible(rows[-1].get("metrics", {})), "Compact RGBA original bounds failed")
        return {"summary": result, "rows": rows}
    if label == "upload-selected":
        result = footer(raw, "EXACT_MATERIAL_UPLOAD_006C_RESULT ")
        require(result.get("checks") == 114 and result.get("failures") == 0
                and result.get("actual_texture_readbacks") == 18
                and result.get("graphical") is True and result.get("native_domain") is True
                and result.get("backend") == "opengl3_angle",
                "Original exact-upload graphical/native population incomplete")
        return result
    result = footer(raw, "GRAPHICAL_006C_EMISSION_RESULT ")
    rows = records(raw, "GRAPHICAL_006C_EMISSION_ROW ")
    require(label == "emission-selected" and result.get("checks") == 1081
            and result.get("failures") == 0 and result.get("rows") == len(rows) == 86
            and len({(row.get("name"), row.get("image_format")) for row in rows}) == 86
            and result.get("driver") == "opengl3_angle" and result.get("natural_shutdown") is True
            and footer(raw, "GRAPHICAL_006C_EMISSION_HDR_CONTROL ").get("ok") is True,
            "Original emission population/HDR control incomplete")
    for field, path in (
        ("helper_sha256", "scripts/emission_presentation_reuse.gd"),
        ("fixture_sha256", "tests/probe_graphical_006c_emission_reuse.gd"),
        ("certificate_sha256", "scripts/palette_material_domain_certificate.gd"),
        ("emission_sha256", "shaders/material_emission.gdshader"),
    ):
        require(result.get(field) == inputs[path], "Emission source identity differs: " + field)
    require(all(row.get("exact") is True and row.get("first", {}).get("exact") is True
                and row.get("steady", {}).get("exact") is True for row in rows),
            "Emission first/steady raw HDR equality failed")
    frames = {}
    frame_receipts([rows, result.get("property_force_records", [])], directory / "raw-frames", frames)
    require(len(frames) == 362, "Original emission raw HDR file population incomplete")
    return {"summary": result, "rows": rows, "raw_frame_files": frames}


def run_controls(repo, project, godot, output, plan, *, reference, admission_started=None):
    """Run the seven fixed cases. Return the complete receipt; caller owns import/custody.

    repo is the complete checkout at cb372. project must be repo/godot and already
    imported without production edits. The plan is a dict
    or JSON path. reference is the byte-exact frozen P3 shader. output must be new.
    Fresh process profiles are siblings of output, excluded from raw evidence.
    admission_started may be the same-process wrapper monotonic start so its
    preflight and original import consume the aggregate admission allowance.
    """
    repo, project = Path(repo).resolve(strict=True), Path(project).resolve(strict=True)
    godot, reference = Path(godot).resolve(strict=True), Path(reference).resolve(strict=True)
    output = Path(output).resolve()
    output.mkdir(parents=True, exist_ok=False)
    plan = json.loads(Path(plan).read_text(encoding="utf-8")) if not isinstance(plan, dict) else plan
    report = {"schema": "cybersand007.focused-windows-render-controls.v1", "status": "running",
              "source_commit": SOURCE, "source_tree": TREE, "godot_tree": GODOT_TREE,
              "application_qualification": False, "owner_physical_acceptance": False,
              "scope": "Seven original-source numerical/resource controls; no gameplay GPU ranking",
              "cold90": "Not established by fresh process profiles",
              "cases": [], "not_run": [], "errors": [], "adapter_sha256": sha256(__file__),
              "aggregate_admission_seconds": AGGREGATE_SECONDS,
              "evidence_reserve_seconds": EVIDENCE_RESERVE_SECONDS,
              "plan": plan}
    receipt = output / "render-controls.json"
    def save():
        receipt.write_text(json.dumps(report, indent=2, sort_keys=True, allow_nan=False) + "\n",
                           encoding="utf-8")
    save()
    began = time.monotonic()
    before = None
    previous_path = list(sys.path)
    try:
        aggregate_began = began if admission_started is None else float(admission_started)
        require(math.isfinite(aggregate_began) and aggregate_began <= began,
                "Aggregate admission start must be finite and not in the future")
        report["aggregate_prior_seconds"] = began - aggregate_began
        require(sys.platform == "win32", "Actual Windows host required")
        require(project == repo / "godot", "Project must be the exact checkout Godot directory")
        require(plan.get("schema") == "cybersand007.focused-windows-render-plan.reconstructed-v1",
                "Unsupported source-bound plan")
        require(plan["cases"] == [{"id": label, "script": "godot/tests/" + name + ".gd",
                                   "profile": profile, "graphical": graphical,
                                   "user_arguments": list(arguments), "watchdog_seconds": 1200}
                                  for label, name, profile, graphical, arguments in CASES],
                "The seven fixed processes/profiles/watchdogs changed")
        before = source_state(repo, project, godot, reference, plan)
        report["before"] = before
        sys.path[:0] = [str(repo / "tools/ci"),
                       str(repo / "tools/admission_003/completion_002/qualification")]
        modules = {}
        for name, relative in (
            ("run_godot_regressions", "tools/ci/run_godot_regressions.py"),
            ("probe_foundation_display_split", "tools/ci/probe_foundation_display_split.py"),
            ("probe_foundation_full_history_visual", "tools/ci/probe_foundation_full_history_visual.py"),
            ("isolated_cli", "tools/admission_003/completion_002/qualification/isolated_cli.py"),
        ):
            module = importlib.import_module(name)
            require(Path(module.__file__).resolve() == repo / relative,
                    "Original module resolved to another checkout: " + name)
            modules[name] = module
        runner = modules["run_godot_regressions"]
        report["parent_execution_policy"] = runner.execution_policy.identity()
        require(report["parent_execution_policy"]["scale"] == 1.0,
                "Parent watchdog scale must remain 1 for the original deadlines")
        require(sha256(runner.execution_policy.POLICY_PATH) ==
                before["inputs"]["godot/tests/support/ci_execution_policy.json"]["sha256"],
                "Original runner execution policy bytes differ")
        require(runner.execution_policy.watchdog_seconds("graphical_case_seconds") == 1200
                and runner.execution_policy.watchdog_seconds("ordinary_case_seconds") == 1200,
                "Original graphical/ordinary watchdog registrations differ")
        cleanup_allowance = runner.execution_policy.godot_process_cleanup_seconds()
        report["original_cleanup_allowance_seconds"] = cleanup_allowance
        profiles = output.with_name(output.name + "-profiles")
        profiles.mkdir(exist_ok=False)
        report["profile_storage"] = str(profiles)
        inputs = {path[6:]: row["sha256"] for path, row in before["inputs"].items()
                  if path.startswith("godot/")}
        for index, (label, name, profile, graphical, arguments) in enumerate(CASES):
            remaining = AGGREGATE_SECONDS - (time.monotonic() - aggregate_began)
            if remaining < 1200 + cleanup_allowance + EVIDENCE_RESERVE_SECONDS:
                report["not_run"] = [{"id": pending[0], "reason": "aggregate admission allowance",
                                      "remaining_seconds": remaining, "original_watchdog_seconds": 1200,
                                      "original_cleanup_allowance_seconds": cleanup_allowance,
                                      "evidence_reserve_seconds": EVIDENCE_RESERVE_SECONDS}
                                     for pending in CASES[index:]]
                save()
                break
            directory = output / label
            directory.mkdir()
            base = {key: value for key, value in os.environ.items()
                    if not key.startswith(("CYBERSAND_", "MEGAFLORA_", "ARCHITECTURE_"))}
            env = modules["isolated_cli"].fresh_environment(profiles, label, base)
            env.update({key: "1" if profile == "selected" else "0" for key in OPTIONS})
            env.update(CYBERSAND_CI_WATCHDOG_SCALE="1", CYBERSAND_SOURCE_REVISION=SOURCE,
                       CYBERSAND_PROFILE_PRESENTATION_BOUNDARIES="0",
                       CYBERSAND_PALETTE_STATIC_REGION_CACHE="0", GODOT_SILENCE_ROOT_WARNING="1",
                       CYBERSAND_FOUNDATION_FULL_PALETTE_REFERENCE=str(reference))
            env.update(runner.native_qualification_environment(plan["runtime"]["native"]["sha256"], SOURCE))
            if label == "emission-selected":
                raw_frames = directory / "raw-frames"
                raw_frames.mkdir()
                env["CYBERSAND_006C_EMISSION_OUTPUT"] = str(raw_frames)
            flags = ["--rendering-driver", "opengl3_angle"] if graphical else []
            flags += ["--script", "res://tests/" + name + ".gd"]
            if arguments:
                flags += ["--", *arguments]
            case = runner.Case(name, tuple(flags), 1200, 30.0, graphical)
            entry = {"id": label, "profile": profile, "case": runner.case_dict(case),
                     "environment": {key: value for key, value in env.items()
                                     if key.startswith(("CYBERSAND_", "MEGAFLORA_"))},
                     "profile_roots": {key: env[key] for key in modules["isolated_cli"].PROFILE_KEYS},
                     "status": "running"}
            report["cases"].append(entry)
            save()
            process, failed = runner.run_case(str(godot), case, directory, "case", env=env)
            entry["process"] = process
            try:
                require(not failed and process.get("returncode") == 0
                        and process.get("natural_completion") is True
                        and process.get("status") == "passed", "Original process supervisor refused the case")
                log = directory / (name + ".log")
                entry["log_sha256"] = sha256(log)
                entry["result"] = read_result(
                    label, log.read_text(encoding="utf-8", errors="replace"), directory, inputs, plan,
                    modules["probe_foundation_display_split"],
                    modules["probe_foundation_full_history_visual"])
                entry["status"] = "passed"
            except (OSError, ValueError, RuntimeError, KeyError, TypeError) as error:
                entry["status"] = "failed"
                entry["reader_error"] = type(error).__name__ + ": " + str(error)
            save()
        report["status"] = ("incomplete" if report["not_run"] else
                            "passed" if len(report["cases"]) == len(CASES)
                            and all(row["status"] == "passed" for row in report["cases"]) else "failed")
    except Exception as error:
        report["status"] = "failed"
        report["errors"].append(type(error).__name__ + ": " + str(error))
    finally:
        sys.path[:] = previous_path
        if before is not None:
            try:
                after = source_state(repo, project, godot, reference, plan)
                report["source_runtime_unchanged"] = after == before
                require(report["source_runtime_unchanged"], "Source/runtime/reference drift during controls")
            except Exception as error:
                report["status"] = "failed"
                report["errors"].append(type(error).__name__ + ": " + str(error))
        report["seconds"] = time.monotonic() - began
        save()
    return report


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    for option in ("repo", "project", "godot", "output", "reference"):
        parser.add_argument("--" + option, type=Path, required=True)
    parser.add_argument("--plan", type=Path,
                        default=Path(__file__).with_name("WINDOWS-RENDER-CONTROLS-PLAN.json"))
    args = parser.parse_args(argv)
    report = run_controls(args.repo, args.project, args.godot, args.output, args.plan,
                          reference=args.reference)
    print(json.dumps({"status": report["status"], "cases": len(report["cases"]),
                      "errors": report["errors"]}))
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
