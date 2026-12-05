#!/usr/bin/env python3
"""Package only the exact qualified GEN-006 expedition application baseline.

The delivery tooling revision is separate from the application revision. Reuse
the retained native provenance as-is; never manufacture a fresh build ledger.
"""
from __future__ import annotations
import argparse
import hashlib
import io
import json
import os
from pathlib import Path, PurePosixPath
import shutil
import subprocess
import sys
import tarfile
import zipfile

SOURCE = "834509863af23932122d92759373822024c30ca2"
TREE = "da741052e6bba5c0be3efd50ffe98cf81461d763"
NATIVE = "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"
PROVENANCE = "godot/addons/cybersand_native/runtime-provenance.json"
RAPIER = "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"
ENGINE = "Godot_v4.7-stable_win64.exe"
QUALIFICATION_RUN = 47543238485
QUALIFICATION_ARTIFACT = 15943095304


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def sha(path):
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def safe(relative):
    path = PurePosixPath(relative)
    require(not path.is_absolute() and relative == path.as_posix() and
            all(p not in (".", "..") and ":" not in p and "\\" not in p for p in path.parts),
            "Unsafe package relative path")
    return path


def verify(folder):
    manifest = json.loads((folder / "evaluation-manifest.json").read_text(encoding="utf-8"))
    require(manifest["schema"] == "gen006-expedition-owner-evaluation-v1"
            and manifest["source_commit"] == SOURCE and manifest["source_tree"] == TREE
            and manifest["disposition"] == "Draft/HOLD", "Wrong evaluator identity")
    files = manifest["files_sha256"]
    for name, expected in files.items():
        path = folder / safe(name)
        require(path.is_file() and not path.is_symlink() and sha(path) == expected,
                "Evaluator payload differs: " + name)
    for name in (ENGINE, NATIVE, RAPIER, PROVENANCE, "Open Expedition.cmd",
                 "Open Persistent Areas.cmd", "Open Workbench.cmd", "Run Expedition Smoke.ps1",
                 "qualification/qualification.json", "runtime-reuse.json"):
        require(name in files, "Incomplete evaluator: " + name)
    q = json.loads((folder / "qualification/qualification.json").read_text(encoding="utf-8"))
    require(q["source_commit"] == SOURCE and q["source_tree"] == TREE
            and q["status"] == "passed" and q["input_custody"] == "passed"
            and q["graphical"] is True and q["platform"] == "windows"
            and q["expedition"]["status"] == "passed"
            and files[NATIVE] == q["native_sha256"] and files[RAPIER] == q["rapier_sha256"]
            and files[ENGINE] == q["engine_sha256"], "Actual qualification binding differs")
    print("GEN006_EXPEDITION_PACKAGE_VERIFIED", len(files), SOURCE)
    return manifest


