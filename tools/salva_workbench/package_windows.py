#!/usr/bin/env python3
"""Portable ordinary Workbench; source-exact candidate and independent launcher review."""
import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/rapier_synthesis"))
import package_windows as retained
from run_probes import identity, sha, MARKER, prepare_engine, terminal, native_runtime, run
from run_probes import source as source_custody, validate_ui, validate_captures

MANIFEST = "salva-workbench-package.json"
SEAL = "salva-workbench-package.sha256"
ENGINE = "Godot_v4.7-stable_win64_console.exe"
GUI = ENGINE.replace("_console.exe", ".exe")
CMD = "Open CyberSand Workbench.cmd"
SALVA = "Open Workbench - Salva Flow.cmd"
PS = "Start CyberSand Workbench.ps1"

def inventory(root):
    return {p.relative_to(root).as_posix(): sha(p) for p in sorted(root.rglob("*"))
            if p.is_file() and ".godot" not in p.parts and p.relative_to(root).as_posix() not in {MANIFEST, SEAL}}

def checkout_head():
    return subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()

def launchers(root, source):
    script = r"""param([switch]$Smoke, [switch]$GraphicalSmoke, [switch]$Salva, [switch]$OrdinarySmoke, [switch]$HybridSmoke, [switch]$PhysicsSmoke)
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
    $manifestPath = Join-Path $root 'salva-workbench-package.json'
    $seal = (Get-Content -Raw -LiteralPath (Join-Path $root 'salva-workbench-package.sha256')).Trim()
    if ((Get-PackageSha256 $manifestPath) -cne $seal) { throw 'Manifest hash mismatch' }
    $manifest = Get-Content -Raw -LiteralPath $manifestPath | ConvertFrom-Json
    if ($manifest.schema -cne 'cybersand-salva-workbench-windows-v1' -or $manifest.source -cne '__SOURCE__') { throw 'Package source/schema mismatch' }
    $entries = @($manifest.files_sha256.PSObject.Properties)
    if ($entries.Count -ne __COUNT__) { throw 'Inventory count mismatch' }
    $prefix = [IO.Path]::GetFullPath($root + [IO.Path]::DirectorySeparatorChar)
    foreach ($entry in $entries) {
        $path = [IO.Path]::GetFullPath((Join-Path $root $entry.Name))
        if (-not $path.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) { throw 'Invalid inventory path' }
        if ($entry.Value -cnotmatch '^[0-9a-f]{64}$') { throw 'Invalid inventory digest' }
        if ((Get-PackageSha256 $path) -cne $entry.Value) { throw ('Payload mismatch: ' + $entry.Name) }
    }
    $env:CYBERSAND_SOURCE_REVISION = $manifest.source
    if (-not $env:RAYON_NUM_THREADS) { $env:RAYON_NUM_THREADS = '1' }
    $engine = Join-Path $root '__ENGINE__'
    $project = Join-Path $root 'godot'
    & $engine --headless --audio-driver Dummy --path $project --editor --import
    if ($LASTEXITCODE -ne 0) { throw 'Project import failed' }
    if ($OrdinarySmoke) {
        & $engine --headless --audio-driver Dummy --path $project --script res://tests/test_rapier_production_workbench.gd -- --rapier-production-owned
    } elseif ($Smoke) {
        $testScript = if ($HybridSmoke) { 'res://tests/test_workbench_hybrid_ui.gd' } elseif ($PhysicsSmoke) { 'res://tests/test_workbench_salva_physics.gd' } else { 'res://tests/test_workbench_salva_ui.gd' }
        if ($GraphicalSmoke) {
            & $engine --audio-driver Dummy --path $project --rendering-method gl_compatibility --resolution 1920x1080 --script $testScript
        } else {
            & $engine --headless --audio-driver Dummy --path $project --script $testScript
        }
    } elseif ($Salva) {
        & $engine --audio-driver Dummy --path $project --rendering-method gl_compatibility --resolution 1920x1080 -- --workbench --rapier-production-owned --salva-flow
    } else {
        & $engine --audio-driver Dummy --path $project --rendering-method gl_compatibility --resolution 1920x1080 -- --workbench --rapier-production-owned
    }
    exit $LASTEXITCODE
} catch {
    [Console]::Error.WriteLine('SALVA_PACKAGE_REFUSED_OR_FAILED ' + $_.Exception.Message)
    exit 2
}
"""
    for name, switch in [(CMD, ""), (SALVA, "-Salva ")]:
        (root / name).write_text(
            '@echo off\nsetlocal\npowershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0' + PS + '" ' + switch + '%*\n'
            'set "salva_exit=%errorlevel%"\nif not "%salva_exit%"=="0" if /i not "%~1"=="-Smoke" pause\nexit /b %salva_exit%\n',
            encoding="utf-8", newline="\r\n")
    path = root / PS
    path.write_text(script, encoding="utf-8", newline="\r\n")
    script = (script.replace("__SOURCE__", source).replace("__COUNT__", str(len(inventory(root))))
              .replace("__ENGINE__", ENGINE))
    path.write_text(script, encoding="utf-8", newline="\r\n")

