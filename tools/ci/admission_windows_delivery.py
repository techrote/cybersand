#!/usr/bin/env python3
"""Read-only admission adapter for the existing source-built owner packager.

Require same-run original Windows coverage and a pinned producer. Use the
existing packager, offline archive verifier, actual CMD, process watchdog
and module probe; never alter committed runtime provenance or publish a DLL.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import zipfile

from ci_json import loads_json, read_json_pinned
import native_candidate_identity as native
import run_godot_regressions as runner
import run_windows_godot_regressions as windows

ROOT = Path(__file__).resolve().parents[2]
MARKER = "STRATA_WORKBENCH_LAUNCH_ADMITTED "
OWNER = ROOT / "tools/acceptance/gentek80_owner.ps1"


def require(ok, message):
    if not ok:
        raise ValueError(message)


def sha(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def write(path, value):
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n", encoding="utf-8")


def verify_coverage(report, source, tree, run_id, coverage_attempt, native_id, producer_attempt):
    require(report.get("schema") == "windows-godot-sharded-coverage-v2"
            and report.get("status") == "passed"
            and report.get("source_sha") == source
            and report.get("source_tree") == tree
            and report.get("run_id") == run_id
            and report.get("attempt") == coverage_attempt,
            "Original Windows coverage source/run/attempt mismatch")
    count = report.get("unique_case_count")
    require(type(count) is int and count > 0 and count == report.get("applicable_case_count")
            and type(report.get("raw_logs_verified")) is int
            and report["raw_logs_verified"] >= count,
            "Incomplete original Windows case coverage")
    custody = report.get("artifact_custody", {})
    producer = custody.get("runtime", {})
    require(custody.get("schema") == "godot-artifact-custody-v1"
            and custody.get("source_sha") == source and custody.get("run_id") == run_id
            and custody.get("consumer_attempt") == coverage_attempt and custody.get("platform") == "windows"
            and type(producer.get("artifact_id")) is int and str(producer["artifact_id"]) == native_id
            and producer.get("producer_attempt") == producer_attempt
            and producer.get("api_head_sha") == source,
            "Windows coverage did not authenticate this exact native producer")
    return count


def launch_admission(log, source):
    rows = [loads_json(line[len(MARKER):]) for line in log.splitlines() if line.startswith(MARKER)]
    require(len(rows) == 1, "Missing or duplicate ordinary Workbench admission")
    row = rows[0]
    require(isinstance(row, dict) and row.get("source_revision") == source
            and row.get("workbench_script") == "res://scripts/shared_workbench.gd"
            and type(row.get("world_generation")) is int and row["world_generation"] > 0
            and isinstance(row.get("worker_id"), str) and row["worker_id"] not in ("", "0")
            and isinstance(row.get("extent"), list) and len(row["extent"]) == 2
            and all(type(n) is int and n > 0 for n in row["extent"]),
            "Ordinary Workbench launch admission is stale or incomplete")
    return row


def owner(action, log, **arguments):
    command = ["powershell.exe", "-NoLogo", "-NoProfile", "-NonInteractive",
               "-ExecutionPolicy", "Bypass", "-File", str(OWNER), "-Action", action]
    for key, value in arguments.items():
        command.extend(["-" + key, str(value)])
    with log.open("w", encoding="utf-8") as stream:
        subprocess.run(command, cwd=ROOT, stdout=stream, stderr=subprocess.STDOUT,
                       check=True, timeout=300)


def deliver(args):
    require(sys.platform == "win32", "Portable qualification requires actual Windows")
    source, tree, _inputs = native.source(ROOT)
    require(source == os.environ["GITHUB_SHA"], "Not the exact hosted checkout")
    run_id, attempt = os.environ["GITHUB_RUN_ID"], os.environ["GITHUB_RUN_ATTEMPT"]
    ids = {k: os.environ[k] for k in ("NATIVE_ARTIFACT", "RAPIER_ARTIFACT",
                                      "PRODUCER_ATTEMPT", "COVERAGE_ARTIFACT", "COVERAGE_ATTEMPT")}
    require(all(v.isdecimal() and int(v) > 0 for v in ids.values()), "Missing positive artifact/run identity")
    evidence = args.evidence.resolve()
    evidence.mkdir(parents=True, exist_ok=True)
    receipt_path = evidence / "delivery.json"
    require(not receipt_path.exists(), "Preserve prior delivery evidence")
    receipt = {"schema": "cybersand.admission-windows-delivery.v1", "source_commit": source,
               "source_tree": tree, "run_id": run_id, "run_attempt": attempt,
               "producer": ids, "status": "failed", "owner_physical_acceptance": False,
               "runtime_publication": False, "mainline_promotion": False}
    write(receipt_path, receipt)
    try:
        report, coverage_sha = read_json_pinned(args.coverage)
        count = verify_coverage(report, source, tree, run_id, ids["COVERAGE_ATTEMPT"],
                                ids["NATIVE_ARTIFACT"], ids["PRODUCER_ATTEMPT"])
        runtime = native.verify(ROOT, args.native_candidate)
        receipt.update(coverage_sha256=coverage_sha, windows_cases=count, native_sha256=runtime["sha256"],
                       native_manifest_sha256=sha(args.native_candidate / native.NAME))
        shutil.copyfile(args.coverage, evidence / "original-windows-coverage.json")
        with windows.metadata_budget():
            console, engine = windows.prepare_godot(args.godot_archive.resolve())
        receipt["engine"] = engine
        args.output.mkdir(parents=True, exist_ok=False)
        output = args.output.resolve()
        archive = output / ("CyberSand-Admission-Windows-" + source[:12] + ".zip")
        with tempfile.TemporaryDirectory(prefix="CS delivery ") as temporary:
            root = Path(temporary)
            package, installed, caller = root / "payload", root / "fresh installation", root / "external caller"
            caller.mkdir()
            guide = "tools/ci/MAINLINE-ADMISSION-001B.md"
            gui = console.with_name("Godot_v4.7-stable_win64.exe")
            command = [sys.executable, str(ROOT / "tools/package_explore001_candidate.py"),
                       "--engine", str(gui), "--engine-notices", str(args.dependencies / "notices"),
                       "--native-candidate", str(args.native_candidate), "--vc-runtime", str(args.dependencies / "vc"),
                       "--output", str(package), "--readme", guide]
            with (evidence / "package-build.log").open("w", encoding="utf-8") as log:
                subprocess.run(command, cwd=ROOT, stdout=log, stderr=subprocess.STDOUT, check=True, timeout=600)
            manifest_path = package / "candidate-manifest.json"
            manifest, manifest_sha = read_json_pinned(manifest_path)
            require(manifest.get("source_commit") == source and manifest.get("source_tree") == tree
                    and manifest.get("native_sha256") == runtime["sha256"], "Packaged source/native identity differs")
            owner("VerifyPayload", evidence / "original-payload.log", PackagePath=package,
                  ExpectedSource=source, ExpectedManifestSha256=manifest_sha)
            with zipfile.ZipFile(archive, "x", zipfile.ZIP_DEFLATED, compresslevel=6) as bundle:
                for relative in sorted([*manifest["files_sha256"], manifest_path.name]):
                    bundle.write(package / relative, relative)
            archive_sha = sha(archive)
            archive.with_suffix(".zip.sha256").write_text(archive_sha + "  " + archive.name + "\n", encoding="ascii")
            archive.with_suffix(".zip.manifest.sha256").write_text(manifest_sha + "  candidate-manifest.json\n", encoding="ascii")
            receipt.update(archive=archive.name, archive_bytes=archive.stat().st_size, archive_sha256=archive_sha,
                           manifest_sha256=manifest_sha, payload_file_count=len(manifest["files_sha256"]))
            write(receipt_path, receipt)
            owner("Extract", evidence / "independent-extraction.log", ArchivePath=archive,
                  ExpectedArchiveSha256=archive_sha, ExpectedSource=source,
                  ExpectedManifestSha256=manifest_sha, Destination=installed)
            # The actual shipped launcher is the child, not a direct Godot
            # substitute. Use the canonical process-tree watchdog/exit/log path.
            old_root, old_command = runner.ROOT, runner.case_command
            try:
                runner.ROOT = caller
                runner.case_command = lambda *_a, **_k: ["cmd.exe", "/d", "/c", "call",
                                                        str(installed / "Open Workbench.cmd")]
                record, failed = runner.run_case(str(console),
                    runner.Case("admission-portable-launcher", (), 240, 30, True), evidence, "case",
                    env={**os.environ, "CYBERSAND_ADMISSION_QUALIFICATION_SMOKE": "1"})
            finally:
                runner.ROOT, runner.case_command = old_root, old_command
            log = evidence / record["log"]
            receipt.update(launcher=record, launcher_log_sha256=sha(log), caller_outside_installation=True)
            write(receipt_path, receipt)
            require(not failed and record["natural_completion"] and record["returncode"] == 0,
                    "Actual delivered launcher did not exit naturally with zero")
            receipt["workbench_admission"] = launch_admission(log.read_text(encoding="utf-8", errors="replace"), source)
            with (evidence / "module-probe.log").open("w", encoding="utf-8") as log:
                subprocess.run(["powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
                                "-File", str(ROOT / "tools/ci/check_windows_package_modules.ps1"),
                                "-Package", str(installed), "-Evidence", str(evidence / "runtime-modules.json")],
                               cwd=ROOT, stdout=log, stderr=subprocess.STDOUT, check=True, timeout=120)
            modules, module_sha = read_json_pinned(evidence / "runtime-modules.json")
            require(modules.get("status") == "passed" and modules.get("source_commit") == source
                    and modules.get("source_tree") == tree, "Loaded module identity differs")
            receipt["module_receipt_sha256"] = module_sha
            owner("VerifyPayload", evidence / "post-execution-payload.log", PackagePath=installed,
                  ExpectedSource=source, ExpectedManifestSha256=manifest_sha)
            require(sha(archive) == archive_sha, "Original ZIP changed during qualification")
            receipt["status"] = "passed"
    except BaseException as error:
        receipt["error"] = f"{type(error).__name__}: {error}"
        raise
    finally:
        write(receipt_path, receipt)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("native-candidate", "coverage", "godot-archive", "dependencies", "output", "evidence"):
        parser.add_argument("--" + name, type=Path, required=True)
    deliver(parser.parse_args())


if __name__ == "__main__":
    main()
