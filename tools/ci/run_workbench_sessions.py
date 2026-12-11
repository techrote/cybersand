#!/usr/bin/env python3
"""Run bounded Workbench sessions with fresh profiles and complete receipts.

This supplements the complete Godot regression suite and reuses its discovery,
original watchdogs, process execution and error policy. Save/Reopen phases share
one isolated profile but use separate processes. Each repeat gets a new profile.
An unsuccessful producer cannot qualify its dependent read. Existing evidence
directories are never overwritten.
"""
from __future__ import annotations

import argparse
from collections import Counter, defaultdict
import contextlib
from dataclasses import replace
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path, PurePosixPath, PureWindowsPath
import re
import statistics
import subprocess
import sys
import tempfile
import uuid

import native_candidate_identity
import run_godot_regressions as regressions
import workbench_session_budget as parent_budget

ROOT = Path(__file__).resolve().parents[2]
MANIFEST = Path(__file__).with_name("workbench_session_cases.json")
PROFILE_VARIABLES = tuple(regressions.PROFILE_DIRECTORIES)
ENGINE_LAB_SCREENSHOT_VARIABLE = "CYBERSAND_ENGINE_LAB_SCREENSHOT"
ENGINE_LAB_SCREENSHOT_FILES = ("engine-lab.png", "engine-lab-root.png")
SOURCE_SCOPES = (
    "godot", ":(exclude)godot/addons/cybersand_native/bin",
    ":(exclude)godot/addons/godot-rapier2d/bin", "examples/worldgen",
    "native/include", "native/src", "tools", "materials/catalogue", "third_party",
)
FOOTER_COUNTS = (
    re.compile(r"checks=(\d+)\s+failures=(\d+)"),
    re.compile(r"(\d+)\s+(?:checks|assertions)[,;]\s+(\d+)\s+failures"),
)
digest = regressions.sha256
write_json = regressions.write_json


def load_manifest(path: Path = MANIFEST) -> dict:
    document = json.loads(path.read_text(encoding="utf-8"))
    if document.get("schema_version") != 1 or type(document.get("schema_version")) is not int:
        raise ValueError("Unsupported Workbench session manifest")
    families, cases = document.get("families"), document.get("cases")
    if not isinstance(families, dict) or set(families) != {f"S{i:02}" for i in range(1, 11)}:
        raise ValueError("Session manifest must describe S01 through S10")
    if not isinstance(cases, list) or not cases:
        raise ValueError("Session manifest has no cases")
    names = set()
    for case in cases:
        name = case.get("name")
        if not isinstance(name, str) or not re.fullmatch(r"test_[a-z0-9_]+", name) or name in names:
            raise ValueError("Invalid or duplicate session case")
        names.add(name)
        marker = case.get("marker")
        if not isinstance(marker, str) or not marker.strip() or "\n" in marker:
            raise ValueError(f"Missing completion marker: {name}")
        if not isinstance(case.get("families"), list) or not case["families"] or any(
                family not in families for family in case["families"]):
            raise ValueError(f"Unknown session family: {name}")
        phases = case.get("phases")
        if not isinstance(phases, list) or not phases:
            raise ValueError(f"Missing session phases: {name}")
        phase_names = set()
        for phase in phases:
            phase_id = phase.get("id")
            if (not isinstance(phase_id, str) or not re.fullmatch(r"[a-z][a-z0-9_-]*", phase_id)
                    or phase_id in phase_names):
                raise ValueError(f"Invalid or duplicate phase: {name}")
            phase_names.add(phase_id)
            environment = phase.get("environment")
            if not isinstance(environment, dict) or any(
                    not isinstance(key, str) or not isinstance(value, str)
                    for key, value in environment.items()):
                raise ValueError(f"Invalid phase environment: {name}")
            if any(key in PROFILE_VARIABLES for key in environment):
                raise ValueError("Phases cannot override isolated profile paths")
    return document


def select_cases(manifest: dict, names: list[str] | None, families: list[str] | None) -> list[dict]:
    unknown = set(names or ()) - {case["name"] for case in manifest["cases"]}
    if unknown:
        raise ValueError("Unknown session cases: " + ", ".join(sorted(unknown)))
    unknown_families = set(families or ()) - set(manifest["families"])
    if unknown_families:
        raise ValueError("Unknown session families: " + ", ".join(sorted(unknown_families)))
    selected = [case for case in manifest["cases"]
                if (not names or case["name"] in names)
                and (not families or set(case["families"]) & set(families))]
    if not selected:
        raise ValueError("No session cases selected")
    return selected


