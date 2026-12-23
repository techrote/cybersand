#!/usr/bin/env python3
"""Run the committed focused provisional union without promoting any runtime.

Canonical discovery, process ownership, diagnostic policy, readbacks and full
watchdogs remain in run_godot_regressions. Only authenticated candidate libraries
enter a disposable tracked project. Original full consumers, repeated readiness,
cold launch and final joined qualification remain independent obligations.
"""
from __future__ import annotations

import argparse
from contextlib import contextmanager, redirect_stdout
from dataclasses import replace
import io
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
import time

ROOT = Path(__file__).resolve().parents[2]
for directory in ("tools/ci", "tools/rapier_production", "tools/cumulative_runtime_preflight"):
    sys.path.insert(0, str(ROOT / directory))
import run_godot_regressions as runner
import run_workbench_sessions as sessions
import workbench_session_budget as parent_budget
import native_runtime
import run_candidate_adversarial as admission
import custody
from ci_json import loads_json

MANIFEST = Path(__file__).with_name("cases.json")
SCOPES = ("godot", "native", "tools", "third_party", "materials", "examples/worldgen",
          ".github/workflows", "README.md", "AGENTS.md", "docs/README.md", "docs/reference",
          "docs/decisions", "docs/operations/cybersand-codex-development-handover.md")
READERS = {
    "test_window_placement": ("WINDOW_PLACEMENT_RESULT", 32),
    "test_play_ui005_session_selection": ("PLAY_UI005_RESULT", 110),
    "test_live_scenario_receipts": ("LIVE_SCENARIO_RECEIPTS:", 80),
    "test_live_scenario_adoption": ("LIVE_SCENARIO_ADOPTION:", 13),
    "test_microscenario_workbench_lifecycle": ("MICROSCENARIO_WORKBENCH_LIFECYCLE:", 26),
    "test_art_response_preparation": ("ART_RESPONSE_PREPARATION_RESULT", 99),
    "test_art_workflow_extension": ("ART_WORKFLOW_EXTENSION_RESULT", 285),
    "test_liquid_physical_transaction": ("LIQUID_PHYSICAL_TRANSACTION:", 119),
    "test_palette_shader_compile_bounds": ("PALETTE_COMPILE_BOUNDS_RESULT", 31),
}
OPT_IN = ("--sand-wetting", "--endampen-all", "--material-primitives")
PREPARED_PHASES = (
    ("worker-start", 2), ("worker-11-accepted", 16),
    ("worker-12-main_refusal", 10), ("worker-13-superseded", 9),
    ("worker-14-accepted", 16), ("worker-15-commit_refused", 11),
    ("worker-16-accepted", 16), ("worker-17-accepted", 16),
    ("worker-receipts", 4), ("worker-stop", 3),
    ("desktop-1-water", 14), ("desktop-2-tower", 1),
    ("desktop-3-water", 14), ("desktop-4-ordinary", 17), ("desktop-5-water", 14),
)
PREPARED_NATIVE_PHASES = tuple(phase for phase, _ in PREPARED_PHASES[1:8]) + (
    "desktop-1-water", "desktop-3-water", "desktop-4-ordinary", "desktop-5-water")
PREPARED_TERRAIN_PHASES = (
    ("worker-11-accepted", 11), ("worker-14-accepted", 14),
    ("worker-15-commit_refused", 15), ("worker-16-accepted", 16), ("worker-17-accepted", 17),
)
ART_WORKFLOW_FRAMES = (
    "00-art-selected-stage-preview.png", "01-art-notebook.png",
    "02-art-finite-plan-review.png", "03-art-finite-plan-verified.png",
    "04-art-notebook-compact.png", "05-art-menu-arcology-review.png",
    "06-art-menu-arcology-verified.png",
)


def write(path, record):
    runner.write_json(path, record)


