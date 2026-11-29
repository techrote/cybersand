#!/usr/bin/env python3
"""New source-matched Windows evaluator, reusing the accepted portable tool stack."""
from __future__ import annotations
import argparse
import hashlib
import importlib.util
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import stat
import subprocess
import sys
import zipfile
import common as c
import benchmark
import qualification

sys.path[:0] = [str(c.ROOT / "tools/ci"), str(c.ROOT / "tools")]
import ramcache_strata_lab_package as lab
from package_wave_flow_candidate import omit_regenerated_imports

spec = importlib.util.spec_from_file_location("wb_original_engine_packager", c.ROOT / "tools/pubpres_playability_windows/package_windows.py")
engine_package = importlib.util.module_from_spec(spec)
spec.loader.exec_module(engine_package)

MANIFEST = "WB-ERGONOMICS-EVALUATOR.json"
SCHEMA = "wb-ergonomics-windows-evaluator-v1"
MAX_FILES = 100000
MAX_EXPANDED = 4 * 1024**3
MAX_MEMBER = 1024**3
COMMANDS = {"Open Workbench.cmd": "ordinary", "Open Water 512.cmd": "water512",
            "Open Actor Workshop.cmd": "workshop", "Open Persistent Areas.cmd": "persistent",
            "Open Diagnostics.cmd": "diagnostics", "Open Blueprint Inspection.cmd": "blueprint"}


def safe(name):
    c.need(isinstance(name, str) and name and len(name) <= 1024, "Invalid package path")
    path = PurePosixPath(name)
    c.need(not path.is_absolute() and path.as_posix() == name and all(p not in ("", ".", "..") for p in name.split("/")),
           "Noncanonical package path")
    for part in path.parts:
        c.need(not re.search(r'[<>:"|?*\\\x00-\x1f]', part) and not part.endswith((".", " ")) and
               not re.fullmatch(r"(?i)(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(?:\..*)?", part), "Unsafe Windows filename")
    return path


def command(scene=None, verify=False):
    c.need(scene in COMMANDS.values() or scene is None, "Unknown launcher scene")
    extra = "" if scene is None else " --scene " + scene
    return ("@echo off\r\nsetlocal\r\n"
            'set "PYTHONHOME="\r\nset "PYTHONPATH="\r\nset "PYTHONNOUSERSITE=1"\r\n'
            'set "PATH=%~dp0dependencies\\python;%~dp0dependencies\\git\\cmd;'
            '%~dp0dependencies\\git\\ucrt64\\bin;%~dp0dependencies\\git\\mingw64\\bin;'
            '%~dp0dependencies\\cxx\\bin;%SystemRoot%\\System32;%SystemRoot%"\r\n'
            'set "CYBERSAND_LAB_CXX=%~dp0dependencies\\cxx\\bin\\g++.exe"\r\n'
            '"%~dp0dependencies\\python\\python.exe" "%~dp0source\\tools\\wb_ergonomics\\launcher.py" '
            + ("verify" if verify else "open") + ' --package "%~dp0."' + extra + ' %*\r\n'
            'set "result=%errorlevel%"\r\n'
            'if not "%result%"=="0" if /i not "%~1"=="--hosted-smoke" pause\r\n'
            'exit /b %result%\r\n').encode("ascii")


def file_map(folder):
    result = {}
    for path in sorted(folder.rglob("*")):
        c.need(not path.is_symlink(), "Linked payload is not portable")
        if path.is_file():
            name = path.relative_to(folder).as_posix()
            if name in (MANIFEST, MANIFEST + ".sha256"):
                continue
            safe(name)
            result[name] = c.digest(path)
    c.need(len(result) <= MAX_FILES and len(result) == len({name.casefold() for name in result}), "Ambiguous/oversized inventory")
    return result


