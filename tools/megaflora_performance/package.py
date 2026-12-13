#!/usr/bin/env python3
"""Add exact native comparisons to the complete botanical Windows evaluator.

Inherited gates remain mandatory. Independent execution consumes the downloaded
archive itself, without making a replacement, and leaves owner acceptance HOLD.
"""
from __future__ import annotations
import argparse
import hashlib
import importlib.util
import json
import os
from pathlib import Path, PurePosixPath
import secrets
import shutil
import stat
import subprocess
import sys
import tempfile
import zipfile
sys.dont_write_bytecode = True
os.environ["PYTHONDONTWRITEBYTECODE"] = "1"
import timing
import delivery_contract
import app as performance_app

ROOT = Path(__file__).resolve().parents[2]
_legacy_spec = importlib.util.spec_from_file_location("megaflora_performance_legacy_app",
    ROOT / "tools/material_convergence/legacy_app.py")
assert _legacy_spec is not None and _legacy_spec.loader is not None
legacy_app = importlib.util.module_from_spec(_legacy_spec)
_legacy_spec.loader.exec_module(legacy_app)
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(ROOT / "tools/ci"))
import package_materials_lab_candidate as lab
import package_material_audition_candidate as audition
import run_material_audition_qualification as custody

BASE = "867b31fcb3bee9a7b092e74641e30053fe1bb27a"
MISSION = "MEGAFLORA-PERFORMANCE-001"
MANIFEST = "material-audition-evaluator.json"
GUIDE = "docs/operations/megaflora/performance-001/owner-evaluation.md"
WRAPPER = ("# CyberSand botanical performance evaluation\n\n"
    "**Draft/HOLD. Physical Windows acceptance is pending.**\n\n"
    "Read the [performance evaluation guide](source/" + GUIDE + ").\n\n"
    "Run **Open Workbench.cmd** for the complete graphical application.\n"
    "Run **Verify performance package.cmd** before evaluation.\n"
    "Run **Compare native performance.cmd** for the bundled native comparison.\n"
    "Run **Exercise mature forest.cmd** for the bounded ordinary Workbench growth/cut/reopen diagnostic.\n"
    "Run **Collect performance diagnostics.cmd** for a local hardware and identity receipt.\n"
    "Results are written to a new folder beside this extraction.\n")
COMMANDS = {"Verify performance package.cmd": "verify", "Compare native performance.cmd": "compare",
            "Collect performance diagnostics.cmd": "diagnostics", "Exercise mature forest.cmd": "exercise"}

def predecessor(arguments):
    subprocess.run([sys.executable, "-B", str(ROOT / "tools/megaflora002/package.py"),
                    *map(str, arguments)], cwd=ROOT, check=True)

def files(package):
    result = {}
    for path in sorted(package.rglob("*")):
        custody.require(not path.is_symlink(), "Evaluator cannot contain symlinks")
        if path.is_file() and path != package / MANIFEST:
            result[path.relative_to(package).as_posix()] = custody.sha(path)
    return result

def command(action):
    return ('@echo off\r\nsetlocal\r\nset "PYTHONUTF8=1"\r\nset "PYTHONNOUSERSITE=1"\r\n'
        'set "PYTHONDONTWRITEBYTECODE=1"\r\nset "PYTHONHOME="\r\nset "PYTHONPATH="\r\n'
        + ''.join('set "' + key + '="\r\n' for key in sorted(lab.GIT_LOCATION | lab.AUTHORING_OVERRIDES)) +
        'set "GIT_CONFIG_NOSYSTEM=1"\r\nset "GIT_CONFIG_GLOBAL=NUL"\r\nset "GIT_TERMINAL_PROMPT=0"\r\n'
        'set "PATH=%~dp0dependencies\\python;%~dp0dependencies\\git\\cmd;%~dp0dependencies\\git\\ucrt64\\bin;%~dp0dependencies\\git\\mingw64\\bin;%~dp0dependencies\\cxx\\bin;%SystemRoot%\\System32;%SystemRoot%"\r\n'
        'set "CYBERSAND_LAB_CXX=%~dp0dependencies\\cxx\\bin\\g++.exe"\r\n'
        '"%~dp0dependencies\\python\\python.exe" -B "%~dp0source\\tools\\megaflora_performance\\owner_tools.py" '
        + action + ' --package "%~dp0." %*\r\nset "CYBERSAND_RESULT=%ERRORLEVEL%"\r\n'
        'if "%~1"=="" pause\r\nexit /b %CYBERSAND_RESULT%\r\n').encode("utf-8")

