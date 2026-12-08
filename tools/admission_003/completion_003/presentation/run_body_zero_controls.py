#!/usr/bin/env python3
"""Bounded exact first-returned body controls; no performance/admission credit."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import sys
import time

ROOT = Path(__file__).resolve().parents[4]
HERE = Path(__file__).resolve().parent
SHARED = HERE.parents[1] / "completion_002"
sys.path[:0] = [str(SHARED / "qualification"), str(SHARED / "presentation")]
import run_candidate_controls as candidate
from isolated_cli import fresh_environment, PROFILE_KEYS
import probe_foundation_display_split as presentation
from readback_region import strict_json

runner, windows = candidate.runner, candidate.windows
BASELINE = "c877383205797aab4408250f6c942867d93e702b"
REFERENCE_SHA = "8f8c6021b259f9e5eddf2ddbd463796951cf8d13f5295e5b2d8da7b934a67349"
REFERENCE_VARIANT_SHA = "eba0fa886aaa011824cb8d9500fe9b3222ce5352a3a18e32a732253a91525268"
PREFIX = b"#define CYBER_BOUNDED_CROSSFADE\n"
OBSERVER_PATHS = (
    "tools/admission_003/completion_003/presentation/run_body_zero_controls.py",
    "godot/tests/probe_body_zero_rotation.gd",
    "godot/tests/probe_foundation_palette_prepass.gd",
    "godot/tests/hdr_framebuffer_readback.gd",
    "godot/scripts/palette_shader_selector.gd",
    "godot/scripts/material_appearance_lut.gd",
    "tools/admission_003/completion_002/presentation/readback_region.py",
    "tools/admission_003/completion_002/presentation/readback.py",
    "tools/admission_003/completion_002/qualification/run_candidate_controls.py",
    "tools/ci/probe_foundation_display_split.py",
)
NAMES = (
    "default_absent", "slot0_zero", "slot1_negative_zero", "slot2_zero",
    "slot0_subnormal_angle", "slot0_near_zero_angle", "slot0_rotated", "live_move", "live_resize",
    "three_live_slots", "lower_guard_below", "lower_guard_exact", "lower_guard_above", "inclusive_size_below",
    "upper_guard_below", "upper_guard_exact", "upper_guard_above", "negative_upper_guard", "negative_size",
    "infinite_width", "nan_width", "infinite_position", "restore_absent",
)
INVISIBLE = {"default_absent", "negative_size", "nan_width", "infinite_position", "restore_absent"}


def source_identity(expected):
    value = candidate.source_identity(expected)
    candidate.require(not windows.git(ROOT, "diff", "HEAD", "--", *OBSERVER_PATHS).strip(),
                      "Uncommitted observer changes")
    candidate.require(all(windows.git(ROOT, "ls-files", "--", path).decode().strip() == path
                          for path in OBSERVER_PATHS), "Every observer/helper must be committed")
    value["observer_inputs"] = {path: runner.sha256(ROOT / path) for path in OBSERVER_PATHS}
    return value


def read_controls(path, *, expected_shader, expected_variant, expected_driver="opengl3_angle"):
    with Path(path).open("rb") as handle:
        raw = handle.read(16 * 1024 * 1024 + 1)
    candidate.require(len(raw) <= 16 * 1024 * 1024, "Body-control log exceeds16MiB bound")
    lines = raw.decode("utf-8", errors="strict").splitlines()
    def records(prefix):
        return [strict_json(line[len(prefix):].encode()) for line in lines if line.startswith(prefix)]
    hdr = records("BODY_ZERO_HDR_READBACK_CONTROL ")
    candidate.require(len(hdr) == 1 and presentation.hdr_readback_control_complete(
        "FOUNDATION_HDR_READBACK_CONTROL " + json.dumps(hdr[0])), "Original lossless HDR control failed")
    footers, rows = records("BODY_ZERO_INPUTS "), records("BODY_ZERO_INPUT_ROW ")
    candidate.require(len(footers) == 1, "Unique body-control terminal required")
    f = footers[0]
    candidate.require(f.get("failures") == 0 and f.get("rows") == 23 and f.get("visible_adverse_controls") == 18
        and f.get("candidate_sha256") == expected_shader and f.get("candidate_variant_sha256") == expected_variant
        and f.get("reference_source") == BASELINE and f.get("reference_sha256") == REFERENCE_SHA
        and f.get("reference_variant_sha256") == REFERENCE_VARIANT_SHA and f.get("driver") == expected_driver
        and f.get("renderer") and f.get("forced_angle_path") is True and f.get("physical_acceptance") is False
        and f.get("readback") == "lossless_rgba16f_via_packed_rgba8" and tuple(r.get("name") for r in rows) == NAMES,
        "Additive body population/source/actual renderer differs")
    for row in rows:
        name = row["name"]
        visible = name not in INVISIBLE
        candidate.require(row.get("adverse_changed") is visible and row.get("expected_visible") is visible
                          and row.get("finite") is True, "Missing actual body-colour/finite control: " + name)
        hashes = [row.get(key) for key in ("reference_first_sha256", "candidate_first_sha256",
                                           "reference_steady_sha256", "candidate_steady_sha256")]
        candidate.require(all(isinstance(v, str) and re.fullmatch(r"[0-9a-f]{64}", v) for v in hashes)
                          and len(set(hashes)) == 1, "Changed first/steady exact HDR bytes: " + name)
        for key in ("first", "steady"):
            m = row.get(key, {})
            candidate.require(m.get("valid") is True and m.get("exact") is True and m.get("format") == 11
                and all(m.get(k) == 0 for k in ("changed_pixels", "max_linear_rgb", "max_relative_rgb",
                    "max_alpha", "max_rgba8_code_delta", "changed_rgba8_channels"))
                and m.get("direct_sha256") == m.get("cached_sha256") == hashes[0],
                "Original exact HDR readback metrics failed: " + name)
        inputs = row.get("inputs", {})
        bodies, angles = inputs.get("data_float32_bits", []), inputs.get("rotation_float32_bits", [])
        candidate.require(len(bodies) == len(angles) == 3 and all(isinstance(v, list) and len(v) == 4 for v in bodies)
            and all(type(v) is int and 0 <= v <= 0xffffffff for b in bodies for v in b)
            and all(type(v) is int and 0 <= v <= 0xffffffff for v in angles), "Missing exact body input bits")
    by_name = {r["name"]: r for r in rows}
    candidate.require(by_name["slot1_negative_zero"]["inputs"]["rotation_float32_bits"][1] == 0x80000000
        and by_name["slot0_subnormal_angle"]["inputs"]["rotation_float32_bits"][0] == 1,
        "Signed-zero or smallest subnormal angle control missing")
    def digest(name):
        return by_name[name]["reference_first_sha256"]
    candidate.require(digest("default_absent") == digest("restore_absent"), "Restoration changed body output")
    for a, b in (("slot0_zero", "slot0_rotated"), ("slot0_zero", "live_move"),
                 ("live_move", "live_resize"), ("lower_guard_exact", "inclusive_size_below")):
        candidate.require(digest(a) != digest(b), "Live rotation/position/size/boundary control was invisible")
    return {"schema": "cybersand.body-zero-controls.readback.v1", "status": "passed", "rows": len(rows),
            "visible_adverse_controls": 18, "shader_sha256": expected_shader, "variant_sha256": expected_variant,
            "reference_sha256": REFERENCE_SHA, "raw_log_sha256": hashlib.sha256(raw).hexdigest(),
            "admission": False, "physical_acceptance": False, "performance_qualified": False}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--native-candidate", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    receipt = out / "supervisor.json"
    report = {"schema": "cybersand.body-zero-controls.supervisor.v1", "status": "running", "cases": [],
              "errors": [], "admission": False, "physical_acceptance": False, "performance_qualified": False,
              "run_id": os.environ.get("GITHUB_RUN_ID"), "attempt": os.environ.get("GITHUB_RUN_ATTEMPT")}
    runner.write_json(receipt, report)
    began = time.monotonic()
    try:
        candidate.require(sys.platform == "win32", "Actual Windows host required")
        with windows.metadata_budget():
            report["source"] = source_identity(args.expected_source)
            report["runtime"] = windows.verify_retained_runtime(ROOT, native_candidate=args.native_candidate.resolve())
            native_sha = report["runtime"]["cybersand_runtime"]["sha256"]
            godot, report["engine"] = windows.prepare_godot(args.godot_archive.resolve())
            reference = out / "frozen-e-palette.gdshader"
            reference.write_bytes(windows.git(ROOT, "show", BASELINE + ":godot/shaders/material_palette.gdshader"))
            candidate.require(runner.sha256(reference) == REFERENCE_SHA, "Frozen E palette source differs")
            shader = ROOT / "godot/shaders/material_palette.gdshader"
            shader_sha = runner.sha256(shader)
            variant_sha = hashlib.sha256(PREFIX + shader.read_bytes()).hexdigest()
        report["reference"] = {"source": BASELINE, "sha256": REFERENCE_SHA}
        cases = [runner.Case("import", ("--editor", "--quit"), 1200.0, 3.0),
                 runner.Case("probe_body_zero_rotation", ("--rendering-driver", "opengl3_angle", "--script",
                             "res://tests/probe_body_zero_rotation.gd"), 1200.0, 240.0, requires_display=True)]
        for index, case in enumerate(cases):
            directory = out / f"{index:02d}-{case.name}"
            directory.mkdir()
            base = {key: value for key, value in os.environ.items()
                    if not key.startswith(("CYBERSAND_", "MEGAFLORA_", "ARCHITECTURE_"))}
            env = fresh_environment(out / "profiles", str(index), base)
            env.update(CYBERSAND_SOURCE_REVISION=args.expected_source, CYBERSAND_CI_WATCHDOG_SCALE="1",
                       CYBERSAND_BODY_ZERO_REFERENCE=str(reference),
                       **runner.native_qualification_environment(native_sha, args.expected_source))
            process, failed = runner.run_case(str(godot), case, directory, "preflight" if index == 0 else "diagnostic", env=env)
            report["cases"].append({"case": runner.case_dict(case), "process": process, "failed": failed,
                                    "profile_roots": {key: env[key] for key in PROFILE_KEYS},
                                    "log_sha256": runner.sha256(directory / process["log"])})
            runner.write_json(receipt, report)
            candidate.require(not failed and process.get("natural_completion") is True, "Original supervisor rejected " + case.name)
            if index:
                report["readback"] = read_controls(directory / process["log"], expected_shader=shader_sha,
                                                    expected_variant=variant_sha)
                runner.write_json(out / "readback.json", report["readback"])
        with windows.metadata_budget():
            candidate.require(source_identity(args.expected_source) == report["source"], "Source/runtime changed during controls")
        report["status"] = "passed"
    except Exception as error:
        report["status"] = "failed"
        report["errors"].append(type(error).__name__ + ": " + str(error))
    report["seconds"] = time.monotonic() - began
    runner.write_json(receipt, report)
    print({"status": report["status"], "errors": report["errors"]})
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