def read_manifest(folder):
    record = json.loads((folder / MANIFEST).read_bytes())
    c.need(record.get("schema") == SCHEMA and record.get("mission") == c.MISSION and record.get("accepted_main") == c.BASE,
           "Unknown or foreign evaluator")
    c.need(record.get("physical_owner_evaluated") is False and record.get("merge_authorized") is False,
           "Changed Draft/HOLD disposition")
    c.need((folder / (MANIFEST + ".sha256")).read_text(encoding="ascii") == c.digest(folder / MANIFEST) + "  " + MANIFEST + "\n",
           "Manifest checksum differs")
    return record


def owner_guide(source, guide):
    """Preserve useful relative documentation links in the root README copy."""
    def link(match):
        target, anchor = match.group(1), match.group(2) or ""
        if ":" in target or target.startswith(("/", "#")):
            return match.group(0)
        relative = (guide.parent / target).resolve().relative_to(source.resolve())
        return "](source/" + relative.as_posix() + anchor + ")"
    return re.sub(r"\]\(([^)#]+)(#[^)]*)?\)", link, guide.read_text(encoding="utf-8"))


def verify(folder, *, pristine=False, execute_tools=False):
    folder = folder.resolve(strict=True)
    record = read_manifest(folder)
    expected = record.get("files_sha256", {})
    c.need(expected and len(expected) == record.get("file_count") and len(expected) <= MAX_FILES, "Missing bounded inventory")
    for name, wanted in expected.items():
        path = folder / safe(name)
        c.need(path.is_file() and not path.is_symlink() and c.digest(path) == wanted, "Changed evaluator payload: " + name)
    c.need(sum((folder / name).stat().st_size for name in expected) == record["expanded_bytes"] <= MAX_EXPANDED,
           "Expanded payload identity changed")
    if pristine:
        c.need(file_map(folder) == expected, "Unexpected pristine files")
    for name, scene in COMMANDS.items():
        c.need((folder / name).read_bytes() == command(scene), "Changed launcher")
    c.need((folder / "Verify Evaluator.cmd").read_bytes() == command(verify=True), "Changed verification command")
    lab.verify_dependencies(folder / "dependencies", record["offline_authoring"], execute=execute_tools)
    source = folder / "source"
    lab.verify_source(source, record["source_repository"], expected_source=record["source_commit"],
                      expected_tree=record["source_tree"], materialized_lfs=record["materialized_lfs"],
                      omitted_files=record["omitted_regenerated_imports"])
    c.need(c.runtime(source, "windows") == record["retained_runtimes"], "Original native/runtime manifest drift")
    c.git(source, "merge-base", "--is-ancestor", c.BASE, record["source_commit"])
    c.need(record["engine"]["version"] == c.VERSION and record["engine"]["archive_sha512"] == engine_package.GODOT_SHA512,
           "Wrong pinned engine")
    for name, wanted in engine_package.GODOT_EXECUTABLE_SHA256.items():
        c.need(c.digest(folder / name) == wanted, "Engine executable differs")
        engine_package.pe_x64(folder / name)
    return record