def build(args):
    root, deps, evidence = args.baseline.resolve(), args.dependencies.resolve(), args.evidence.resolve()
    git = lambda *a: subprocess.check_output(["git", *a], cwd=root, timeout=120).decode().strip()
    require(git("rev-parse", "HEAD") == SOURCE and git("rev-parse", "HEAD^{tree}") == TREE,
            "Wrong frozen application source")
    sys.path.insert(0, str(root / "tools"))
    sys.path.insert(0, str(root / "tools/ci"))
    import package_gen006_persistent_areas as donor
    import package_gen006_ramcache as ramcache
    import reciprocal_windows_package as reciprocal
    from package_explore001_candidate import verify_vc_runtime, stage_generator_profiles

    q = json.loads((evidence / "qualification.json").read_text(encoding="utf-8"))
    require(q["source_commit"] == SOURCE and q["source_tree"] == TREE
            and q["status"] == "passed" and q["completed"] is True
            and q["platform"] == "windows" and q["graphical"] is True
            and q["input_custody"] == "passed" and q["local_delta"] == []
            and q["missing_source_inputs"] == [] and q["qualification_scope"] == "expedition-only"
            and q["expedition"]["status"] == "passed"
            and all(c["unchanged"] for c in q["custody_checks"]), "Frozen graphical evidence is incomplete")
    for name, expected in q["files_sha256"].items():
        require(sha(evidence / safe(name)) == expected, "Original evidence differs: " + name)
    require(q["expedition"]["runs"]["write"]["pid"] != q["expedition"]["runs"]["reopen"]["pid"],
            "Qualification processes are not independent")
    for name, expected in q["source_inputs_sha256"].items():
        path = root / safe(name)
        require(path.is_file() and hashlib.sha256(path.read_bytes().replace(b"\r\n", b"\n")).hexdigest() == expected,
                "Frozen source input differs: " + name)
    prov = json.loads((root / PROVENANCE).read_text(encoding="utf-8"))
    runtime_receipt = json.loads(args.runtime_receipt.read_text(encoding="utf-8"))
    require(runtime_receipt["application_source"] == SOURCE and runtime_receipt["new_native_build"] is False
            and runtime_receipt["native_source_inputs"] == prov["source_inputs"]
            and all(q["source_inputs_sha256"].get(k) == v for k, v in prov["source_inputs"].items())
            and sha(root / NATIVE) == prov["sha256"] == q["native_sha256"] == runtime_receipt["native_sha256"]
            and sha(root / PROVENANCE) == runtime_receipt["provenance_sha256"]
            and sha(root / RAPIER) == q["rapier_sha256"]
            and sha(deps / ENGINE) == q["engine_sha256"] == runtime_receipt["godot_sha256"],
            "Retained runtime is not the exact qualified native/engine/Rapier identity")
    for name, digest in donor.DEPENDENCIES.items():
        require(sha(deps / name) == digest, "Pinned dependency mismatch: " + name)
    verify_vc_runtime(deps)
    folder = args.output.resolve()
    require(not folder.exists(), "Evaluator output must be a new directory")
    folder.mkdir(parents=True)
    paths = ["godot", "examples/worldgen", "native/include", "native/src",
             "native/tests/test_persistent_area_continuation.cpp",
             "third_party/godot-runtime.lock.json", "third_party/native-toolchain.lock.json",
             "third_party/rapier-bvh-build.lock.json", "third_party/patches/rapier-0.35.1-cooperative-bvh-join.patch",
             "THIRD_PARTY_NOTICES.md", "LICENSE_STATUS.md"]
    archive = subprocess.check_output(["git", "-c", "core.autocrlf=false", "-c", "core.eol=lf",
                                      "archive", SOURCE, "--", *paths], cwd=root,
                                      env=dict(os.environ, GIT_LFS_SKIP_SMUDGE="1"), timeout=120)
    replacements = {**reciprocal.windows_cli_replacement(root), NATIVE: root / NATIVE, RAPIER: root / RAPIER}
    with tarfile.open(fileobj=io.BytesIO(archive)) as contents:
        for entry in contents:
            if not entry.isfile() or entry.name.startswith("godot/.godot/"):
                continue
            if "/bin/" in entry.name and entry.name not in replacements:
                continue
            if entry.name in reciprocal.FOREIGN_PATHS or entry.name == "godot/addons/cybersand_native/runtime-provenance.linux.json":
                continue
            data = replacements[entry.name].read_bytes() if entry.name in replacements else contents.extractfile(entry).read()
            require(not data.startswith(b"version https://git-lfs.github.com/spec/v1\n"),
                    "Required package asset remains an LFS pointer: " + entry.name)
            dst = folder / safe(entry.name)
            dst.parent.mkdir(parents=True, exist_ok=True)
            dst.write_bytes(data)
    stage_generator_profiles(folder)
    for name in [*donor.DEPENDENCIES, "vcruntime140.dll", "vc-runtime-provenance.json"]:
        shutil.copyfile(deps / name, folder / name)
    # All three launchers use the accepted direct launch paths; expedition is
    # explicitly selected and never shares the legacy profile directory.
    expedition_launcher = donor.launcher(SOURCE, True).replace("--persistent-areas ", "--persistent-areas --persistent-expedition ", 1).replace("persistent-profile", "expedition-profile")
    # Replace only the value, not the recognized CLI option name.
    expedition_launcher = expedition_launcher.replace("--expedition-profile=", "--persistent-profile=")
    for name, body in (("Open Expedition.cmd", expedition_launcher),
                       ("Open Persistent Areas.cmd", donor.launcher(SOURCE, True)),
                       ("Open Workbench.cmd", donor.launcher(SOURCE, False))):
        (folder / name).write_text(body, encoding="utf-8", newline="\r\n")
    prefix = ramcache.RAM_SMOKE.partition("[void](Invoke-LoggedGodot")[0]
    require("$script:payloadAnchor = Get-PayloadIdentity" in prefix, "Expected packaged process custody helper")
    tail = r'''[void](Invoke-LoggedGodot -GodotArguments @('--headless','--path',$project,'--editor','--import','--quit') -LogPath (Join-Path $output 'import.log') -Mode 'import')
$observedPids = @{}
foreach ($mode in @('write', 'reopen')) {
    $arguments = @('--path',$project,'--rendering-method','gl_compatibility','--rendering-driver','opengl3',
        '--audio-driver','Dummy','--script','res://tests/test_persistent_areas_workbench.gd','--',
        "--persistent-profile=$output\profile","--persistent-evidence=$output",
        "--persistent-test-mode=$mode",'--persistent-test-workers=1',
        '--persistent-start-paused','--persistent-require-graphics','--persistent-expedition')
    $actualPid = Invoke-LoggedGodot -GodotArguments $arguments -LogPath (Join-Path $output "$mode.log") -Mode $mode
    $observedPids[$mode] = $actualPid
    $receipt = Get-Content -Raw (Join-Path $output "workbench-$mode.json") | ConvertFrom-Json
    $markers = @(Get-Content -LiteralPath (Join-Path $output "$mode.log") | Where-Object { $_.StartsWith('PERSISTENT_AREAS_WORKBENCH ') })
    if ($markers.Count -ne 1) { throw "Missing actual $mode completion marker." }
    $done = $markers[0].Substring('PERSISTENT_AREAS_WORKBENCH '.Length) | ConvertFrom-Json
    if ($receipt.failures.Count -ne 0 -or !$receipt.graphical -or !$receipt.expedition -or $receipt.mode -ne $mode -or
        $receipt.process_id -ne $actualPid -or $receipt.assertions -lt 200 -or
        $receipt.evidence.identity.source_revision -ne $manifest.source_commit -or
        $receipt.evidence.identity.native_runtime_sha256 -ne $manifest.native_sha256 -or
        $done.pid -ne $actualPid -or $done.mode -ne $mode -or !$done.graphical -or
        $done.failures.Count -ne 0 -or $done.checks -ne ($receipt.assertions + 1)) {
        throw "Incomplete or wrong-process graphical expedition receipt: $mode."
    }
}
if ($observedPids.write -eq $observedPids.reopen) { throw 'Reopening did not use an independent engine process.' }
[ordered]@{
    schema = 'gen006-expedition-packaged-smoke-v1'; source_commit = $manifest.source_commit
    payload = Get-PayloadIdentity; processes = @($script:processRows.ToArray()); status = 'passed'
} | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath (Join-Path $output 'packaged-report.json') -Encoding UTF8
Write-Output "GEN006_EXPEDITION_PACKAGED_GRAPHICAL_SMOKE_PASS $output"
'''
    (folder / "Run Expedition Smoke.ps1").write_text(prefix + tail, encoding="utf-8", newline="\r\n")
    (folder / "Run Expedition Smoke.cmd").write_text('@echo off\npowershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Run Expedition Smoke.ps1"\nexit /b %errorlevel%\n', encoding="utf-8", newline="\r\n")
    (folder / "Capture Failure Evidence.ps1").write_text(donor.FAILURE_CAPTURE, encoding="utf-8", newline="\r\n")
    (folder / "Capture Failure Evidence.cmd").write_text('@echo off\npowershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Capture Failure Evidence.ps1"\npause\n', encoding="utf-8", newline="\r\n")
    (folder / "READ-ME.md").write_text(
        "# CyberSand GEN-006 seven-area expedition — Draft/HOLD\n\n"
        "Application source: " + SOURCE + "\n\n"
        "Extract into a writable folder. Open Expedition.cmd launches the seven-area experiment with isolated userdata/expedition-profile. "
        "Open Persistent Areas.cmd retains the original three-area profile; Open Workbench.cmd retains ordinary gameplay. "
        "Use A–G travel, native paint/erase, pause, Simulate Ahead, Cancel safely, Save all areas and independent reopen. "
        "Game time is completed native ticks; offscreen debt is not physical simulation until native work completes. "
        "All areas are 512 x 512. No actor or cross-area material transfer, no global capacity increase, no automatic migration. "
        "Preserve the evaluator and profile together. Do not remove a refused save to hide corruption. "
        "Run Expedition Smoke.cmd uses a separate fresh profile and records actual graphical writer and reopener. "
        "Capture Failure Evidence.cmd makes local evidence for review. Hosted Windows compatibility evidence is not physical owner acceptance. "
        "This package retains the known-good baseline, not the newer validation-reuse experiment.\n",
        encoding="utf-8")
    ev = folder / "qualification"
    ev.mkdir()
    for relative in ["qualification.json", *q["files_sha256"]]:
        dst = ev / safe(relative)
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(evidence / safe(relative), dst)
    shutil.copyfile(args.runtime_receipt, folder / "runtime-reuse.json")
    files = {p.relative_to(folder).as_posix(): sha(p) for p in sorted(folder.rglob("*")) if p.is_file()}
    manifest = {"schema":"gen006-expedition-owner-evaluation-v1", "disposition":"Draft/HOLD",
                "source_commit":SOURCE, "source_tree":TREE, "native_sha256":q["native_sha256"],
                "native_build_commit":prov["build_commit"], "qualification_run":QUALIFICATION_RUN,
                "qualification_artifact":QUALIFICATION_ARTIFACT, "files_sha256":files}
    (folder / "evaluation-manifest.json").write_text(json.dumps(manifest, indent=2, sort_keys=True)+"\n", encoding="utf-8")
    verify(folder)
    args.archive.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(args.archive, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as z:
        for p in sorted(folder.rglob("*")):
            if p.is_file():
                z.write(p, p.relative_to(folder).as_posix())
    print("GEN006_EXPEDITION_PACKAGE_CREATED", args.archive, sha(args.archive))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="mode", required=True)
    p = sub.add_parser("build")
    for name in ("baseline", "dependencies", "evidence", "runtime-receipt", "output", "archive"):
        p.add_argument("--" + name, required=True, type=Path)
    v = sub.add_parser("verify")
    v.add_argument("folder", type=Path)
    args = parser.parse_args()
    if args.mode == "build":
        build(args)
    else:
        verify(args.folder.resolve())


if __name__ == "__main__":
    main()