def completion(text: str, marker: str, *, expected_phase: str | None = None,
               expected_source: str | None = None) -> dict:
    records = [line[len(marker):].strip() for line in text.splitlines() if line.startswith(marker + " ")]
    if len(records) != 1:
        raise ValueError(f"Expected exactly one {marker} completion, observed {len(records)}")
    tail = records[0]
    if tail.startswith("{"):
        receipt = json.loads(tail)
        if not isinstance(receipt, dict):
            raise ValueError("Completion receipt must be an object")
        checks, failures = receipt.get("checks", receipt.get("assertions")), receipt.get("failures")
        if "completed" in receipt and receipt["completed"] is not True:
            raise ValueError("Fixture reported incomplete execution")
        if expected_phase is not None and receipt.get("phase") != expected_phase:
            raise ValueError("Completion phase differs from requested phase")
        if expected_source is not None and "source" in receipt and receipt["source"] != expected_source:
            raise ValueError("Completion source differs from the executed source")
    else:
        matches = [pattern.fullmatch(tail) for pattern in FOOTER_COUNTS]
        match = next((match for match in matches if match), None)
        if match is None or expected_phase is not None:
            raise ValueError("Malformed or phase-less completion")
        checks, failures = map(int, match.groups())
        receipt = {"checks": checks, "failures": failures}
    if type(checks) is not int or checks < 1:
        raise ValueError("Fixture must complete positive integer assertions")
    if not ((type(failures) is int and failures == 0) or (isinstance(failures, list) and not failures)):
        raise ValueError("Fixture reported missing, malformed or unsuccessful assertions")
    return receipt


def phase_environment(profile: Path, phase: dict, manifest: dict, source: str) -> dict[str, str]:
    environment = dict(os.environ)
    environment.pop(ENGINE_LAB_SCREENSHOT_VARIABLE, None)
    for case in manifest["cases"]:
        for entry in case["phases"]:
            for name in entry["environment"]:
                environment.pop(name, None)
    environment.update({key: str(profile.resolve()) for key in PROFILE_VARIABLES})
    environment.update(phase["environment"])
    environment["CYBERSAND_SOURCE_REVISION"] = source
    return environment


def capture_environment(identity: dict, spec: dict, phase: dict, repeat: int) -> dict[str, str]:
    """Address the existing graphical Engine Lab hook within its own phase."""
    capture = identity.get("engine_lab_capture")
    if not capture or spec["name"] != "test_workbench_engine_lab":
        return {}
    path_type = PureWindowsPath if identity["platform"] == "win32" else PurePosixPath
    root = path_type(capture["output_directory"])
    if not root.is_absolute() or ".." in root.parts:
        raise ValueError("Engine Lab capture root must be an absolute evidence directory")
    destination = root / f"repeat-{repeat:03d}" / spec["name"] / phase["id"] / ENGINE_LAB_SCREENSHOT_FILES[0]
    return {ENGINE_LAB_SCREENSHOT_VARIABLE: str(destination)}


