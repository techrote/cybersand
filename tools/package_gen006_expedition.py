#!/usr/bin/env python3
"""Package a current-source Windows GEN006 expedition after graphical qualification.

Application source and the reused native build keep separate, authenticated
identities. This creates an experimental evaluator; extracted execution is a
separate required gate before the ZIP is delivered.
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import sys
import tarfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools/ci"))
import run_windows_godot_regressions as windows
from package_explore001_candidate import stage_generator_profiles, verify_vc_runtime
from package_wave_flow_candidate import archive_environment, omit_regenerated_imports
from package_workbench_landscape_review import DEPENDENCIES

MANIFEST = "evaluation-manifest.json"
SCHEMA = "gen006-post976-expedition-evaluator-v1"
ARCHIVE_INPUTS = (
    "godot", "examples/worldgen", "third_party/godot-runtime.lock.json",
    "third_party/native-toolchain.lock.json", "third_party/rapier-bvh-build.lock.json",
    "third_party/patches/rapier-0.35.1-cooperative-bvh-join.patch",
    "THIRD_PARTY_NOTICES.md", "LICENSE_STATUS.md",
    "docs/operations/persistent-expedition-evaluation.md",
    "docs/operations/persistent-area-ramcache-evaluation.md",
    "docs/operations/persistent-areas-evaluation.md",
    "docs/systems/persistent-area-residency.md",
    "docs/systems/persistent-authored-areas.md",
    "docs/reference/level-saves-and-replay.md",
)
MATERIALIZED = {
    windows.NATIVE, windows.RAPIER, "godot/tools/gentek_reciprocal.exe",
}
LAUNCHERS = {
    "Open CyberSand.cmd": "",
    "Open Workbench.cmd": "--workbench",
    "Open Persistent Areas.cmd": "--persistent-areas",
    "Open Persistent Expedition.cmd": "--persistent-expedition",
}
REQUIRED_CASES = {
    "import", "expedition-clock", "expedition-prediction-ledger",
    "expedition-launcher", "expedition-immutable-validation",
    "world-continuity-expedition-write", "world-continuity-expedition-reopen",
}


def require(ok: bool, message: str) -> None:
    if not ok:
        raise ValueError(message)


def sha(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def write_json(path: Path, value: dict) -> None:
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n", encoding="utf-8")


def git(*args: str) -> bytes:
    return subprocess.check_output(["git", *args], cwd=ROOT, timeout=120)


def identity() -> dict:
    return {"source_commit": git("rev-parse", "HEAD").decode().strip(),
            "source_tree": git("rev-parse", "HEAD^{tree}").decode().strip()}


def safe(name: str) -> Path:
    path = PurePosixPath(name)
    require(bool(name) and not path.is_absolute() and ".." not in path.parts
            and ":" not in name and "\\" not in name and path.as_posix() == name,
            "Unsafe or noncanonical relative path: " + name)
    return Path(*path.parts)


def files(folder: Path) -> dict[str, str]:
    result = {}
    for path in sorted(folder.rglob("*")):
        require(not path.is_symlink(), "Symlink in evaluator: " + str(path))
        if path.is_file() and path != folder / MANIFEST:
            result[path.relative_to(folder).as_posix()] = sha(path)
    return result


def verify_materialized() -> dict:
    result = {}
    for name in sorted(MATERIALIZED):
        pointer = git("show", "HEAD:" + name)
        match = re.fullmatch(rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n", pointer)
        require(match is not None, "Missing canonical committed LFS pointer: " + name)
        path = ROOT / name
        require(path.is_file() and not path.is_symlink()
                and path.stat().st_size == int(match[2]) and sha(path) == match[1].decode(),
                "Materialized payload differs from the source tree: " + name)
        result[name] = {"sha256": match[1].decode(), "size": int(match[2])}
    return result


def verify_qualification(folder: Path, reuse_path: Path, source: dict, runtime: dict) -> tuple[dict, dict]:
    report = json.loads((folder / "qualification.json").read_text(encoding="utf-8"))
    require(report.get("schema") == "gen006-expedition-qualification-v1"
            and report.get("qualification_scope") == "expedition-only"
            and report.get("status") == "passed" and report.get("completed") is True
            and report.get("platform") == "windows" and report.get("graphical") is True
            and report.get("input_custody") == "passed"
            and report.get("local_delta") == [] and report.get("missing_source_inputs") == [],
            "A complete clean-source Windows graphical expedition campaign is required")
    require(all(report.get(key) == value for key, value in source.items()),
            "Qualification application source/tree differs from packaging")
    require(report.get("engine_version") == windows.GODOT_VERSION
            and report.get("engine_sha256") == DEPENDENCIES["Godot_v4.7-stable_win64.exe"]
            and report.get("native_sha256") == runtime["cybersand_runtime"]["sha256"]
            and report.get("rapier_sha256") == runtime["rapier_runtime"]["sha256"],
            "Qualification engine/native/Rapier differs from the delivered runtimes")
    inputs = report.get("source_inputs_sha256", {})
    require(bool(inputs), "Qualification has no source-input ledger")
    for name, digest in inputs.items():
        path = ROOT / safe(name)
        require(path.is_file() and not path.is_symlink()
                and hashlib.sha256(path.read_bytes().replace(b"\r\n", b"\n")).hexdigest() == digest,
                "Qualified source input changed: " + name)
    cases = report.get("results", [])
    labels = [row.get("label") for row in cases]
    require(len(labels) == len(set(labels)) and REQUIRED_CASES <= set(labels)
            and all(row.get("status") == "passed" for row in cases),
            "Qualification cases are incomplete, repeated or failed")
    require(report.get("expedition", {}).get("status") == "passed"
            and report["expedition"].get("graphical") is True,
            "Missing actual graphical seven-area writer/reopener")
    runs = report["expedition"].get("runs", {})
    require(set(runs) == {"write", "reopen"} and runs["write"].get("pid") != runs["reopen"].get("pid")
            and all(row.get("arrival_count", 0) >= 7 and row.get("assertions", 0) > 0 for row in runs.values()),
            "The complete circuit must include an independent-process reopen")
    require(bool(report.get("custody_checks"))
            and all(row.get("unchanged") is True for row in report["custody_checks"]),
            "Source/runtime custody did not remain unchanged")
    evidence = report.get("files_sha256", {})
    require(bool(evidence), "Qualification has no original evidence ledger")
    for name, digest in evidence.items():
        path = folder / safe(name)
        require(path.is_file() and not path.is_symlink() and sha(path) == digest,
                "Qualification evidence changed: " + name)
    reuse = json.loads(reuse_path.read_text(encoding="utf-8"))
    require(reuse.get("schema") == "gen006-retained-runtime-reuse-v1"
            and reuse.get("platform") == "windows" and reuse.get("new_native_build") is False
            and reuse.get("application_source") == source["source_commit"]
            and reuse.get("native_source_commit") == runtime["runtime_source_commit"]
            and reuse.get("native_build_commit") == runtime["runtime_build_commit"]
            and reuse.get("native_source_inputs") == runtime["native_source_inputs"]
            and reuse.get("native_sha256") == runtime["cybersand_runtime"]["sha256"]
            and reuse.get("native_bytes") == runtime["cybersand_runtime"]["size"]
            and reuse.get("provenance_sha256") == runtime["runtime_provenance"]["sha256"]
            and reuse.get("godot_version") == windows.GODOT_VERSION
            and reuse.get("godot_sha256") == report["engine_sha256"],
            "Current application-to-retained-native correspondence was not authenticated")
    return report, reuse


def launcher_text(source: dict, mode: str) -> str:
    require(mode in LAUNCHERS.values(), "Unknown owner launcher mode")
    suffix = " -- " + mode if mode else ""
    return (
        '@echo off\nsetlocal\ncd /d "%~dp0"\n'
        'set "APPDATA=%~dp0userdata\\roaming"\n'
        'set "LOCALAPPDATA=%~dp0userdata\\local"\n'
        'set "XDG_DATA_HOME=%~dp0userdata\\roaming"\n'
        f'set "CYBERSAND_SOURCE_REVISION={source["source_commit"]}"\n'
        '"%~dp0Godot_v4.7-stable_win64_console.exe" --headless --audio-driver Dummy --path "%~dp0godot" --editor --import --quit\n'
        'if errorlevel 1 (\n  if not "%CYBERSAND_EVALUATOR_NONINTERACTIVE%"=="1" pause\n  exit /b 1\n)\n'
        '"%~dp0Godot_v4.7-stable_win64_console.exe" --path "%~dp0godot" %*' + suffix + '\n'
        'set "gen006_exit=%errorlevel%"\n'
        'if not "%gen006_exit%"=="0" if not "%CYBERSAND_EVALUATOR_NONINTERACTIVE%"=="1" pause\n'
        'exit /b %gen006_exit%\n'
    )


def verify(folder: Path, *, pristine: bool = False, expected_source: str | None = None) -> dict:
    record = json.loads((folder / MANIFEST).read_text(encoding="utf-8"))
    require(record.get("schema") == SCHEMA and record.get("draft_hold") is True
            and record.get("godot_version") == windows.GODOT_VERSION, "Wrong expedition evaluator manifest")
    require(expected_source is None or record.get("source_commit") == expected_source, "Wrong evaluator application source")
    ledger = record.get("files_sha256", {})
    require(bool(ledger), "Missing evaluator payload ledger")
    for name, digest in ledger.items():
        path = folder / safe(name)
        require(path.is_file() and not path.is_symlink() and sha(path) == digest, "Original payload changed: " + name)
    required = {"godot/project.godot", "godot/feature_launcher.tscn", "godot/persistent_areas.tscn",
                "godot/persistent_expedition.tscn", "godot/tests/test_persistent_areas_workbench.gd",
                "godot/tests/fixtures/persistent_area_expedition_launcher.gd", "READ-ME.md",
                "vcruntime140.dll", "vc-runtime-provenance.json", *LAUNCHERS, *DEPENDENCIES, *MATERIALIZED}
    require(required <= set(ledger), "Missing required application, test, launcher or runtime input")
    require(not any(Path(name).suffix.lower() in {".so", ".wasm", ".dylib"} for name in ledger),
            "A Windows-only evaluator contains an unrelated platform binary")
    for name, digest in DEPENDENCIES.items():
        require(ledger.get(name) == digest, "Packaged dependency differs from its pin: " + name)
    vc = verify_vc_runtime(folder)
    require(record.get("vc_runtime_sha256") == vc["files_sha256"]["vcruntime140.dll"], "VC runtime custody differs")
    for name, mode in LAUNCHERS.items():
        require((folder / name).read_text(encoding="utf-8") == launcher_text(record, mode), "Owner launcher changed: " + name)
    runtime = record.get("runtime", {})
    for key in ("cybersand_runtime", "rapier_runtime"):
        item = runtime.get(key, {})
        require(item.get("path") in MATERIALIZED and ledger.get(item.get("path")) == item.get("sha256"),
                "Packaged native/Rapier runtime differs from its provenance")
    if pristine:
        require(files(folder) == ledger, "Pristine evaluator contains extra or missing files")
    return record


def build(args: argparse.Namespace) -> dict:
    source = identity()
    require(os.environ.get("GITHUB_SHA", source["source_commit"]) == source["source_commit"], "Wrong checkout")
    runtime = windows.verify_retained_runtime(ROOT)
    materialized = verify_materialized()
    report, reuse = verify_qualification(args.qualification, args.runtime_receipt, source, runtime)
    for name, digest in DEPENDENCIES.items():
        require(sha(args.dependencies / name) == digest, "Pinned dependency changed: " + name)
    vc = verify_vc_runtime(args.dependencies)
    output, archive = args.output.resolve(), args.archive.resolve()
    require(not output.exists() and not archive.exists(), "Use fresh evaluator and archive paths")
    output.mkdir(parents=True)
    blobs = {}
    for row in git("ls-tree", "-rz", "HEAD", "--", *ARCHIVE_INPUTS).split(b"\0"):
        if not row:
            continue
        metadata, name = row.split(b"\t", 1)
        mode, kind, oid = metadata.decode().split()
        require(kind == "blob" and mode in ("100644", "100755"), "Unexpected archive object")
        blobs[name.decode()] = oid
    payload = subprocess.check_output(["git", "archive", "HEAD", "--", *ARCHIVE_INPUTS], cwd=ROOT,
                                      env=archive_environment(), timeout=120)
    originals = {}
    with tarfile.open(fileobj=io.BytesIO(payload)) as members:
        for member in members:
            name = member.name
            if not member.isfile() or name.startswith("godot/.godot/"):
                continue
            if ("/bin/" in name or name == "godot/tools/gentek_reciprocal") and name not in MATERIALIZED:
                continue
            data = (ROOT / name).read_bytes() if name in MATERIALIZED else members.extractfile(member).read()
            require(not data.startswith(b"version https://git-lfs.github.com/spec/v1\n"), "Unmaterialized package asset: " + name)
            if name not in MATERIALIZED:
                require(hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest() == blobs[name],
                        "Archived content differs from the committed source: " + name)
            target = output / safe(name)
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(data)
            originals[name] = blobs[name]
    require(MATERIALIZED <= set(originals), "Incomplete Windows native payload")
    profiles = stage_generator_profiles(output)
    omitted = omit_regenerated_imports(output)
    for name in omitted:
        originals.pop(name, None)
    for name in [*DEPENDENCIES, "vcruntime140.dll", "vc-runtime-provenance.json"]:
        shutil.copyfile(args.dependencies / name, output / name)
    for name, mode in LAUNCHERS.items():
        (output / name).write_text(launcher_text(source, mode), encoding="utf-8", newline="\r\n")
    (output / "READ-ME.md").write_text(
        "# CyberSand — persistent expedition experimental evaluator\n\n"
        "**Draft / HOLD. No mainline or physical owner acceptance is implied.**\n\n"
        f"Application source: `{source['source_commit']}`; tree `{source['source_tree']}`.\n\n"
        "Extract the whole ZIP into a writable directory. Open **Open CyberSand.cmd** and choose "
        "**Persistent expedition**. **Open Persistent Expedition.cmd** is the direct shortcut. "
        "**Open Persistent Areas.cmd** retains the separate legacy three-area route; "
        "**Open Workbench.cmd** opens the ordinary Workbench. Godot, native libraries, reciprocal helper and notices are bundled. "
        "The first launch imports the project. No compiler or Python installation is required to explore.\n\n"
        "Follow **A → B → C → D → E → F → G → A**, with A–C and B–F shortcuts. "
        "Use **Route / field notes** for destinations and material interventions. Pause, paint or erase, resume, "
        "travel and revisit your edits. **Save all areas** waits for a durable checkpoint. "
        "Use **Save & Menu**, close normally and reopen the same evaluator.\n\n"
        "Both profile directories stay under this extraction's `userdata`: legacy `three-areas-v1` and "
        "expedition `seven-area-expedition-v1` are separate. Keep the evaluator and userdata together. "
        "The profile admits actor-free 512×512 Current/FreeMass native continuation. It does not add actor transfer or cross-area fluid flow. "
        "Automatic preparation remains off until enabled in **RAM cache…**; strict saving and the 512 MiB cache budget remain default.\n\n"
        "Read [the owner guide](docs/operations/persistent-expedition-evaluation.md) for exact controls, "
        "repeatable interventions, restart and recovery. Other development tools present in the ordinary Workbench "
        "are not independently qualified by this scoped kit.\n\n"
        "`evaluation-manifest.json` records the current application separately from the retained native build. "
        "`qualification/windows` contains compact original receipts and captures; the complete campaign archive "
        "also retains profile bytes. Hosted graphical execution does not establish owner-machine playfeel.\n",
        encoding="utf-8")
    retained = {}
    evidence_target = output / "qualification/windows"
    evidence_target.mkdir(parents=True)
    for name, digest in report["files_sha256"].items():
        path = safe(name)
        # Retain receipts/logs/screenshots without installing test saves as user data.
        if path.suffix not in {".json", ".log", ".png", ".import"} or any(
                part in {"userdata", "localdata", "profile"} or part.startswith("frozen-") for part in path.parts):
            continue
        destination = evidence_target / path
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(args.qualification / path, destination)
        retained[name] = digest
    shutil.copyfile(args.qualification / "qualification.json", evidence_target / "qualification.json")
    shutil.copyfile(args.runtime_receipt, evidence_target / "retained-runtime-reuse.json")
    record = {"schema": SCHEMA, "draft_hold": True, **source, "godot_version": windows.GODOT_VERSION,
              "runtime": runtime, "native_source_input_count": len(runtime["native_source_inputs"]),
              "new_native_build": False, "materialized_lfs": materialized, "archived_git_blobs": originals,
              "generator_profiles_sha256": profiles, "regenerated_imports_sha256": omitted,
              "vc_runtime_sha256": vc["files_sha256"]["vcruntime140.dll"],
              "profiles": {"legacy": "persistent-areas/three-areas-v1", "expedition": "persistent-areas/seven-area-expedition-v1"},
              "qualification": {"platform": "windows", "graphical": True, "status": "passed",
                  "report_sha256": sha(args.qualification / "qualification.json"),
                  "runtime_reuse_sha256": sha(args.runtime_receipt), "included_evidence_sha256": retained,
                  "scope": "current-source expedition; complete evidence/profile ledger remains in the original CI artifact",
                  "extracted_smoke": "required separately before delivery"},
              "files_sha256": files(output)}
    write_json(output / MANIFEST, record)
    verify(output, pristine=True, expected_source=source["source_commit"])
    require(identity() == source and windows.verify_retained_runtime(ROOT) == runtime, "Source/runtime changed during packaging")
    archive.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(archive, "x", zipfile.ZIP_DEFLATED, compresslevel=6) as bundle:
        for path in sorted(output.rglob("*")):
            if path.is_file():
                bundle.write(path, path.relative_to(output).as_posix())
    archive.with_suffix(archive.suffix + ".sha256").write_text(sha(archive) + "  " + archive.name + "\n", encoding="utf-8")
    write_json(archive.with_suffix(".manifest.json"), record)
    return record


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)
    make = sub.add_parser("build")
    for name in ("dependencies", "qualification", "runtime-receipt", "output", "archive"):
        make.add_argument("--" + name, type=Path, required=True)
    check = sub.add_parser("verify")
    check.add_argument("package", type=Path)
    check.add_argument("--pristine", action="store_true")
    args = parser.parse_args()
    record = build(args) if args.command == "build" else verify(args.package, pristine=args.pristine)
    print(json.dumps({"source_commit": record["source_commit"], "schema": record["schema"], "draft_hold": True}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
