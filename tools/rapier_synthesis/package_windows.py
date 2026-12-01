#!/usr/bin/env python3
"""Build a verified Draft/HOLD Windows physics workshop using retained helpers."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT / "tools"), str(ROOT / "tools/ci")]
import package_explore001_candidate as desktop
from package_wave_flow_candidate import omit_regenerated_imports
from run_windows_godot_regressions import prepare_godot, verify_retained_runtime


def sha(path):
    with Path(path).open("rb") as stream: return hashlib.file_digest(stream, "sha256").hexdigest()


def inventory(root):
    return {path.relative_to(root).as_posix(): sha(path) for path in sorted(root.rglob("*"))
            if path.is_file() and path != root / "physics-package.json" and ".godot" not in path.parts}


def clean_generated_products(output, baseline):
    observed = inventory(output)
    if any(observed.get(path) != digest for path, digest in baseline.items()):
        raise ValueError("Packaged immutable input changed during smoke")
    generated = {}
    for path, digest in observed.items():
        if path not in baseline:
            if not path.startswith("godot/") or not path.endswith((".uid", ".import")):
                raise ValueError("Unexpected packaged smoke product: " + path)
            generated[path] = digest
            (output / path).unlink()
    shutil.rmtree(output / "godot/.godot", ignore_errors=True)
    return generated


def checked(command, log, marker=None, timeout=180):
    from qualify import terminal_report
    row = {"command": command, "timeout_seconds": timeout, "ok": False}
    try:
        result = subprocess.run(command, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=timeout)
        log.write_bytes(result.stdout)
        row["returncode"] = result.returncode
        text = result.stdout.decode("utf-8", errors="replace")
        if result.returncode or re.search(r"^\s*(SCRIPT ERROR:|ERROR:|FATAL:)", text, re.M):
            raise ValueError("Packaged execution returned failure or runtime diagnostics")
        if marker: row["terminal_report"] = terminal_report(text, marker)
        row["ok"] = True
    except subprocess.TimeoutExpired as error:
        log.write_bytes(error.output or b"")
        row.update(timed_out=True, error="Packaged process exhausted its bounded timeout")
    except ValueError as error:
        row["error"] = str(error)
    row["log_sha256"] = sha(log)
    log.with_suffix(".process.json").write_text(json.dumps(row, indent=2) + "\n", encoding="utf-8")
    if not row["ok"]: raise RuntimeError("Packaged execution failed; retained " + str(log))
    return row


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--qualification", type=Path, required=True)
    parser.add_argument("--engine-notices", type=Path, required=True)
    parser.add_argument("--vc-runtime", type=Path, required=True)
    parser.add_argument("--scene", default="res://rapier_synthesis.tscn", help="committed res:// synthesis scene")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--zip", type=Path, required=True)
    args = parser.parse_args()
    if os.name != "nt": raise RuntimeError("Windows package must be assembled and smoked on Windows")
    if not re.fullmatch(r"res://[A-Za-z0-9_/.-]+\.tscn", args.scene) or ".." in args.scene.split("/"):
        raise ValueError("Expected an ordinary committed project scene")
    scene = "godot/" + args.scene.removeprefix("res://")
    source = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
    qualification = json.loads(args.qualification.read_text())
    if (not qualification.get("ok") or not qualification.get("complete")
            or qualification.get("scope") != "committed-source"
            or qualification["custody"]["head"] != source
            or not qualification["custody"]["clean_against_head"]
            or scene not in qualification["custody"]["sha256"]):
        raise ValueError("A passing exact-source Windows qualification including the scene is required")
    if not qualification["source"]["host"]["platform"].startswith("Windows"):
        raise ValueError("Linux execution cannot qualify the Windows package")
    from qualify import source_custody
    current = source_custody(True)
    if current["sha256"] != qualification["custody_after"]["sha256"]:
        raise ValueError("Source changed after qualification")
    helpers = ["tools/package_explore001_candidate.py", "tools/package_wave_flow_candidate.py",
               "tools/pubpres_final/prepare_windows_dependencies.ps1"]
    if subprocess.check_output(["git", "diff", "--name-only", "HEAD", "--", *helpers], cwd=ROOT):
        raise ValueError("Package dependency helper differs from HEAD")
    runtime = verify_retained_runtime(ROOT)
    console, engine = prepare_godot(args.godot_archive.resolve())
    gui = console.with_name(console.name.replace("_console.exe", ".exe"))
    if sha(console) != qualification["source"]["engine"]["sha256"]:
        raise ValueError("Packaged engine differs from the qualified engine")
    output = args.output.resolve()
    archive = args.zip.resolve()
    if output.exists() or archive.exists(): raise ValueError("Preserve package evidence: output paths must be new")
    desktop.verify_vc_runtime(args.vc_runtime)
    for name in ["LICENSE.txt", "COPYRIGHT.txt"]:
        if not (args.engine_notices / name).is_file(): raise ValueError("Missing Godot redistribution notice " + name)
    names = ["godot", "tools/rapier_synthesis", "docs/architecture/rapier-owned-physics-sessions.md",
             "docs/research/rapier-renaissance-synthesis-001", "third_party/godot-runtime.lock.json",
             "third_party/native-toolchain.lock.json", "third_party/rapier-bvh-build.lock.json",
             "third_party/patches/rapier-0.35.1-cooperative-bvh-join.patch", "THIRD_PARTY_NOTICES.md", "LICENSE_STATUS.md"]
    output.mkdir(parents=True)
    desktop.stage_project_archive(desktop.committed_archive(names, root=ROOT), None, output, root=ROOT)
    omitted = omit_regenerated_imports(output)
    for file in [console, gui]: shutil.copyfile(file, output / file.name)
    for name in ["LICENSE.txt", "COPYRIGHT.txt"]:
        shutil.copyfile(args.engine_notices / name, output / ("Godot-" + name))
    vc_sha = desktop.stage_vc_runtime(args.vc_runtime, output)
    shutil.copyfile(args.qualification, output / "hosted-qualification.json")
    launcher = """param([switch]$Smoke)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = $PSScriptRoot
