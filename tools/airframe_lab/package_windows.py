#!/usr/bin/env python3
"""Build and qualify the private Draft/HOLD Windows airframe evaluator.

Consumes the existing staged project, pinned engine, and signed VC redistributable
stager. This is an application-source evaluator, not a Godot export or release.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import stat
import subprocess
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[2]
SCHEMA = "cybersand-airframe-portable-windows-v1"
FOLDER = "Airframe-Destruction-Lab"
MANIFEST = "package-manifest.json"
VERSION = "4.7.stable.official.5b4e0cb0f"
CPP_PIN = "101ae38034304346a46ea9ea84ae156d3e860496"
MAX_FILES, MAX_BYTES = 4096, 1024 * 1024 * 1024
SUITES = ("native_bridge", "session_codec", "crash_physics", "host_physics")
NOTICES = {
    "Godot-LICENSE.txt": "b0435e3b3e4e55238f05f4b306f30524a1b2e20147810d436eaa554fa6855c80",
    "Godot-COPYRIGHT.txt": "cb1980c88089573bcacd7221d777c689bb8bbd778799f24c27fca0fe5f774d6d",
    "Microsoft-Visual-C-Runtime-LICENSE.docx": "f1e3d56ceb2ad68aae0711b910375009e651ac5530fa0760f0dea6e81e54fae1",
    "Microsoft-Visual-Studio-2022-LICENSE.docx": "9c0cd52b20db9d081854c75bd1b50c75514b8f8cb09c8cad15e89d90b97b5bf3",
}

def need(condition, message):
    if not condition:
        raise ValueError(message)

def sha(path):
    digest = hashlib.sha256()
    with Path(path).open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()

def read_json(path):
    return json.loads(Path(path).read_text(encoding="utf-8-sig"),
                      parse_constant=lambda value: (_ for _ in ()).throw(ValueError(value)))

def write_json(path, value):
    Path(path).write_text(json.dumps(value, indent=2, sort_keys=True, allow_nan=False) + "\n", encoding="utf-8")

def relative(name):
    need(isinstance(name, str) and name and "\\" not in name and ":" not in name, "Unsafe package path")
    path = PurePosixPath(name)
    need(bool(path.parts) and not path.is_absolute() and all(part not in ("", ".", "..") for part in path.parts)
         and str(path) == name, "Unsafe or noncanonical package path: " + name)
    return path

def real_file(path):
    path = Path(path)
    need(path.is_file() and not path.is_symlink(), "Missing or linked file: " + str(path))
    return path

def copy_file(origin, destination):
    real_file(origin)
    destination.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(origin, destination)
    need(sha(origin) == sha(destination), "Copy changed bytes: " + str(origin))

def inventory(folder):
    result = {}
    for path in sorted(folder.rglob("*")):
        need(not path.is_symlink(), "Linked package member: " + str(path))
        if path.is_file() and path != folder / MANIFEST:
            name = path.relative_to(folder).as_posix()
            relative(name)
            result[name] = {"sha256": sha(path), "bytes": path.stat().st_size}
    need(len(result) <= MAX_FILES and sum(v["bytes"] for v in result.values()) <= MAX_BYTES, "Package capacity")
    need(len({name.casefold() for name in result}) == len(result), "Windows path case collision")
    return result

def lock():
    return read_json(ROOT / "third_party/workbench-godot.lock.json")["official_reference"]

def launcher(engine):
    # A synchronous console invocation is intentional: no START or lost child exit code.
    return (
        '@echo off\nsetlocal DisableDelayedExpansion\n'
        f'if not exist "%~dp0{engine["gui"]}" exit /b 3\n'
        f'if not exist "%~dp0{engine["console"]}" exit /b 3\n'
        'if not exist "%~dp0project\\project.godot" exit /b 4\n'
        'set "APPDATA=%~dp0userdata\\roaming"\n'
        'set "LOCALAPPDATA=%~dp0userdata\\local"\n'
        f'"%~dp0{engine["console"]}" --path "%~dp0project" %*\n'
        'set "airframe_exit=%errorlevel%"\nexit /b %airframe_exit%\n'
    )

def verify_vc(directory):
    # Reuse the repository's established checker; staging/signature/licensing is
    # owned by tools/ci/stage_windows_vc_runtime.ps1, not this laboratory.
    sys.path.insert(0, str(ROOT / "tools"))
    from package_explore001_candidate import verify_vc_runtime
    value = verify_vc_runtime(directory)
    need(value.get("kind") == "app-local-microsoft-visual-c-runtime"
         and value.get("architecture") == "x86_64"
         and value.get("authenticode", {}).get("status") == "Valid", "Unsigned or wrong-architecture VC custody")
    for name in ("Microsoft-Visual-C-Runtime-LICENSE.docx", "Microsoft-Visual-Studio-2022-LICENSE.docx"):
        need(sha(directory / name) == NOTICES[name], "Microsoft licence identity: " + name)
    need(value["runtime"]["sha256"] == sha(directory / "vcruntime140.dll"), "VC receipt/runtime mismatch")
    return value

def verify_package(folder, pristine=True):
    value = read_json(folder / MANIFEST)
    need(value.get("schema") == SCHEMA and value.get("disposition") == "Draft/HOLD"
         and value.get("physical_owner_acceptance") is False, "Wrong package disposition/schema")
    expected = value["files"]
    need(isinstance(expected, dict) and 0 < len(expected) <= MAX_FILES, "Invalid package inventory")
    actual = inventory(folder)
    for name, row in expected.items():
        relative(name)
        if not pristine and name.startswith("project/.godot/"):
            continue  # Derived engine cache, never application/native authority.
        need(actual.get(name) == row, "Package member changed or missing: " + name)
    if pristine:
        need(actual == expected, "Pristine package inventory differs")
    else:
        extras = set(actual) - set(expected)
        need(all(n.startswith(("project/.godot/", "userdata/")) for n in extras), "Unexpected files after smoke: " + repr(sorted(extras)))
    engine = value["engine"]
    for kind in ("gui", "console"):
        need(sha(folder / engine[kind]) == engine[kind + "_sha256"], "Engine checksum: " + kind)
    for name, digest in NOTICES.items():
        need(sha(folder / name) == digest, "Notice checksum: " + name)
    verify_vc(folder)
    need((folder / "launch.cmd").read_text(encoding="utf-8") == launcher(engine), "Launcher differs from source")
    need((folder / "project/airframe_lab.tscn").is_file(), "Graphical evaluator is missing")
    stage = read_json(folder / "project/stage-receipt.json")
    need(stage["native"]["binary_sha256"] == value["native_sha256"]
         and stage["native"]["source_commit"] == value["source_commit"], "Native custody differs")
    need(sha(folder / "project/addons/airframe_lab" / stage["native"]["binary"]) == value["native_sha256"], "Native DLL identity")
    return value

def build(args):
    need(os.name == "nt", "Windows evaluator assembly requires the qualified Windows job")
    stage_dir, engine_dir, dependencies = args.stage.resolve(), args.engine_dir.resolve(), args.dependencies.resolve()
    out, archive = args.output.resolve(), args.archive.resolve()
    need(not out.exists() and not archive.exists(), "Preserve evidence: package and ZIP must be new")
    stage = read_json(stage_dir / "stage-receipt.json")
    native = stage["native"]
    need(stage.get("status") == "staged" and not stage.get("tests_only", False)
         and native.get("status") == "built" and native.get("godot_cpp") == CPP_PIN
         and native["binary"].endswith(".dll"), "Expected full Windows staged project")
    current = subprocess.check_output(["git", "-C", str(ROOT), "rev-parse", "HEAD"], text=True, timeout=30).strip()
    need(native["source_commit"] == current, "Native receipt is from another source checkpoint")
    for name, digest in native["source_hashes"].items():
        need(sha(ROOT / relative(name)) == digest, "Native source changed since build: " + name)
    engine = lock()
    need(engine["version"] == VERSION, "Pinned engine version changed")
    for kind in ("gui", "console"):
        need(sha(real_file(engine_dir / engine[kind])) == engine[kind + "_sha256"], "Pinned engine mismatch")
    engine_receipt = read_json(engine_dir / "engine-receipt.json")
    need(engine_receipt.get("version") == VERSION
         and engine_receipt.get("executable_sha256") == engine["console_sha256"]
         and engine_receipt.get("archive_algorithm") == "sha512"
         and engine_receipt.get("archive_digest") == engine["sha512"], "Engine download custody differs")
    campaign = read_json(args.qualification)
    need(campaign.get("status") == "passed" and campaign.get("source_commit") == current
         and campaign.get("native_sha256") == native["binary_sha256"]
         and campaign.get("stage_receipt_sha256") == sha(stage_dir / "stage-receipt.json")
         and campaign.get("engine_sha256") == engine["console_sha256"], "Source Windows campaign is not exact and passing")
    need({row["suite"] for row in campaign["suites"]} == set(SUITES)
         and all(row.get("status") == "passed" and row.get("exit_code") == 0
                 and not row.get("errors") and not row.get("result", {}).get("failures")
                 for row in campaign["suites"]), "All four source Windows suites are required")
    vc = verify_vc(dependencies / "vc")
    for origin, name in ((dependencies / "notices/LICENSE.txt", "Godot-LICENSE.txt"),
                         (dependencies / "notices/COPYRIGHT.txt", "Godot-COPYRIGHT.txt")):
        need(sha(real_file(origin)) == NOTICES[name], "Pinned Godot notice changed")
    out.mkdir(parents=True)
    need(0 < len(stage["files"]) <= MAX_FILES, "Stage file capacity")
    for name, digest in stage["files"].items():
        rel = relative(name)
        if name.startswith(".godot/") and name != ".godot/extension_list.cfg":
            continue
        origin = real_file(stage_dir / rel)
        need(sha(origin) == digest, "Staged bytes changed: " + name)
        copy_file(origin, out / "project" / rel)
    copy_file(stage_dir / "stage-receipt.json", out / "project/stage-receipt.json")
    for kind in ("gui", "console"):
        copy_file(engine_dir / engine[kind], out / engine[kind])
    for name in (*vc["files_sha256"], "vc-runtime-provenance.json"):
        copy_file(dependencies / "vc" / name, out / name)
    for name in ("LICENSE.txt", "COPYRIGHT.txt"):
        copy_file(dependencies / "notices" / name, out / ("Godot-" + name))
    for name in ("LICENSE_STATUS.md", "THIRD_PARTY_NOTICES.md"):
        copy_file(ROOT / name, out / name)
    copy_file(ROOT / "godot/addons/cybersand_native/LICENSE-godot-cpp.md", out / "LICENSE-godot-cpp.md")
    for origin, name in ((engine_dir / "engine-receipt.json", "engine-receipt.json"),
                         (args.qualification, "source-windows-results.json"),
                         (ROOT / "third_party/workbench-godot.lock.json", "workbench-godot.lock.json"),
                         (Path(__file__), "package_windows.py")):
        copy_file(origin, out / "receipts" / name)
    write_json(out / "receipts/build-receipt.json", native)
    (out / "launch.cmd").write_text(launcher(engine), encoding="utf-8", newline="\r\n")
    (out / "README.txt").write_text(
        "PixelFlyers - Airframe Destruction Lab\n\nDraft/HOLD. Private cloud research evaluator; not a release.\n"
        "Extract the entire ZIP into a writable folder and open launch.cmd.\n"
        "The bundled Godot, native laboratory and Rapier runtime require no installation.\n"
        "Select an aircraft and damage case, Run/Pause, Reset, and inspect structure/aerodynamic overlays.\n"
        "Application saves and engine logs stay in the local userdata folder.\n"
        "This planar proxy is not the final PixelFlyers flight model. Cloud tests do not establish owner flight feel.\n"
        "Keep all licence/notices files with this package. Original CyberSand work has no selected public licence.\n"
        "Source checkpoint: " + current + "\n", encoding="utf-8")
    manifest = dict(schema=SCHEMA, disposition="Draft/HOLD", physical_owner_acceptance=False,
                    source_commit=current, native_sha256=native["binary_sha256"], engine=engine,
                    source_stage_sha256=sha(stage_dir / "stage-receipt.json"),
                    source_campaign_sha256=sha(args.qualification),
                    packager_sha256=sha(Path(__file__)), files=inventory(out))
    write_json(out / MANIFEST, manifest)
    verify_package(out)
    archive.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(archive, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as zipped:
        for path in sorted(out.rglob("*")):
            if path.is_file():
                info = zipfile.ZipInfo(FOLDER + "/" + path.relative_to(out).as_posix(), (1980, 1, 1, 0, 0, 0))
                info.compress_type = zipfile.ZIP_DEFLATED
                info.external_attr = (stat.S_IFREG | 0o644) << 16
                with path.open("rb") as original, zipped.open(info, "w") as packed:
                    shutil.copyfileobj(original, packed, 1024 * 1024)
    receipt = dict(schema=SCHEMA, status="assembled", source_commit=current,
                   archive=archive.name, archive_sha256=sha(archive), archive_bytes=archive.stat().st_size,
                   manifest_sha256=sha(out / MANIFEST), payload_files=len(manifest["files"]),
                   native_sha256=native["binary_sha256"], physical_owner_acceptance=False)
    write_json(archive.with_suffix(".receipt.json"), receipt)
    print("AIRFRAME_PORTABLE_BUILD_RESULT=" + json.dumps(receipt))

def launch(folder, arguments, logs, label, timeout=180):
    # Explicit cmd.exe command string keeps a quoted batch path with spaces as
    # one command. Arguments below are authored test literals, never user input.
    comspec = os.environ.get("COMSPEC", r"C:\Windows\System32\cmd.exe")
    command = subprocess.list2cmdline([str(folder / "launch.cmd"), *arguments])
    complete = subprocess.list2cmdline([comspec]) + ' /d /s /c "' + command + '"'
    result = subprocess.run(complete, cwd=logs, capture_output=True, text=True, timeout=timeout)
    text = result.stdout + result.stderr
    (logs / (label + ".log")).write_text(text, encoding="utf-8")
    return result.returncode, text

def qualify(args):
    need(os.name == "nt", "Launcher qualification requires actual Windows")
    archive, receipt_path = args.archive.resolve(), args.receipt.resolve()
    target, logs = args.extraction.resolve(), args.output.resolve()
    need(not target.exists() and " " in str(target), "Use a fresh extraction directory containing spaces")
    need(not logs.exists(), "Preserve evidence: qualification output must be new")
    logs.mkdir(parents=True)
    report = dict(schema=SCHEMA, status="failed", physical_owner_acceptance=False, probes=[], suites=[])
    try:
        receipt = read_json(receipt_path)
        need(receipt.get("schema") == SCHEMA and receipt.get("archive_sha256") == sha(archive), "ZIP receipt mismatch")
        target.mkdir(parents=True)
        with zipfile.ZipFile(archive) as zipped:
            members = zipped.infolist()
            need(len(members) <= MAX_FILES + 1 and sum(m.file_size for m in members) <= MAX_BYTES, "ZIP capacity")
            names = set()
            for member in members:
                rel = relative(member.filename)
                need(rel.parts[0] == FOLDER and len(rel.parts) > 1
                     and not member.is_dir() and not stat.S_ISLNK(member.external_attr >> 16)
                     and member.filename.casefold() not in names, "Invalid ZIP member")
                names.add(member.filename.casefold())
                destination = target / rel
                destination.parent.mkdir(parents=True, exist_ok=True)
                with zipped.open(member) as source, destination.open("wb") as sink:
                    shutil.copyfileobj(source, sink)
        folder = target / FOLDER
        need(sha(folder / MANIFEST) == receipt["manifest_sha256"], "Extracted manifest differs")
        manifest = verify_package(folder)
        report.update(source_commit=manifest["source_commit"], archive_sha256=receipt["archive_sha256"],
                      manifest_sha256=receipt["manifest_sha256"], native_sha256=manifest["native_sha256"],
                      extraction=str(folder), pristine_verified=True)
        for kind in ("console", "gui"):
            executable = folder / manifest["engine"][kind]
            held = logs / (kind + "-temporarily-held.exe")
            executable.rename(held)
            try:
                code, output = launch(folder, ["--headless", "--quit"], logs, "missing-" + kind)
                need(code == 3, "Missing " + kind + " must refuse with exit 3")
                report["probes"].append(dict(case="missing-" + kind, exit_code=code, passed=True))
            finally:
                held.rename(executable)
        probe = folder / "project/tests/airframe_lab/package_exit_probe.gd"
        need(not probe.exists(), "Probe would overwrite authored source")
        probe.write_text('extends SceneTree\nfunc _initialize() -> void:\n\tprint("AIRFRAME_PACKAGE_EXIT=37")\n\tquit(37)\n', encoding="utf-8")
        try:
            code, output = launch(folder, ["--headless", "--script", "res://tests/airframe_lab/package_exit_probe.gd"], logs, "nonzero-exit")
            need(code == 37 and "AIRFRAME_PACKAGE_EXIT=37" in output, "Launcher lost actual engine nonzero exit")
            report["probes"].append(dict(case="nonzero-exit", exit_code=code, passed=True))
        finally:
            probe.unlink()
            probe.with_suffix(".gd.uid").unlink(missing_ok=True)
        for suite in SUITES:
            code, output = launch(folder, ["--headless", "--script", "res://tests/airframe_lab/test_" + suite + ".gd"], logs, suite)
            prefix = "AIRFRAME_" + suite.upper() + "_RESULT="
            found = [line[len(prefix):] for line in output.splitlines() if line.startswith(prefix)]
            errors = [line for line in output.splitlines() if re.match(r"^(SCRIPT ERROR:|ERROR:|FATAL:)", line.strip())]
            row = dict(suite=suite, exit_code=code, errors=errors, passed=False)
            report["suites"].append(row)
            need(code == 0 and len(found) == 1 and not errors, "Extracted suite failed: " + suite)
            result = json.loads(found[0], parse_constant=lambda value: (_ for _ in ()).throw(ValueError(value)))
            need(result.get("passed") is True and not result.get("failures"), "Nonaffirmative extracted result: " + suite)
            row.update(passed=True, result=result)
        code, output = launch(folder, ["--headless", "--quit-after", "20"], logs, "ordinary-evaluator")
        need(code == 0 and not re.search(r"^(?:SCRIPT ERROR:|ERROR:|FATAL:)", output, re.M), "Ordinary extracted scene failed")
        need("Rapier2D" in output, "Ordinary scene did not identify Rapier")
        report["probes"].append(dict(case="ordinary-evaluator", exit_code=code, passed=True))
        verify_package(folder, pristine=False)
        need(sha(archive) == receipt["archive_sha256"], "Smoke changed original archive")
        report.update(status="passed", immutable_payload_verified_after_smoke=True)
    except (ValueError, OSError, subprocess.SubprocessError, KeyError, TypeError, zipfile.BadZipFile) as error:
        report["error"] = str(error)
    write_json(logs / "results.json", report)
    print("AIRFRAME_PORTABLE_QUALIFICATION_RESULT=" + json.dumps(report, allow_nan=False))
    return 0 if report["status"] == "passed" else 1

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    assembly = commands.add_parser("build")
    for name in ("stage", "engine-dir", "dependencies", "qualification", "output", "archive"):
        assembly.add_argument("--" + name, type=Path, required=True)
    extraction = commands.add_parser("qualify")
    for name in ("archive", "receipt", "extraction", "output"):
        extraction.add_argument("--" + name, type=Path, required=True)
    inspection = commands.add_parser("verify")
    inspection.add_argument("--directory", type=Path, required=True)
    args = parser.parse_args()
    if args.command == "build":
        build(args)
    elif args.command == "qualify":
        raise SystemExit(qualify(args))
    else:
        value = verify_package(args.directory.resolve())
        print(json.dumps(dict(status="verified", source_commit=value["source_commit"])))

if __name__ == "__main__":
    main()
