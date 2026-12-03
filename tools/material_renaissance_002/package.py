#!/usr/bin/env python3
"""Extend the authenticated offline Lab package with Renaissance qualification.

The delivered ZIP executes the inherited Workbench/Lab suite and, in a second
fresh extraction, all four predecessor and six experimental gallery scenes. Owner acceptance remains pending.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import sys
import tempfile
import zipfile
import qualification as renaissance
import performance_status
from audition_contract import AUDITION_SCENES

base = renaissance.audition_package
custody = renaissance.custody
ROOT = Path(__file__).resolve().parents[2]
OWNER_GUIDE = "docs/operations/material-renaissance-002/owner-evaluation.md"
PROFILE_VISCOSITIES = (0, 128, 255)
PROFILE_MATERIALS = (135, 142, 144, 149)
PROFILE_NAMES = tuple("renaissance-viscosity-" + str(value) + ".json" for value in PROFILE_VISCOSITIES)
GUIDE = """CYBERSAND - MATERIAL RENAISSANCE 002 EXPERIMENTAL GALLERY

Extract the entire ZIP into a writable folder. Run Open Workbench.cmd.
The first launch imports the project. Keep source and dependencies together.

Open Workbench -> Materials Lab -> Current scene -> Demonstration scene.
The six Experimental entries are ordinary editable finite authored starts:
  Crystal garden: seeded crystal fingers beside an unseeded control.
  Capillary orchard: a finite Oil dose climbs a porous fibre network.
  Foam foundry: expansion -> Aerogel -> Oil sorption -> Resin -> cured shell.
  Boundary atelier: finite tips trace hard boundaries and leave Scar Tissue.
  Remembering arbor: a pulse writes persistent local memory in a branching wire.
  Nutrient conservatory: a finite feed dose travels through a conduit to growth.

Load replaces the canvas after confirmation. Pause, paint small patches, Play or
single-step, zoom to inspect, and restore the start to repeat an experiment.
The four predecessor showcases and earlier Materials Lab demonstrations remain.
Read Owner-evaluation.md for recipes, controls, limitations and physical checks.

Profiles/ retains the three predecessor viscosity profiles for Resin, Morph Gel,
Repair Gel and Grey Goo. Crystal Solution has its own admitted live viscosity
control in the Lab. These profiles and the new identities require this DLL.

