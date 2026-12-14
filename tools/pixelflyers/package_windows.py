#!/usr/bin/env python3
"""Source-bound PixelFlyers owner package, using the retained dependency stager."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import sys
import zipfile
ROOT = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT / "tools"), str(ROOT / "tools/ci")]
from package_explore001_candidate import committed_archive, stage_project_archive, stage_vc_runtime, stage_generator_profiles
from run_windows_godot_regressions import GODOT_SHA512, GODOT_VERSION
from native_candidate_identity import verify as verify_candidate
from native_manifest import verify as verify_native_manifest
MANIFEST = "PIXELFLYERS-MANIFEST.json"
NATIVE = "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"
RAPIER = "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"
NOTICE_HASHES = {"LICENSE.txt":"b0435e3b3e4e55238f05f4b306f30524a1b2e20147810d436eaa554fa6855c80", "COPYRIGHT.txt":"cb1980c88089573bcacd7221d777c689bb8bbd778799f24c27fca0fe5f774d6d"}


def digest(path: Path, algorithm: str = "sha256") -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, algorithm).hexdigest()


def need(condition: bool, message: str) -> None:
    if not condition:
        raise ValueError(message)


def safe_name(name: str) -> PurePosixPath:
    path = PurePosixPath(name)
    need(not path.is_absolute() and path.parts and str(path) == name and ".." not in path.parts, "Unsafe package path")
    for part in path.parts:
        need(not re.search(r'[<>:"|?*\\\x00-\x1f]', part) and not part.endswith((".", " "))
             and not re.fullmatch(r"(?i)(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(?:\..*)?", part), "Windows-incompatible path: " + name)
    return path


def git(*args: str) -> str:
    return subprocess.check_output(["git", *args], cwd=ROOT, text=True, timeout=90).strip()


def json_write(path: Path, data: dict) -> None:
    path.write_text(json.dumps(data, indent=2, sort_keys=True) + "\n", encoding="utf-8")


def verify(directory: Path) -> dict:
    manifest = json.loads((directory / MANIFEST).read_text(encoding="utf-8"))
    need(manifest.get("schema") == "pixelflyers-windows-evaluator-v1", "Unknown package manifest")
    need(re.fullmatch(r"[0-9a-f]{40}", manifest.get("source_commit", "")) is not None, "Invalid source identity")
    need(manifest.get("disposition") == "Draft/HOLD pending owner physical Windows evaluation", "Missing disposition")
    for name, expected in manifest["files_sha256"].items():
        path = directory / safe_name(name)
        need(path.is_file() and digest(path) == expected, "Package file differs: " + name)
    for name in [NATIVE, RAPIER, "Godot_v4.7-stable_win64.exe", "Godot_v4.7-stable_win64_console.exe", "vcruntime140.dll"]:
        need((directory / name).read_bytes().startswith(b"MZ"), "Missing Windows PE dependency: " + name)
    need(digest(directory / NATIVE) == manifest["native"]["sha256"], "Native provenance differs from DLL")
    build = json.loads((directory / "godot/addons/cybersand_native/runtime-provenance.json").read_text(encoding="utf-8"))
    need(build.get("sha256") == manifest["native"]["sha256"] and build.get("source_commit") == manifest["source_commit"]
         and build.get("source_inputs") == manifest["native"]["source_inputs"], "Fresh native build record differs from packaged inputs")
    return manifest


def build(args: argparse.Namespace) -> dict:
    source = git("rev-parse", "HEAD")
    need(source == args.source_sha, "Package source must equal checked-out commit")
    candidate = verify_candidate(ROOT, args.native)
    fresh_native = args.native / "runtime-provenance.json"
    verify_native_manifest(ROOT, "windows", args.native / Path(NATIVE).name,
                           json.loads(fresh_native.read_text(encoding="utf-8")))
    need(candidate["source_commit"] == source, "Native source differs from package source")
    need(digest(args.godot_zip, "sha512") == GODOT_SHA512, "Official Godot checksum mismatch")
    for name, expected in NOTICE_HASHES.items():
        need(digest(args.notices / name) == expected, "Godot notice checksum mismatch")
    need(not args.output.exists(), "Package destination already exists")
    args.output.mkdir(parents=True)
    roots = ["godot", "native/include", "native/src", "examples/worldgen", "third_party", "LICENSE_STATUS.md", "THIRD_PARTY_NOTICES.md", "tools/pixelflyers", "docs/operations/pixelflyers-post976-owner-guide.md", "docs/operations/pixelflyers-post976-atmospheric-recovery-001", "docs/research/pixelflyers/post976-recovery-intake.md"]
    stage_project_archive(committed_archive(roots), args.native, args.output, actor_evaluator=True)
    with zipfile.ZipFile(args.godot_zip) as engine_zip:
        need(engine_zip.testzip() is None, "Official engine ZIP is corrupt")
        for name in engine_zip.namelist():
            path = safe_name(name)
            if name.endswith(".exe"):
                (args.output / path.name).write_bytes(engine_zip.read(name))
    for name in NOTICE_HASHES:
        shutil.copyfile(args.notices / name, args.output / ("GODOT-" + name))
    stage_vc_runtime(args.vc, args.output)
    stage_generator_profiles(args.output)
    json_write(args.output / "NATIVE-CANDIDATE.json", candidate)
    historical = args.output / "godot/addons/cybersand_native/runtime-provenance.json"
    historical.rename(historical.with_name("retained-runtime-provenance.reference.json"))
    shutil.copyfile(fresh_native, historical)
    guide = args.output / "docs/operations/pixelflyers-post976-owner-guide.md"
    need(guide.is_file(), "Owner guide missing")
    shutil.copyfile(guide, args.output / "READ-ME.md")
    for name in ["Launch-PixelFlyers.ps1", "Verify-Package.ps1", "Collect-Diagnostics.ps1"]:
        shutil.copyfile(args.output / "tools/pixelflyers" / name, args.output / name)
    for name, script in [("Start PixelFlyers.cmd", "Launch-PixelFlyers.ps1"), ("Verify Package.cmd", "Verify-Package.ps1"), ("Collect Diagnostics.cmd", "Collect-Diagnostics.ps1")]:
        (args.output / name).write_text('@echo off\r\npowershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0' + script + '"\r\nif errorlevel 1 pause\r\n', encoding="ascii")
    expeditions = [
        ("SKYLINE", "skyline", "pxf_kestrel"),
        ("STRATOS", "stratos", "pxf_helix"),
        ("Canyon Run", "canyon_run", "pxf_kestrel"),
        ("Thermal Frontier", "thermal_frontier", "pxf_zephyr"),
        ("Archipelago", "archipelago", "pxf_pelican"),
        ("Firewatch", "firewatch", "pxf_nimbus"),
        ("Airframe Range", "airframe_range", "pxf_wisp"),
        ("Alpine Soaring", "alpine_soaring", "pxf_zephyr"),
        ("Canyon Descent", "canyon_descent", "pxf_kestrel"),
        ("Thermal Archipelago", "thermal_archipelago", "pxf_pelican"),
        ("Storm Corridor", "storm_corridor", "pxf_stratus"),
        ("Industrial Airlift", "industrial_airlift", "pxf_atlas"),
        ("Mountain Wave", "mountain_wave", "pxf_zephyr"),
    ]
    for label, environment, aircraft in expeditions:
        command = ('@echo off\r\npowershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File '
                   '"%~dp0Launch-PixelFlyers.ps1" -Environment ' + environment + ' -Aircraft ' + aircraft
                   + '\r\nif errorlevel 1 pause\r\n')
        (args.output / ("Start " + label + ".cmd")).write_text(command, encoding="ascii")
    files = {}
    for path in sorted(args.output.rglob("*")):
        if path.is_file():
            relative = path.relative_to(args.output).as_posix()
            safe_name(relative)
            need(not path.read_bytes().startswith(b"version https://git-lfs.github.com/spec/v1"), "Unmaterialized LFS file: " + relative)
            files[relative] = digest(path)
    manifest = {"schema":"pixelflyers-windows-evaluator-v1", "source_commit":source, "source_tree":git("rev-parse", "HEAD^{tree}"), "godot_version":GODOT_VERSION, "native":candidate, "rapier_sha256":digest(ROOT / RAPIER), "files_sha256":files, "disposition":"Draft/HOLD pending owner physical Windows evaluation", "physical_windows_acceptance":False}
    json_write(args.output / MANIFEST, manifest)
    verify(args.output)
    args.archive.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(args.archive, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as package_zip:
        for path in sorted(args.output.rglob("*")):
            if path.is_file():
                package_zip.write(path, path.relative_to(args.output).as_posix())
    with zipfile.ZipFile(args.archive) as package_zip:
        need(package_zip.testzip() is None, "Evaluator ZIP integrity failed")
    json_write(args.archive.with_suffix(".sha256.json"), {"source_commit":source, "archive":args.archive.name, "sha256":digest(args.archive), "size":args.archive.stat().st_size})
    return manifest


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-sha")
    parser.add_argument("--native", type=Path)
    parser.add_argument("--godot-zip", type=Path)
    parser.add_argument("--notices", type=Path)
    parser.add_argument("--vc", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--archive", type=Path)
    parser.add_argument("--verify", action="store_true")
    arguments = parser.parse_args()
    result = verify(arguments.output) if arguments.verify else build(arguments)
    print(json.dumps({"source_commit":result["source_commit"], "files":len(result["files_sha256"]), "disposition":result["disposition"]}))
