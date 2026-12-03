#!/usr/bin/env python3
"""Portable Windows Salva laboratory; publish only from passing exact-source probes."""
import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/rapier_synthesis"))
import package_windows as retained
from run_probes import identity, sha, SCENE, MARKER, prepare_engine

MANIFEST = "salva-package.json"
SEAL = "salva-package.sha256"
ENGINE = "Godot_v4.7-stable_win64_console.exe"
GUI = ENGINE.replace("_console.exe", ".exe")
CMD = "Open Salva Flow Workshop.cmd"
ORDINARY = "Open Ordinary Workbench.cmd"
PS = "Start Salva Flow Workshop.ps1"

def inventory(root):
    return {p.relative_to(root).as_posix(): sha(p) for p in sorted(root.rglob("*"))
            if p.is_file() and ".godot" not in p.parts and p.relative_to(root).as_posix() not in {MANIFEST, SEAL}}

def checkout_head():
    return subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()

def launchers(root, source):
    script = r"""param([switch]$Smoke, [switch]$GraphicalSmoke, [switch]$Workbench)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = $PSScriptRoot
function Get-PackageSha256([string]$Path) {
    $stream = $null
    $hasher = $null
    try {
        $stream = [IO.File]::OpenRead($Path)
        $hasher = [System.Security.Cryptography.SHA256]::Create()
        return ([BitConverter]::ToString($hasher.ComputeHash($stream))).Replace('-', '').ToLowerInvariant()
    } finally {
        if ($null -ne $hasher) { $hasher.Dispose() }
        if ($null -ne $stream) { $stream.Dispose() }
    }
}
try {
    $manifestPath = Join-Path $root 'salva-package.json'
    $seal = (Get-Content -Raw -LiteralPath (Join-Path $root 'salva-package.sha256')).Trim()
    if ((Get-PackageSha256 $manifestPath) -cne $seal) { throw 'Manifest hash mismatch' }
    $manifest = Get-Content -Raw -LiteralPath $manifestPath | ConvertFrom-Json
    if ($manifest.schema -cne 'cybersand-salva-genesis-windows-v1' -or $manifest.source -cne '__SOURCE__') { throw 'Package source/schema mismatch' }
    $entries = @($manifest.files_sha256.PSObject.Properties)
    if ($entries.Count -ne __COUNT__) { throw 'Inventory count mismatch' }
    $prefix = [IO.Path]::GetFullPath($root + [IO.Path]::DirectorySeparatorChar)
    foreach ($entry in $entries) {
        $path = [IO.Path]::GetFullPath((Join-Path $root $entry.Name))
        if (-not $path.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) { throw 'Invalid inventory path' }
        if ($entry.Value -cnotmatch '^[0-9a-f]{64}$') { throw 'Invalid inventory digest' }
        if ((Get-PackageSha256 $path) -cne $entry.Value) { throw ('Payload mismatch: ' + $entry.Name) }
    }
    $engine = Join-Path $root '__ENGINE__'
    $project = Join-Path $root 'godot'
    & $engine --headless --audio-driver Dummy --path $project --editor --import
    if ($LASTEXITCODE -ne 0) { throw 'Project import failed' }
    if ($Workbench) {
        if ($Smoke) {
            & $engine --headless --audio-driver Dummy --path $project --script res://tests/test_rapier_production_workbench.gd -- --rapier-production-owned
        } else {
            & $engine --audio-driver Dummy --path $project --rendering-method gl_compatibility --resolution 1920x1080 -- --workbench --rapier-production-owned
        }
    } elseif ($Smoke) {
        if ($GraphicalSmoke) {
            & $engine --audio-driver Dummy --path $project --rendering-method gl_compatibility --resolution 1920x1080 '__SCENE__' -- --salva-probe=128 --salva-wheel --salva-graphical
        } else {
            & $engine --headless --audio-driver Dummy --path $project '__SCENE__' -- --salva-probe=128 --salva-wheel
        }
    } else {
        & $engine --audio-driver Dummy --path $project --rendering-method gl_compatibility --resolution 1920x1080 '__SCENE__'
    }
    exit $LASTEXITCODE
} catch {
    [Console]::Error.WriteLine('SALVA_PACKAGE_REFUSED_OR_FAILED ' + $_.Exception.Message)
    exit 2
}
"""
    for name, switch in [(CMD, ""), (ORDINARY, "-Workbench ")]:
        (root / name).write_text(
            '@echo off\nsetlocal\npowershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0' + PS + '" ' + switch + '%*\n'
            'set "salva_exit=%errorlevel%"\nif not "%salva_exit%"=="0" if /i not "%~1"=="-Smoke" pause\nexit /b %salva_exit%\n',
            encoding="utf-8", newline="\r\n")
    path = root / PS
    path.write_text(script, encoding="utf-8", newline="\r\n")
    script = (script.replace("__SOURCE__", source).replace("__COUNT__", str(len(inventory(root))))
              .replace("__ENGINE__", ENGINE).replace("__SCENE__", SCENE))
    path.write_text(script, encoding="utf-8", newline="\r\n")