def source_custody(root, expected_source):
    admission.require(bool(admission.SHA1.fullmatch(expected_source)), "Expected source must be a full commit")
    admission.require(admission.git(root, "rev-parse", "HEAD") == expected_source, "Unexpected source checkout")
    runtime_paths = {
        "godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so",
        "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll",
        "godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so",
        "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll",
    }
    dirty = set(admission.git(root, "diff", "--name-only", "HEAD").splitlines()) - runtime_paths
    admission.require(not dirty, "Uncommitted tracked source: " + ", ".join(sorted(dirty)))
    untracked = admission.git(root, "ls-files", "--others", "--exclude-standard", "--", *SCOPES).splitlines()
    untracked = [p for p in untracked if "/__pycache__/" not in p and not p.endswith((".pyc", ".uid", ".import"))
                 and not p.startswith("godot/.godot/")]
    admission.require(not untracked, "Untracked source inputs: " + ", ".join(untracked))
    paths = admission.git(root, "ls-files", "--", *SCOPES).splitlines()
    hashes = {}
    for relative in paths:
        path = root / relative
        admission.require(path.is_file() and not path.is_symlink(), "Missing or linked source input: " + relative)
        hashes[relative] = runner.sha256(path)
    return {"source": expected_source, "tree": admission.git(root, "rev-parse", "HEAD^{tree}"),
            "sha256": hashes, "scopes": list(SCOPES),
            "runtime_overlays_verified_separately": sorted(runtime_paths)}


def select_plan(discovered, document):
    admission.require(isinstance(document, dict) and document.get("schema") == "cybersand.portfolio-focused-cases.v1",
                      "Unsupported focused manifest")
    rows = document.get("cases")
    admission.require(isinstance(rows, list) and rows, "Empty focused manifest")
    by_name = {}
    for case in discovered:
        admission.require(case.name not in by_name, "Duplicated canonical case")
        by_name[case.name] = case
    plan, labels, pairs = [], set(), set()
    for row in rows:
        admission.require(isinstance(row, dict) and set(row) <= {"case", "label", "extra_user_args", "graphical"}
                          and {"case", "label", "extra_user_args"} <= set(row), "Invalid focused case row")
        name, label, extra = row["case"], row["label"], row["extra_user_args"]
        admission.require(isinstance(label, str) and re.fullmatch(r"[a-z][a-z0-9-]+", label)
                          and label not in labels and label not in ("version", "import"), "Invalid or duplicated case label")
        admission.require(name in by_name, "Missing canonical case: " + str(name))
        original = by_name[name]
        admission.require(original.flags == ("--script", "res://tests/" + name + ".gd"), "Canonical fixture command changed")
        admission.require(isinstance(extra, list) and (extra == [] or
            (name == "test_material_primitives_worker" and tuple(extra) == OPT_IN)), "Unsupported user arguments")
        admission.require("graphical" not in row or row["graphical"] is True, "Display obligations cannot be disabled")
        graphical = original.requires_display or row.get("graphical", False)
        flags = original.flags
        if graphical and not original.requires_display and sys.platform == "win32":
            flags += ("--rendering-driver", "opengl3_angle")
        if extra:
            flags += ("--", *extra)
        pair = (name, tuple(extra))
        admission.require(pair not in pairs, "Duplicate default/opt-in arm")
        pairs.add(pair); labels.add(label)
        plan.append((row, replace(original, flags=flags, requires_display=graphical)))
    worker_arms = {extra for name, extra in pairs if name == "test_material_primitives_worker"}
    admission.require(worker_arms == {(), OPT_IN}, "Both original-default and complete opt-in worker arms are required")
    return plan