This is a Draft/HOLD experimental evaluator. Candidate materials, automated
Windows execution, the registered performance decision and physical owner
acceptance are distinct. No runtime publication or mainline merge is enabled.
Report the scene, material, action, result and source identity below.
"""


def qualified_profiles(directory: Path, report: dict, candidate: dict) -> dict:
    """Preserve the three actual native-qualified profile envelopes verbatim."""
    custody.require(all(report.get(key) == candidate[key] for key in ("source_commit", "source_tree", "native_sha256")),
                    "Named profile execution belongs to another source or runtime")
    profiles = directory / "profiles"
    custody.require(profiles.is_dir() and not profiles.is_symlink(), "Missing qualified named profile directory")
    entries = list(profiles.iterdir())
    custody.require({entry.name for entry in entries} == set(PROFILE_NAMES) and
                    all(entry.is_file() and not entry.is_symlink() for entry in entries),
                    "Qualified profiles must contain exactly the three original regular files")
    inventory = report.get("files_sha256", {})
    custody.require({name for name in inventory if name.startswith("profiles/")} ==
                    {"profiles/" + name for name in PROFILE_NAMES},
                    "Profile files are missing or extra in the original execution inventory")
    result, compatibilities = {}, set()
    for value, name in zip(PROFILE_VISCOSITIES, PROFILE_NAMES):
        path = profiles / name
        digest = custody.sha(path)
        custody.require(path.stat().st_size <= 65536 and inventory["profiles/" + name] == digest,
                        "Qualified named profile changed: " + name)
        envelope = json.loads(path.read_text(encoding="utf-8"))
        custody.require(isinstance(envelope, dict) and isinstance(envelope.get("payload"), dict),
                        "Named profile is not its qualified envelope")
        payload = envelope["payload"]
        profile = payload.get("profile", {})
        custody.require(isinstance(profile, dict), "Named profile body is not an object")
        rows = profile.get("materials", [])
        custody.require(payload.get("source_identity") == "native-file-sha256:" + candidate["native_sha256"] and
                        isinstance(payload.get("native_compatibility"), str) and bool(payload["native_compatibility"]) and
                        payload.get("schema_id") == "cybersand.material-audition.profile" and
                        payload.get("schema_version") == 1 and profile.get("schema_version") == 1,
                        "Named profile runtime or schema differs from its qualified native owner")
        custody.require(isinstance(rows, list) and len(rows) == len(PROFILE_MATERIALS) and
                        all(isinstance(row, dict) for row in rows) and
                        {row.get("material_id") for row in rows} == set(PROFILE_MATERIALS) and
                        all(set(row) == {"material_id", "viscosity"} and type(row["material_id"]) is int and
                            type(row["viscosity"]) is int and row["viscosity"] == value for row in rows) and
                        profile.get("reactions") == [], "Named profile changes more than the four qualified viscosities")
        result[name] = digest
        compatibilities.add(payload["native_compatibility"])
    custody.require(len(compatibilities) == 1, "Named profiles have different native compatibility identities")
    return result


def verify_profile_copies(package: Path, qualified: dict) -> None:
    directory = package / "Profiles"
    custody.require(directory.is_dir() and not directory.is_symlink(), "Owner profile directory is missing")
    entries = list(directory.iterdir())
    custody.require({path.name for path in entries} == set(PROFILE_NAMES) and
                    all(path.is_file() and not path.is_symlink() and custody.sha(path) == qualified[path.name]
                        for path in entries), "Owner profile copies are missing, extra or changed")


def verify(package: Path) -> dict:
    identity = base.verify(package, additional_frames=AUDITION_SCENES)
    mission = identity.get("material_renaissance", {})
    custody.require(mission.get("mission") == "MATERIAL-RENAISSANCE-002" and
                    mission.get("scenes") == list(renaissance.SCENES) and
                    mission.get("owner_acceptance") == "PENDING", "Missing Renaissance package identity")
    candidate = custody.verify(package / "source", package / "qualification/candidate", "windows")
    source_execution = package / "qualification/renaissance-source-execution"
    report = renaissance.verify_execution(source_execution, candidate, True,
                                          custody.sha(package / "Godot_v4.7-stable_win64_console.exe"))
    presentation = package / "qualification/material-presentation"
    renaissance.verify_presentation(presentation, candidate, custody.sha(package / "Godot_v4.7-stable_win64_console.exe"))
    custody.require(mission.get("presentation_sha256") == custody.sha(presentation / "presentation.json"),
                    "Full-catalogue graphical evidence identity changed")
    profiles = qualified_profiles(source_execution, report, candidate)
    custody.require(mission.get("profiles_sha256") == profiles, "Owner profile manifest differs from original execution")
    verify_profile_copies(package, profiles)
    custody.require(custody.sha(package / "README.txt") == mission.get("guide_sha256"), "Guide changed")
    custody.require(custody.sha(package / "Owner-evaluation.md") == mission.get("owner_guide_sha256"),
                    "Physical owner-evaluation guide changed")
    performance = package / "qualification/material-performance-status.json"
    custody.require(custody.sha(performance) == mission.get("performance_status_sha256") and
                    json.loads(performance.read_text()) == mission.get("performance") and
                    mission["performance"].get("source_commit") == identity["source_commit"] and
                    mission["performance"].get("owner_acceptance") == "PENDING",
                    "Evaluator performance status is missing or differs from its source")
    performance_status.verify(mission["performance"], identity["source_commit"],
                              package / "qualification/material-performance")
    return identity


def build(args: argparse.Namespace) -> Path:
    candidate = custody.verify(ROOT, args.candidate, "windows")
    console = args.engine.with_name(args.engine.stem + "_console.exe")
    report = renaissance.verify_execution(args.evidence / "renaissance", candidate, True, custody.sha(console))
    renaissance.verify_presentation(args.evidence / "presentation", candidate, custody.sha(console))
    profiles = qualified_profiles(args.evidence / "renaissance", report, candidate)
    inherited = argparse.Namespace(**vars(args))
    inherited.evidence = args.evidence / "audition"
    base.build(inherited, additional_frames=AUDITION_SCENES)
    package = args.output
    shutil.copytree(args.evidence / "renaissance", package / "qualification/renaissance-source-execution",
                    ignore=shutil.ignore_patterns("userdata"))
    shutil.copytree(args.evidence / "renaissance/profiles", package / "Profiles")
    shutil.copytree(args.evidence / "presentation", package / "qualification/material-presentation",
                    ignore=shutil.ignore_patterns("userdata"))
    path = package / base.MANIFEST
    identity = json.loads(path.read_text(encoding="utf-8"))
    custody.require(not (ROOT / OWNER_GUIDE).is_symlink() and custody.git(ROOT, "show", candidate["source_commit"] + ":" + OWNER_GUIDE)
                    == (ROOT / OWNER_GUIDE).read_bytes().replace(b"\r\n", b"\n"),
                    "Owner guide is not the committed candidate source")
    shutil.copyfile(ROOT / OWNER_GUIDE, package / "Owner-evaluation.md")
    performance_path = getattr(args, "performance_status", None)
    performance_evidence = getattr(args, "performance_evidence", None)
    performance = (json.loads(performance_path.read_text(encoding="utf-8")) if performance_path is not None else
                   performance_status.not_evaluated(candidate["source_commit"], performance_evidence))
    performance_status.verify(performance, candidate["source_commit"], performance_evidence)
    status_destination = package / "qualification/material-performance-status.json"
    custody.write(status_destination, performance)
    if performance_evidence is not None and performance_evidence.exists():
        shutil.copytree(performance_evidence, package / "qualification/material-performance")
    performance_status.verify(performance, candidate["source_commit"],
                              package / "qualification/material-performance")
    (package / "README.txt").write_text(GUIDE + "\nPerformance disposition: " + performance["disposition"] +
        "\nRead qualification/material-performance-status.json and its retained evidence.\n"
        "A usable graphical evaluator does not imply the performance gate or owner acceptance passed.\n" +
        "\nSource: " + candidate["source_commit"] +
        "\nNative DLL SHA-256: " + candidate["native_sha256"] +
        "\nOriginal qualification: qualification/source-execution and qualification/renaissance-source-execution.\n",
        encoding="utf-8")
    identity["material_renaissance"] = {"mission": "MATERIAL-RENAISSANCE-002", "issue": 807,
        "scenes": list(renaissance.SCENES), "owner_acceptance": "PENDING",
        "material_catalogue_expanded": True, "experimental_gallery": True,
        "predecessor_mission": "MATERIAL-RENAISSANCE-001", "production_promotion": False,
        "performance": performance, "performance_status_sha256": custody.sha(status_destination),
        "profiles_sha256": profiles,
        "presentation_sha256": custody.sha(package / "qualification/material-presentation/presentation.json"),
        "owner_guide_sha256": custody.sha(package / "Owner-evaluation.md"),
        "guide_sha256": custody.sha(package / "README.txt")}
    identity["canonical_defaults_changed"] = True
    identity["files_sha256"] = base.files(package)
    custody.write(path, identity)
    verify(package)
    return package


def verify_archive_execution(evidence: Path, archive: Path, candidate: dict,
                             candidate_digest: str, *, source_execution: Path | None = None) -> dict:
    """Recheck the exact delivered ZIP and its original Windows receipts.

    This is portable read-only verification of prior target-OS execution, not
    another execution claim. The Windows smoke path also verifies the complete
    extracted source/package before producing these receipts.
    """
    with zipfile.ZipFile(archive) as zipped:
        manifest_bytes = zipped.read(base.MANIFEST)
        identity = json.loads(manifest_bytes)
        with zipped.open("Godot_v4.7-stable_win64_console.exe") as stream:
            engine = hashlib.file_digest(stream, "sha256").hexdigest()
        bundled_candidate = zipped.read("qualification/candidate/" + custody.MANIFEST)
    custody.require(hashlib.sha256(bundled_candidate).hexdigest() == candidate_digest and
                    json.loads(bundled_candidate) == candidate and
                    all(identity.get(key) == candidate[key] for key in ("source_commit", "source_tree", "native_sha256")) and
                    identity.get("material_renaissance", {}).get("owner_acceptance") == "PENDING",
                    "Archive candidate or owner disposition differs from the qualified source")
    if source_execution is not None:
        base.verified_execution(source_execution / "audition", candidate, graphical=True,
                                 candidate_digest=candidate_digest, godot_digest=engine,
                                 additional_frames=AUDITION_SCENES)
        renaissance.verify_execution(source_execution / "renaissance", candidate, True, engine)
    base.verify_extracted_execution(evidence / "audition", candidate, archive,
        candidate_digest=candidate_digest, godot_digest=engine, additional_frames=AUDITION_SCENES)
    renaissance.verify_execution(evidence / "renaissance", candidate, True, engine)
    report = json.loads((evidence / "package-execution.json").read_text(encoding="utf-8"))
    custody.require(report.get("schema") == "cybersand.material-renaissance.package-execution" and
        report.get("status") == "passed" and report.get("relocated_zip_executed") is True and
        report.get("source_commit") == identity["source_commit"] and
        report.get("archive_sha256") == custody.sha(archive) and report.get("archive_bytes") == archive.stat().st_size and
        report.get("package_manifest_sha256") == hashlib.sha256(manifest_bytes).hexdigest() and
        report.get("audition_sha256") == custody.sha(evidence / "audition/package-execution.json") and
        report.get("renaissance_sha256") == custody.sha(evidence / "renaissance/execution.json"),
        "Delivered archive, source identity or extracted execution changed")
    return report


def verify_extracted(package: Path, evidence: Path, archive: Path) -> dict:
    verify(package)
    candidate_directory = package / "qualification/candidate"
    candidate = custody.verify(package / "source", candidate_directory, "windows")
    report = verify_archive_execution(evidence, archive, candidate,
                                      custody.sha(candidate_directory / custody.MANIFEST))
    custody.require(report["package_manifest_sha256"] == custody.sha(package / base.MANIFEST),
                    "Pristine evaluator manifest differs from the extracted archive")
    return report


def smoke(package: Path, evidence: Path, archive: Path, *, sealed_archive_sha256: str | None = None) -> dict:
    package, evidence, archive = package.resolve(), evidence.resolve(), archive.resolve()
    custody.require(os.name == "nt", "Extracted qualification requires actual Windows")
    identity = verify(package)
    custody.require(not evidence.exists(), "Choose new immutable package evidence")
    evidence.mkdir(parents=True)
    base.smoke(package, evidence / "audition", archive, additional_frames=AUDITION_SCENES,
               sealed_archive_sha256=sealed_archive_sha256)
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
    p.add_argument("--sealed-archive-sha256")
    for name in ("candidate", "evidence", "archive", "engine", "engine-notices", "vc-runtime", "performance-status", "performance-evidence"):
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
        smoke(a.output, a.evidence, a.archive, sealed_archive_sha256=a.sealed_archive_sha256)
    else:
        verify(a.output)
    print(json.dumps({"status": "passed", "command": a.command}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
