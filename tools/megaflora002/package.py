#!/usr/bin/env python3
"""Add botanical evidence to the complete inherited offline Windows evaluator.

All inherited source, rendering, native, profile, performance-custody and ZIP
execution gates remain mandatory. A third fresh extraction runs all thirteen
botanical scenes with the bundled dependencies. Physical acceptance stays HOLD.
"""
from __future__ import annotations
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import zipfile
import qualification as botanical

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
import package_materials_lab_candidate as lab
custody = botanical.custody
MANIFEST = "material-audition-evaluator.json"
OWNER_GUIDE = "docs/operations/megaflora/botanical-renaissance-owner.md"
OWNER_WRAPPER = """# CyberSand Botanical Renaissance evaluation

This evaluator remains **Draft/HOLD**. Physical Windows acceptance remains
pending. Read the source and execution receipts included with this particular
candidate before treating any qualification outcome as established.

Start with the [Botanical Renaissance owner guide](source/docs/operations/megaflora/botanical-renaissance-owner.md).
The guide remains in the preserved source tree so its gallery and evidence
links resolve alongside the original documentation and images.

Run **Open Workbench.cmd** to explore the authored botanical starts.
"""


def verify_owner_source(package, committed_source):
    guide = package / "source" / OWNER_GUIDE
    custody.require(guide.is_file() and not guide.is_symlink(),
                    "Preserved owner guide is missing or is not a regular file")
    custody.require(guide.read_bytes().replace(b"\r\n", b"\n") == committed_source,
                    "Preserved owner guide differs from committed source")


def prepare_owner_guide(package, committed_source):
    verify_owner_source(package, committed_source)
    (package / "Botanical-evaluation.md").write_text(OWNER_WRAPPER, encoding="utf-8", newline="\n")


def verify_owner_guide(package, committed_source):
    verify_owner_source(package, committed_source)
    wrapper = package / "Botanical-evaluation.md"
    custody.require(wrapper.is_file() and not wrapper.is_symlink() and
                    wrapper.read_bytes() == OWNER_WRAPPER.encode("utf-8"),
                    "Botanical evaluator owner wrapper changed")


def predecessor(arguments):
    # A fresh interpreter prevents the two independently named qualification
    # modules from borrowing one another's validators or scene lists.
    subprocess.run([sys.executable, str(ROOT / "tools/material_renaissance_002/package.py"),
                    *map(str, arguments)], cwd=ROOT, check=True)


def files(package):
    result = {}
    for path in sorted(package.rglob("*")):
        custody.require(not path.is_symlink(), "Evaluator cannot contain symlinks")
        if path.is_file() and path != package / MANIFEST:
            result[path.relative_to(package).as_posix()] = custody.sha(path)
    return result


def verify(package):
    predecessor(["verify", "--output", package])
    identity = json.loads((package / MANIFEST).read_text())
    mission = identity.get("megaflora002", {})
    custody.require(mission.get("mission") == "MEGAFLORA-002" and mission.get("disposition") == "Draft/HOLD" and
                    mission.get("scenes") == list(botanical.SCENES) and mission.get("owner_acceptance") == "PENDING" and
                    mission.get("runtime_publication_eligible") is False, "Botanical evaluator disposition changed")
    candidate = custody.verify(package / "source", package / "qualification/candidate", "windows")
    committed_owner = custody.git(package / "source", "show", candidate["source_commit"] + ":" + OWNER_GUIDE)
    verify_owner_guide(package, committed_owner)
    evidence = package / "qualification/botanical-source-execution"
    botanical.verify_execution(evidence, candidate, custody.sha(package / "Godot_v4.7-stable_win64_console.exe"))
    custody.require(mission.get("execution_sha256") == custody.sha(evidence / "execution.json") and
                    mission.get("owner_guide_sha256") == custody.sha(package / "Botanical-evaluation.md") and
                    identity.get("files_sha256") == files(package), "Botanical evaluator bytes changed")
    return identity


