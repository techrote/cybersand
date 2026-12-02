#!/usr/bin/env python3
"""Run the thirteen current-catalogue Godot fixtures, retaining every outcome.

Use one existing Xvfb display after the source-built extension and Godot editor
import. This is the complete current mode of each fixture: no retained-receipt,
directory-only, or mount-only shortcuts. Workbench runs author/reopen at both
worker counts; PAINT native runs both counts and PAINT history reopens in a new
process. History itself has no worker selector and is not labelled as a worker
comparison. Pair userdata is external to the repository and archived at exit.
"""
from __future__ import annotations

import argparse
from contextlib import contextmanager
from dataclasses import asdict, dataclass
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/ci"))
import execution_policy
import run_timed_command
from run_workbench_qualification import ERRORS, Runner, completion

NATIVE = "godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so"
RAPIER = "godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so"
SOURCE_ROOTS = (
    "native/include", "native/src", "godot/native_extension", "godot/scripts",
    "godot/tests", "godot/shaders", "godot/scenes", "godot/project.godot",
    "godot/addons/cybersand_native/cybersand_native.gdextension",
    "tools/material_catalogue", "tools/megaflora", "tools/megaflora002", "tools/ci",
)
SOURCE_SUFFIXES = {".py", ".gd", ".json", ".cpp", ".hpp", ".h", ".inc",
                   ".gdshader", ".tscn", ".tres", ".godot", ".gdextension"}
DATA_VARS = ("XDG_DATA_HOME", "XDG_CONFIG_HOME", "APPDATA", "LOCALAPPDATA")
CASE_VARS = (
    "MAT_WB_REOPEN", "ART_UNDO_WORKERS", "PAINT_TEST_WORKERS", "MAT_WB_SCREENSHOTS",
    "CYBERSAND_PAINT_HISTORY_REOPEN", "MATERIAL_RENAISSANCE_EVIDENCE_DIR",
    "MATERIAL_RENAISSANCE_002_EVIDENCE_DIR", "CYBERSAND_MATERIAL_LAB_WINDOW_OUTPUT",
    "CYBERSAND_TEST_ARTIFACT_DIR",
)
# Preserve mat_workbench_runtime_publication.py's existing software-rendered
# compatibility fixture cap; these four processes are not performance probes.
COMBINED_GRAPHICAL_MAX_FPS = 1
LUT_MARKER = ("Material appearance LUT regression passed; all 198 ID slots, "
              "256 palette/program rows, 50 flair classes")


@dataclass(frozen=True)
class Case:
    script: str
    marker: str
    label: str = ""
    group: str = ""
    workers: int = 0
    phase: str = ""


def cases() -> list[Case]:
    result = []
    for workers in (1, 4):
        for phase in ("author", "reopen"):
            result.append(Case("test_material_lab_workbench_integration", "MAT_WB_EVIDENCE",
                f"workbench-{workers}-{phase}", f"workbench-{workers}", workers, phase))
    result.extend([
        Case("test_material_lab_ui", "MATERIAL_LAB_UI:"),
        Case("test_material_appearance_lut", LUT_MARKER),
        Case("test_material_lab_catalogue", "MATERIAL_LAB_CATALOGUE:"),
        Case("material_renaissance_test", "MATERIAL_RENAISSANCE_RESULT"),
        Case("material_renaissance_002_test", "MATERIAL_RENAISSANCE_002_RESULT"),
        Case("test_material_lab_experiment", "MATERIAL_LAB_EXPERIMENT:"),
    ])
    for phase in ("author", "reopen"):
        result.append(Case("test_paint_editor_history", "PAINT_EDITOR_HISTORY",
                           f"paint-history-{phase}", "paint-history", phase=phase))
    result.append(Case("test_material_audition_profile", "MAT_AUDITION_PROFILE:"))
    for workers in (1, 4):
        result.append(Case("test_paint_editor_native", "PAINT_EDITOR_NATIVE",
                           f"paint-native-{workers}", workers=workers))
    result.extend([
        Case("test_material_lab_diagnostics", "MATERIAL_LAB_DIAGNOSTICS:"),
        Case("test_material_lab_world", "Materials Lab World UI:"),
        Case("test_paint_editor_shapes", "PAINT_EDITOR_SHAPES"),
    ])
    return [Case(row.script, row.marker, row.label or row.script,
                 row.group or row.label or row.script, row.workers, row.phase) for row in result]