def phase_context(identity: dict, spec: dict, phase: dict, repeat: int,
                  profile: Path, output: Path, environment: dict) -> dict:
    """Record only registered execution inputs, never the caller's full environment.

    The context is prepared from the exact environment handed to run_case. Its
    completed copy binds that original process receipt and output hash to the
    authored/reopen phase, isolated profile and campaign attempt. It supplements
    unchanged fixture assertions; it does not invent an application observation.
    """
    if environment.get("CYBERSAND_SOURCE_REVISION") != identity["source_commit"]:
        raise ValueError("Phase source environment differs from the campaign")
    if any(environment.get(name) != str(profile.resolve()) for name in PROFILE_VARIABLES):
        raise ValueError("Phase does not use its registered isolated profile")
    registered_environment = {**phase["environment"], **capture_environment(identity, spec, phase, repeat)}
    if any(environment.get(name) != value for name, value in registered_environment.items()):
        raise ValueError("Phase environment differs from its registered inputs")
    if ENGINE_LAB_SCREENSHOT_VARIABLE in registered_environment:
        destination = profile.parent / phase["id"] / ENGINE_LAB_SCREENSHOT_FILES[0]
        if Path(registered_environment[ENGINE_LAB_SCREENSHOT_VARIABLE]).resolve() != destination.resolve():
            raise ValueError("Engine Lab capture does not belong to its phase evidence directory")
    fixture = "godot/tests/" + spec["name"] + ".gd"
    return {
        "schema_version": 1, "campaign_id": identity["campaign_id"],
        "repeat": repeat, "case": spec["name"], "phase": phase["id"],
        "profile_directory": profile.resolve().relative_to(output.resolve()).as_posix(),
        "phase_environment": {name: environment[name] for name in sorted(registered_environment)},
        "source_commit": identity["source_commit"], "source_tree": identity["source_tree"],
        "fixture": {"path": fixture, "sha256": identity["tested_inputs"][fixture]},
        "engine_sha256": identity["engine"]["sha256"],
        "manifest_sha256": identity["manifest_sha256"],
        "run_id": identity["run_id"], "run_attempt": identity["run_attempt"],
    }


def git_names(root: Path, *arguments: str) -> list[str]:
    return [name for name in subprocess.check_output(["git", *arguments, "-z", "--", *SOURCE_SCOPES],
                                                    cwd=root, timeout=60).decode("utf-8").split("\0") if name]


def untracked_source(root: Path = ROOT) -> list[str]:
    # Ordinary first import emits these derived sidecars. Tracked sidecars remain
    # source inputs; newly generated sidecars are not application source changes.
    return [name for name in git_names(root, "ls-files", "--others", "--exclude-standard")
            if not name.endswith((".uid", ".import"))]


def source_inputs(root: Path = ROOT) -> dict[str, str]:
    names = set(git_names(root, "ls-files", "--cached")) | set(untracked_source(root))
    return {name: digest(root / name) for name in sorted(names)}


def verify_runtime(root: Path, binary: Path, provenance_path: Path, *, native: bool) -> dict:
    provenance = json.loads(provenance_path.read_text(encoding="utf-8"))
    actual = digest(binary)
    with binary.open("rb") as stream:
        header = stream.read(4)
    if not (header.startswith(b"MZ") if binary.suffix == ".dll" else header == b"\x7fELF"):
        raise ValueError(f"Runtime is not a materialized platform library: {binary}")
    if actual != provenance.get("sha256") or binary.stat().st_size != provenance.get("size"):
        raise ValueError(f"Unmaterialized or wrong runtime bytes: {binary}")
    inputs = provenance.get("source_inputs")
    if not isinstance(inputs, dict) or not inputs:
        raise ValueError(f"Runtime has no source input binding: {provenance_path}")
    if native:
        _, _, current = native_candidate_identity.source(root)
        if current != inputs:
            raise ValueError("Native runtime source inputs differ from this checkout")
    else:
        for name, expected in inputs.items():
            if hashlib.sha256((root / name).read_bytes().replace(b"\r\n", b"\n")).hexdigest() != expected:
                raise ValueError("Rapier runtime source input differs: " + name)
    return {"path": str(binary.relative_to(root)), "sha256": actual,
            "size": binary.stat().st_size, "provenance": str(provenance_path),
            "provenance_sha256": digest(provenance_path),
            "build_commit": provenance.get("build_commit"), "source_inputs_verified": len(inputs)}


def engine_files(godot: Path, platform: str = sys.platform) -> dict[str, str]:
    files = [godot]
    # The official Windows console entry point launches its sibling engine.
    # Hash both actual inputs rather than identifying only the small wrapper.
    if platform == "win32" and godot.name.lower().endswith("_console.exe"):
        files.append(godot.with_name(godot.name[:-len("_console.exe")] + ".exe"))
    return {str(path.resolve()): digest(path) for path in files}


def inputs_unchanged(identity: dict) -> bool:
    return (source_inputs() == identity["tested_inputs"]
            and all(digest(ROOT / identity[name]["path"]) == identity[name]["sha256"]
                    for name in ("native", "rapier"))
            and engine_files(Path(identity["engine"]["path"]), identity["platform"])
            == identity["engine"]["files"])


