#!/usr/bin/env python3
"""Bounded exact first-returned time controls; no performance/admission credit."""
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
from readback_region import strict_json

runner, windows = candidate.runner, candidate.windows
BASELINE = "c877383205797aab4408250f6c942867d93e702b"
REFERENCE_SHA = "8f8c6021b259f9e5eddf2ddbd463796951cf8d13f5295e5b2d8da7b934a67349"
REFERENCE_VARIANT_SHA = "eba0fa886aaa011824cb8d9500fe9b3222ce5352a3a18e32a732253a91525268"
PREFIX = b"#define CYBER_BOUNDED_CROSSFADE\n"
OBSERVER_PATHS = (
    "tools/admission_003/completion_003/presentation/run_fragment_time_controls.py",
    "godot/tests/probe_fragment_time_selection.gd",
    "godot/scripts/palette_shader_selector.gd",
    "tools/admission_003/completion_002/presentation/readback_region.py",
    "tools/admission_003/completion_002/presentation/readback.py",
    "tools/admission_003/completion_002/qualification/run_candidate_controls.py",
    "tools/ci/probe_foundation_display_split.py",
)
INPUTS = {
    "engine_time": (0xbf800000, False),
    "positive_zero": (0x00000000, True),
    "negative_zero": (0x80000000, True),
    "positive_subnormal": (0x00000001, True),
    "positive_min_normal": (0x00800000, True),
    "positive_small": (0x33800000, True),
    "authored_phase": (0x3fa00000, True),
    "large_phase": (0x45e10000, True),
    "positive_infinity": (0x7f800000, True),
    "negative_infinity": (0xff800000, False),
    "nan_override": (0x7fc00001, False),
    "edited_phase": (0x40f00000, True),
    "restore_engine_time": (0xbf800000, False),
}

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
    candidate.require(len(raw) <= 16 * 1024 * 1024, "Time-control log exceeds16MiB bound")
    lines = raw.decode("utf-8", errors="strict").splitlines()
    def records(prefix):
        return [strict_json(line[len(prefix):].encode()) for line in lines if line.startswith(prefix)]
    footers, rows = records("FRAGMENT_TIME_RESULT "), records("FRAGMENT_TIME_ROW ")
    candidate.require(len(footers) == 1, "Unique scalar-time terminal required")
    f = footers[0]
    candidate.require(f.get("failures") == 0 and f.get("rows") == 13
        and f.get("candidate_sha256") == expected_shader and f.get("candidate_variant_sha256") == expected_variant
        and f.get("reference_source") == BASELINE and f.get("reference_sha256") == REFERENCE_SHA
        and f.get("driver") == expected_driver and f.get("renderer")
        and f.get("forced_angle_path") is True and f.get("physical_acceptance") is False
        and tuple(r.get("name") for r in rows) == tuple(INPUTS),
        "Additive scalar-time population/source/actual renderer differs")
    candidate.require(all(isinstance(f.get(k), str) and re.fullmatch(r"[0-9a-f]{64}", f[k])
        for k in ("scalar_candidate_shader_sha256", "scalar_reference_shader_sha256")),
        "Actual diagnostic source identity missing")
    for row in rows:
        name = row["name"]
        bits, literal = INPUTS[name]
        candidate.require(type(row.get("input_bits")) is int and row["input_bits"] == bits
            and row.get("literal") is literal, "Changed scalar input: " + name)
        for key in ("first", "steady"):
            values = row.get(key, {})
            candidate.require(set(values) == {"Reference", "Candidate", "Adverse"}
                and all(type(v) is int and 0 <= v <= 0xffffffff for v in values.values())
                and values["Reference"] == values["Candidate"]
                and values["Reference"] ^ 1 == values["Adverse"],
                "Exact scalar or one-bit adverse transport failed: " + name)
            if literal:
                candidate.require(values["Reference"] == bits, "Literal override was not observed: " + name)
            else:
                candidate.require(values["Reference"] < 0x7f800000,
                    "Engine time was negative/nonfinite: " + name)
        if not literal:
            candidate.require(row["first"]["Reference"] != row["steady"]["Reference"],
                "Actual engine time did not advance: " + name)
    return {"schema": "cybersand.fragment-time-controls.readback.v1", "status": "passed", "rows": len(rows),
            "actual_first_and_steady_pairs": 26, "adverse_bit_controls": 26,
            "shader_sha256": expected_shader, "variant_sha256": expected_variant,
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
    report = {"schema": "cybersand.fragment-time-controls.supervisor.v1", "status": "running", "cases": [],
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
                 runner.Case("probe_fragment_time_selection", ("--rendering-driver", "opengl3_angle", "--script",
                             "res://tests/probe_fragment_time_selection.gd"), 1200.0, 240.0, requires_display=True)]
        for index, case in enumerate(cases):
            directory = out / f"{index:02d}-{case.name}"
            directory.mkdir()
            base = {key: value for key, value in os.environ.items()
                    if not key.startswith(("CYBERSAND_", "MEGAFLORA_", "ARCHITECTURE_"))}
            env = fresh_environment(out / "profiles", str(index), base)
            env.update(CYBERSAND_SOURCE_REVISION=args.expected_source, CYBERSAND_CI_WATCHDOG_SCALE="1",
                       CYBERSAND_FRAGMENT_TIME_REFERENCE=str(reference),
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
