#!/usr/bin/env python3
"""Run the actual compact archive using all retained application populations.

Both Windows consumers must run this independently. Existing validators keep
their exact scenes, frame populations and original watchdogs. This supplements
the unchanged engineering package; it grants no runtime publication permission.
"""
from __future__ import annotations
import argparse
import json
import os
from pathlib import Path
import secrets
import shutil
import sys
import tempfile
import zipfile
import compact

pub = compact.pub


def execute(archive, expected_sha, source, evidence):
    pub.custody.require(sys.platform == "win32", "Actual Windows execution is required")
    archive, evidence = archive.resolve(), evidence.resolve()
    pub.custody.require(not evidence.exists() and not archive.is_relative_to(evidence), "Choose fresh external evidence")
    original = compact.verify_archive(archive, expected_sha, source)
    evidence.mkdir(parents=True)
    package = evidence / "Extracted compact evaluator with spaces"
    with zipfile.ZipFile(archive) as zipped:
        value = json.loads(zipped.read(compact.MANIFEST))
        for name in [compact.MANIFEST, *value["files_sha256"]]:
            target = package / name
            target.parent.mkdir(parents=True, exist_ok=True)
            with zipped.open(name) as reader, target.open("xb") as writer: shutil.copyfileobj(reader, writer)
    identity = compact.verify(package, source)
    candidate_directory = evidence / "candidate-custody"
    candidate_directory.mkdir()
    for name, origin in ((pub.custody.MANIFEST, compact.CANDIDATE), (Path(compact.NATIVE).name, compact.NATIVE)):
        shutil.copyfile(package / origin, candidate_directory / name)
    toolchain = package / "qualification/candidate/toolchain.txt"
    if toolchain.exists(): shutil.copyfile(toolchain, candidate_directory / "toolchain.txt")
    candidate = pub.custody.verify(pub.ROOT, candidate_directory, "windows")
    pub.custody.require(candidate["source_commit"] == source, "Qualification checkout differs from compact source")
    engine = package / "Godot_v4.7-stable_win64_console.exe"
    report = {"schema": "cybersand.material-closure.compact-execution.v1", "status": "running",
        "source_commit": source, "source_tree": candidate["source_tree"], "native_sha256": candidate["native_sha256"],
        "archive": original, "physical_owner_acceptance": False, "disposition": "Draft/HOLD",
        "engineering_package_required_for_qualification": True, "executions": {}}
    try:
        environment = dict(os.environ)
        for key in tuple(environment):
            if key.startswith(("CYBERSAND_", "MEGAFLORA_", "MAT_AUDITION_")): environment.pop(key)
        unrelated = evidence / "unrelated working directory"
        unrelated.mkdir()
        nonce = secrets.token_hex(16)
        environment.update(MAT_AUDITION_LAUNCHER_RECEIPT=str(unrelated / "shipped-launcher-native.json"),
                           MAT_AUDITION_LAUNCHER_NONCE=nonce)
        process = pub.custody.run_process(["cmd.exe", "/d", "/c", "call", str(package / "Open Workbench.cmd"),
            "--qualification"], unrelated / "shipped-launcher.log", environment, 1200)
        launcher = {"nonce": nonce, "process": process}
        pub.evaluator.audition.verified_launcher(unrelated, identity, launcher)
        report["shipped_launcher"] = launcher
        for name, operation in (
            ("audition", lambda project, output: pub.custody.execute(pub.ROOT, candidate_directory, engine, output,
                project=project, graphical=True, include_legacy=False)),
            ("botanical", lambda project, output: pub.botanical.execute(pub.ROOT, candidate_directory, engine, output, project=project)),
            ("legacy-botanical", lambda project, output: pub.evaluator.legacy_app.execute(pub.ROOT, candidate_directory, engine, output, project=project)),
            ("performance-application", lambda project, output: pub.app.execute(pub.ROOT, candidate_directory, engine, output, project=project)),
            ("presentation", lambda project, output: pub.renaissance.execute_presentation(pub.ROOT, candidate_directory, engine, output, project=project)),
        ):
            with tempfile.TemporaryDirectory(prefix="material-compact-" + name + "-") as temporary:
                stage = Path(temporary)
                for directory in ("godot", "examples", "materials"): shutil.copytree(package / directory, stage / directory)
                project = stage / "godot"
                pub.custody.verify_project_inputs(project, candidate)
                if name == "presentation":
                    imports = evidence / "presentation-import"
                    imports.mkdir()
                    report["presentation_import"] = pub.custody.run_process([str(engine), "--audio-driver", "Dummy",
                        "--path", str(project), "--headless", "--editor", "--import", "--quit"],
                        imports / "import.log", dict(os.environ), 900)
                output = evidence / name
                result = operation(project, output)
                pub.custody.verify_project_inputs(project, candidate, after_import=True)
                pub.custody.require(result.get("status") == "passed", "Compact application family failed: " + name)
                receipt = output / ("presentation.json" if name == "presentation" else "execution.json")
                report["executions"][name] = {"receipt": receipt.relative_to(evidence).as_posix(), "sha256": pub.custody.sha(receipt)}
        pub.app.verify_execution(pub.ROOT, evidence / "performance-application", candidate, pub.custody.sha(engine))
        pub.custody.verify(pub.ROOT, candidate_directory, "windows")
        pub.custody.require(compact.verify(package, source) == identity, "Sealed compact payload changed during execution")
        pub.custody.require(compact.verify_archive(archive, expected_sha, source) == original, "Original compact archive changed")
        report.update(status="passed", sealed_payload_unchanged=True, original_archive_unchanged=True,
                      shipped_launcher_natural_shutdown=True)
    except BaseException as error:
        report.update(status="failed", error=str(error))
        raise
    finally:
        pub.custody.write(evidence / "compact-execution.json", report)
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--archive", type=Path, required=True)
    parser.add_argument("--archive-sha256", required=True)
    parser.add_argument("--source-sha", required=True)
    parser.add_argument("--evidence", type=Path, required=True)
    args = parser.parse_args()
    result = execute(args.archive, args.archive_sha256, args.source_sha, args.evidence)
    print(json.dumps({key: result[key] for key in ("status", "source_commit", "native_sha256")}))


if __name__ == "__main__": main()
