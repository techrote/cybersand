#!/usr/bin/env python3
"""Source-bound, keyless Art/Architecture workflow qualification.

This targeted campaign complements the retained Art and complete Godot suites.
Every process has an isolated profile. No owner provider configuration is read.
The same runner can exercise the actual extracted Windows package, whose entire
immutable inventory is verified before and after execution.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
SCHEMA = "creative-workflow-003-qualification-v1"
VERSION = "4.7.stable.official.5b4e0cb0f"
WINDOWS_RUNTIME_PATHS = frozenset((
    "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll",
    "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll",
))
LINUX_RUNTIME_PATHS = frozenset((
    "godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so",
    "godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so",
))
HEADLESS = (
    "test_creative_workflow_policy", "test_creative_plan_review",
    "test_art_authoring_proposal",
    "test_art_creative_cohort",
    "test_art_owned_transport", "test_art_collaboration_authority",
    "test_art_collaboration_session", "test_art_collaboration_workspace",
    "test_art_panel_ui",
    "test_art_architecture_workbench", "test_art_workflow_recovery",
    "test_art_workflow_reentrancy", "test_art_workflow_extension",
    "test_art_workflow_mode_comparison",
    "test_architecture_controls",
    "test_architecture_workflow_controls", "test_architecture_stage_plan",
    "test_architecture_stage_modules", "test_architecture_connections",
    "test_architecture_workflow", "test_architecture_session_views",
    "test_architecture_proposal_bridge", "test_art_stored_material",
    "test_art_undo", "test_architecture_workflow_003",
    "test_art_request_admission", "test_art_session_log",
    "test_art_history_receipt_identity", "test_art_provider_failure_lifecycle",
    "test_architecture_assembly_recipes", "test_architecture_assembly_workflow",
    "test_native_module_catalogue_native",
)
DISPLAYED = (
    "test_art_collaboration_workspace", "test_art_collaboration_session",
    "test_art_panel_ui",
    "test_art_workflow_recovery",
    "test_architecture_controls",
    "test_architecture_workflow_003", "test_art_architecture_workbench",
    "test_art_workflow_extension", "test_art_workflow_mode_comparison",
    "test_architecture_assembly_workflow",
    "test_architecture_collaborative_ui",
)
ERRORS = re.compile(r"SCRIPT ERROR:|Parse Error:|Failed to load script|Failed loading resource:|Error loading resource:")


def digest(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def git(*args: str) -> str:
    return subprocess.check_output(["git", *args], cwd=ROOT, text=True, timeout=120).strip()


def package_identity(package: Path) -> dict:
    manifest = json.loads((package / "candidate-manifest.json").read_text(encoding="utf-8"))
    if manifest.get("programme") == "WORKBENCH-PRODUCTION-COMPLETION-002":
        from package_workbench_production_002 import verify
        return verify(package)
    from package_creative_workflow_003 import verify
    return verify(package)


def source_identity(package: bool, allow_dirty: bool) -> dict:
    if package:
        manifest = package_identity(ROOT)
        return {"commit": manifest["source_commit"], "tree": manifest["source_tree"],
                "clean": True, "inventory_sha256": digest(ROOT / "candidate-manifest.json"),
                "kind": "extracted-package"}
    from strata_generated_imports import is_generated_strata_import
    # NUL records retain literal filenames. Git's human-readable quoting of
    # profile directories containing spaces must not resemble a source edit.
    rows = subprocess.check_output(
        ["git", "status", "--porcelain=v1", "-z", "--untracked-files=all"],
        cwd=ROOT, text=True, timeout=120).split("\0")
    rows = [row for row in rows if row]
    rejected = [row for row in rows if not (
        row.startswith("?? evidence/") or
        row.startswith("?? godot/") and row.endswith((".gd.uid", ".gdshader.uid")) or
        row.startswith("?? ") and is_generated_strata_import(ROOT, row[3:]))]
    if rejected and not allow_dirty:
        raise ValueError("Commit qualification inputs first: " + "\n".join(rejected))
    return {"commit": git("rev-parse", "HEAD"), "tree": git("rev-parse", "HEAD^{tree}"),
            "clean": not rejected, "changed_paths": rejected, "kind": "source"}


def parse_result(text: str) -> dict:
    if ERRORS.search(text):
        raise ValueError("Original log contains a script/resource error")
    found = []
    for line in text.splitlines():
        match = re.match(r"^([A-Z][A-Z0-9_]*(?:RESULT)?)\s+(\{.*\})$", line.strip())
        if match:
            try:
                value = json.loads(match.group(2))
            except json.JSONDecodeError:
                continue
            if isinstance(value, dict) and "checks" in value and "failures" in value:
                if type(value["checks"]) is not int or value["checks"] <= 0:
                    raise ValueError("No executed assertions")
                failure = value["failures"]
                if not ((type(failure) is int and failure == 0) or (type(failure) is list and not failure)):
                    raise ValueError("Fixture reports failures: " + str(failure))
                if value.get("model_calls", 0) != 0:
                    raise ValueError("Fixture reports genuine model calls")
                found.append({"marker": match.group(1), "result": value})
        match = re.match(r"^([A-Z][A-Z0-9_]+): (\d+) checks, (\d+) failures$", line.strip())
        if match:
            checks, failures = int(match.group(2)), int(match.group(3))
            if checks <= 0 or failures != 0:
                raise ValueError("Fixture reports missing assertions or failures")
            found.append({"marker": match.group(1), "result": {"checks": checks, "failures": failures}})
    if not found:
        raise ValueError("No complete positive assertion/result marker")
    return {"summaries": found, "checks": sum(row["result"]["checks"] for row in found)}


def validate_prerequisites(value: dict, source: str, tree: str, graphical: bool) -> list[dict]:
    entries = value.get("prerequisites", [])
    if not graphical:
        if entries != []:
            raise ValueError("Headless qualification cannot claim a displayed prerequisite")
        return []
    if not isinstance(entries, list) or len(entries) != 1 or not isinstance(entries[0], dict):
        raise ValueError("Displayed qualification needs one exact native catalogue prerequisite")
    entry = entries[0]
    if (entry.get("case") != "test_native_module_catalogue_native"
            or entry.get("source_commit") != source or entry.get("source_tree") != tree
            or entry.get("platform") != value.get("platform")):
        raise ValueError("Displayed native prerequisite uses another case, source, tree or platform")
    for key in ("summary_sha256", "library_sha256", "report_sha256"):
        if not isinstance(entry.get(key), str) or re.fullmatch(r"[0-9a-f]{64}", entry[key]) is None:
            raise ValueError("Displayed native prerequisite is missing its original file identities")
    return entries


def validate_summary(value: dict, source: str, tree: str, graphical: bool) -> dict:
    expected = DISPLAYED if graphical else HEADLESS
    if value.get("schema") != SCHEMA or value.get("status") != "passed":
        raise ValueError("Workflow qualification did not pass")
    identity = value.get("source", {})
    if identity.get("commit") != source or identity.get("tree") != tree or identity.get("clean") is not True:
        raise ValueError("Workflow qualification does not match clean package source")
    if value.get("graphical") is not graphical or value.get("platform") != "windows":
        raise ValueError("Package requires actual Windows execution in both modes")
    cases = value.get("cases", [])
    if [case.get("name") for case in cases] != list(expected):
        raise ValueError("Incomplete or reordered workflow qualification")
    runtime = value.get("runtime", {})
    if runtime.get("version") != VERSION:
        raise ValueError("Engine pin differs")
    payloads = runtime.get("payloads", {})
    if not isinstance(payloads, dict) or set(payloads) != WINDOWS_RUNTIME_PATHS:
        raise ValueError("Complete native/Rapier Windows identity is required")
    for digest_value in [runtime.get("engine_sha256"), *payloads.values()]:
        if not isinstance(digest_value, str) or re.fullmatch(r"[0-9a-f]{64}", digest_value) is None:
            raise ValueError("Engine/runtime digest is missing or invalid")
    for case in cases:
        if (case.get("status") != "passed" or type(case.get("exit_code")) is not int
                or case.get("exit_code") != 0 or case.get("timed_out") is not False):
            raise ValueError("Unexecuted or failed workflow case")
        checks = case.get("result", {}).get("checks", 0)
        if type(checks) is not int or checks <= 0 or not re.fullmatch(r"[0-9a-f]{64}", case.get("log_sha256", "")):
            raise ValueError("Missing original process assertion evidence")
    validate_prerequisites(value, source, tree, graphical)
    return value


def validate_cross_proof(headless: dict, displayed: dict, headless_sha256: str) -> dict:
    """Bind displayed catalogue input to these exact supplied headless originals."""
    if (headless.get("status") != "passed" or displayed.get("status") != "passed"
            or headless.get("graphical") is not False or displayed.get("graphical") is not True):
        raise ValueError("Cross-proof requires complete headless and displayed evidence")
    source = headless.get("source", {})
    other = displayed.get("source", {})
    if (source.get("commit") != other.get("commit") or source.get("tree") != other.get("tree")
            or source.get("clean") is not True or other.get("clean") is not True
            or headless.get("platform") != displayed.get("platform")
            or headless.get("runtime") != displayed.get("runtime")):
        raise ValueError("Cross-proof source, platform or runtime differs")
    binding = validate_prerequisites(displayed, source["commit"], source["tree"], True)[0]
    case = next((item for item in headless.get("cases", [])
                 if item.get("name") == "test_native_module_catalogue_native"), None)
    artifacts = case.get("artifacts_sha256") if isinstance(case, dict) else None
    if not isinstance(artifacts, dict):
        raise ValueError("Headless native catalogue original inventory is missing")
    expected = {"summary_sha256": headless_sha256,
                "library_sha256": artifacts.get("curated-library-v2.json"),
                "report_sha256": artifacts.get("native-catalogue-report.json")}
    if any(not isinstance(value, str) or re.fullmatch(r"[0-9a-f]{64}", value) is None
           or binding.get(key) != value for key, value in expected.items()):
        raise ValueError("Displayed catalogue prerequisite does not match the supplied headless originals")
    return binding


def native_catalogue_input(summary: Path | None, source: dict, runtime: dict,
                           system: str) -> tuple[Path, dict]:
    """Use only the unchanged native fixture's checked same-source library."""
    if summary is None:
        raise ValueError("Displayed qualification requires its passed headless summary")
    # Import after this module's declarations: the existing evidence reader
    # reuses this runner's case/receipt contract and checks every original file.
    from report_creative_workflow_003 import read_summary, contained, bounded_read, MAX_JSON_BYTES
    report, _logs = read_summary(summary, source["commit"], source["tree"])
    if report["graphical"] or report["platform"] != system or report["runtime"] != runtime:
        raise ValueError("Native catalogue prerequisite uses another display scope, platform or runtime")
    name = "test_native_module_catalogue_native"
    case = next((item for item in report["cases"] if item["name"] == name), None)
    required = ("curated-library-v2.json", "native-catalogue-report.json")
    if case is None or not all(item in case["artifacts_sha256"] for item in required):
        raise ValueError("Native catalogue prerequisite lacks its recorded library or report")
    # Godot FileAccess resolves relative paths against its --path project.
    # Hand the child the checked absolute native fixture directory.
    directory = contained(summary.parent, name).resolve()
    native_report = json.loads(bounded_read(contained(directory, required[1]), MAX_JSON_BYTES))
    if (not isinstance(native_report, dict)
            or native_report.get("format") != "cybersand-native-catalogue-qualification-v1"
            or native_report.get("passed") is not True
            or native_report.get("source_revision") != source["commit"]):
        raise ValueError("Native catalogue report does not describe this passed source")
    binding = {"case": name, "source_commit": source["commit"], "source_tree": source["tree"],
               "platform": system, "summary_sha256": report["summary_sha256"],
               "library_sha256": case["artifacts_sha256"][required[0]],
               "report_sha256": case["artifacts_sha256"][required[1]],
               "scope": "Actual native catalogue fixture; imported geometry is historical, never current authority"}
    return directory, binding


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--graphical", action="store_true")
    parser.add_argument("--headless-summary", type=Path,
                        help="Passed same-source native prerequisite for the displayed retained Architecture route")
    parser.add_argument("--package", action="store_true")
    parser.add_argument("--allow-dirty", action="store_true", help="Development only; never qualifies a package")
    args = parser.parse_args()
    sys.path.insert(0, str(ROOT / "tools"))
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    source = source_identity(args.package, args.allow_dirty)
    engine = args.godot.resolve()
    version = subprocess.check_output([str(engine), "--version"], text=True, timeout=30).strip()
    if version != VERSION:
        raise ValueError("Use the exact official Godot 4.7 pin")
    system = "windows" if os.name == "nt" else "linux"
    runtime_paths = ["godot/addons/cybersand_native/bin/" + (
        "cybersand_native.windows.x86_64.dll" if os.name == "nt" else "libcybersand_native.linux.x86_64.so"),
        "godot/addons/godot-rapier2d/bin/" + (
        "libgodot_rapier.windows.x86_64-pc-windows-msvc.dll" if os.name == "nt" else "libgodot_rapier.linux.x86_64-unknown-linux-gnu.so")]
    for path in runtime_paths:
        if (ROOT / path).stat().st_size < 1024:
            raise ValueError("Runtime is an unmaterialized LFS pointer: " + path)
    value = {"schema": SCHEMA, "source": source, "platform": system,
             "host": platform.platform(), "graphical": args.graphical,
             "runtime": {"version": version, "engine_sha256": digest(engine),
                         "payloads": {path: digest(ROOT / path) for path in runtime_paths}},
             "scope": "Deterministic fixtures and loopback mock transport; no genuine inference or physical owner acceptance",
             "status": "running", "cases": []}
    catalogue_directory = None
    if args.graphical:
        catalogue_directory, binding = native_catalogue_input(
            args.headless_summary, source, value["runtime"], system)
        value["prerequisites"] = [binding]
        print("WORKFLOW_NATIVE_CATALOGUE_INPUT " + json.dumps(binding, sort_keys=True), flush=True)
    elif args.headless_summary is not None:
        raise ValueError("--headless-summary is only used by the displayed campaign")
    summary = output / "summary.json"
    def save() -> None:
        summary.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    save()
    for name in DISPLAYED if args.graphical else HEADLESS:
        case_dir = output / name
        case_dir.mkdir()
        profile = case_dir / "profile"
        profile.mkdir()
        env = dict(os.environ, APPDATA=str(profile), LOCALAPPDATA=str(profile / "local"),
                   XDG_DATA_HOME=str(profile), CYBERSAND_SOURCE_REVISION=source["commit"],
                   CYBERSAND_TEST_ARTIFACT_DIR=str(case_dir),
                   WB_ART_WORKFLOW_EXTENSION_EVIDENCE=str(case_dir),
                   ARCHITECTURE_ASSEMBLY_WORKFLOW_DIR=str(case_dir), WB_ART_COLLAB_UI_EVIDENCE=str(case_dir),
                   WB_ART_WORKFLOW_EVIDENCE=str(case_dir), ARCHITECTURE_WORKFLOW_003_DIR=str(case_dir),
                   ARCHITECTURE_WORKFLOW_MODES="rapid,guided,structured")
        if name == "test_native_module_catalogue_native":
            env["NATIVE_CATALOGUE_EVIDENCE_DIR"] = str(case_dir)
            env.pop("ARCHITECTURE_DEVELOPMENT_CORE_CAPACITY", None)
        elif name == "test_architecture_collaborative_ui":
            env["ARCHITECTURE_MODULE_CATALOGUE_DIR"] = str(catalogue_directory)
            env["ARCHITECTURE_COLLABORATIVE_UI_DIR"] = str(case_dir)
            env.pop("ARCHITECTURE_DEVELOPMENT_CORE_CAPACITY", None)
        command = [str(engine), "--path", str(ROOT / "godot"), "--audio-driver", "Dummy"]
        if args.graphical:
            command += ["--rendering-method", "gl_compatibility"]
            if os.name == "nt":
                command += ["--rendering-driver", "opengl3_angle"]
        else:
            command.append("--headless")
        command += ["--script", "res://tests/" + name + ".gd"]
        # Retain generous per-process watchdogs; these are not performance gates.
        timeout = 1200 if name in ("test_art_undo", "test_architecture_workflow_003",
                                   "test_art_workflow_extension", "test_art_workflow_mode_comparison",
                                   "test_architecture_assembly_workflow", "test_native_module_catalogue_native",
                                   "test_architecture_collaborative_ui") else 600
        record = {"name": name, "command": command, "watchdog_seconds": timeout,
                  "status": "running", "exit_code": None, "timed_out": False}
        began = time.monotonic()
        log = case_dir / "process.log"
        print("BEGIN", name, "graphical=" + str(args.graphical), flush=True)
        with log.open("w", encoding="utf-8") as stream:
            process = subprocess.Popen(command, cwd=ROOT, env=env, stdout=stream, stderr=subprocess.STDOUT)
            try:
                record["exit_code"] = process.wait(timeout=timeout)
            except subprocess.TimeoutExpired:
                record["timed_out"] = True
                if os.name == "nt":
                    subprocess.run(["taskkill", "/PID", str(process.pid), "/T", "/F"], stdout=stream, stderr=subprocess.STDOUT, timeout=30, check=False)
                else:
                    process.kill()
                process.wait(timeout=30)
        record["elapsed_seconds"] = round(time.monotonic() - began, 3)
        record["log_sha256"] = digest(log)
        try:
            if record["exit_code"] != 0 or record["timed_out"]:
                raise ValueError("Process failed or timed out")
            record["result"] = parse_result(log.read_text(encoding="utf-8", errors="replace"))
            record["status"] = "passed"
        except ValueError as error:
            record["status"] = "failed"
            record["error"] = str(error)
        record["artifacts_sha256"] = {p.relative_to(case_dir).as_posix(): digest(p)
            for p in sorted(case_dir.rglob("*")) if p.is_file() and "profile" not in p.relative_to(case_dir).parts}
        value["cases"].append(record)
        save()
        print(record["status"].upper(), name, record.get("error", ""), flush=True)
        if record["status"] == "failed":
            # Expose an original bounded tail while retaining the complete log.
            with log.open("rb") as original_log:
                original_log.seek(max(0, log.stat().st_size - 32768))
                tail = original_log.read(32768).decode("utf-8", errors="replace")
            print("WORKFLOW_FAILURE_LOG " + json.dumps({"case": name, "tail": tail}), flush=True)
    if args.package:
        package_identity(ROOT)
    else:
        final_source = source_identity(False, args.allow_dirty)
        if final_source != source:
            value["source_drift"] = final_source
            value["status"] = "failed"
            save()
            raise ValueError("Source changed during qualification")
    if digest(engine) != value["runtime"]["engine_sha256"] or any(
            digest(ROOT / path) != expected for path, expected in value["runtime"]["payloads"].items()):
        value["status"] = "failed"
        value["runtime_drift"] = True
        save()
        raise ValueError("Executed runtime changed during qualification")
    value["status"] = "passed" if all(case["status"] == "passed" for case in value["cases"]) else "failed"
    save()
    return int(value["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