def build(args, inherited_arguments):
    custody.require(args.botanical_evidence is not None, "Build requires complete botanical source execution")
    candidate = custody.verify(ROOT, args.candidate, "windows")
    console = args.engine.with_name(args.engine.stem + "_console.exe")
    botanical.verify_execution(args.botanical_evidence, candidate, custody.sha(console))
    predecessor(inherited_arguments)
    package = args.output
    shutil.copytree(args.botanical_evidence, package / "qualification/botanical-source-execution",
                    ignore=shutil.ignore_patterns("userdata"))
    guide = ROOT / OWNER_GUIDE
    custody.require(not guide.is_symlink() and custody.git(ROOT, "show", candidate["source_commit"] + ":" + OWNER_GUIDE)
                    == guide.read_bytes().replace(b"\r\n", b"\n"), "Owner guide differs from committed source")
    prepare_owner_guide(package, guide.read_bytes().replace(b"\r\n", b"\n"))
    identity = json.loads((package / MANIFEST).read_text())
    readme = package / "README.txt"
    readme.write_text("CYBERSAND - MEGAFLORA-002 BOTANICAL RENAISSANCE\n\n"
        "Start with Botanical-evaluation.md. Run Open Workbench.cmd, then Materials Lab -> Current scene -> "
        "Demonstration scene -> Botanical Renaissance. Thirteen native seed habitats and thirty-one species "
        "are included. Giant organisms need thousands to tens of thousands of native ticks.\n"
        "Draft/HOLD. Physical Windows acceptance remains pending.\n\n"
        + readme.read_text(encoding="utf-8"), encoding="utf-8")
    identity["material_renaissance"]["guide_sha256"] = custody.sha(readme)
    identity["megaflora002"] = {"mission": "MEGAFLORA-002", "disposition": "Draft/HOLD",
        "scenes": list(botanical.SCENES), "owner_acceptance": "PENDING", "runtime_publication_eligible": False,
        "execution_sha256": custody.sha(package / "qualification/botanical-source-execution/execution.json"),
        "owner_guide_sha256": custody.sha(package / "Botanical-evaluation.md"),
        "authored_start_persistence": True, "wave_flow_exact_live_continuation_qualified": False}
    identity["files_sha256"] = files(package)
    custody.write(package / MANIFEST, identity)
    return verify(package)


def smoke(package, evidence, archive, *, sealed_archive_sha256=None):
    package, evidence, archive = (p.resolve() for p in (package, evidence, archive))
    custody.require(os.name == "nt", "Fresh-extraction execution requires actual Windows")
    identity = verify(package)
    custody.require(not evidence.exists(), "Choose a new immutable extraction evidence directory")
    evidence.mkdir(parents=True)
    inherited = ["smoke", "--output", package, "--evidence", evidence / "inherited", "--archive", archive]
    if sealed_archive_sha256 is not None:
        inherited += ["--sealed-archive-sha256", sealed_archive_sha256]
    predecessor(inherited)
    with tempfile.TemporaryDirectory(prefix="CyberSand Botanical Relocated ") as temporary:
        copied = Path(temporary) / "writable evaluation"
        copied.mkdir()
        with zipfile.ZipFile(archive) as zipped:
            for entry in zipped.infolist():
                path = Path(entry.filename)
                custody.require(not path.is_absolute() and ".." not in path.parts and not entry.filename.startswith(("/", "\\")),
                                "Unsafe ZIP member")
            zipped.extractall(copied)
        verify(copied)
        command = [str(copied / "dependencies/python/python.exe"),
                   str(copied / "source/tools/megaflora002/qualification.py"), "run", "--root", str(copied / "source"),
                   "--candidate", str(copied / "qualification/candidate"),
                   "--godot", str(copied / "Godot_v4.7-stable_win64_console.exe"),
                   "--evidence", str(evidence / "botanical")]
        custody.run_process(command, evidence / "botanical-extraction.log", lab.dependency_environment(copied), 7800)
        candidate = custody.verify(copied / "source", copied / "qualification/candidate", "windows")
        botanical.verify_execution(evidence / "botanical", candidate,
                                   custody.sha(copied / "Godot_v4.7-stable_win64_console.exe"))
    report = {"schema": "cybersand.megaflora002.package-execution.v1", "status": "passed",
        "source_commit": identity["source_commit"], "relocated_zip_executed": True, "owner_acceptance": "PENDING",
        "archive_sha256": custody.sha(archive), "archive_bytes": archive.stat().st_size,
        "package_manifest_sha256": custody.sha(package / MANIFEST),
        "inherited_execution_sha256": custody.sha(evidence / "inherited/package-execution.json"),
        "botanical_execution_sha256": custody.sha(evidence / "botanical/execution.json")}
    custody.write(evidence / "package-execution.json", report)
    verify(package)
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("build", "verify", "smoke"))
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--sealed-archive-sha256")
    for name in ("candidate", "evidence", "archive", "engine", "botanical-evidence"):
        parser.add_argument("--" + name, type=Path)
    args, _ = parser.parse_known_args()
    inherited = sys.argv[1:]
    if "--botanical-evidence" in inherited:
        index = inherited.index("--botanical-evidence")
        inherited = inherited[:index] + inherited[index + 2:]
    if args.command == "build": result = build(args, inherited)
    elif args.command == "smoke":
        custody.require(args.evidence and args.archive, "Smoke requires evidence and archive")
        result = smoke(args.output, args.evidence, args.archive, sealed_archive_sha256=args.sealed_archive_sha256)
    else: result = verify(args.output)
    print(json.dumps({"status": "passed", "source_commit": result["source_commit"], "command": args.command}))


if __name__ == "__main__":
    main()