def verify_bundle(directory, source, repository=ROOT):
    binaries, bundle = timing.load_bundle(directory)
    return delivery_contract.validate_native_bundle(bundle, binaries, repository, source)

def verify_exact_report(path, source, repository=ROOT):
    report = json.loads(path.read_text(encoding="utf-8"))
    return delivery_contract.validate_exact_report(report, repository, source)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("build", "verify", "smoke", "seal", "relocated", "independent"))
    for name in ("output", "candidate", "archive", "evidence", "native-bundle", "exact-evidence", "application-evidence", "legacy-evidence", "engine"):
        parser.add_argument("--" + name, type=Path)
    parser.add_argument("--archive-sha256")
    parser.add_argument("--source")
    args, _ = parser.parse_known_args()
    if args.command in ("independent", "relocated"):
        custody.require(all((args.archive, args.evidence, args.archive_sha256, args.source)), "Exact archive/source identities required")
        action = independent if args.command == "independent" else relocated
        result = action(args.archive, args.evidence, args.archive_sha256, args.source)
    else:
        custody.require(args.output, "Package output is required")
        if args.command == "build":
            inherited = sys.argv[1:]
            for key in ("--native-bundle", "--exact-evidence", "--application-evidence", "--legacy-evidence"):
                if key in inherited:
                    at = inherited.index(key)
                    inherited = inherited[:at] + inherited[at + 2:]
            result = build(args, inherited)
        elif args.command == "seal":
            custody.require(args.archive, "Seal requires a new immutable archive path")
            result = seal(args.output, args.archive)
        elif args.command == "smoke":
            custody.require(args.archive and args.evidence, "Smoke requires immutable archive and evidence paths")
            verify(args.output)
            predecessor(["smoke", "--output", args.output, "--archive", args.archive, "--evidence", args.evidence])
            result = verify(args.output)
            custody.write(args.archive.with_suffix(".identity.json"), {"source_commit": result["source_commit"],
                "archive_sha256": custody.sha(args.archive), "archive_bytes": args.archive.stat().st_size,
                "package_manifest_sha256": custody.sha(args.output / MANIFEST), "disposition": "Draft/HOLD"})
        else:
            result = verify(args.output)
    print(json.dumps({"status": "passed", "command": args.command, "source_commit": result["source_commit"]}))