def stage_project(root, source, destination, builds):
    raw = subprocess.check_output(["git", "-C", str(root), "archive", "--format=tar", source, "godot"],
                                  timeout=runner.execution_policy.watchdog_seconds("operation_seconds"))
    with tarfile.open(fileobj=io.BytesIO(raw), mode="r:") as archive:
        for member in archive.getmembers():
            path = Path(member.name)
            admission.require(not path.is_absolute() and ".." not in path.parts
                and (member.isfile() or member.isdir()), "Unsafe tracked project entry")
        archive.extractall(destination, filter="data")
    project = destination / "godot"
    for build in builds:
        relative = admission.safe_relative(build["runtime_path"])
        target = project / relative
        admission.require(target.is_file() and not target.is_symlink(), "Candidate runtime path absent from tracked project")
        shutil.copy2(build["library"], target)
        admission.require(runner.sha256(target) == build["runtime_sha256"]
            and target.stat().st_size == build["runtime_size"], "Staged candidate runtime changed")
    return project


def project_inventory(project, initial=None):
    # Retain tracked sidecars; ignore only newly generated .uid/.import products.
    result = {}
    for path in sorted(project.rglob("*")):
        relative = path.relative_to(project)
        if ".godot" in relative.parts or path.is_dir():
            continue
        if initial is not None and path.suffix in (".uid", ".import") and relative.as_posix() not in initial:
            continue
        admission.require(path.is_file() and not path.is_symlink(), "Linked staged input")
        result[relative.as_posix()] = runner.sha256(path)
    return result


def changed(before, after):
    return sorted(p for p in before.keys() | after.keys() if before.get(p) != after.get(p))


@contextmanager
def staged_commands(project):
    original = runner.case_command
    def command(godot, case, platform=sys.platform):
        result = original(godot, case, platform)
        admission.require(result.count("--path") == 1, "Ambiguous canonical project path")
        result[result.index("--path") + 1] = str(project)
        return result
    runner.case_command = command
    try:
        yield
    finally:
        runner.case_command = original


def prepared_completion(text, source):
    """Bind every original phase while retaining its variable readiness samples.

    The fixture has 163 unconditional assertions, one original conditional
    native-timing assertion per admission, and one assertion per sampled physics
    frame in five bounded terrain loops. A fixed total cannot qualify that
    population: verify actual phase counters and reconcile both receipts.
    """
    legacy = sessions.completion(text, "PREPARED_ADMISSION_DIAGNOSTICS:", expected_source=source)
    marker = "PREPARED_ADMISSION_COVERAGE "
    records = [loads_json(line[len(marker):]) for line in text.splitlines() if line.startswith(marker)]
    admission.require(len(records) == 1 and isinstance(records[0], dict),
                      "Missing or duplicated prepared-admission coverage")
    receipt = records[0]
    admission.require(set(receipt) == {"schema", "assertions", "failures", "phases", "native_phase_checks", "terrain_samples"}
        and receipt["schema"] == "cybersand.prepared-admission-coverage.v1"
        and type(receipt["assertions"]) is int and type(receipt["failures"]) is int and receipt["failures"] == 0,
        "Invalid prepared-admission coverage receipt")
    phases, native, terrain = receipt["phases"], receipt["native_phase_checks"], receipt["terrain_samples"]
    admission.require(isinstance(phases, list) and all(isinstance(row, dict) for row in phases)
        and [row.get("id") for row in phases] == [phase for phase, _ in PREPARED_PHASES],
        "Incomplete original prepared-admission phases")
    admission.require(isinstance(native, list) and all(isinstance(row, dict) for row in native)
        and [row.get("phase") for row in native] == list(PREPARED_NATIVE_PHASES),
        "Incomplete original native-phase observations")
    native_counts = {}
    for row in native:
        admission.require(set(row) == {"phase", "present"} and type(row["present"]) is bool,
                          "Invalid native-phase observation")
        admission.require(row["present"], "Required native admission diagnostics are absent")
        native_counts[row["phase"]] = int(row["present"])
    admission.require(isinstance(terrain, list) and all(isinstance(row, dict) for row in terrain)
        and [(row.get("phase"), row.get("serial")) for row in terrain] == list(PREPARED_TERRAIN_PHASES),
        "Incomplete original terrain sampling phases")
    terrain_counts = {}
    for row in terrain:
        admission.require(set(row) == {"phase", "serial", "frames"} and type(row["serial"]) is int
            and type(row["frames"]) is int and 1 <= row["frames"] <= 60,
            "Terrain samples exceed their original bounded workload")
        terrain_counts[row["phase"]] = row["frames"]
    for row, (phase, fixed) in zip(phases, PREPARED_PHASES):
        admission.require(set(row) == {"id", "assertions", "fixed_assertions", "native_phase_checks", "terrain_samples"}
            and all(type(row[key]) is int for key in ("assertions", "fixed_assertions", "native_phase_checks", "terrain_samples"))
            and row["fixed_assertions"] == fixed
            and row["native_phase_checks"] == native_counts.get(phase, 0)
            and row["terrain_samples"] == terrain_counts.get(phase, 0)
            and row["assertions"] == fixed + native_counts.get(phase, 0) + terrain_counts.get(phase, 0),
            "Incomplete original prepared-admission assertion population: " + phase)
    admission.require(receipt["assertions"] == sum(row["assertions"] for row in phases) == legacy["checks"],
                      "Prepared-admission coverage and completion totals differ")
    return {**legacy, "coverage": receipt}