def identify(godot: Path, *, allow_worktree: bool, native_provenance: Path | None = None) -> dict:
    def git(*arguments: str) -> str:
        return subprocess.check_output(["git", *arguments], cwd=ROOT, text=True, timeout=60).strip()
    state = sorted(set(git_names(ROOT, "diff", "--name-only", "HEAD")) | set(untracked_source()))
    if state and not allow_worktree:
        raise ValueError("Relevant source differs from HEAD; commit it or explicitly use --allow-worktree")
    platform = "windows" if sys.platform == "win32" else "linux"
    native, rapier = regressions.runtime_paths()
    expected_version = json.loads((ROOT / "third_party/godot-runtime.lock.json").read_text())["godot_version"]
    with tempfile.TemporaryDirectory(prefix="cybersand-session-version-") as profile:
        version = subprocess.check_output([str(godot), "--version"], text=True, timeout=60,
            env=regressions.isolated_engine_environment(Path(profile))).strip()
    if version != expected_version:
        raise ValueError(f"Expected locked engine {expected_version}, observed {version}")
    return {
        "source_commit": git("rev-parse", "HEAD"), "source_tree": git("rev-parse", "HEAD^{tree}"),
        "source_status": state, "allow_worktree": allow_worktree,
        "tested_inputs": source_inputs(), "platform": sys.platform, "project_path": str(ROOT / "godot"),
        "engine": {"path": str(godot), "sha256": digest(godot), "version": version,
                   "files": engine_files(godot)},
        "native": verify_runtime(ROOT, native, native_provenance or ROOT /
                                 ("godot/addons/cybersand_native/runtime-provenance.json" if platform == "windows"
                                  else "godot/addons/cybersand_native/runtime-provenance.linux.json"), native=True),
        "rapier": verify_runtime(ROOT, rapier, ROOT /
                                 f"godot/addons/godot-rapier2d/runtime-provenance.{platform}.json", native=False),
        "execution_policy": regressions.execution_policy.identity(), "manifest_sha256": digest(MANIFEST),
        "run_id": os.environ.get("GITHUB_RUN_ID", "local"),
        "run_attempt": os.environ.get("GITHUB_RUN_ATTEMPT", "local"),
    }


def summarize(report: dict) -> dict:
    rows = report["results"]
    executed = [row for row in rows if row.get("executed")]
    timings: dict[str, list[float]] = defaultdict(list)
    for row in executed:
        if row["status"] == "passed":
            timings[row["case"] + "/" + row["phase"]].append(row["process"]["seconds"])
    return {
        "planned_processes": report["planned_processes"], "recorded_phases": len(rows),
        "executed_processes": len(executed), "phase_statuses": dict(Counter(row["status"] for row in rows)),
        "natural_zero_exits": sum(row["process"].get("natural_completion") is True
                                  and row["process"].get("returncode") == 0 for row in executed),
        "unsuccessful_exits": sum(row["process"].get("returncode") not in (None, 0) for row in executed),
        "complete_and_passed": report.get("completed") is True and len(rows) == report["planned_processes"] and all(
            row["status"] == "passed" for row in rows),
        "duration_seconds": {name: {"samples": len(values), "minimum": min(values),
                                    "median": statistics.median(values), "maximum": max(values)}
                             for name, values in timings.items()},
        "measurement_scope": "Whole fixture process wall time, not isolated transition latency or physical-owner responsiveness.",
    }


def selected_execution_case(case: regressions.Case, graphical: bool) -> regressions.Case:
    if not graphical or case.requires_display:
        return case
    flags = case.flags
    if sys.platform == "win32" and "--rendering-driver" not in flags:
        flags = (*flags, "--rendering-driver", "opengl3_angle")
    return replace(case, requires_display=True, flags=flags,
                   timeout=max(case.timeout, regressions.execution_policy.case_seconds(case.name, True)))


def process_passed(record: dict, failed: bool) -> bool:
    return (not failed and record.get("status") == "passed"
            and record.get("natural_completion") is True
            and type(record.get("returncode")) is int and record["returncode"] == 0
            and record.get("diagnostic_error") is False
            and record.get("timeout_kind") is None and record.get("launch_error") is None
            and not record.get("skip_messages", []))


