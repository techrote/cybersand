#!/usr/bin/env python3
"""Isolated Windows shader experiment; no original application acceptance credit."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import sys

import probe_foundation_display_split as staging
import run_godot_regressions as runner
import run_windows_godot_regressions as windows

ROOT = windows.ROOT
PROBE = "tests/probe_foundation_full_history_cold.gd"
TRANSPORT_PREFIX = b"#define CYBER_BOUNDED_CROSSFADE\n#define CYBER_FULL_HISTORY_TRANSPORT\n"


def require(value, message):
    if not value:
        raise RuntimeError(message)


def validate(raw, inputs, expected_variant):
    marker = "FOUNDATION_FULL_HISTORY_COLD "
    row_marker = "FOUNDATION_FULL_HISTORY_COLD_ROW "
    footers = [json.loads(line[len(marker):]) for line in raw.splitlines() if line.startswith(marker)]
    rows = [json.loads(line[len(row_marker):]) for line in raw.splitlines() if line.startswith(row_marker)]
    require(staging.hdr_readback_control_complete(raw), "Lossless HDR control failed")
    require(len(footers) == 1 and len(rows) == 4, "Cold shader population incomplete")
    footer = footers[0]
    require(footer.get("failures") == 0 and footer.get("rows") == 4, "Cold shader assertions failed")
    require(0 <= footer.get("first_return_usec", -1) <= 90_000_000, "First shader return missed 90 seconds")
    require(footer.get("source_sha256") == inputs["shaders/material_palette.gdshader"], "Palette source mismatch")
    require(footer.get("selected_variant_sha256") == expected_variant and footer.get("selected_variant_kind") == "angle_full_history_transport"
            and footer.get("full_history_transport") is True, "Explicit full-history shader variant mismatch")
    require(footer.get("helper_sha256") == inputs["scripts/palette_presentation_cache.gd"], "Production helper source mismatch")
    require(footer.get("driver") == "opengl3_angle", "Actual ANGLE renderer required")
    require([row.get("name") for row in rows] == ["ordinary_architecture", "grid_history",
            "raster_history", "raster_live_program"], "Cold shader scene order changed")
    require(all(row.get("natural_delta", 0) > 0 and row.get("cache", {}).get("shader_shared") is True and row.get("finite") is True and len(row.get("frame_sha256", "")) == 64
                for row in rows), "Natural framebuffer progression missing")
    require(rows[0]["cache"].get("side_active") is False and rows[0]["cache"].get("active") is True,
            "Settled cold endpoint must use original combined cache")
    require(all(row["cache"].get("side_active") is True and row["cache"].get("side_shader_shared") is True for row in rows[1:]), "Nonendpoint full side history missing")
    require(rows[0]["frame_sha256"] != rows[1]["frame_sha256"] and rows[2]["frame_sha256"] != rows[3]["frame_sha256"],
            "Dynamic scene, history or live program control unchanged")
    return {"summary": footer, "rows": rows}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    report = {"schema": "cybersand.foundation.full-history-cold.v1", "status": "running",
              "errors": [], "application_qualification": False, "case_watchdog_seconds": 90,
              "scope": "Candidate-only shader compilation and output. No full-reference, Main readiness, cumulative or owner acceptance."}
    receipt = out / "experiment.json"
    previous_root = runner.ROOT
    inputs = {}
    staged = None
    try:
        require(sys.platform == "win32", "Actual Windows host required")
        with windows.metadata_budget():
            source = windows.git(ROOT, "rev-parse", "HEAD").decode().strip()
            require(source == args.expected_source, "Exact source mismatch")
            report.update(source_commit=source, source_tree=windows.git(ROOT, "rev-parse", "HEAD^{tree}").decode().strip())
            godot, report["godot_identity"] = windows.prepare_godot(args.godot_archive.resolve())
            staged, inputs = staging.stage_palette_project(out, cache_probe=True)
            expected_variant = hashlib.sha256(TRANSPORT_PREFIX + (staged / "godot/shaders/material_palette.gdshader").read_bytes()).hexdigest()
            report["expected_variant_sha256"] = expected_variant
            data = windows.git(ROOT, "show", "HEAD:godot/" + PROBE)
            target = staged / "godot" / PROBE
            target.write_bytes(data)
            inputs[PROBE] = hashlib.sha256(data).hexdigest()
        report["inputs"] = inputs
        runner.ROOT = staged
        profile = out / "isolated-profile"
        profile.mkdir()
        env = {key: value for key, value in os.environ.items() if not key.startswith("CYBERSAND_")}
        env.update(APPDATA=str(profile / "roaming"), LOCALAPPDATA=str(profile / "local"),
                   CYBERSAND_SOURCE_REVISION=source, GODOT_SILENCE_ROOT_WARNING="1")
        for name in ("roaming", "local"):
            (profile / name).mkdir()
        case = runner.Case("probe_foundation_full_history_cold",
                           ("--rendering-driver", "opengl3_angle", "--script", "res://" + PROBE),
                           90, 30.0, True)
        (out / "cold").mkdir()
        runner.write_json(receipt, report)
        record, failed = runner.run_case(str(godot), case, out / "cold", "case", env=env)
        report["process"] = record
        require(not failed, "Cold shader process failed; original process evidence retained")
        log = out / "cold" / "probe_foundation_full_history_cold.log"
        report["log_sha256"] = runner.sha256(log)
        report["result"] = validate(log.read_text(encoding="utf-8", errors="replace"), inputs, expected_variant)
        report["status"] = "passed"
    except Exception as error:
        report["status"] = "failed"
        report["errors"].append(repr(error))
        print(repr(error), file=sys.stderr)
    finally:
        runner.ROOT = previous_root
        if staged is not None:
            drift = [name for name, digest in inputs.items()
                     if runner.sha256(staged / "godot" / name) != digest]
            report["source_drift"] = drift
            if drift:
                report["status"] = "failed"
        runner.write_json(receipt, report)
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