def package(args):
    if os.name != "nt":
        raise RuntimeError("Windows package must be assembled on Windows")
    source = checkout_head()
    headless = json.loads((args.probes / "headless/receipt.json").read_text())
    graphical = json.loads((args.probes / "graphical/receipt.json").read_text())
    for receipt in (headless, graphical):
        if receipt["head"] != source or receipt["platform"] != "windows" or receipt["status"] != "PASS":
            raise ValueError("Passing exact-source Windows receipts required")
        for path, digest in receipt["source"].items():
            if sha(ROOT / path) != digest:
                raise ValueError("Source changed after qualification: " + path)
    engine, info = prepare_engine(args.engine_archive.resolve())
    runtimes = identity(engine, info)
    if headless["runtime"] != runtimes or graphical["runtime"] != runtimes:
        raise ValueError("Runtime identity differs from qualification")
    out, archive = args.output.resolve(), args.zip.resolve()
    out.mkdir(parents=True, exist_ok=False)
    archive.parent.mkdir(parents=True, exist_ok=True)
    if archive.exists():
        raise ValueError("Archive exists")
    names = ["godot", "examples/worldgen", "THIRD_PARTY_NOTICES.md", "LICENSE_STATUS.md",
             "docs/research/salva-hybrid-hydromechanics-genesis-001"]
    retained.desktop.stage_project_archive(retained.desktop.committed_archive(names, root=ROOT), None, out, root=ROOT)
    omitted = retained.omit_regenerated_imports(out)
    for path in (engine, engine.with_name(GUI)):
        shutil.copy2(path, out / path.name)
    for name in ("LICENSE.txt", "COPYRIGHT.txt"):
        shutil.copy2(args.dependencies / "notices" / name, out / ("Godot-" + name))
    retained.desktop.stage_vc_runtime(args.dependencies / "vc", out)
    for label in ("headless", "graphical"):
        shutil.copy2(args.probes / label / "receipt.json", out / (label + "-qualification.json"))
    (out / "READ-ME.md").write_text(
        "# Salva Flow Workshop — Experimental / Draft / HOLD\n\n"
        "Extract the complete archive. Double-click Open Salva Flow Workshop.cmd. "
        "The scene starts paused. Choose an environment, click Resume or Single step, "
        "select a click action, and adjust the external faucet. Particle liquid is not native Water. "
        "Reset retires the private generation; it discards external liquid. No hybrid saving. "
        "Open Ordinary Workbench.cmd launches the retained ordinary route. "
        "Hosted smoke execution is not physical owner acceptance.\n", encoding="utf-8")
    launchers(out, source)
    manifest = {"schema": "cybersand-salva-genesis-windows-v1", "source": source, "disposition": "Draft/HOLD",
                "owner_physical_acceptance": False, "engine": info, "runtime": runtimes,
                "omitted_regenerated_imports": omitted, "files_sha256": inventory(out)}
    (out / MANIFEST).write_text(json.dumps(manifest, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    (out / SEAL).write_text(sha(out / MANIFEST) + "\n", encoding="ascii")
    with zipfile.ZipFile(archive, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as z:
        for path in sorted(out.rglob("*")):
            if path.is_file():
                z.write(path, path.relative_to(out).as_posix())
    receipt = {"source": source, "zip": archive.name, "bytes": archive.stat().st_size,
               "sha256": sha(archive), "manifest_sha256": sha(out / MANIFEST), "files": len(manifest["files_sha256"]),
               "status": "CANDIDATE_NOT_REVIEWED", "owner_physical_acceptance": False}
    archive.with_suffix(".json").write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(receipt))

def review(args):
    archive = args.zip.resolve()
    candidate = json.loads(archive.with_suffix(".json").read_text())
    if candidate["source"] != checkout_head() or candidate["sha256"] != sha(archive) or candidate["bytes"] != archive.stat().st_size:
        raise ValueError("Downloaded candidate identity mismatch")
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    extracted = out / "fresh Salva extraction with spaces"
    extracted.mkdir()
    with zipfile.ZipFile(archive) as z:
        if z.testzip() is not None or len(set(z.namelist())) != len(z.namelist()):
            raise ValueError("Invalid ZIP inventory")
        for name in z.namelist():
            path = PurePosixPath(name)
            if path.is_absolute() or ".." in path.parts or ":" in name or "\\" in name:
                raise ValueError("Non-local ZIP path")
            dest = extracted / name
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_bytes(z.read(name))
    manifest = json.loads((extracted / MANIFEST).read_text())
    baseline = manifest["files_sha256"]
    if (manifest["source"] != candidate["source"] or sha(extracted / MANIFEST) != candidate["manifest_sha256"]
            or (extracted / SEAL).read_text().strip() != candidate["manifest_sha256"]
            or inventory(extracted) != baseline):
        raise ValueError("Extracted inventory differs")
    # The retained helper includes our two Salva metadata files; bind them too.
    retained_baseline = retained.inventory(extracted)
    rows = []
    for label, launcher, flags, marker in [
        ("fluid-headless", CMD, ["-Smoke"], MARKER),
        ("fluid-graphical", CMD, ["-Smoke", "-GraphicalSmoke"], MARKER),
        ("ordinary-workbench", ORDINARY, ["-Smoke"], "RAPIER_PRODUCTION_WORKBENCH_TEST")]:
        cmd = [os.environ.get("COMSPEC", "cmd.exe"), "/d", "/c", str(extracted / launcher), *flags]
        row = retained.checked(cmd, out / (label + ".log"), marker=None, timeout=600)
        text = (out / (label + ".log")).read_text(errors="replace")
        if label.startswith("fluid"):
            records = [json.loads(line[len(marker):]) for line in text.splitlines() if line.startswith(marker)]
            if (len(records) != 1 or records[0]["status"] != "PASS" or records[0]["steps"] != 60
                    or Path(records[0]["project_path"]).resolve() != (extracted / "godot").resolve()
                    or Path(records[0]["executable_path"]).resolve() != (extracted / GUI).resolve()):
                raise ValueError("Extracted launcher did not complete real fluid steps")
        elif marker not in text:
            raise ValueError("Ordinary Workbench completion marker absent")
        retained.clean_generated_products(extracted, retained_baseline)
        rows.append({"label": label, "process": row})
    if inventory(extracted) != baseline:
        raise ValueError("Payload mutated after execution")
    receipt = dict(candidate, status="PASS", fresh_download=True, fresh_extraction=True,
                   immutable_payload_verified=True, cases=rows)
    (out / "review.json").write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(receipt))

def main():
    p = argparse.ArgumentParser()
    p.add_argument("mode", choices=["package", "review"])
    p.add_argument("--engine-archive", type=Path)
    p.add_argument("--dependencies", type=Path)
    p.add_argument("--probes", type=Path)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--zip", type=Path, required=True)
    args = p.parse_args()
    (package if args.mode == "package" else review)(args)

if __name__ == "__main__":
    main()