def execute_phase(godot: Path, spec: dict, phase: dict, case: regressions.Case,
                  directory: Path, environment: dict, *, context: dict) -> dict:
    directory.mkdir()
    context_path = directory / "phase-context.json"
    write_json(context_path, context)
    with (directory / "runner.txt").open("w", encoding="utf-8") as log, contextlib.redirect_stdout(log):
        record, failed = regressions.run_case(str(godot), case, directory, "case", env=environment)
    write_json(context_path, {**context, "process": record})
    row = {"executed": True, "process": record, "status": record["status"],
           "phase_context": {"file": context_path.name, "sha256": digest(context_path)}}
    if not process_passed(record, failed):
        if row["status"] == "passed":
            row.update(status="failed", reason="Process receipt does not establish complete successful natural execution.")
        return row
    try:
        row["completion"] = completion((directory / record["log"]).read_text(
            encoding="utf-8", errors="replace"), spec["marker"],
            expected_phase=phase.get("receipt_phase"), expected_source=context["source_commit"])
        if environment.get(ENGINE_LAB_SCREENSHOT_VARIABLE):
            captures = {name: digest(directory / name) for name in ENGINE_LAB_SCREENSHOT_FILES
                        if (directory / name).is_file()}
            required = set(ENGINE_LAB_SCREENSHOT_FILES if row["completion"].get("render_thread") == "separate"
                           else ENGINE_LAB_SCREENSHOT_FILES[:1])
            if not required <= captures.keys():
                raise ValueError("Graphical Engine Lab did not retain its requested framebuffer capture")
            row["screenshots"] = captures
    except (OSError, ValueError, TypeError) as error:
        row.update(status="failed", reason=str(error))
    return row


def planned_phase_rows(selected: list[dict], repeats: int) -> list[dict]:
    return [{"repeat": repeat, "case": spec["name"], "phase": phase["id"],
             "families": spec["families"]}
            for repeat in range(1, repeats + 1) for spec in selected for phase in spec["phases"]]


def incomplete_budget(report: dict, planned: list[dict], reason: str,
                      admission: dict | None = None) -> None:
    report.update(completed=False, status="failed", incomplete_reason=reason,
                  disposition="HOLD - parent allowance did not qualify all planned work")
    if admission is not None:
        report["aggregate_admission"] = admission
    for phase in planned[len(report["results"]):]:
        report["results"].append({**phase, "executed": False, "status": "incomplete",
                                  "reason": reason})


def admit_process(budget, timeout: float, report: dict, planned: list[dict],
                  stage: str, *, readback: bool = True) -> dict:
    admission = {**budget.admission(timeout, readback=readback), "stage": stage}
    if not admission["admitted"]:
        incomplete_budget(report, planned, "aggregate_execution_budget_exhausted", admission)
        raise RuntimeError("Full child watchdog, cleanup and final evidence do not fit the remaining parent")
    return admission


def complete_parent_stage(budget, admission: dict) -> dict:
    """Retain the completed interval on the same clock as parent admission.

    Process wall-time reports use perf_counter. On supported Windows Python
    versions its resolution can differ from time.monotonic, so those reports
    cannot establish a millisecond-exact decrement of the parent clock.
    """
    return {"clock": "time.monotonic", "stage": admission["stage"],
            "started_remaining_seconds": admission["remaining_seconds"],
            "completed_remaining_seconds": round(budget.remaining(), 3)}


def retain_parent_budget(path: Path | None, identity: dict, output: Path) -> dict:
    """Retain authenticated original clocks inside the portable campaign.

    Independent archive readers need the original API and receipt bytes without
    a live runner. Re-read their identities before copying so a changed
    observation cannot be relabelled as the already admitted parent.
    """
    if identity.get("scope") != "current-hosted-job":
        return identity
    if path is None:
        raise ValueError("Hosted parent evidence has no original observation path")
    sources = {
        "receipt": (path, parent_budget.MAX_RECEIPT_BYTES, identity["receipt_sha256"]),
        "api_response": (path.with_suffix(".api-response.json"), parent_budget.MAX_API_BYTES,
                         identity["api_response"]["sha256"]),
    }
    retained = {}
    for role, (source, maximum, expected) in sources.items():
        with source.open("rb") as stream:
            raw = stream.read(maximum + 1)
        if len(raw) > maximum or hashlib.sha256(raw).hexdigest() != expected:
            raise ValueError("Original parent evidence changed before retention: " + role)
        relative = "parent-budget/" + role.replace("_", "-") + ".json"
        target = output / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        with target.open("xb") as stream:
            stream.write(raw)
        retained[role] = {"file": relative, "sha256": expected}
    return {**identity, "retained_files": retained}