def package(args):
    if os.name != "nt":
        raise RuntimeError("Windows package must be assembled on Windows")
    source = checkout_head()
    current_source = source_custody()
    headless = json.loads((args.probes / "headless/receipt.json").read_text())
    graphical = json.loads((args.probes / "graphical/receipt.json").read_text())
    for receipt, expected_graphical in ((headless, False), (graphical, True)):
        if (receipt["head"] != source or receipt["platform"] != "windows" or receipt["status"] != "PASS"
                or receipt["graphical"] is not expected_graphical):
            raise ValueError("Passing exact-source Windows receipts required")
        if receipt["source"] != current_source:
            raise ValueError("Complete committed source identity differs from qualification")
    engine, info = prepare_engine(args.engine_archive.resolve())
    candidate = native_runtime.verify(ROOT, args.native_manifest.resolve(), "windows")
    runtimes = identity(engine, info, args.native_manifest.resolve())
    if headless["runtime"] != runtimes or graphical["runtime"] != runtimes:
        raise ValueError("Runtime identity differs from qualification")
    out, archive = args.output.resolve(), args.zip.resolve()
    out.mkdir(parents=True, exist_ok=False)
    archive.parent.mkdir(parents=True, exist_ok=True)
    if archive.exists():
        raise ValueError("Archive exists")
    names = ["godot", "examples/worldgen", "THIRD_PARTY_NOTICES.md", "LICENSE_STATUS.md",
             "docs/operations/workbench-salva-evaluation.md", "docs/architecture/workbench-salva.md", "docs/architecture/workbench-hybrid-water.md", "docs/architecture/workbench-salva-mechanics.md", "docs/qualification/salva-workbench"]
    retained.desktop.stage_project_archive(retained.desktop.committed_archive(names, root=ROOT), args.native_manifest.resolve().parent, out, root=ROOT)
    omitted = retained.omit_regenerated_imports(out)
    retained.desktop.stage_generator_profiles(out)
    shutil.copy2(args.native_manifest, out / "native-candidate.json")
    shutil.copy2(args.native_manifest, out / "godot/addons/cybersand_native/workbench-candidate.json")
    if sha(out / runtimes["native"]["path"]) != runtimes["native"]["sha256"]:
        raise ValueError("Packaged native candidate differs from qualified bytes")
    for path in (engine, engine.with_name(GUI)):
        shutil.copy2(path, out / path.name)
    for name in ("LICENSE.txt", "COPYRIGHT.txt"):
        shutil.copy2(args.dependencies / "notices" / name, out / ("Godot-" + name))
    retained.desktop.stage_vc_runtime(args.dependencies / "vc", out)
    for label in ("headless", "graphical"):
        shutil.copy2(args.probes / label / "receipt.json", out / (label + "-qualification.json"))
    performance = {}
    for label in ("performance-headless", "performance-graphical"):
        record = json.loads((args.probes / label / "receipt.json").read_text())
        if (record["head"] != source or record["runtime"] != runtimes or record["source"] != current_source
                or record["platform"] != "windows" or record["graphical"] != label.endswith("graphical")
                or record["status"] not in {"PASS", "PARTIAL"}):
            raise ValueError("Source-bound measured Workbench performance required")
        performance[label] = record["status"]
        shutil.copy2(args.probes / label / "receipt.json", out / (label + ".json"))
    (out / "READ-ME.md").write_text(
        "# CyberSand Workbench — Experimental Salva / Draft / HOLD\n\n"
        "Extract the complete archive. Double-click Open CyberSand Workbench.cmd. "
        "Open Workbench - Salva Flow.cmd selects experimental particle Water in the same Workbench. "
        "Use Water Lab > Solvers to select Water brush ownership; native solvers remain available. "
        "Use familiar material, brush, camera, Pause and Step controls. "
        "Water Lab > Salva Flow offers editable native environments and bounded liquid authoring. "
        "Particle liquid is experimental: save is refused while it owns material. Reset discards external particles. "
        "Read docs/operations/workbench-salva-evaluation.md for controls and explicit limits. "
        "Hosted Windows qualification is not physical owner acceptance.\n", encoding="utf-8")
    launchers(out, source)
    manifest = {"schema": "cybersand-salva-workbench-windows-v1", "source": source, "disposition": "Draft/HOLD",
                "owner_physical_acceptance": False, "engine": info, "runtime": runtimes, "native_candidate": candidate["manifest"],
                "performance": performance, "omitted_regenerated_imports": omitted, "files_sha256": inventory(out)}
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

