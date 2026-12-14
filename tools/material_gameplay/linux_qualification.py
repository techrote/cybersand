#!/usr/bin/env python3
"""Bounded real Linux Workbench lifecycle, paired persistence and six-scene previews."""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/ci"))
sys.path.insert(0, str(ROOT / "tools/rapier_synthesis"))
import check_art_runtime
import qualify
import run_godot_regressions as runner
from windows_evaluator import require, sha, terminal_record, validate_persistence, write

SCENES = {
    "mig001_flooded_quarry", "mig001_sorting_works", "mig001_cinderwater_foundry",
    "mig001_saltworks_reservoir", "mig001_living_ruin", "mig001_fungal_hollow",
}


def validate_preview(record: dict, location: Path) -> dict:
    require(record.get("preview_only") is True and record.get("failures") == []
            and record.get("display") == "X11", "Six-scene actual X11 preview required")
    rows = record.get("observations", [])
    require(len(rows) == len(SCENES) and {row["scene_id"] for row in rows} == SCENES,
            "Initial gallery population differs")
    require(all(row.get("extent") == [1024, 512] and row["samples"][0]["tick"] == 0
                and 0 < row["rectangles"] <= 32768 for row in rows),
            "Actual paused authored starts differ from their bounded recipes")
    generations = [row["samples"][0]["generation"] for row in rows]
    require(all(a < b for a, b in zip(generations, generations[1:])),
            "Six ordered, distinct native World generations required")
    frames = record.get("frames", []) + record.get("comparison_frames", [])
    names = [row["file"] for row in frames]
    require(record.get("frame_custody", {}).get("verified") is True
            and len(frames) >= len(SCENES) + 1 and len(names) == len(set(names)),
            "Missing or overwritten gallery/World frame")
    for frame in frames:
        path = frame["file"]
        require(Path(path).name == path and sha(location / path) == frame["sha256"],
                "Actual retained framebuffer digest differs")
    return {"scenes": sorted(SCENES), "generations": generations,
            "frames": len(frames), "checks": record["checks"],
            "scope": "initial native installation and rendering; not full physical replay"}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    report = {"status": "FAIL", "scope": __doc__, "source": args.expected_source,
              "cases": [], "owner_physical_acceptance": False, "complete_registry_claim": False}
    try:
        require(sys.platform.startswith("linux") and bool(os.environ.get("DISPLAY")), "Real Linux display required")
        source = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
        tree = subprocess.check_output(["git", "rev-parse", "HEAD^{tree}"], cwd=ROOT, text=True).strip()
        require(source == args.expected_source, "Exact source checkout differs")
        report["tree"] = tree
        report["custody"] = qualify.source_custody(require_clean=True)
        report["runtime"] = check_art_runtime.check(ROOT, "linux")
        binary, report["engine"] = qualify.prepare_engine(args.godot_archive.resolve())
        imported = qualify.execute("import", [str(binary), "--headless", "--path", "godot", "--editor", "--quit"],
                                   output, 1200)
        report["import"] = imported
        require(imported["status"] == "pass" and imported["joined"], "Exact-source Godot import failed")
        report["parser_preflight"] = []
        for script in ("scripts/material_audition_controller.gd", "tests/material_gameplay_gallery_guards.gd",
                       "tests/material_gameplay_persistence.gd"):
            parsed = qualify.execute("parse-" + Path(script).stem,
                                     [str(binary), "--headless", "--path", "godot", "--check-only",
                                      "--script", "res://" + script], output, 120)
            report["parser_preflight"].append(parsed)
            write(output / "FINAL.json", report)
            require(parsed["status"] == "pass" and parsed["joined"], "Pinned Godot parser failed: " + script)
        runtime = report["runtime"]["provenance"]["native"]["runtime_sha256"]
        cases = (
            ("gallery-guards", "material_gameplay_gallery_guards.gd", 600, "MIG001_GALLERY_GUARDS "),
            ("persistence-write", "material_gameplay_persistence.gd", 300, "MIG002_PERSISTENCE_RESULT "),
            ("persistence-reopen", "material_gameplay_persistence.gd", 300, "MIG002_PERSISTENCE_RESULT "),
            ("six-initial-previews", "material_gameplay_application_observation.gd", 600, "MIG001_APPLICATION_RESULT "),
        )
        profile = output / "persistence-profile"
        producer = None
        for name, script, timeout, marker in cases:
            location = output / name
            location.mkdir()
            env = {key: value for key, value in os.environ.items()
                   if not key.startswith(("MIG001_", "MIG002_", "CYBERSAND_", "MATERIAL_RENAISSANCE_"))}
            env.update(MIG001_SOURCE=source, MIG001_WORKERS="1",
                       MIG001_OUTPUT=str(location), MIG001_VIEWPORT="1280x800",
                       MIG001_SMALL_INITIAL_BLANK="1", MIG001_SCENES="",
                       MIG001_PREVIEW_ONLY="1" if name == "six-initial-previews" else "0",
                       CYBERSAND_SOURCE_REVISION=source, CYBERSAND_SOURCE_TREE=tree)
            mode = name.removeprefix("persistence-") if name.startswith("persistence-") else None
            if mode:
                env = runner.isolated_engine_environment(profile, env)
                env["MIG002_PERSISTENCE_MODE"] = mode
                if mode == "reopen":
                    require(producer is not None, "Fresh process requires the successful producer")
                    env.update(MIG002_EXPECTED_SAVE_SHA=producer["save_sha256"],
                               MIG002_EXPECTED_INITIAL_SHA=producer["initial_shelf_sha256"],
                               MIG002_EXPECTED_EDITED_SHA=producer["edited_shelf_sha256"])
            case = runner.Case(name, ("--script", "res://tests/" + script), timeout, 1.0, requires_display=True)
            process, failed = runner.run_case(str(binary), case, location, "laboratory-linux",
                                             env=env, observe_process_tree=True)
            row = {"name": name, "process": process}
            report["cases"].append(row)
            write(output / "FINAL.json", report)
            require(not failed and process.get("status") == "passed" and process.get("returncode") == 0
                    and process.get("natural_completion") is True, "Actual Linux process failed: " + name)
            row["terminal"] = terminal_record((location / process["log"]).read_text(encoding="utf-8", errors="replace"), marker)
            record = json.loads((location / "application-readback.json").read_text(encoding="utf-8"))
            identity = record["source_identity"]
            require(identity.get("application_source") == source and identity.get("os") == "Linux"
                    and identity.get("native_sha256") == runtime and record.get("display") == "X11",
                    "Executed source, native bytes or display differ")
            if mode:
                require(row["terminal"].get("mode") == mode, "Persistence mode differs")
                row["persistence"] = validate_persistence(record, profile, location, mode, producer)
                if mode == "write":
                    producer = row["persistence"]
            if name == "six-initial-previews":
                row["preview"] = validate_preview(record, location)
            write(output / "FINAL.json", report)
        require(subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip() == source,
                "Checkout moved during observation")
        report["status"] = "PASS"
    except Exception as error:
        report["error"] = type(error).__name__ + ": " + str(error)
        print(report["error"], file=sys.stderr)
    finally:
        write(output / "FINAL.json", report)
    return int(report["status"] != "PASS")


if __name__ == "__main__":
    raise SystemExit(main())