def verify(package):
    package = package.resolve()
    predecessor(["verify", "--output", package])
    identity = json.loads((package / MANIFEST).read_text(encoding="utf-8"))
    mission = identity.get("megaflora_performance001", {})
    custody.require(mission.get("mission") == MISSION and mission.get("disposition") == "Draft/HOLD" and
                    mission.get("owner_acceptance") == "PENDING" and mission.get("runtime_publication_eligible") is False and
                    mission.get("control_source_commit") == BASE, "Performance evaluator disposition changed")
    source = identity["source_commit"]
    verify_bundle(package / "native-comparison", source, package / "source")
    verify_exact_report(package / "qualification/performance-exact-msvc.json", source, package / "source")
    candidate = custody.verify(package / "source", package / "qualification/candidate", "windows")
    application = package / "qualification/performance-application"
    performance_app.verify_execution(package / "source", application, candidate,
                                     custody.sha(package / "Godot_v4.7-stable_win64_console.exe"))
    legacy = package / "qualification/legacy-botanical"
    legacy_app.verify_execution(legacy, candidate, custody.sha(package / "Godot_v4.7-stable_win64_console.exe"))
    custody.require(mission.get("legacy_execution_sha256") == custody.sha(legacy / "execution.json") and
                    mission.get("legacy_scene_ids") == list(legacy_app.SCENES) and
                    mission.get("legacy_required_frames") == list(legacy_app.FRAMES),
                    "Original ten-scene execution or twenty-frame capture contract changed")
    custody.require(mission.get("native_comparison_manifest_sha256") == custody.sha(package / "native-comparison/manifest.json") and
                    mission.get("exact_msvc_report_sha256") == custody.sha(package / "qualification/performance-exact-msvc.json"),
                    "Native comparison or original exact report changed")
    custody.require(mission.get("application_execution_sha256") == custody.sha(application / "execution.json"),
                    "Ordinary mature/cut application execution changed")
    owner = package / "source" / GUIDE
    custody.require(owner.read_bytes().replace(b"\r\n", b"\n") == custody.git(package / "source", "show", source + ":" + GUIDE),
                    "Performance owner guide differs from committed source")
    custody.require((package / "Performance-evaluation.md").read_bytes() == WRAPPER.encode("utf-8"), "Guide wrapper changed")
    for name, action in COMMANDS.items():
        custody.require((package / name).read_bytes() == command(action), "Owner command changed: " + name)
    custody.require(identity["files_sha256"] == files(package), "Performance package payload changed")
    return identity

def build(args, inherited):
    candidate = custody.verify(ROOT, args.candidate, "windows")
    custody.require(args.native_bundle and args.exact_evidence, "Build requires exact evidence and native bundle")
    custody.require(args.application_evidence and args.legacy_evidence and args.engine,
                    "Build requires complete mature and original ten-scene application execution")
    performance_app.verify_execution(ROOT, args.application_evidence, candidate,
                                     custody.sha(args.engine.with_name(args.engine.stem + "_console.exe")))
    legacy_app.verify_execution(args.legacy_evidence, candidate,
                               custody.sha(args.engine.with_name(args.engine.stem + "_console.exe")))
    verify_bundle(args.native_bundle, candidate["source_commit"])
    verify_exact_report(args.exact_evidence, candidate["source_commit"])
    predecessor(inherited)
    package = args.output.resolve()
    shutil.copytree(args.native_bundle, package / "native-comparison")
    shutil.copyfile(args.exact_evidence, package / "qualification/performance-exact-msvc.json")
    shutil.copytree(args.application_evidence, package / "qualification/performance-application",
                    ignore=shutil.ignore_patterns("userdata"))
    shutil.copytree(args.legacy_evidence, package / "qualification/legacy-botanical",
                    ignore=shutil.ignore_patterns("userdata"))
    (package / "Performance-evaluation.md").write_text(WRAPPER, encoding="utf-8", newline="\n")
    for name, action in COMMANDS.items():
        (package / name).write_bytes(command(action))
    readme = package / "README.txt"
    readme.write_text("CYBERSAND - MEGAFLORA-PERFORMANCE-001\n\n"
        "Start with Performance-evaluation.md. The complete Workbench and botanical gallery are included.\n"
        "Optional native comparisons run the pinned control and candidate automatically.\n"
        "Draft/HOLD. Hosted qualification is distinct from physical Windows owner acceptance.\n\n"
        + readme.read_text(encoding="utf-8"), encoding="utf-8")
    identity = json.loads((package / MANIFEST).read_text(encoding="utf-8"))
    identity["material_renaissance"]["guide_sha256"] = custody.sha(readme)
    identity["megaflora_performance001"] = {"mission": MISSION, "disposition": "Draft/HOLD", "owner_acceptance": "PENDING",
        "runtime_publication_eligible": False, "control_source_commit": BASE,
        "native_comparison_manifest_sha256": custody.sha(package / "native-comparison/manifest.json"),
        "exact_msvc_report_sha256": custody.sha(package / "qualification/performance-exact-msvc.json"),
        "application_execution_sha256": custody.sha(package / "qualification/performance-application/execution.json"),
        "legacy_execution_sha256": custody.sha(package / "qualification/legacy-botanical/execution.json"),
        "legacy_scene_ids": list(legacy_app.SCENES), "legacy_required_frames": list(legacy_app.FRAMES),
        "authored_start_persistence": True, "wave_flow_exact_live_continuation_qualified": False,
        "comparison_scope": "Matched native workloads; graphical application uses the candidate runtime"}
    identity["files_sha256"] = files(package)
    custody.write(package / MANIFEST, identity)
    return verify(package)

