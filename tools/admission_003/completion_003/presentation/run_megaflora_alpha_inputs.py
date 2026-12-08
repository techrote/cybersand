#!/usr/bin/env python3
"""Exact Megaflora alpha dependency proof; original qualification stays separate."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import struct
import sys
import time

ROOT = Path(__file__).resolve().parents[4]
sys.path[:0] = [str(ROOT / "tools/ci"), str(ROOT / "tools/admission_003/completion_002/qualification")]
import probe_foundation_display_split as staging
import run_godot_regressions as runner
import run_windows_godot_regressions as windows
from isolated_cli import fresh_environment, PROFILE_KEYS

REFERENCE = "42a4b55a0b338343828af2b3d6aa4424dd03cacb"
REFERENCE_SHA = "8f8c6021b259f9e5eddf2ddbd463796951cf8d13f5295e5b2d8da7b934a67349"
PROBE = "tests/probe_megaflora_alpha_inputs.gd"
ROWS = ("authored", "live_alpha", "custom_flair_hdr", "reversed_curve", "equal_curve",
        "nonfinite_dead_rgb", "nonfinite_alpha_curve")
COMPONENTS = 31 * 256 * 4


def require(ok, message):
    if not ok:
        raise ValueError(message)


def readback(log, raw_root, candidate_sha):
    raw = Path(log).read_bytes()
    require(len(raw) <= 4 * 1024 * 1024, "Bounded raw log")
    lines = raw.decode("utf-8").splitlines()
    def records(prefix):
        return [json.loads(line[len(prefix):]) for line in lines if line.startswith(prefix)]
    rows = records("MEGA_ALPHA_INPUTS_ROW ")
    footers = records("MEGA_ALPHA_INPUTS_RESULT ")
    require(len(footers) == 1 and tuple(row.get("name") for row in rows) == ROWS, "Exact additive population")
    footer = footers[0]
    require(footer.get("rows") == 7 and footer.get("logical_samples_per_row") == 31 * 256
            and footer.get("float32_components_per_row") == COMPONENTS and footer.get("failures") == 0
            and footer.get("reference_source") == REFERENCE and footer.get("reference_sha256") == REFERENCE_SHA
            and footer.get("candidate_sha256") == candidate_sha and footer.get("driver") == "opengl3_angle"
            and footer.get("renderer") and footer.get("physical_acceptance") is False
            and footer.get("performance_qualified") is False, "Exact source, renderer and terminal proof")
    retained = []
    for row in rows:
        phase_hashes = []
        for phase in ("first", "steady"):
            value = row[phase]
            require(value.get("complete") is True and value.get("mismatches") == 0
                    and value.get("float32_components") == COMPONENTS and value.get("adverse_bits") == COMPONENTS,
                    "Raw result changed for " + row["name"])
            require(set(value.get("raw", {})) == {"Reference", "Candidate", "Adverse"}, "Complete retained frames")
            frames = {}
            for arm, record in value["raw"].items():
                expected_name = row["name"] + "-" + phase + "-" + arm + ".rgba32-bits"
                require(record.get("path") == expected_name, "Exact raw member name")
                data = (raw_root / expected_name).read_bytes()
                digest = hashlib.sha256(data).hexdigest()
                require(len(data) == record.get("bytes") == COMPONENTS * 4
                        and digest == record.get("sha256"), "Raw frame bytes/hash")
                frames[arm] = data
                retained.append({"path": expected_name, "bytes": len(data), "sha256": digest})
            require(frames["Reference"] == frames["Candidate"], "Independent exact RGBA32 mismatch")
            a = struct.iter_unpack("<I", frames["Reference"])
            b = struct.iter_unpack("<I", frames["Adverse"])
            require(all(x[0] ^ 1 == y[0] for x, y in zip(a, b)), "Independent one-bit adverse mismatch")
            phase_hashes.append(hashlib.sha256(frames["Reference"]).hexdigest())
            require(phase_hashes[-1] == value.get("reference_sha256") == value.get("candidate_sha256"),
                    "Reported comparison does not match actual retained bytes")
        require(phase_hashes[0] == phase_hashes[1], "First/steady returned equality")
    require({path.name for path in raw_root.iterdir()} == {row["path"] for row in retained}, "Raw frame inventory")
    return {"status": "passed", "rows": 7, "first_and_steady_comparisons": 14,
            "float32_components_compared": COMPONENTS * 14, "adverse_bits": COMPONENTS * 14,
            "files": retained, "source": footer, "log_sha256": hashlib.sha256(raw).hexdigest(),
            "original_numerical_qualification": False, "performance_qualified": False, "physical_acceptance": False}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    receipt = out / "supervisor.json"
    report = {"status": "running", "cases": [], "errors": [], "admission": False,
              "physical_acceptance": False, "performance_qualified": False,
              "run_id": os.environ.get("GITHUB_RUN_ID"), "attempt": os.environ.get("GITHUB_RUN_ATTEMPT")}
    began = time.monotonic()
    old_root = runner.ROOT
    staged, inputs = None, {}
    runner.write_json(receipt, report)
    try:
        require(sys.platform == "win32", "Actual Windows execution required")
        with windows.metadata_budget():
            require(windows.git(ROOT, "rev-parse", "HEAD").decode().strip() == args.expected_source, "Exact source")
            report.update(source=args.expected_source, tree=windows.git(ROOT, "rev-parse", "HEAD^{tree}").decode().strip())
            godot, report["engine"] = windows.prepare_godot(args.godot_archive.resolve())
            staged, inputs = staging.stage_palette_project(out)
            for relative in (PROBE,):
                data = windows.git(ROOT, "show", "HEAD:godot/" + relative)
                require((ROOT / "godot" / relative).read_bytes() == data, "Committed probe bytes")
                (staged / "godot" / relative).write_bytes(data)
                inputs[relative] = hashlib.sha256(data).hexdigest()
            reference = windows.git(ROOT, "show", REFERENCE + ":godot/shaders/material_palette.gdshader")
            require(hashlib.sha256(reference).hexdigest() == REFERENCE_SHA, "Frozen independent G shader")
            reference_path = out / "frozen-g-palette.gdshader"
            reference_path.write_bytes(reference)
        report["inputs"] = inputs
        runner.ROOT = staged
        cases = (runner.Case("import", ("--editor", "--quit"), 1200.0, 3.0),
                 runner.Case("probe_megaflora_alpha_inputs", ("--rendering-driver", "opengl3_angle", "--script", "res://" + PROBE), 1200.0, 240.0, requires_display=True))
        for index, case in enumerate(cases):
            directory = out / f"{index:02d}-{case.name}"
            directory.mkdir()
            base = {key: value for key, value in os.environ.items() if not key.startswith("CYBERSAND_")}
            env = fresh_environment(out / "profiles", str(index), base)
            env.update(CYBERSAND_SOURCE_REVISION=args.expected_source, CYBERSAND_CI_WATCHDOG_SCALE="1",
                       CYBERSAND_MEGA_ALPHA_REFERENCE=str(reference_path), CYBERSAND_MEGA_ALPHA_RAW_DIR=str(out / "raw"),
                       GODOT_SILENCE_ROOT_WARNING="1")
            process, failed = runner.run_case(str(godot), case, directory, "preflight" if not index else "diagnostic", env=env)
            report["cases"].append({"case": runner.case_dict(case), "process": process, "failed": failed,
                                    "profile_roots": {key: env[key] for key in PROFILE_KEYS},
                                    "log_sha256": runner.sha256(directory / process["log"])})
            runner.write_json(receipt, report)
            require(not failed and process.get("natural_completion") is True, "Original process owner rejected " + case.name)
            if index:
                report["readback"] = readback(directory / process["log"], out / "raw", inputs["shaders/material_palette.gdshader"])
                runner.write_json(out / "readback.json", report["readback"])
        report["status"] = "passed"
    except Exception as error:
        report["status"] = "failed"
        report["errors"].append(type(error).__name__ + ": " + str(error))
    finally:
        runner.ROOT = old_root
        if staged is not None:
            report["source_drift"] = [name for name, digest in inputs.items() if runner.sha256(staged / "godot" / name) != digest]
            if report["source_drift"]:
                report["status"] = "failed"
        report["seconds"] = time.monotonic() - began
        runner.write_json(receipt, report)
    print({"status": report["status"], "errors": report["errors"]})
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