def execute(args: argparse.Namespace, manifest: dict, selected: list[dict]) -> int:
    output = args.output.resolve()
    if output.exists() and any(output.iterdir()):
        raise ValueError("Output directory is not empty; retain the previous attempt and choose a new path")
    output.mkdir(parents=True, exist_ok=True)
    report = {"schema_version": 1, "scope": manifest["scope"], "status": "running",
              "campaign_id": uuid.uuid4().hex,
              "started_utc": datetime.now(timezone.utc).isoformat(),
              "repeats": args.repeat, "graphical": args.graphical, "selected_cases": selected,
              "planned_processes": args.repeat * sum(len(case["phases"]) for case in selected),
              "results": [], "identity": {}, "completed": False}
    destination = output / "session-results.json"
    write_json(destination, report)
    planned = planned_phase_rows(selected, args.repeat)
    try:
        if getattr(args, "parent_budget_failed", False):
            incomplete_budget(report, planned, "parent_observation_step_failed")
            raise RuntimeError("Parent observation step failed; no engine process was admitted")
        try:
            budget, budget_identity = parent_budget.load_budget(getattr(args, "parent_budget", None))
        except (OSError, ValueError) as error:
            incomplete_budget(report, planned, "parent_budget_unavailable")
            raise ValueError("Cannot establish the parent execution allowance") from error
        budget_identity = retain_parent_budget(getattr(args, "parent_budget", None), budget_identity, output)
        report["parent_budget"] = {"identity": budget_identity, "execution": budget.metadata(),
                                   "started_monotonic": budget.started}
        import_timeout = regressions.execution_policy.watchdog_seconds("godot_import_seconds")
        # Source/runtime identification includes a bounded --version probe.
        # Require the larger import allowance before any engine invocation.
        report["identity_admission"] = admit_process(
            budget, import_timeout, report, planned, "source-and-runtime-identity", readback=False)
        cases = {case.name: selected_execution_case(case, args.graphical) for case in regressions.discover_cases()}
        for spec in selected:
            if spec["name"] not in cases:
                raise ValueError("Session manifest references missing registered fixture: " + spec["name"])
        identity = identify(args.godot.resolve(), allow_worktree=args.allow_worktree,
                            native_provenance=args.native_provenance)
        report["identity_budget_interval"] = complete_parent_stage(budget, report["identity_admission"])
        receipt = budget_identity.get("receipt")
        if receipt is not None and receipt["context"]["source_commit"] != identity["source_commit"]:
            incomplete_budget(report, planned, "parent_budget_source_mismatch")
            raise ValueError("Parent observation and tested Git source differ")
        identity["campaign_id"] = report["campaign_id"]
        identity["engine_lab_capture"] = {"output_directory": str(output)} if args.graphical else None
        report["identity"] = identity
        write_json(output / "identity.json", identity)
        preflight = output / "preflight"
        preflight.mkdir()
        preflight_profile = preflight / "profile"
        preflight_profile.mkdir()
        env = phase_environment(preflight_profile, {"environment": {}}, manifest, identity["source_commit"])
        case = regressions.Case("import", ("--editor", "--quit"), import_timeout, 3.0)
        report["preflight_admission"] = admit_process(
            budget, case.timeout, report, planned, "import", readback=False)
        with (preflight / "runner.txt").open("w", encoding="utf-8") as log, contextlib.redirect_stdout(log):
            record, failed = regressions.run_case(str(args.godot.resolve()), case, preflight, "preflight", env=env)
        report["preflight_budget_interval"] = complete_parent_stage(budget, report["preflight_admission"])
        report["preflight"] = record
        write_json(destination, report)
        if not process_passed(record, failed):
            raise ValueError("Ordinary Godot import preflight failed; original output retained")
        print(f"PASS import: {record['seconds']:.3f}s", flush=True)
        for repeat in range(1, args.repeat + 1):
            for spec in selected:
                directory = output / f"repeat-{repeat:03d}" / spec["name"]
                profile = directory / "profile"
                profile.mkdir(parents=True)
                prior_phase_passed = True
                for phase in spec["phases"]:
                    row = {"repeat": repeat, "case": spec["name"], "phase": phase["id"],
                           "families": spec["families"], "executed": False, "status": "blocked"}
                    if not prior_phase_passed:
                        report["results"].append(row)
                        row["reason"] = "An earlier phase did not qualify the shared saved state."
                        write_json(destination, report)
                        continue
                    phase_directory = directory / phase["id"]
                    env = phase_environment(profile, phase, manifest, identity["source_commit"])
                    env.update(capture_environment(identity, spec, phase, repeat))
                    context = phase_context(identity, spec, phase, repeat, profile, output, env)
                    row["budget_admission"] = admit_process(
                        budget, cases[spec["name"]].timeout, report, planned,
                        f"repeat-{repeat:03d}/{spec['name']}/{phase['id']}")
                    report["results"].append(row)
                    row.update(execute_phase(args.godot.resolve(), spec, phase, cases[spec["name"]],
                                             phase_directory, env, context=context))
                    row["parent_budget_interval"] = complete_parent_stage(budget, row["budget_admission"])
                    row["evidence_directory"] = phase_directory.relative_to(output).as_posix()
                    prior_phase_passed = row["status"] == "passed"
                    write_json(destination, report)
                    record = row["process"]
                    print(f"{row['status'].upper()} {repeat}/{args.repeat} {spec['name']}/{phase['id']}: "
                          f"exit={record['returncode']}, {record['seconds']:.3f}s", flush=True)
        remaining = budget.remaining()
        report["finalization_budget"] = {"remaining_seconds": round(remaining, 3),
                                         "required_seconds": budget.terminal_reserve}
        if remaining < budget.terminal_reserve:
            incomplete_budget(report, planned, "aggregate_metadata_reserve_exhausted")
            raise RuntimeError("Insufficient parent reserve to qualify final source and evidence checks")
        report["inputs_unchanged"] = inputs_unchanged(identity)
        if not report["inputs_unchanged"]:
            raise ValueError("Source/runtime inputs changed during the session cohort")
        report["completed"] = True
        report["summary"] = summarize(report)
        report["status"] = "passed" if report["summary"]["complete_and_passed"] else "failed"
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as error:
        report.update(status="failed", error=f"{type(error).__name__}: {error}")
        report["summary"] = summarize(report)
        print(report["error"], file=sys.stderr, flush=True)
    finally:
        report["finished_utc"] = datetime.now(timezone.utc).isoformat()
        write_json(destination, report)
    print(json.dumps({"status": report["status"], "summary": report["summary"], "evidence": str(destination)}), flush=True)
    return 0 if report["status"] == "passed" else 1


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--case", action="append", dest="cases", help="Registered case; repeat to select several")
    parser.add_argument("--family", action="append", dest="families", help="S01 through S10; supplementary scope selection")
    parser.add_argument("--repeat", type=int, default=1, help="Fixed repetitions, 1 through 100; fresh profile each time")
    parser.add_argument("--graphical", action="store_true", help="Use actual Compatibility rendering; display is required")
    parser.add_argument("--allow-worktree", action="store_true", help="Record actual modified inputs for local development")
    parser.add_argument("--native-provenance", type=Path, help="Explicit independently built native candidate manifest")
    parser.add_argument("--parent-budget", type=Path, help="Current-attempt hosted job observation; required on GitHub Actions")
    parser.add_argument("--parent-budget-failed", action="store_true",
                        help="Record all planned work incomplete after a failed collector; never invoke the engine")
    parser.add_argument("--list", action="store_true", help="Show selected cases without running them")
    args = parser.parse_args()
    try:
        if not 1 <= args.repeat <= 100:
            raise ValueError("--repeat must be between 1 and 100")
        manifest = load_manifest()
        selected = select_cases(manifest, args.cases, args.families)
        if args.list:
            print(json.dumps(selected, indent=2))
            return 0
        if args.godot is None or args.output is None:
            raise ValueError("--godot and --output are required for execution")
        return execute(args, manifest, selected)
    except (OSError, ValueError) as error:
        parser.error(str(error))
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