def verify_extracted_identity(extracted, manifest, evidence):
    current = source_custody()
    for label, graphical in (("headless", False), ("graphical", True)):
        receipt = json.loads((extracted / (label + "-qualification.json")).read_text())
        if (receipt.get("head") != manifest["source"] or receipt.get("status") != "PASS"
                or receipt.get("platform") != "windows" or receipt.get("graphical") is not graphical
                or receipt.get("source") != current or receipt.get("runtime") != manifest["runtime"]):
            raise ValueError("Extracted qualification differs from independently checked source/runtime")
    for path, digest in current.items():
        if path in manifest["files_sha256"] and sha(extracted / path) != digest:
            raise ValueError("Extracted committed input differs: " + path)
    for name, key in ((ENGINE, "console_sha256"), (GUI, "runtime_sha256")):
        if sha(extracted / name) != manifest["engine"][key]:
            raise ValueError("Extracted actual engine identity differs: " + name)
    if manifest["runtime"]["engine"] != {"launcher_sha256":manifest["engine"]["console_sha256"],
            "runtime_sha256":manifest["engine"]["runtime_sha256"]}:
        raise ValueError("Qualified and packaged engine identities differ")
    backend_path = ROOT / "godot/addons/godot-rapier2d/runtime-provenance.windows.json"
    backend = json.loads(backend_path.read_text())
    declared = manifest["runtime"]["rapier"]
    if (declared["manifest_sha256"] != sha(backend_path) or declared["sha256"] != backend["sha256"]
            or declared["path"] != backend["artifact"] or sha(extracted / backend["artifact"]) != backend["sha256"]):
        raise ValueError("Extracted mechanical runtime differs from the committed selection")
    native_manifest = extracted / "native-candidate.json"
    native = manifest["runtime"]["native"]
    if (sha(native_manifest) != native["manifest_sha256"]
            or sha(extracted / "godot/addons/cybersand_native/workbench-candidate.json") != native["manifest_sha256"]
            or json.loads(native_manifest.read_text()) != manifest["native_candidate"]):
        raise ValueError("Extracted native provenance is inconsistent")
    # Re-run the source/toolchain/PE checks using extracted bytes. The reviewer
    # needs no compiler and does not trust the packaging process's prior result.
    with tempfile.TemporaryDirectory(prefix="native-identity-", dir=evidence) as directory:
        stage = Path(directory)
        shutil.copyfile(native_manifest, stage / "native-candidate.json")
        shutil.copyfile(extracted / native["path"], stage / native_runtime.NAMES["windows"])
        verified = native_runtime.verify(ROOT, stage / "native-candidate.json", "windows")
        if verified["runtime_sha256"] != native["sha256"] or verified["runtime_size"] != native["bytes"]:
            raise ValueError("Extracted native executable differs from its source-bound candidate")
    return {"source_commit":manifest["source"],"committed_input_count":len(current),
            "native_source_inputs_verified":True,"native_sha256":native["sha256"],
            "mechanical_sha256":backend["sha256"],"engine":manifest["engine"]}