def safe_members(archive):
    names = set()
    for entry in archive.infolist():
        path = PurePosixPath(entry.filename)
        custody.require(not path.is_absolute() and ".." not in path.parts and "\\" not in entry.filename and
                        ":" not in entry.filename and entry.filename not in names and not stat.S_ISLNK(entry.external_attr >> 16),
                        "Unsafe or duplicate ZIP member: " + entry.filename)
        names.add(entry.filename)


def verify_archive_payload(archive, expected_sha, source, manifest_sha):
    """Recheck the sealed delivery after its disposable extraction has run.

    Godot may create import caches in the executed copy. Those do not become
    exceptions to the sealed inventory: this checks the original archive and
    every original member again, without rewriting it or its manifest.
    """
    custody.require(archive.is_file() and not archive.is_symlink(), "Downloaded archive is not a regular file")
    custody.require(custody.sha(archive) == expected_sha, "Downloaded archive changed during extracted execution")
    with zipfile.ZipFile(archive) as zipped:
        safe_members(zipped)
        manifest_bytes = zipped.read(MANIFEST)
        custody.require(hashlib.sha256(manifest_bytes).hexdigest() == manifest_sha,
                        "Downloaded package manifest differs from the executed extraction")
        identity = json.loads(manifest_bytes)
        custody.require(identity.get("source_commit") == source, "Downloaded archive has another source")
        inventory = identity.get("files_sha256")
        custody.require(isinstance(inventory, dict) and inventory and MANIFEST not in inventory,
                        "Downloaded archive lacks a complete payload inventory")
        actual = {entry.filename for entry in zipped.infolist() if not entry.is_dir()}
        custody.require(actual == set(inventory) | {MANIFEST},
                        "Downloaded archive member inventory differs from its manifest")
        payload_bytes = 0
        for name, expected in inventory.items():
            with zipped.open(name) as member:
                observed = hashlib.file_digest(member, "sha256").hexdigest()
            custody.require(observed == expected, "Downloaded archive payload changed: " + name)
            payload_bytes += zipped.getinfo(name).file_size
    return {"schema": "cybersand.megaflora-performance.archive-revalidation.v1", "status": "passed",
            "source_commit": source, "archive_sha256": expected_sha,
            "package_manifest_sha256": manifest_sha, "payload_files": len(inventory),
            "payload_bytes": payload_bytes, "all_original_members_rehashed": True}


def seal(package, archive):
    """Produce one immutable Draft ZIP before either target-OS consumer runs."""
    package, archive = package.resolve(), archive.resolve()
    identity = verify(package)
    sidecar = archive.with_suffix(".identity.json")
    custody.require(not archive.exists() and not sidecar.exists() and not archive.is_relative_to(package) and
                    archive.suffix == ".zip", "Choose new sealed ZIP and identity paths outside the package")
    archive.parent.mkdir(parents=True, exist_ok=True)
    produced = Path(shutil.make_archive(str(archive.with_suffix("")), "zip", package))
    custody.require(produced == archive, "Sealed ZIP path mismatch")
    digest, manifest = custody.sha(archive), custody.sha(package / MANIFEST)
    verified = verify_archive_payload(archive, digest, identity["source_commit"], manifest)
    custody.require(verify(package) == identity, "Pristine evaluator changed while sealing")
    custody.write(sidecar, {"source_commit": identity["source_commit"], "archive_sha256": digest,
        "archive_bytes": archive.stat().st_size, "package_manifest_sha256": manifest,
        "disposition": "Draft/HOLD", "physical_owner_acceptance": False,
        "execution_status": "RELOCATED_AND_INDEPENDENT_EXECUTION_PENDING",
        "runtime_publication_eligible": False, "archive_revalidation": verified})
    return identity