def build(args):
    c.need(os.name == "nt", "Build the complete portable tools on Windows")
    source = args.source.resolve()
    c.need(source == c.ROOT.resolve(), "Run the packager from its identified source")
    who = c.identity(source)
    c.git(source, "merge-base", "--is-ancestor", c.BASE, "HEAD")
    c.need(not c.git(source, "diff", "--name-only", "HEAD").strip(), "Tracked source must be clean before packaging")
    runtime = c.runtime(source, "windows")
    # Re-execute the original source result reader, with all registered cases.
    gate = qualification.verify(source, args.engine.resolve(), args.qualification.resolve())
    c.need(gate["platform"] == "windows" and gate["scope"] == "source", "Wrong source qualification role")
    measured = benchmark.verify(args.benchmark.resolve())
    registered = measured["registration"]
    c.need(measured["functional_status"] == "pass" and not registered["development_smoke"]
           and not registered["blueprint_pilot"] and registered["source"] == who
           and registered["engine"]["sha256"] == c.digest(args.engine)
           and registered["runtime"] == runtime, "Matched observation is incomplete or identifies another source/runtime")
    folder, archive = args.output.resolve(), args.archive.resolve()
    c.need(not folder.exists() and not archive.exists() and not folder.is_relative_to(source)
           and not archive.is_relative_to(folder), "Choose fresh external package destinations")
    folder.mkdir(parents=True)
    repository = lab.stage_source(source, who["source_commit"], folder / "source")
    materialized = {}
    for name in sorted(lab.WINDOWS_LFS):
        pointer = c.LFS.fullmatch(c.git(source, "show", "HEAD:" + name))
        c.need(pointer is not None, "Canonical Windows LFS pointer required")
        expected = {"sha256": pointer[1].decode(), "size": int(pointer[2])}
        c.need(c.digest(source / name) == expected["sha256"] and (source / name).stat().st_size == expected["size"],
               "Missing Windows runtime/dependency materialization: " + name)
        shutil.copyfile(source / name, folder / "source" / name)
        materialized[name] = expected
    omitted = omit_regenerated_imports(folder / "source")
    dependencies = lab.stage_dependencies(folder / "dependencies", python_root=Path(sys.base_prefix))
    engine = engine_package.stage_dependencies(folder, args.godot_zip, args.vc_runtime, args.notices)
    shutil.copyfile(folder / "vcruntime140.dll", folder / "source/godot/addons/cybersand_native/bin/vcruntime140.dll")
    for name, scene in COMMANDS.items():
        (folder / name).write_bytes(command(scene))
    (folder / "Verify Evaluator.cmd").write_bytes(command(verify=True))
    guide = source / "docs/operations/workbench-ergonomics-evaluation.md"
    c.need(guide.is_file(), "Owner route must accompany the evaluator")
    (folder / "READ-ME.md").write_text(owner_guide(source, guide), encoding="utf-8")
    shots = folder / "Screenshots"
    shots.mkdir()
    for location in (source / "docs/images/wb-ergonomics", args.qualification / "workspace-layout", args.qualification / "professional-workspace", args.qualification / "netgraph-modes", args.qualification / "netgraph"):
        if location.is_dir():
            for path in location.glob("*.png"):
                prefix = "professional-" if location.name == "professional-workspace" else ""
                target = shots / (prefix + path.name)
                c.need(not target.exists(), "Duplicate screenshot name")
                shutil.copyfile(path, target)
    c.write_json(folder / "qualification/source-windows.json", gate)
    measurements = folder / "qualification/netgraph-matched"
    measurements.mkdir(parents=True)
    for name in ("registration.json", "campaign.json", "summary.json", "summary.md"):
        shutil.copyfile(args.benchmark / name, measurements / name)
    for arm in measured["arms"]:
        original = args.benchmark / arm["id"]
        receipt = json.loads((original / "receipt.json").read_bytes())
        target = measurements / arm["id"]
        target.mkdir()
        for name in ("receipt.json", *receipt["files"]):
            shutil.copyfile(original / name, target / name)
    c.need(benchmark.verify(measurements)["functional_status"] == "pass", "Copied original matched evidence differs")
    record = {"schema": SCHEMA, "mission": c.MISSION, **who, "accepted_main": c.BASE,
              "source_repository": repository, "materialized_lfs": materialized,
              "omitted_regenerated_imports": omitted, "retained_runtimes": runtime,
              "engine": engine, "offline_authoring": dependencies,
              "source_qualification_sha256": c.digest(args.qualification / "qualification.json"),
              "matched_observation_registration_sha256": measured["registration_sha256"],
              "independent_extracted_execution": "pending separate Windows job",
              "physical_owner_evaluated": False, "merge_authorized": False}
    record["files_sha256"] = file_map(folder)
    record["file_count"] = len(record["files_sha256"])
    record["expanded_bytes"] = sum((folder / name).stat().st_size for name in record["files_sha256"])
    c.need(record["expanded_bytes"] <= MAX_EXPANDED, "Portable evaluator exceeds 4GiB expanded bound")
    c.write_json(folder / MANIFEST, record)
    (folder / (MANIFEST + ".sha256")).write_text(c.digest(folder / MANIFEST) + "  " + MANIFEST + "\n", encoding="ascii")
    verify(folder, pristine=True, execute_tools=True)
    archive.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(archive, "x", zipfile.ZIP_DEFLATED, compresslevel=6, allowZip64=True) as bundle:
        for name in sorted([*record["files_sha256"], MANIFEST, MANIFEST + ".sha256"]):
            bundle.write(folder / name, name)
    with zipfile.ZipFile(archive) as bundle:
        c.need(bundle.testzip() is None, "Archive CRC failed")
    receipt = {"schema": SCHEMA, **who, "archive_sha256": c.digest(archive), "archive_bytes": archive.stat().st_size,
               "manifest_sha256": c.digest(folder / MANIFEST), "expanded_bytes": record["expanded_bytes"],
               "independent_extracted_execution": "pending", "physical_owner_evaluated": False}
    c.write_json(Path(str(archive) + ".json"), receipt)
    Path(str(archive) + ".sha256").write_text(receipt["archive_sha256"] + "  " + archive.name + "\n", encoding="ascii")
    if os.environ.get("GITHUB_OUTPUT"):
        with open(os.environ["GITHUB_OUTPUT"], "a", encoding="utf-8") as stream:
            for key in ("archive_sha256", "archive_bytes", "manifest_sha256"):
                stream.write(key + "=" + str(receipt[key]) + "\n")
    print(json.dumps(receipt), flush=True)
    return receipt


