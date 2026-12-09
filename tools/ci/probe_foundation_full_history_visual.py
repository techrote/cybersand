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
PROBE = "tests/probe_foundation_palette_full_history.gd"
REFERENCE = "fdcf4f6ae761a148efed41cd722ab8d75d6922cd"
REFERENCE_SHA256 = "d1e8e7d7a4a28ed600d89d10b4e8350d93d6710fa8c1ba8234e4c8856d2d6a2b"
TRANSPORT_PREFIX = b"#define CYBER_BOUNDED_CROSSFADE\n#define CYBER_FULL_HISTORY_TRANSPORT\n"


def require(value, message):
    if not value:
        raise RuntimeError(message)


def validate(raw, inputs, smoke, transparent, wide, expected_variant):
    marker, row_marker = "FOUNDATION_FULL_HISTORY ", "FOUNDATION_FULL_HISTORY_ROW "
    summaries = [json.loads(line[len(marker):]) for line in raw.splitlines() if line.startswith(marker)]
    rows = [json.loads(line[len(row_marker):]) for line in raw.splitlines() if line.startswith(row_marker)]
    count = 2 if wide else (4 if smoke else 48)
    require(staging.hdr_readback_control_complete(raw), "Lossless HDR control failed")
    require(len(summaries) == 1 and len(rows) == count, "Full history population incomplete")
    footer = summaries[0]
    require(footer.get("failures") == 0 and footer.get("rows") == count and footer.get("adverse_rows") == count, "History assertions failed")
    require(footer.get("smoke_only") is smoke and footer.get("transparent_background") is transparent and footer.get("wide_row_wrap_supplement") is wide, "History population changed")
    require(footer.get("reference_source_sha256") == REFERENCE_SHA256, "Frozen reference mismatch")
    require(footer.get("candidate_source_sha256") == inputs["shaders/material_palette.gdshader"], "Candidate source mismatch")
    require(footer.get("helper_sha256") == inputs["scripts/palette_presentation_cache.gd"], "Production helper mismatch")
    require(footer.get("selector_sha256") == inputs["scripts/palette_shader_selector.gd"], "Selector mismatch")
    require(footer.get("candidate_variant_sha256") == expected_variant and footer.get("candidate_variant_kind") == "angle_full_history_transport"
            and footer.get("full_history_transport") is True, "Explicit full-history shader variant mismatch")
    require(footer.get("driver") == "opengl3_angle" and footer.get("forced_angle_path") is True, "Actual ANGLE required")
    require(len({row.get("name") for row in rows}) == count, "Duplicate history cases")
    def admissible(diff):
        return (diff.get("valid") is True and diff.get("max_rgba8_code_delta", 256) <= 1
                and diff.get("max_relative_rgb", 1.0) <= 1.0 / 512.0
                and diff.get("max_alpha", 1.0) <= 1.0 / 1024.0)
    require(all(admissible(row.get("first_draw", {})) and admissible(row.get("steady", {}))
                and row.get("first_matches_steady") is True and row.get("adverse_control_differs") is True
                and row.get("candidate_natural_draw_delta", 0) > 0
                and row.get("cache", {}).get("shader_shared") is True for row in rows), "Strict visual, ordering or progression predicate failed")
    require(sum(row.get("snapshot_blend") == 1.0 for row in rows) == (0 if smoke or wide else 12), "Endpoint population changed")
    for row in rows:
        state = row["cache"]
        raster = row.get("requested_raster")
        require(isinstance(raster, bool) and raster == row["name"].endswith("_raster"), "Raster intent mismatch")
        if row.get("snapshot_blend") == 1.0:
            require(state.get("side_active") is False and state.get("active") is (not raster), "Endpoint must use original cache/direct route")
        else:
            require(state.get("side_active") is True and state.get("side_shader_shared") is True and state.get("side_raster") is raster, "Nonendpoint full history path missing")
    require(not wide or (footer.get("output_size") == [1920, 1080] and all(row["cache"].get("side_size") == "(2048, 2025)" for row in rows)), "Physical 1080p row-wrap proof missing")
    return {"summary": footer, "rows": rows}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    report = {"schema": "cybersand.foundation.full-history-visual.v1", "status": "running",
              "errors": [], "application_qualification": False, "focused_watchdogs": {"smoke": 600, "full": 1200},
              "scope": "Production full-history helper against independently qualified packed float32 oracle; no Main, cumulative or owner acceptance."}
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
            for relative in (PROBE, "tests/full_crossfade_reference.gd", "tests/probe_foundation_palette_crossfade.gd", "tests/probe_foundation_palette_crossfade_reference.gd"):
                data = windows.git(ROOT, "show", "HEAD:godot/" + relative)
                (staged / "godot" / relative).write_bytes(data)
                inputs[relative] = hashlib.sha256(data).hexdigest()
            frozen = windows.git(ROOT, "show", REFERENCE + ":godot/shaders/material_palette.gdshader")
            require(hashlib.sha256(frozen).hexdigest() == REFERENCE_SHA256, "Reference source authentication failed")
            reference_path = out / "frozen-p3-palette.gdshader"
            reference_path.write_bytes(frozen)
            report["reference"] = {"source": REFERENCE, "sha256": REFERENCE_SHA256}
        report["inputs"] = inputs
        runner.ROOT = staged
        profile = out / "isolated-profile"
        profile.mkdir()
        env = {key: value for key, value in os.environ.items() if not key.startswith("CYBERSAND_")}
        env.update(APPDATA=str(profile / "roaming"), LOCALAPPDATA=str(profile / "local"),
                   CYBERSAND_SOURCE_REVISION=source, GODOT_SILENCE_ROOT_WARNING="1")
        for name in ("roaming", "local"):
            (profile / name).mkdir()
        env["CYBERSAND_FOUNDATION_FULL_PALETTE_REFERENCE"] = str(reference_path)
        report["cases"] = []
        populations = [("smoke-opaque", True, False, False), ("smoke-transparent", True, True, False),
                       ("full-opaque", False, False, False), ("full-transparent", False, True, False),
                       ("full1080-row-wrap", False, False, True)]
        for label, smoke, transparent, wide in populations:
            flags = ["--rendering-driver", "opengl3_angle", "--script", "res://" + PROBE, "--"]
            if smoke: flags.append("--foundation-full-history-smoke")
            if transparent: flags.append("--foundation-full-history-transparent")
            if wide: flags.append("--foundation-full-history-wide")
            case = runner.Case("probe_foundation_palette_full_history", tuple(flags), 600 if smoke else 1200, 30.0, True)
            directory = out / label
            directory.mkdir()
            record, failed = runner.run_case(str(godot), case, directory, "case", env=env)
            entry = {"name": label, "process": record}
            report["cases"].append(entry)
            runner.write_json(receipt, report)
            require(not failed, "Full history process failed: " + label)
            log = directory / "probe_foundation_palette_full_history.log"
            entry["log_sha256"] = runner.sha256(log)
            entry["result"] = validate(log.read_text(encoding="utf-8", errors="replace"), inputs, smoke, transparent, wide, expected_variant)
            runner.write_json(receipt, report)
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
