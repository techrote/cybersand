#!/usr/bin/env python3
"""Extend the authenticated offline Lab package with Renaissance qualification.

The delivered ZIP executes the inherited Workbench/Lab suite and, in a second
fresh extraction, all four Renaissance scenes. Owner acceptance remains pending.
"""
from __future__ import annotations
import argparse
import json
import os
from pathlib import Path
import shutil
import sys
import tempfile
import zipfile
import qualification as renaissance

base = renaissance.audition_package
custody = renaissance.custody
ROOT = Path(__file__).resolve().parents[2]
GUIDE = """CYBERSAND - MATERIAL RENAISSANCE

Extract the entire ZIP into a writable folder. Run Open Workbench.cmd.
The first launch imports the project. Keep source and dependencies together.

Open Materials Lab in the ordinary Workbench. Its Demonstration scene selector
offers four repeatable environments (Load replaces the canvas after confirmation):
  Material industrial bench: fuels, residue, curing and useful finishes.
  Material programmable garden: finite feedstock growth, repair and signals.
  Material living terrarium: contrasting flora and small living materials.
  Material mixed playground: combine new families with familiar matter.

Paint small patches using the ordinary palette, then Play or single-step.
Pause to inspect reactions. Walls contain matter; Erase removes unwanted patches.
Reload a demonstration for its initial arrangement. Undo/Redo covers authoring
edits, not elapsed simulation. Save/reopen an authored scene; distinguish an
authored scene save from a complete live continuation checkpoint.

Try isolated Molten Glass inside a Wall cup: its existing countdown now completes.
Touching molten pools retain their existing mutual-heating behavior. Compare
growth with plentiful, depleted and blocked feedstock. Look for containment,
extinction, readable colors, responsive painting and stable rest.

Materials Lab live tuning remains explicit and scene-local. Apply changes only
supported properties; Revert restores settings without moving flowed cells back.
The chemistry is game-like, not a claim of real chemical fidelity.

Report the scene, material, action, result and source identity below. Automated
Windows qualification is not an owner TITAN RTX performance result. Draft/HOLD:
no merge or physical acceptance is implied.
"""


def verify(package: Path) -> dict:
    identity = base.verify(package)
    mission = identity.get("material_renaissance", {})
    custody.require(mission.get("mission") == "MATERIAL-RENAISSANCE-001" and
                    mission.get("scenes") == list(renaissance.SCENES) and
                    mission.get("owner_acceptance") == "PENDING", "Missing Renaissance package identity")
    candidate = custody.verify(package / "source", package / "qualification/candidate", "windows")
    renaissance.verify_execution(package / "qualification/renaissance-source-execution", candidate, True,
                                 custody.sha(package / "Godot_v4.7-stable_win64_console.exe"))
    custody.require(custody.sha(package / "README.txt") == mission.get("guide_sha256"), "Guide changed")
    return identity


def build(args: argparse.Namespace) -> Path:
    candidate = custody.verify(ROOT, args.candidate, "windows")
    console = args.engine.with_name(args.engine.stem + "_console.exe")
    renaissance.verify_execution(args.evidence / "renaissance", candidate, True, custody.sha(console))
    inherited = argparse.Namespace(**vars(args))
    inherited.evidence = args.evidence / "audition"
    base.build(inherited)
    package = args.output
    shutil.copytree(args.evidence / "renaissance", package / "qualification/renaissance-source-execution",
                    ignore=shutil.ignore_patterns("userdata"))
    path = package / base.MANIFEST
    identity = json.loads(path.read_text(encoding="utf-8"))
    (package / "README.txt").write_text(GUIDE + "\nSource: " + candidate["source_commit"] +
        "\nNative DLL SHA-256: " + candidate["native_sha256"] +
        "\nOriginal qualification: qualification/source-execution and qualification/renaissance-source-execution.\n",
        encoding="utf-8")
    identity["material_renaissance"] = {"mission": "MATERIAL-RENAISSANCE-001", "issue": 807,
        "scenes": list(renaissance.SCENES), "owner_acceptance": "PENDING",
        "material_catalogue_expanded": True, "molten_glass_cooling_repaired": True,
        "guide_sha256": custody.sha(package / "README.txt")}
    identity["canonical_defaults_changed"] = True
    identity["files_sha256"] = base.files(package)
    custody.write(path, identity)
    verify(package)
    return package