def digest(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def write_json(path: Path, value) -> None:
    run_timed_command.write_json(path, value)


def git(*arguments: str) -> str:
    return subprocess.check_output(["git", *arguments], cwd=ROOT, text=True,
        timeout=execution_policy.watchdog_seconds("operation_seconds")).strip()


def source_identity() -> dict:
    names = [name for name in git("ls-files", "--", *SOURCE_ROOTS).splitlines()
             if Path(name).suffix in SOURCE_SUFFIXES]
    changed = set(git("diff", "--name-only", "HEAD", "--", *SOURCE_ROOTS).splitlines())
    if changed.intersection(names):
        raise ValueError("Tested source differs from HEAD: " + ", ".join(sorted(changed.intersection(names))))
    for name in ("tools/megaflora/qualify_catalogue_app.py", *(
            "godot/tests/" + case.script + ".gd" for case in cases())):
        if name not in names:
            raise ValueError("Required qualification input is untracked: " + name)
    native = {}
    for name in (NATIVE, RAPIER):
        path = ROOT / name
        with path.open("rb") as stream:
            if stream.read(4) != b"\x7fELF":
                raise ValueError("Missing materialized Linux runtime: " + name)
        native[name] = {"sha256": digest(path), "bytes": path.stat().st_size}
    return {"commit": git("rev-parse", "HEAD"), "tree": git("rev-parse", "HEAD^{tree}"),
            "inputs_sha256": {name: digest(ROOT / name) for name in names}, "native": native}


def validate_completion(case: Case, text: str, native_sha: str) -> dict:
    if ERRORS.search(text):
        raise ValueError("Script error or resource parse failure in original log")
    if case.marker == LUT_MARKER:
        if text.splitlines().count(LUT_MARKER) != 1:
            raise ValueError("The complete 186-slot appearance marker is absent or duplicated")
        return {"marker": LUT_MARKER, "material_slots": 186, "palette_rows": 256,
                "flair_classes": 50}
    lines = [line for line in text.splitlines() if line.startswith(case.marker + " ")]
    if len(lines) != 1:
        raise ValueError("Expected exactly one completion marker: " + case.marker)
    if case.script == "test_material_lab_catalogue":
        match = re.fullmatch(r"MATERIAL_LAB_CATALOGUE: (\d+) assertions, (\d+) failures; "
            r"actual compiled native descriptor and resolver readback", lines[0])
        if match is None:
            raise ValueError("Incomplete native catalogue completion marker")
        result = {"checks": int(match[1]), "failures": int(match[2])}
    else:
        result = completion(text, case.marker)
    if (type(result.get("checks")) is not int or result["checks"] <= 0
            or not ((type(result.get("failures")) is int and result["failures"] == 0)
                    or result.get("failures") == [])):
        raise ValueError("Incomplete or failing assertions: " + case.label)
    if case.workers and (type(result.get("workers")) is not int or result["workers"] != case.workers):
        raise ValueError("Observed worker count differs from requested fixture")
    if case.script == "test_material_lab_workbench_integration":
        if result.get("phase") != case.phase or result.get("complete") is not True:
            raise ValueError("Workbench author/reopen phase did not complete")
        terminal = f"MAT_WB_INTEGRATION checks={result['checks']} failures=0 complete=true"
        if text.splitlines().count(terminal) != 1:
            raise ValueError("Workbench terminal completion marker is absent")
    elif case.script == "test_paint_editor_history":
        expected = "true" if case.phase == "reopen" else "false"
        if not lines[0].endswith(" reopened=" + expected):
            raise ValueError("PAINT history process did not execute the required phase")
    elif case.script in ("material_renaissance_test", "material_renaissance_002_test"):
        if result.get("native_backend") is not True or result.get("display") != "X11":
            raise ValueError("Renaissance fixture lacks the actual graphical native backend")
    elif case.script == "test_paint_editor_shapes":
        if result.get("actual_native_readback") is not True:
            raise ValueError("PAINT shape fixture lacks actual native readback")
    if "source_identity" in result:
        identity = result["source_identity"]
        key = "native_linux" if case.script == "test_paint_editor_native" else "native_sha256"
        if not isinstance(identity, dict) or identity.get(key) != native_sha:
            raise ValueError("In-process native SHA differs from the qualified runtime")
    return result


@contextmanager
def environment(values: dict):
    # The suite is deliberately sequential. Nested compiler processes inherit
    # the same external userdata, compiler PATH and exact fixture selectors.
    previous = dict(os.environ)
    try:
        os.environ.clear()
        os.environ.update(values)
        yield
    finally:
        os.environ.clear()
        os.environ.update(previous)


class CatalogueRunner(Runner):
    """Reuse Workbench's environment setup with the shared process-tree owner."""
    def __init__(self, args):
        super().__init__(args)
        for name in CASE_VARS:
            self.env.pop(name, None)

    def run_case(self, case: Case, userdata: Path, native_sha: str) -> dict:
        artifact_dir = self.evidence / "artifacts" / case.label
        artifact_dir.mkdir(parents=True)
        effective = dict(self.env)
        effective.update({name: str(userdata) for name in DATA_VARS})
        effective["CYBERSAND_TEST_ARTIFACT_DIR"] = str(artifact_dir)
        if case.script == "test_material_lab_workbench_integration":
            effective.update(ART_UNDO_WORKERS=str(case.workers), MAT_WB_REOPEN=str(int(case.phase == "reopen")),
                             MAT_WB_SCREENSHOTS=str(artifact_dir))
        elif case.script == "test_paint_editor_history":
            effective["CYBERSAND_PAINT_HISTORY_REOPEN"] = str(int(case.phase == "reopen"))
        elif case.script == "test_paint_editor_native":
            effective["PAINT_TEST_WORKERS"] = str(case.workers)
        elif case.script == "material_renaissance_test":
            effective["MATERIAL_RENAISSANCE_EVIDENCE_DIR"] = str(artifact_dir)
        elif case.script == "material_renaissance_002_test":
            effective["MATERIAL_RENAISSANCE_002_EVIDENCE_DIR"] = str(artifact_dir)
        command = [str(self.args.godot), "--audio-driver", "Dummy", "--rendering-method", "gl_compatibility",
                   "--display-driver", "x11", "--path", str(ROOT / "godot"),
                   "--script", "res://tests/" + case.script + ".gd"]
        if case.script == "test_material_lab_workbench_integration":
            command += ["--max-fps", str(COMBINED_GRAPHICAL_MAX_FPS)]
        if case.script in {"test_material_lab_ui", "test_material_lab_world", "test_material_lab_diagnostics"}:
            command += ["--", "--capture-output=" + str(artifact_dir)]
        output = self.evidence / "processes" / case.label
        result = {**asdict(case), "status": "running", "userdata": str(userdata),
                  "max_fps": COMBINED_GRAPHICAL_MAX_FPS if case.script == "test_material_lab_workbench_integration" else None,
                  "environment": {key: effective[key] for key in (*DATA_VARS, *CASE_VARS) if key in effective},
                  "process_receipt": str(output.relative_to(self.evidence) / "receipt.json")}
        self.results.append(result)
        write_json(self.evidence / "results.json", self.results)
        try:
            with environment(effective):
                original = run_timed_command.run(command, label=case.label, output_dir=output,
                    timeout_seconds=execution_policy.complex_process_seconds(), root=ROOT)
            result["process"] = original
            text = (output / "command.log").read_text(encoding="utf-8", errors="replace")
            if (original.get("status") != "passed" or original.get("returncode") != 0
                    or original.get("natural_completion") is not True or original.get("complete") is not True):
                raise RuntimeError("Original Godot process failed or did not finish naturally")
            result["completion"] = validate_completion(case, text, native_sha)
            result["status"] = "passed"
        except Exception as error:
            result.update(status="failed", error=f"{type(error).__name__}: {error}")
        finally:
            write_json(self.evidence / (case.label + ".result.json"), result)
            write_json(self.evidence / "results.json", self.results)
        print(f"CATALOGUE_APP {case.label}: {result['status']}", flush=True)
        return result


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True, help="Source-qualified Godot executable path or PATH name")
    parser.add_argument("--evidence", type=Path, required=True, help="New directory for original logs, receipts and captures")
    parser.add_argument("--expected-source", help="Optional exact source commit enforced before executing")
    args = parser.parse_args()
    executable = shutil.which(args.godot)
    if executable is None:
        parser.error("Godot executable is unavailable: " + args.godot)
    args.godot = Path(executable).resolve()
    args.evidence = args.evidence.resolve()
    if args.evidence.exists():
        parser.error("Evidence directory must be new; earlier outcomes are never overwritten")
    args.evidence.mkdir(parents=True)
    planned = cases()
    report = {"schema": "megaflora-current-catalogue-app-v1", "status": "RUNNING", "complete": False,
              "started_utc": datetime.now(timezone.utc).isoformat(), "execution_policy": execution_policy.identity(),
              "cases": [asdict(case) for case in planned], "fixture_count": len({case.script for case in planned}),
              "process_count": len(planned), "results": [], "userdata_archives": {},
              "owner_physical_acceptance": "NOT_EVALUATED"}
    write_json(args.evidence / "receipt.json", report)
    runner = CatalogueRunner(args)
    report["results"] = runner.results
    try:
        if not sys.platform.startswith("linux") or not os.environ.get("DISPLAY"):
            raise ValueError("Run the Linux graphical suite under one existing Xvfb display")
        if not (ROOT / "godot/.godot/global_script_class_cache.cfg").is_file():
            raise ValueError("Run source-matched Godot editor import before this suite")
        identity = source_identity()
        report["source"] = identity
        if args.expected_source and identity["commit"] != args.expected_source:
            raise ValueError("Checkout does not match --expected-source")
        report["godot"] = {"path": str(args.godot), "sha256": digest(args.godot),
            "version": subprocess.check_output([str(args.godot), "--version"], text=True,
                timeout=execution_policy.watchdog_seconds("operation_seconds")).strip()}
        write_json(args.evidence / "receipt.json", report)
        with tempfile.TemporaryDirectory(prefix="megaflora-catalogue-userdata-") as temporary:
            base = Path(temporary).resolve()
            if base.is_relative_to(ROOT):
                raise ValueError("Temporary userdata must be external to the Git repository")
            groups = dict.fromkeys(case.group for case in planned)
            for group in groups:
                (base / group).mkdir()
            try:
                for case in planned:
                    runner.run_case(case, base / case.group, identity["native"][NATIVE]["sha256"])
                    write_json(args.evidence / "receipt.json", report)
            finally:
                archive_dir = args.evidence / "userdata"
                archive_dir.mkdir(parents=True, exist_ok=True)
                for group in groups:
                    archive = archive_dir / (group + ".tar.gz")
                    with tarfile.open(archive, "w:gz") as destination:
                        destination.add(base / group, arcname=group)
                    report["userdata_archives"][group] = {"path": str(archive.relative_to(args.evidence)),
                        "sha256": digest(archive), "bytes": archive.stat().st_size}
                    write_json(args.evidence / "receipt.json", report)
        report["source_unchanged"] = source_identity() == identity
        if not report["source_unchanged"]:
            raise ValueError("Source inputs or native runtime changed during qualification")
        report["complete"] = len(runner.results) == len(planned)
        report["status"] = "PASS" if report["complete"] and all(
            row["status"] == "passed" for row in runner.results) else "FAIL"
    except Exception as error:
        report.update(status="FAIL", error=f"{type(error).__name__}: {error}")
    finally:
        report["ended_utc"] = datetime.now(timezone.utc).isoformat()
        write_json(args.evidence / "receipt.json", report)
    print(f"MEGAFLORA_CATALOGUE_APP {report['status']}: {len(runner.results)}/{len(planned)} processes", flush=True)
    return 0 if report["status"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