def completion(case, text, source):
    if case.name == "test_prepared_admission_diagnostics":
        return prepared_completion(text, source)
    if case.name in READERS:
        marker, expected = READERS[case.name]
        # Reuse the existing Workbench completion reader, first rejecting JSON
        # duplicate keys and nonfinite numbers that cannot be stable evidence.
        tails = [line[len(marker) + 1:] for line in text.splitlines() if line.startswith(marker + " ")]
        if len(tails) == 1 and tails[0].startswith("{"):
            loads_json(tails[0])
        record = sessions.completion(text, marker, expected_source=source)
        admission.require(expected is None or record.get("checks", record.get("assertions")) == expected,
                          "Incomplete original assertion population: " + case.name)
        if case.name == "test_art_workflow_extension":
            admission.require(isinstance(record.get("display"), str)
                and bool(record["display"].strip()) and record["display"] != "headless",
                "Art graphical population absent")
            admission.require(record.get("frames") == list(ART_WORKFLOW_FRAMES),
                              "Incomplete original Art graphical capture population")
        return record
    if case.name == "test_workbench_failure_recovery":
        marker = "WORKBENCH_FAILURE_RECOVERY "
        records = [loads_json(line[len(marker):]) for line in text.splitlines() if line.startswith(marker)]
        admission.require(len(records) == 1 and isinstance(records[0], dict) and records[0].get("failures") == [],
                          "Missing successful Workbench recovery witness")
        return records[0]
    markers = {
        "test_material_primitive_configuration": "PASS: material primitive configuration (default/off-on/transactional/reset)",
        "test_material_primitive_render": "PASS: material primitive rendering (absorption slots and both crossfade sources)",
        "test_material_primitives_worker": "MATERIAL_PRIMITIVES_WORKER_RESULT",
    }
    marker = markers.get(case.name)
    admission.require(marker is not None, "No completion reader for selected case")
    if case.name == "test_material_primitives_worker":
        tails = [line[len(marker) + 1:] for line in text.splitlines() if line.startswith(marker + " ")]
        if len(tails) == 1:
            loads_json(tails[0])
        record = sessions.completion(text, marker, expected_source=source)
        enabled = "--sand-wetting" in case.flags
        admission.require(record.get("checks") == 74
            and record.get("startup_wet") is enabled and record.get("startup_profiles") is enabled
            and type(record.get("startup_mask")) is int and record["startup_mask"] == (15 if enabled else 0)
            and type(record.get("workers")) is int and record["workers"] == 2,
            "Worker receipt belongs to another default/opt-in configuration")
        return record
    admission.require(text.splitlines().count(marker) == 1, "Missing or duplicated material adapter completion")
    return {"marker": marker, "observed": True}