def extract(archive, destination, expected):
    c.need(c.digest(archive) == expected, "Archive SHA-256 differs from producer")
    c.need(not destination.exists(), "Use a fresh extraction directory")
    names, total = set(), 0
    with zipfile.ZipFile(archive) as bundle:
        c.need(len(bundle.infolist()) <= MAX_FILES + 2, "Too many archive members")
        for entry in bundle.infolist():
            c.need(entry.orig_filename == entry.filename, "Noncanonical ZIP entry")
            name = entry.filename
            safe(name)
            c.need(name.casefold() not in names and not entry.is_dir() and not stat.S_ISLNK(entry.external_attr >> 16),
                   "Ambiguous/linked ZIP entry")
            c.need(entry.file_size <= MAX_MEMBER, "Oversized ZIP member")
            names.add(name.casefold())
            total += entry.file_size
        c.need(total <= MAX_EXPANDED and bundle.testzip() is None, "Invalid/oversized archive")
        destination.mkdir(parents=True)
        for entry in bundle.infolist():
            path = destination / safe(entry.filename)
            path.parent.mkdir(parents=True, exist_ok=True)
            with bundle.open(entry) as source, path.open("xb") as target:
                shutil.copyfileobj(source, target, 1024 * 1024)
    return read_manifest(destination)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="action", required=True)
    build_parser = sub.add_parser("build")
    for name in ("source", "engine", "godot-zip", "vc-runtime", "notices", "qualification", "benchmark", "output", "archive"):
        build_parser.add_argument("--" + name, type=Path, required=True)
    verify_parser = sub.add_parser("verify")
    verify_parser.add_argument("--package", type=Path, required=True)
    verify_parser.add_argument("--pristine", action="store_true")
    unpack = sub.add_parser("extract")
    for name in ("archive", "destination"):
        unpack.add_argument("--" + name, type=Path, required=True)
    unpack.add_argument("--sha256", required=True)
    args = parser.parse_args()
    if args.action == "build":
        build(args)
    elif args.action == "verify":
        verify(args.package, pristine=args.pristine, execute_tools=os.name == "nt")
    else:
        extract(args.archive, args.destination, args.sha256)


if __name__ == "__main__":
    main()
