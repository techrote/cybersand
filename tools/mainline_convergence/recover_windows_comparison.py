#!/usr/bin/env python3
"""Repair only the failed owner wrapper around immutable request-001 controls."""
from __future__ import annotations
import argparse
from datetime import datetime
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import urllib.request
import zipfile

import windows_native_benchmark as package

ROOT = Path(__file__).resolve().parents[2]
SOURCE = "20f7486413eae49c62dc81b59a6f006b1daac6d9"
BRANCH = "qualification/mainline-convergence-002-windows-launcher-001"
REQUEST = ".github/mainline-windows-recovery-request.json"
ORIGIN = {"run_id": 47003623589, "job_id": 143903863796, "attempt": 1,
          "artifact_id": 15671631897,
          "artifact_sha256": "9a1203acf6b6d053f4f24799da3c61b1e06d942d5ef372e96076c225b36b542b",
          "artifact_size": 23207518,
          "package_sha256": "eba1ca456b302991258c19f0e79e043747a3cc2261fb4b1ed5784eb67a1e3aac",
          "package_size": 11494475}
ALLOWED = {REQUEST, ".github/workflows/mainline-convergence-windows-recovery.yml",
           "tools/mainline_convergence/compare_native.ps1",
           "tools/mainline_convergence/recover_windows_comparison.py",
           "tools/mainline_convergence/test_windows_recovery.py",
           "tools/mainline_convergence/summarize_performance.py",
           "tools/mainline_convergence/test_summarize_performance.py"}


def require(value, detail):
    if not value:
        raise ValueError(detail)


def git(*args):
    return subprocess.check_output(["git", "-C", str(ROOT), *args], text=True).strip()


def request_value(parent):
    require(re.fullmatch(r"[0-9a-f]{40}", parent), "A concrete correction parent is required")
    return {"schema": "mainline-windows-wrapper-recovery-v1", "expected_parent": parent,
            "native_source": SOURCE, "origin": ORIGIN, "intent": "repair-wrapper-and-execute-complete-native-comparison"}


def check_checkpoint(correction):
    require(os.environ.get("GITHUB_REF") == "refs/heads/" + BRANCH, "Recovery branch differs")
    require(git("rev-parse", "HEAD") == correction, "Correction checkout differs")
    require(not git("diff", "--name-only") and not git("diff", "--cached", "--name-only"),
            "Recovery has modified tracked source")
    parents = git("show", "-s", "--format=%P", correction).split()
    require(len(parents) == 1, "Recovery request must have one implementation parent")
    require(json.loads((ROOT / REQUEST).read_text()) == request_value(parents[0]), "Recovery request differs")
    require(git("diff", "--name-only", parents[0], correction).splitlines() == [REQUEST], "Request is not isolated")
    require(git("merge-base", SOURCE, correction) == SOURCE, "Frozen native source is not an ancestor")
    require(set(git("diff", "--name-only", SOURCE, correction).splitlines()) <= ALLOWED,
            "Recovery changes frozen application, native implementation or measurement semantics")


def api(relative):
    token = os.environ.get("GH_TOKEN", "")
    require(bool(token), "Read-only Actions token is required for origin custody")
    request = urllib.request.Request("https://api.github.com/repos/techrote/cybersand/" + relative,
        headers={"Authorization": "Bearer " + token, "Accept": "application/vnd.github+json",
                 "X-GitHub-Api-Version": "2022-11-28"})
    with urllib.request.urlopen(request, timeout=60) as response:
        return json.load(response)


def validate_origin(run, job, artifact):
    require(run.get("id") == ORIGIN["run_id"] and run.get("head_sha") == SOURCE,
            "Foreign producing workflow source")
    require(job.get("id") == ORIGIN["job_id"] and job.get("run_id") == ORIGIN["run_id"]
            and job.get("run_attempt") == ORIGIN["attempt"] and job.get("head_sha") == SOURCE
            and job.get("name") == "windows-native-comparison / controls"
            and job.get("status") == "completed" and job.get("conclusion") == "success",
            "Original control producer did not complete successfully")
    require(artifact.get("id") == ORIGIN["artifact_id"] and artifact.get("expired") is False
            and artifact.get("digest") == "sha256:" + ORIGIN["artifact_sha256"]
            and artifact.get("size_in_bytes") == ORIGIN["artifact_size"]
            and artifact.get("name") == "mainline-windows-native-controls-" + SOURCE + "-47003623589-1"
            and artifact.get("workflow_run", {}).get("id") == ORIGIN["run_id"]
            and artifact.get("workflow_run", {}).get("head_sha") == SOURCE,
            "Original artifact custody differs")
    stamp = lambda value: datetime.fromisoformat(value.replace("Z", "+00:00"))
    require(stamp(job["started_at"]) <= stamp(artifact["created_at"]) <= stamp(job["completed_at"]),
            "Artifact was not created during the pinned producing job")