def relocated(archive, evidence, expected_sha, source):
    """Execute the complete inherited relocated suites from the sealed ZIP.

    The original archive is never recreated. This consumer and independent()
    can run on distinct Windows hosts without sharing mutable extracted state.
    """
    custody.require(os.name == "nt", "Relocated extracted delivery requires actual Windows")
    archive, evidence = archive.resolve(), evidence.resolve()
    custody.require(custody.sha(archive) == expected_sha, "Downloaded archive differs from producer identity")
    custody.require(not evidence.exists(), "Choose a new immutable relocated evidence directory")
    with zipfile.ZipFile(archive) as zipped:
        safe_members(zipped)
        manifest_sha = hashlib.sha256(zipped.read(MANIFEST)).hexdigest()
    verify_archive_payload(archive, expected_sha, source, manifest_sha)
    with tempfile.TemporaryDirectory(prefix="CyberSand Sealed Relocated ") as temporary:
        pristine = Path(temporary) / "Pristine extraction with spaces"
        pristine.mkdir()
        with zipfile.ZipFile(archive) as zipped:
            zipped.extractall(pristine)
        identity = verify(pristine)
        custody.require(identity["source_commit"] == source, "Sealed archive belongs to another source")
        predecessor(["smoke", "--output", pristine, "--archive", archive, "--evidence", evidence,
                     "--sealed-archive-sha256", expected_sha])
        verify(pristine)
    report = json.loads((evidence / "package-execution.json").read_text(encoding="utf-8"))
    custody.require(report.get("status") == "passed" and report.get("source_commit") == source and
                    report.get("archive_sha256") == expected_sha and report.get("package_manifest_sha256") == manifest_sha,
                    "Relocated consumer did not execute this exact sealed archive")
    report["archive_revalidation"] = verify_archive_payload(archive, expected_sha, source, manifest_sha)
    report["sealed_archive_consumed"] = True
    custody.write(evidence / "package-execution.json", report)
    return report


