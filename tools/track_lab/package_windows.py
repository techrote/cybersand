#!/usr/bin/env python3
"""Build and execute the actual portable Windows source-project launcher."""
from __future__ import annotations
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import zipfile
import runtime as rt

NOTICES = {
    "LICENSE.txt": "b0435e3b3e4e55238f05f4b306f30524a1b2e20147810d436eaa554fa6855c80",
    "COPYRIGHT.txt": "cb1980c88089573bcacd7221d777c689bb8bbd778799f24c27fca0fe5f774d6d",
}
MS_LICENSES = [
    ("https://visualstudio.microsoft.com/wp-content/uploads/2021/09/Visual-C-Runtime-2015-2022-License-1.docx",
     "Visual-C-Runtime.docx", 39644, "f1e3d56ceb2ad68aae0711b910375009e651ac5530fa0760f0dea6e81e54fae1"),
    ("https://visualstudio.microsoft.com/wp-content/uploads/2021/11/Visual-Studio-2022-Enterprise-Professional-License-EN.docx",
     "Visual-Studio.docx", 63513, "9c0cd52b20db9d081854c75bd1b50c75514b8f8cb09c8cad15e89d90b97b5bf3"),
]
CMD = '@echo off\r\nsetlocal\r\nset "PSModulePath="\r\npowershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Launch-Track-Lab.ps1" %*\r\nexit /b %errorlevel%\r\n'
README = """CyberSand TRACK-LAB-001 -- research / Draft-HOLD
================================================
Extract the complete ZIP into a writable folder, then double-click
Launch-Track-Lab.cmd. Python, a source checkout and installed Godot are not
required. The included pinned Godot 4.7 runtime imports this sparse project on
first launch. Keep every packaged file together.

Choose raycast, physical wheels, bogie, continuous footprint or articulated
reference in the evaluator. The chassis, authored ground and recorded controls
are shared. Pause, reset and single-step are available. This is a locomotion
laboratory, not the PixelTanks integration.

A graphical run on a hosted cloud machine does not qualify physical owner feel.
The side-profile experiment does not combine yaw with vertical terrain response;
the separate planar experiment records eight actual Rapier steering maneuvers.

The launcher checks the package manifest and every listed file before opening
Godot. If a file is missing or changed, extract a fresh copy. This protects
against accidental package corruption; it is not an external signing service.
Runtime logs are written in logs/. No machine-wide installation is performed.

The package includes runtime licenses and provenance. Do not merge or promote
this research branch automatically. The source commit and runtime hashes are
recorded in package-manifest.json. Hosted raw experimental reports are separate
artifacts; incomplete terrain traversal remains useful negative evidence.
"""