def review(args):
    if os.name != "nt": raise RuntimeError("Shipped Windows launchers must be reviewed on Windows")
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
    if (manifest.get("schema") != "cybersand-salva-workbench-windows-v1"
            or manifest["source"] != candidate["source"] or sha(extracted / MANIFEST) != candidate["manifest_sha256"]
            or (extracted / SEAL).read_text().strip() != candidate["manifest_sha256"]
            or inventory(extracted) != baseline):
        raise ValueError("Extracted inventory differs")
    extracted_identity = verify_extracted_identity(extracted, manifest, out)
    # The retained helper includes our two Salva metadata files; bind them too.
    retained_baseline = retained.inventory(extracted)
    rows = []
    for label, launcher, flags, marker in [
        ("workbench-headless", CMD, ["-Smoke"], MARKER),
        ("workbench-graphical", SALVA, ["-Smoke", "-GraphicalSmoke"], MARKER),
        ("workbench-hybrid-graphical", CMD, ["-Smoke", "-GraphicalSmoke", "-HybridSmoke"], "WORKBENCH_HYBRID_UI "),
        ("workbench-physics-graphical", CMD, ["-Smoke", "-GraphicalSmoke", "-PhysicsSmoke"], "WORKBENCH_SALVA_PHYSICS "),
        ("ordinary-workbench", CMD, ["-Smoke", "-OrdinarySmoke"], "RAPIER_PRODUCTION_WORKBENCH_TEST ")]:
        artifacts = out / label
        artifacts.mkdir()
        cmd = [os.environ.get("COMSPEC", "cmd.exe"), "/d", "/c", str(extracted / launcher), *flags]
        row, text = run(cmd, out / (label + ".log"), timeout=600,
            env=dict(os.environ, CYBERSAND_TEST_ARTIFACT_DIR=str(artifacts), GITHUB_SHA=manifest["source"]))
        row["command"] = cmd
        (out / (label + ".process.json")).write_text(json.dumps(row, indent=2)+"\n")
        if row["exit"] or row["timed_out"] or re.search(r"^\s*(SCRIPT ERROR:|ERROR:|FATAL:)", text, re.M):
            raise ValueError("Extracted launcher failed; original process log and receipt retained")
        record = terminal(text, marker)
        if label == "workbench-physics-graphical":
            physical = json.loads((artifacts / "workbench-salva-physics.json").read_text())
            if physical.get("ok") is not True or physical.get("failures") != 0 or physical.get("display") == "headless":
                raise ValueError("Extracted Workbench physical witness failed or was not graphical")
            validate_captures(physical, artifacts, True)
        elif label.startswith("workbench"):
            ui = json.loads((artifacts / ("workbench-hybrid-ui.json" if "hybrid" in label else "workbench-salva-ui.json")).read_text())
            validate_ui(ui, manifest["source"], extracted / "godot", extracted / GUI,
                manifest["runtime"]["native"]["sha256"], label.endswith("graphical"))
            validate_captures(ui, artifacts, ui["graphical"])
        retained.clean_generated_products(extracted, retained_baseline)
        rows.append({"label": label, "process": row, "terminal": record, "natural_completion": True})
    from review_owner_launch import review as review_owner_launch
    rows.extend(review_owner_launch(extracted, out, manifest["source"], manifest["runtime"],
        cleanup=lambda: retained.clean_generated_products(extracted, retained_baseline)))
    if inventory(extracted) != baseline:
        raise ValueError("Payload mutated after execution")
    receipt = dict(candidate, status="PASS", fresh_download=True, fresh_extraction=True,
                   immutable_payload_verified=True, independent_identity=extracted_identity, cases=rows)
    (out / "review.json").write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(receipt))

def main():
    p = argparse.ArgumentParser()
    p.add_argument("mode", choices=["package", "review"])
    p.add_argument("--engine-archive", type=Path)
    p.add_argument("--dependencies", type=Path)
    p.add_argument("--native-manifest", type=Path)
    p.add_argument("--probes", type=Path)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--zip", type=Path, required=True)
    args = p.parse_args()
    (package if args.mode == "package" else review)(args)

if __name__ == "__main__":
    main()