def verify_extracted(package: Path, evidence: Path, archive: Path) -> dict:
    identity = verify(package)
    candidate_directory = package / "qualification/candidate"
    candidate = custody.verify(package / "source", candidate_directory, "windows")
    engine = custody.sha(package / "Godot_v4.7-stable_win64_console.exe")
    base.verify_extracted_execution(evidence / "audition", candidate, archive,
        candidate_digest=custody.sha(candidate_directory / custody.MANIFEST), godot_digest=engine)
    renaissance.verify_execution(evidence / "renaissance", candidate, True, engine)
    report = json.loads((evidence / "package-execution.json").read_text(encoding="utf-8"))
    custody.require(report.get("schema") == "cybersand.material-renaissance.package-execution" and
        report.get("status") == "passed" and report.get("relocated_zip_executed") is True and
        report.get("source_commit") == identity["source_commit"] and
        report.get("archive_sha256") == custody.sha(archive) and report.get("archive_bytes") == archive.stat().st_size and
        report.get("package_manifest_sha256") == custody.sha(package / base.MANIFEST) and
        report.get("audition_sha256") == custody.sha(evidence / "audition/package-execution.json") and
        report.get("renaissance_sha256") == custody.sha(evidence / "renaissance/execution.json"),
        "Delivered archive, source identity or extracted execution changed")
    return report


def smoke(package: Path, evidence: Path, archive: Path) -> dict:
    package, evidence, archive = package.resolve(), evidence.resolve(), archive.resolve()
    custody.require(os.name == "nt", "Extracted qualification requires actual Windows")
    identity = verify(package)
    custody.require(not evidence.exists(), "Choose new immutable package evidence")
    evidence.mkdir(parents=True)
    base.smoke(package, evidence / "audition", archive)
    with tempfile.TemporaryDirectory(prefix="CyberSand Renaissance Relocated ") as temporary:
        copied = Path(temporary) / "writable evaluation"
        copied.mkdir()
        with zipfile.ZipFile(archive) as zipped:
            for entry in zipped.infolist():
                p = Path(entry.filename)
                custody.require(not p.is_absolute() and ".." not in p.parts, "Unsafe ZIP member")
            zipped.extractall(copied)
        verify(copied)
        renaissance.execute_scene(copied / "source", copied / "qualification/candidate",
            copied / "Godot_v4.7-stable_win64_console.exe", evidence / "renaissance", True,
            base.lab.dependency_environment(copied))
    custody.write(evidence / "package-execution.json", {
        "schema": "cybersand.material-renaissance.package-execution", "status": "passed",
        "source_commit": identity["source_commit"], "relocated_zip_executed": True,
        "archive_sha256": custody.sha(archive), "archive_bytes": archive.stat().st_size,
        "package_manifest_sha256": custody.sha(package / base.MANIFEST),
        "audition_sha256": custody.sha(evidence / "audition/package-execution.json"),
        "renaissance_sha256": custody.sha(evidence / "renaissance/execution.json"), "owner_acceptance": "PENDING"})
    return verify_extracted(package, evidence, archive)


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("command", choices=("build", "verify", "smoke"))
    p.add_argument("--output", type=Path, required=True)
    for name in ("candidate", "evidence", "archive", "engine", "engine-notices", "vc-runtime"):
        p.add_argument("--" + name, type=Path)
    p.add_argument("--python-root", type=Path, default=Path(sys.base_prefix))
    p.add_argument("--git-root", type=Path, default=Path(r"C:\Program Files\Git"))
    p.add_argument("--compiler-root", type=Path, default=Path(r"C:\mingw64"))
    a = p.parse_args()
    if a.command == "build":
        custody.require(all(getattr(a, k) for k in ("candidate", "evidence", "engine", "engine_notices", "vc_runtime")),
                        "Build requires source-qualified candidate, evidence and pinned licensed dependencies")
        build(a)
    elif a.command == "smoke":
        custody.require(a.evidence and a.archive, "Smoke requires evidence and delivered archive")
        smoke(a.output, a.evidence, a.archive)
    else:
        verify(a.output)
    print(json.dumps({"status": "passed", "command": a.command}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