def execute(args):
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    destination = output / "portfolio-qualification.json"
    report = {"schema": "cybersand.portfolio-provisional-qualification.v1", "status": "running",
        "complete": False, "disposition": "Draft/HOLD", "final_join_qualified": False,
        "accepted_runtime_publication": False, "physical_owner_acceptance": False,
        "full_regression_qualification": False, "results": [], "errors": [], "incomplete_cases": [],
        "source": args.expected_source, "platform": sys.platform,
        "run_id": os.environ.get("GITHUB_RUN_ID"), "run_attempt": os.environ.get("GITHUB_RUN_ATTEMPT")}
    started = time.monotonic()
    plan, source_before, runtime_before = [], None, None
    write(destination, report)
    try:
        admission.require(sys.platform == "win32" or sys.platform.startswith("linux"), "Unsupported execution host")
        admission.require(os.environ.get(runner.execution_policy.SCALE_ENV, "1") in ("", "1", "1.0"),
                          "Focused qualification cannot enlarge original watchdogs")
        budget, binding = parent_budget.load_budget(args.parent_budget)
        report["parent_budget"] = sessions.retain_parent_budget(args.parent_budget, binding, output)
        report["execution_budget"] = budget.metadata()
        document = admission.strict_json(MANIFEST)
        report["requested_cases"] = [row.get("label") for row in document.get("cases", []) if isinstance(row, dict)]
        source_before = source_custody(ROOT, args.expected_source)
        report["source_before"] = source_before
        plan = select_plan(runner.discover_cases(ROOT), document)
        report["manifest_sha256"] = runner.sha256(MANIFEST)
        report["scope"] = document["scope"]
        report["plan"] = [{**row, "canonical_execution": runner.case_dict(case)} for row, case in plan]
        write(destination, report)
        godot = args.godot.resolve(strict=True)
        target = "windows" if sys.platform == "win32" else "linux"
        native = native_runtime.verify(ROOT, args.native_build, target)
        complete_native = custody.verify(ROOT, args.native_custody, args.native_build, target)
        admission.require(complete_native["build_source"] == args.expected_source, "Native build is not fresh for this exact source")
        rapier = admission.verify_build(ROOT, args.rapier_build, args.expected_build_source, godot)
        admission.require(rapier["variant"] == "production-repair", "Selected production Rapier is required")
        report.update(native=native, complete_native_inputs=complete_native, rapier=rapier)
        runtime_paths = [godot, Path(native["library"]), Path(rapier["library"]),
                         args.native_build, args.native_custody, args.rapier_build]
        if sys.platform == "win32" and godot.name.endswith("_console.exe"):
            runtime_paths.append(godot.with_name(godot.name.replace("_console.exe", ".exe")))
        runtime_before = {str(p.resolve()): runner.sha256(p) for p in runtime_paths}
        report["runtime_before"] = runtime_before
        with tempfile.TemporaryDirectory(prefix="cybersand-portfolio-") as temporary:
            temporary = Path(temporary)
            project = stage_project(ROOT, args.expected_source, temporary, (native, rapier))
            initial = project_inventory(project)
            report["project_before"] = initial
            base_environment = {**os.environ, **runner.native_qualification_environment(native["runtime_sha256"], args.expected_source),
                "CYBERSAND_SOURCE_REVISION": args.expected_source, "CYBERSAND_PRESERVE_WINDOW_GEOMETRY": "1"}
            expected = admission.strict_json(ROOT / "third_party/godot-runtime.lock.json")["godot_version"]
            version_case = runner.Case("version", ("--version",), 60, 1.0)
            import_case = runner.Case("import", ("--editor", "--quit"),
                runner.execution_policy.watchdog_seconds("godot_import_seconds"), 3.0)
            all_cases = [({"label": "version"}, version_case), ({"label": "import"}, import_case), *plan]
            with staged_commands(project):
                for row, case in all_cases:
                    record = {"label": row["label"], "case": case.name, "status": "not_executed",
                              "admission": budget.admission(case.timeout, readback=case.name not in ("import", "version"))}
                    report["results"].append(record)
                    write(destination, report)
                    if not record["admission"]["admitted"]:
                        record["status"] = "incomplete"
                        record["reason"] = "full_original_watchdog_not_admitted"
                        break
                    folder = output / row["label"]
                    folder.mkdir()
                    environment = runner.isolated_engine_environment(temporary / (row["label"] + "-profile"), base_environment)
                    with (folder / "runner.log").open("w", encoding="utf-8") as stream, redirect_stdout(stream):
                        process, failed = runner.run_case(str(godot), case, folder,
                            "preflight" if case.name in ("import", "version") else "case", env=environment)
                    record.update(status=process["status"], process=process)
                    if not failed and case.name == "version":
                        observed = (folder / process["log"]).read_text(encoding="utf-8").strip()
                        report["engine"] = {"version": observed, "sha256": runner.sha256(godot)}
                        if observed != expected:
                            record.update(status="failed", completion_error="Exact pinned engine version differs")
                            failed = True
                    elif not failed and case.name != "import":
                        try:
                            record["completion"] = completion(case, (folder / process["log"]).read_text(encoding="utf-8"), args.expected_source)
                        except (ValueError, TypeError, KeyError) as error:
                            record.update(status="failed", completion_error=str(error))
                    write(destination, report)
                    print(row["label"], record["status"], flush=True)
                    if failed and case.name in ("import", "version"):
                        break
            report["project_after"] = project_inventory(project, initial)
            report["project_drift"] = changed(initial, report["project_after"])
            admission.require(not report["project_drift"], "Staged source or runtime changed during execution")
            admission.require(budget.remaining() >= budget.terminal_reserve, "Terminal custody allowance exhausted")
    except (OSError, ValueError, RuntimeError, KeyError, TypeError, subprocess.SubprocessError, tarfile.TarError) as error:
        report["errors"].append(type(error).__name__ + ": " + str(error))
    finally:
        if source_before is not None:
            try:
                report["source_after"] = source_custody(ROOT, args.expected_source)
                report["source_drift"] = changed(source_before["sha256"], report["source_after"]["sha256"])
                admission.require(not report["source_drift"], "Source inputs changed during qualification")
            except (OSError, ValueError, subprocess.SubprocessError) as error:
                report["errors"].append("Source custody: " + str(error))
        if runtime_before is not None:
            try:
                report["runtime_after"] = {p: runner.sha256(Path(p)) for p in runtime_before}
                report["runtime_drift"] = changed(runtime_before, report["runtime_after"])
                admission.require(not report["runtime_drift"], "Runtime/build provenance changed during qualification")
            except (OSError, ValueError) as error:
                report["errors"].append("Runtime custody: " + str(error))
        observed = {r["label"] for r in report["results"] if r.get("process")}
        report["incomplete_cases"] = [label for label in report.get("requested_cases", []) if label not in observed]
        report["complete"] = bool(plan) and not report["incomplete_cases"] and "import" in observed
        report["status"] = "passed" if (report["complete"] and not report["errors"]
            and all(r["status"] == "passed" for r in report["results"])) else "failed"
        report["seconds"] = round(time.monotonic() - started, 3)
        write(destination, report)
        hashes = {p.relative_to(output).as_posix(): runner.sha256(p) for p in sorted(output.rglob("*")) if p.is_file()}
        write(output / "sha256-manifest.json", hashes)
    print("Portfolio focused qualification:", report["status"], flush=True)
    return int(report["status"] != "passed")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("godot", "native-build", "native-custody", "rapier-build", "output"):
        parser.add_argument("--" + name, type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--expected-build-source", required=True)
    parser.add_argument("--parent-budget", type=Path, help="Required current-attempt observation on hosted CI")
    return execute(parser.parse_args())


if __name__ == "__main__":
    raise SystemExit(main())