def origin_custody(correction):
    check_checkpoint(correction)
    run = api("actions/runs/" + str(ORIGIN["run_id"]))
    job = api("actions/jobs/" + str(ORIGIN["job_id"]))
    artifact = api("actions/artifacts/" + str(ORIGIN["artifact_id"]))
    validate_origin(run, job, artifact)
    return {"native_source": SOURCE, "correction_source": correction, "origin": ORIGIN,
            "run": run, "job": job, "artifact": artifact}


def extract_fresh(archive: Path, output: Path):
    require(not output.exists(), "Extraction must be fresh")
    with zipfile.ZipFile(archive) as zipped:
        names = set()
        for member in zipped.infolist():
            path = PurePosixPath(member.filename)
            require(not path.is_absolute() and ".." not in path.parts and "\\" not in member.filename
                    and path.parts[0] == "CyberSand Native Comparison"
                    and member.filename.casefold() not in names and not member.is_dir(), "Unexpected package path")
            names.add(member.filename.casefold())
        require(zipped.testzip() is None, "Original package ZIP CRC differs")
        zipped.extractall(output)


def repackage(archive: Path, output: Path, correction: str, custody: dict) -> dict:
    check_checkpoint(correction)
    require(custody.get("native_source") == SOURCE and custody.get("correction_source") == correction
            and custody.get("origin") == ORIGIN, "Recovery custody differs")
    validate_origin(custody["run"], custody["job"], custody["artifact"])
    require(package.sha(archive) == ORIGIN["package_sha256"] and archive.stat().st_size == ORIGIN["package_size"],
            "Actual original owner ZIP differs from independently downloaded bytes")
    require(not output.exists(), "Recovery output must be fresh")
    output.mkdir(parents=True)
    extract_fresh(archive, output / "original")
    original = output / "original/CyberSand Native Comparison"
    before = package.verify(original, SOURCE)
    original_inventory = package.inventory(original)
    payload = output / "CyberSand Native Comparison"
    shutil.copytree(original, payload)
    launcher = ROOT / "tools/mainline_convergence/compare_native.ps1"
    committed = subprocess.check_output(["git", "-C", str(ROOT), "show", correction + ":tools/mainline_convergence/compare_native.ps1"])
    require(launcher.read_bytes().replace(b"\r\n", b"\n") == committed.replace(b"\r\n", b"\n"),
            "Corrective launcher differs from its committed source")
    shutil.copy2(launcher, payload / "compare_native.ps1")
    correction_record = {"schema": "mainline-native-launcher-correction-v1", "native_source": SOURCE,
        "correction_source": correction, "origin": ORIGIN,
        "original_manifest_sha256": package.sha(original / "native-benchmark-manifest.json"),
        "changed_payload_paths": ["compare_native.ps1"], "native_binaries_changed": False,
        "corrected_launcher_sha256": package.sha(payload / "compare_native.ps1"),
        "reason": "Module-independent .NET SHA-256 and explicitly owned bounded native process/exit handles; original controls and semantic windows unchanged."}
    (payload / "launcher-correction.json").write_text(json.dumps(correction_record, indent=2) + "\n")
    before["files_sha256"] = package.inventory(payload)
    (payload / "native-benchmark-manifest.json").write_text(json.dumps(before, indent=2, sort_keys=True) + "\n")
    after = package.verify(payload, SOURCE)
    require(all(after["files_sha256"][name] == digest for name, digest in original_inventory.items()
                if name != "compare_native.ps1"), "Recovery changed a control binary, build record or other original payload")
    target = output / "CyberSand-Native-Comparison-Corrected.zip"
    with zipfile.ZipFile(target, "x", compression=zipfile.ZIP_DEFLATED) as zipped:
        for path in sorted(payload.rglob("*")):
            if path.is_file():
                zipped.write(path, (Path(payload.name) / path.relative_to(payload)).as_posix())
    receipt = {"source_sha": SOURCE, "correction_source": correction, "archive": target.name,
               "sha256": package.sha(target), "size": target.stat().st_size,
               "files": len(after["files_sha256"]), "status": "corrected-wrapper-not-yet-executed", "origin": ORIGIN}
    (output / "package-receipt.json").write_text(json.dumps(receipt, indent=2) + "\n")
    target.with_suffix(".zip.sha256").write_text(receipt["sha256"] + "  " + target.name + "\n")
    return receipt


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("request", "origin", "repackage"))
    parser.add_argument("--source")
    parser.add_argument("--parent")
    parser.add_argument("--archive", type=Path)
    parser.add_argument("--custody", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if args.command == "request":
        result = request_value(args.parent)
    elif args.command == "origin":
        result = origin_custody(args.source)
    else:
        result = repackage(args.archive, args.output, args.source, json.loads(args.custody.read_text()))
        print(json.dumps(result, sort_keys=True))
        return
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps({"command": args.command, "native_source": SOURCE, "correction_source": args.source}))


if __name__ == "__main__":
    main()