def build_and_qualify(project, engine_dir, staged, identity, engine_identity, work, output, destination):
    if sys.platform != "win32":
        raise RuntimeError("Windows package qualification requires actual Windows")
    from qualify import marker, finite_json, png_dimensions
    name = "CyberSand-TrackLab-" + identity["source_sha"][:12]
    package = work / name
    package.mkdir()
    shutil.copytree(project, package / "project",
                    ignore=shutil.ignore_patterns(".godot", "*.uid", "*.import"))
    for relative in rt.BOOTSTRAP:
        target = package / "project" / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(project / relative, target)
    if rt.project_hashes(package / "project") != staged["files_sha256"]:
        raise RuntimeError("Packaged project differs from the tested sparse project")
    for filename, digest in engine_identity["files_sha256"].items():
        if rt.sha256(engine_dir / filename) != digest:
            raise RuntimeError("Engine changed before packaging")
        shutil.copyfile(engine_dir / filename, package / filename)
    for filename, digest in NOTICES.items():
        rt.download("https://raw.githubusercontent.com/godotengine/godot/5b4e0cb0f/" + filename,
                    package / ("Godot-" + filename), digest)
    for filename in ["THIRD_PARTY_NOTICES.md", "LICENSE_STATUS.md"]:
        shutil.copyfile(rt.ROOT / filename, package / filename)
    licenses = work / "microsoft-licenses"
    licenses.mkdir()
    for url, filename, size, digest in MS_LICENSES:
        rt.download(url, licenses / filename, digest, size=size)
    vc = work / "vc-runtime"
    rt.run(["powershell.exe", "-NoLogo", "-NoProfile", "-ExecutionPolicy", "Bypass",
            "-File", str(rt.ROOT / "tools/ci/stage_windows_vc_runtime.ps1"),
            "-Output", str(vc), "-License", str(licenses / MS_LICENSES[0][1]),
            "-DeveloperLicense", str(licenses / MS_LICENSES[1][1])],
           cwd=work, log=output / "stage-vc-runtime.log",
           env={"GITHUB_SHA": identity["source_sha"]}, drop_env=("PSModulePath",),
           seconds=rt.allowance("operation_seconds"))
    vc_record = json.loads((vc / "vc-runtime-provenance.json").read_text(encoding="utf-8"))
    if vc_record["authenticode"]["status"] != "Valid" or "Microsoft Corporation" not in vc_record["authenticode"]["signer_subject"]:
        raise RuntimeError("VC runtime lacks the required verified Microsoft signature")
    for filename, digest in vc_record["files_sha256"].items():
        if rt.sha256(vc / filename) != digest:
            raise RuntimeError("VC staging identity changed: " + filename)
    for source in vc.iterdir():
        if source.is_file():
            shutil.copyfile(source, package / source.name)
    (package / "Launch-Track-Lab.cmd").write_bytes(CMD.encode("ascii"))
    (package / "README.txt").write_text(README, encoding="utf-8")
    rt.write_json(package / "source-manifest.json", identity)
    rt.write_json(package / "project-manifest.json", staged)
    manifest = {"schema": 1, "source_sha": identity["source_sha"], "engine": engine_identity,
        "platform": "windows x86_64", "kind": "portable sparse source-project evaluator",
        "physical_owner_accepted": False, "native_game_extension": False,
        "files_sha256": {p.relative_to(package).as_posix(): rt.sha256(p)
                         for p in sorted(package.rglob("*")) if p.is_file()},
        "integrity_scope": "payload and manifest; ZIP receipt also hashes generated launcher"}
    rt.write_json(package / "package-manifest.json", manifest)
    manifest_hash = rt.sha256(package / "package-manifest.json")
    launcher = (rt.ROOT / "tools/track_lab/Launch-Track-Lab.ps1").read_text(encoding="utf-8")
    launcher = launcher.replace("__MANIFEST_SHA256__", manifest_hash).replace(
        "__SOURCE_SHA__", identity["source_sha"]).replace("__ENGINE_VERSION__", engine_identity["version"])
    (package / "Launch-Track-Lab.ps1").write_text(launcher, encoding="utf-8")
    archive = work / (name + ".zip")
    with zipfile.ZipFile(archive, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as bundle:
        for item in sorted(package.rglob("*")):
            if item.is_file():
                bundle.write(item, name + "/" + item.relative_to(package).as_posix())
    fresh_parent = work / "Fresh extraction with spaces"
    with zipfile.ZipFile(archive) as bundle:
        if bundle.testzip() is not None:
            raise RuntimeError("Portable ZIP CRC failure")
        bundle.extractall(fresh_parent)
    fresh = fresh_parent / name
    unrelated = work / "Unrelated working directory"
    unrelated.mkdir()
    checks = []
    receipt = {"schema": 1, "source_sha": identity["source_sha"], "platform": sys.platform,
               "status": "running", "checks": checks, "manifest_sha256": manifest_hash,
               "launcher_sha256": rt.sha256(fresh / "Launch-Track-Lab.ps1"),
               "working_directory": str(unrelated), "fresh_extraction": str(fresh)}

    def invoke(label, arguments, expected=0, scan=True):
        command = 'cmd.exe /d /s /c "' + subprocess.list2cmdline(
            [str(fresh / "Launch-Track-Lab.cmd"), *arguments]) + '"'
        log = output / ("package-" + label + ".log")
        process = rt.run(command, cwd=unrelated, log=log,
                         seconds=rt.allowance("graphical_case_seconds"),
                         expected=expected, scan=scan)
        text = log.read_text(encoding="utf-8", errors="replace")
        if expected == 0 and "TRACK_LAB_PACKAGE_VERIFIED " not in text:
            raise RuntimeError("Actual generated launcher did not verify its package")
        checks.append({"name": label, "expected_exit": expected, "process": process})
        rt.write_json(output / "package-qualification.json", receipt)
        return log, text
    try:
        invoke("verify", ["-VerifyOnly"])
        smoke = output / "package-smoke.json"
        log, _ = invoke("headless", ["-HeadlessSmoke", "-Architecture", "wheels", "-Output", str(smoke)])
        terminal = marker(log, "TRACK_LAB_COMPLETE")
        raw = finite_json(smoke.read_text(encoding="utf-8"))
        if terminal.get("cases") != 1 or terminal.get("failures") != [] or raw.get("source_sha") != identity["source_sha"]:
            raise RuntimeError("Fresh launcher did not execute one source-bound smoke case")
        if raw.get("failures") or len(raw.get("results", [])) != 1 or raw["results"][0].get("fault"):
            raise RuntimeError("Fresh launcher smoke failed")
        png = output / "package-evaluator.png"
        log, _ = invoke("graphics", ["-Capture", str(png), "-Architecture", "wheels", "-Course", "bumps"])
        terminal = marker(log, "TRACK_LAB_CAPTURE")
        if terminal.get("error") != 0 or terminal.get("script_ticks", 0) < 240:
            raise RuntimeError("Fresh launcher did not complete native graphical capture")
        receipt["capture"] = {"path": png.name, "dimensions": png_dimensions(png), "sha256": rt.sha256(png)}
        negatives = [
            ("corrupt-source", fresh / "project/track_lab/models/wheel_track.gd", "hash mismatch"),
            ("missing-rapier", fresh / "project" / rt.RAPIER["windows"][0].replace("bin/", "addons/godot-rapier2d/bin/", 1), "Missing package file"),
            ("corrupt-manifest", fresh / "package-manifest.json", "manifest hash mismatch"),
        ]
        for label, path, reason in negatives:
            original = path.read_bytes()
            try:
                if label == "missing-rapier":
                    path.unlink()
                else:
                    path.write_bytes(original + b"\ncorruption qualification specimen\n")
                _, text = invoke(label, ["-HeadlessSmoke"], expected=2, scan=False)
                if reason not in text or "TRACK_LAB_LAUNCH_REFUSED " not in text:
                    raise RuntimeError("Launcher did not identify the intended refusal: " + label)
                if "TRACK_LAB_PACKAGE_VERIFIED " in text or "Godot Engine" in text:
                    raise RuntimeError("Corrupt package reached engine execution: " + label)
            finally:
                path.write_bytes(original)
        invalid = output / "package-invalid-case.json"
        log, _ = invoke("child-exit-propagation", ["-HeadlessSmoke", "-SmokeCase", "not-a-case",
                                                "-Output", str(invalid)], expected=1, scan=False)
        terminal = marker(log, "TRACK_LAB_COMPLETE")
        if terminal.get("cases") != 0 or not terminal.get("failures"):
            raise RuntimeError("Child exit specimen did not reach the actual campaign failure")
        for relative, digest in manifest["files_sha256"].items():
            if rt.sha256(fresh / relative) != digest:
                raise RuntimeError("Fresh extraction drift after refusal tests: " + relative)
        receipt["status"] = "passed"
        receipt["zip_sha256"] = rt.sha256(archive)
        receipt["zip_size"] = archive.stat().st_size
        receipt["scope"] = "actual Windows cloud launcher/import/smoke/graphics/refusal; physical owner feel unqualified"
        destination.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(archive, destination / archive.name)
        receipt["archive"] = archive.name
        shutil.copyfile(package / "package-manifest.json", output / "package-manifest.json")
        shutil.copyfile(package / "Launch-Track-Lab.ps1", output / "generated-Launch-Track-Lab.ps1")
        return receipt
    except Exception as error:
        receipt["status"] = "failed"
        receipt["error"] = type(error).__name__ + ": " + str(error)
        raise
    finally:
        rt.write_json(output / "package-qualification.json", receipt)