def independent(archive, evidence, expected_sha, source):
    custody.require(os.name == "nt", "Independent extracted delivery requires actual Windows")
    archive, evidence = archive.resolve(), evidence.resolve()
    custody.require(custody.sha(archive) == expected_sha, "Downloaded archive differs from producer identity")
    custody.require(not evidence.exists(), "Choose a new immutable independent evidence directory")
    evidence.mkdir(parents=True)
    report = {"schema": "cybersand.megaflora-performance.independent-package.v1", "status": "running",
        "source_commit": source, "archive_sha256": expected_sha, "archive_bytes": archive.stat().st_size,
        "physical_owner_acceptance": False, "disposition": "Draft/HOLD", "processes": {}}
    custody.write(evidence / "independent-execution.json", report)
    try:
        with tempfile.TemporaryDirectory(prefix="CyberSand Independent Download ") as temporary:
            package = Path(temporary) / "Fresh extraction with spaces"
            package.mkdir()
            with zipfile.ZipFile(archive) as zipped:
                safe_members(zipped)
                zipped.extractall(package)
            identity = verify(package)
            custody.require(identity["source_commit"] == source, "Downloaded package has another source")
            report["package_manifest_sha256"] = custody.sha(package / MANIFEST)
            report["native_sha256"] = identity["native_sha256"]
            environment = lab.dependency_environment(package)
            environment.update(APPDATA=str(evidence / "isolated-userdata"), XDG_DATA_HOME=str(evidence / "isolated-userdata"),
                               CYBERSAND_SOURCE_REVISION=source)
            python = package / "dependencies/python/python.exe"
            # The shipped commands must establish their own bundled tools.
            command_environment = dict(environment)
            system = Path(os.environ.get("SystemRoot", r"C:\Windows"))
            command_environment.update(PATH=os.pathsep.join(map(str, (system / "System32", system))),
                PYTHONHOME=str(evidence / "not-a-python-install"), PYTHONPATH=str(evidence / "not-a-python-module-path"),
                GIT_DIR=str(evidence / "not-a-git-repository"), GIT_WORK_TREE=str(evidence / "not-a-source-tree"))
            for action in ("verify", "diagnostics"):
                name = next(name for name, value in COMMANDS.items() if value == action)
                cmd = [str(package / name), "--noninteractive"]
                if action == "diagnostics":
                    cmd += ["--output", str(evidence / "owner-diagnostics")]
                report["processes"][action] = custody.run_process(cmd, evidence / (action + ".log"), command_environment, 1200)
            nonce = secrets.token_hex(16)
            environment.update(MAT_AUDITION_LAUNCHER_RECEIPT=str(evidence / "shipped-launcher-native.json"),
                               MAT_AUDITION_LAUNCHER_NONCE=nonce)
            launcher = custody.run_process([str(package / "Open Workbench.cmd"), "--quit-after", "1800", "--max-fps", "30",
                "--log-file", str(evidence / "shipped-launcher-engine.log")], evidence / "shipped-launcher.log", environment, 300)
            report["shipped_launcher"] = {"nonce": nonce, "process": launcher}
            audition.verified_launcher(evidence, identity, report["shipped_launcher"])
            for name in ("MAT_AUDITION_LAUNCHER_RECEIPT", "MAT_AUDITION_LAUNCHER_NONCE"):
                environment.pop(name, None)
            report["processes"]["legacy_botanical"] = custody.run_process([str(python), "-B",
                str(package / "source/tools/material_convergence/legacy_app.py"), "run", "--root", str(package / "source"),
                "--candidate", str(package / "qualification/candidate"), "--godot", str(package / "Godot_v4.7-stable_win64_console.exe"),
                "--evidence", str(evidence / "legacy-botanical")], evidence / "legacy-botanical.log", environment, 3000)
            report["processes"]["botanical"] = custody.run_process([str(python), "-B",
                str(package / "source/tools/megaflora002/qualification.py"), "run", "--root", str(package / "source"),
                "--candidate", str(package / "qualification/candidate"), "--godot", str(package / "Godot_v4.7-stable_win64_console.exe"),
                "--evidence", str(evidence / "botanical")], evidence / "botanical.log", environment, 7800)
            report["processes"]["native_comparison"] = custody.run_process([
                str(package / "Compare native performance.cmd"), "--noninteractive", "--output",
                str(evidence / "native-comparison"), "--workers", "1"],
                evidence / "native-comparison.log", command_environment, 7800)
            native = json.loads((evidence / "native-comparison/report.json").read_text())
            custody.require(native["status"] == "passed", "Extracted native comparison failed")
            report["processes"]["mature_application"] = custody.run_process([
                str(package / "Exercise mature forest.cmd"), "--noninteractive", "--output",
                str(evidence / "mature-application")], evidence / "mature-application.log", command_environment, 4500)
            candidate = custody.verify(package / "source", package / "qualification/candidate", "windows")
            legacy_app.verify_execution(evidence / "legacy-botanical", candidate,
                                        custody.sha(package / "Godot_v4.7-stable_win64_console.exe"))
            performance_app.verify_execution(package / "source", evidence / "mature-application", candidate,
                                             custody.sha(package / "Godot_v4.7-stable_win64_console.exe"))
            report["archive_revalidation"] = verify_archive_payload(
                archive, expected_sha, source, report["package_manifest_sha256"])
            report.update(status="passed", fresh_extraction_path_contains_spaces=True, unrelated_working_directory=True,
                shipped_launcher_natural_shutdown=True, botanical_execution_sha256=custody.sha(evidence / "botanical/execution.json"),
                legacy_execution_sha256=custody.sha(evidence / "legacy-botanical/execution.json"),
                native_comparison_sha256=custody.sha(evidence / "native-comparison/report.json"),
                mature_application_sha256=custody.sha(evidence / "mature-application/execution.json"))
    except BaseException as error:
        report.update(status="failed", error=str(error))
        raise
    finally:
        custody.write(evidence / "independent-execution.json", report)
    return report

if __name__ == "__main__":
    main()