$manifest = Get-Content -Raw -LiteralPath (Join-Path $root 'physics-package.json') | ConvertFrom-Json
if ($manifest.source_commit -ne '__SOURCE__') { throw 'Package source mismatch' }
foreach ($file in $manifest.files_sha256.PSObject.Properties) {
    $path = Join-Path $root $file.Name
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw ('Missing package file: ' + $file.Name) }
    if ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant() -ne $file.Value) {
        throw ('Package file changed: ' + $file.Name)
    }
}
$engine = Join-Path $root '__ENGINE__'
& $engine --headless --audio-driver Dummy --path (Join-Path $root 'godot') --editor --quit
if ($LASTEXITCODE -ne 0) { throw 'Physics workshop import failed' }
if ($Smoke) {
    & $engine --headless --audio-driver Dummy --path (Join-Path $root 'godot') '__SCENE__' -- --rapier-synthesis-smoke
} else {
    & $engine --path (Join-Path $root 'godot') --rendering-method gl_compatibility --resolution 1920x1080 '__SCENE__'
}
exit $LASTEXITCODE
""".replace("__SOURCE__", source).replace("__ENGINE__", console.name).replace("__SCENE__", args.scene)
    (output / "Start Physics Workshop.ps1").write_text(launcher, encoding="utf-8", newline="\r\n")
    (output / "Open Physics Workshop.cmd").write_text('@echo off\nsetlocal\npowershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Start Physics Workshop.ps1" %*\nset "rapier_exit=%errorlevel%"\nif not "%rapier_exit%"=="0" if /i not "%~1"=="-Smoke" pause\nexit /b %rapier_exit%\n', encoding="utf-8", newline="\r\n")
    (output / "READ-ME.md").write_text("# CyberSand physics workshop\n\nDraft/HOLD for owner evaluation. Extract this ZIP into a new directory, then open **Open Physics Workshop.cmd**. The launcher verifies shipped file hashes, imports the project, and opens the physics scene at 1920×1080 using the compatibility renderer.\n\nThe intended physical target is Windows 11, Ryzen 5 5600X and TITAN RTX. Hosted qualification is recorded separately and does not establish owner physical acceptance.\n\nSource: " + source + "\n\nThe architecture and workload reports are included under docs/. Save observations and reproducible failures alongside this source identity.\n", encoding="utf-8")
    baseline = inventory(output)
    smoke_dir = archive.parent / (archive.stem + "-smoke")
    smoke_dir.mkdir(parents=True, exist_ok=False)
    base = [str(output / console.name), "--headless", "--audio-driver", "Dummy", "--path", str(output / "godot")]
    smoke = [checked(base + ["--editor", "--quit"], smoke_dir / "import.log"),
             checked(base + ["--script", "res://tests/test_rapier_owned_session.gd"], smoke_dir / "owned-session.log", "RAPIER_OWNED_SESSION_TEST ")]
    generated = clean_generated_products(output, baseline)
    manifest = {"schema": "cybersand-rapier-synthesis-windows-package/v1", "source_commit": source,
                "disposition": "Draft/HOLD", "owner_physical_acceptance": False, "scene": args.scene,
                "engine": engine, "runtime": runtime, "vc_runtime_sha256": vc_sha,
                "qualification_sha256": sha(args.qualification), "packaged_smoke": smoke,
                "package_helper_sha256": {name: sha(ROOT / name) for name in helpers},
                "omitted_regenerated_imports_sha256": omitted, "removed_generated_smoke_products": generated,
                "files_sha256": inventory(output)}
    (output / "physics-package.json").write_text(json.dumps(manifest, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    # Exercise the same CMD and manifest-verifying PowerShell entry point that
    # the owner receives. The watchdog owns its entire Windows process tree.
    from qualify import execute
    launcher_command = [os.environ.get("COMSPEC", "cmd.exe"), "/d", "/c",
                        str(output / "Open Physics Workshop.cmd"), "-Smoke"]
    launcher_receipt = execute("owner-launcher", launcher_command, smoke_dir, 240, "RAPIER_SYNTHESIS_WORKSHOP_SMOKE")
    if launcher_receipt["status"] != "pass": raise RuntimeError("Actual package launcher smoke failed")
    launcher_generated = clean_generated_products(output, manifest["files_sha256"])
    manifest.update(owner_launcher_smoke=launcher_receipt, removed_launcher_products=launcher_generated,
                    files_sha256=inventory(output))
    (output / "physics-package.json").write_text(json.dumps(manifest, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    archive.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(archive, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as bundle:
        for path in sorted(output.rglob("*")):
            if path.is_file(): bundle.write(path, path.relative_to(output).as_posix())
    with zipfile.ZipFile(archive) as bundle:
        if bundle.testzip() is not None: raise ValueError("Package ZIP integrity failure")
        for path, digest in manifest["files_sha256"].items():
            if hashlib.sha256(bundle.read(path)).hexdigest() != digest:
                raise ValueError("Package ZIP readback differs: " + path)
    receipt = {"source": source, "zip": archive.name, "bytes": archive.stat().st_size, "sha256": sha(archive),
               "manifest_sha256": sha(output / "physics-package.json"), "ok": True, "owner_physical_acceptance": False}
    archive.with_suffix(".json").write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(receipt))


if __name__ == "__main__": main()

