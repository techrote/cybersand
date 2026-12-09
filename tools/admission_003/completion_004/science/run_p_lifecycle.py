#!/usr/bin/env python3
"""Run unchanged, registered P lifecycle cases through their original runner.

This is a scoped local replay. It cannot qualify another source, the complete
campaign, physical Windows hardware, or the historical spill acceptance gate.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT/"tools/ci"))
import run_godot_regressions as original

SOURCE = "4ef3b80abec9ffb29186467ba11258abb538ef3b"
TREE = "f22108570a1da921814793ddae503590a213b89d"
ENGINE = "f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75"
RUNTIME = {
    "godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so":
        "4972dd5a2addc801bf7fe35f35e168ca23aa9aa5bbe3e8faa56d1849d560bf0c",
    "godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so":
        "e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e",
}
CASES = (
    "test_workbench_wave", "test_workbench_step_material_completion",
    "test_workbench_paused_step_intent", "test_workbench_step_completion_admission",
    "test_workbench_paused_step_adoption", "test_liquid_default_resource_lifetime",
    "test_liquid_desktop_default_host", "test_liquid_desktop_default_host", "test_liquid_desktop_default_host",
    "test_play_life010_acrobat", "test_play_life010_arcadelander", "test_play_life010_jetbarrel",
    "test_play_life010_stuntbuggy", "test_play_life010_trialsbike",
)
SCOPES = ("godot", "tools/ci", "tools/wb_ergonomics", "tools/pubpres_mainline",
          "tools/material_catalogue", "materials/catalogue")


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def git(*args: str) -> str:
    return subprocess.check_output(["git", "-C", str(ROOT), *args], text=True).strip()


def source_inputs() -> dict:
    paths = git("ls-files", "-z", "--", *SCOPES).split("\0")
    return {name: sha(ROOT/name) for name in paths if name}


def save(path: Path, value: object) -> None:
    path.write_text(json.dumps(value, indent=2, sort_keys=True)+"\n")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if git("rev-parse", "HEAD") != SOURCE or git("rev-parse", "HEAD^{tree}") != TREE:
        raise RuntimeError("This local replay is bound to exact P only")
    if git("diff", "--name-only", "HEAD", "--", *SCOPES):
        raise RuntimeError("Tracked application inputs differ from P")
    if sha(args.godot) != ENGINE:
        raise RuntimeError("Engine differs from original pinned Godot4.7")
    for name, expected in RUNTIME.items():
        if sha(ROOT/name) != expected or f"oid sha256:{expected}" not in git("show", SOURCE+":"+name):
            raise RuntimeError("Published runtime bytes differ from P LFS authority")
    before = source_inputs()
    if args.output.exists() and any(args.output.iterdir()):
        raise RuntimeError("Replay output must be fresh")
    args.output.mkdir(parents=True, exist_ok=True)
    registry = {case.name: case for case in original.discover_cases()}
    assigned = [registry[name] for name in CASES]
    if any(case.requires_display for case in assigned):
        raise RuntimeError("This replay admits registered headless routes only")
    result = {"schema": "cybersand.completion004.P-lifecycle-local.v1", "source": SOURCE, "tree": TREE,
              "scope": __doc__, "engine_sha256": ENGINE, "runtime_sha256": RUNTIME,
              "execution_policy": original.execution_policy.identity(),
              "input_hashes": before, "registration": [original.case_dict(case) for case in assigned],
              "results": [], "completed": False, "passed": False}
    save(args.output/"receipt.json", result)
    env = {key: value for key, value in os.environ.items()
           if not key.startswith(("CYBERSAND_", "MEGAFLORA_", "LIFE010_"))}
    env["CYBERSAND_SOURCE_REVISION"] = SOURCE
    preflight = args.output/"import"
    preflight.mkdir()
    case = original.Case("import", ("--editor", "--quit"),
                         original.execution_policy.watchdog_seconds("godot_import_seconds"), 3.0)
    record, failed = original.run_case(str(args.godot), case, preflight, "preflight", env=env)
    result["results"].append(record)
    save(args.output/"receipt.json", result)
    if failed:
        raise RuntimeError("Original import failed; child cases not executed")
    any_failed = False
    for index, case in enumerate(assigned):
        folder = args.output/f"{index:02}-{case.name}"
        folder.mkdir()
        profile = folder/"profile"
        profile.mkdir()
        case_env = dict(env)
        case_env.update({key: str(profile) for key in
                         ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME")})
        record, failed = original.run_case(str(args.godot), case, folder, "case", env=case_env)
        record["evidence_directory"] = folder.name
        result["results"].append(record)
        any_failed |= failed
        save(args.output/"receipt.json", result)
    after = source_inputs()
    drift = sorted(name for name in before.keys() | after.keys() if before.get(name) != after.get(name))
    result.update(completed=True, source_drift=drift, passed=not any_failed and not drift)
    save(args.output/"receipt.json", result)
    print(json.dumps({key: result[key] for key in ("source", "completed", "passed", "source_drift")}, indent=2))
    if not result["passed"]:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
