"""Validate the delivered Windows ZIP through its actual generated launchers."""
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import zipfile
import qualify
import package_window_close as window_close

MANIFEST = "physics-package.json"
SEAL = "physics-package.sha256"
METADATA = {MANIFEST, SEAL}
SCHEMA = "cybersand-rapier-synthesis-windows-package/v1"


def sha(path):
    with Path(path).open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def reseal(root):
    (root / SEAL).write_text(sha(root / MANIFEST) + "\n", encoding="utf-8", newline="\n")


def write_manifest(root, manifest):
    (root / MANIFEST).write_text(json.dumps(manifest, indent=2, sort_keys=True) + "\n",
                                 encoding="utf-8", newline="\n")
    reseal(root)


def write_launchers(root, source, console, scene):
    script = r"""param([switch]$Smoke, [switch]$GraphicalSmoke)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = $PSScriptRoot
$engineStarted = $false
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
    $manifestPath = Join-Path $root 'physics-package.json'
    $sealPath = Join-Path $root 'physics-package.sha256'
    if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf)) { throw 'Missing package manifest' }
    if (-not (Test-Path -LiteralPath $sealPath -PathType Leaf)) { throw 'Missing manifest digest' }
    $expectedDigest = (Get-Content -Raw -LiteralPath $sealPath).Trim()
    if ($expectedDigest -cnotmatch '^[0-9a-f]{64}$') { throw 'Malformed manifest digest' }
    if ((Get-PackageSha256 $manifestPath) -cne $expectedDigest) {
        throw 'Manifest hash mismatch'
    }
    try { $manifest = Get-Content -Raw -LiteralPath $manifestPath | ConvertFrom-Json }
    catch { throw 'Malformed package manifest JSON' }
    if ($manifest.schema -cne 'cybersand-rapier-synthesis-windows-package/v1') { throw 'Unexpected package manifest schema' }
    if ($manifest.source_commit -cne '__SOURCE__') { throw 'Package source mismatch' }
    if ($manifest.scene -cne '__SCENE__') { throw 'Package scene mismatch' }
    if ($null -eq $manifest.files_sha256 -or $manifest.files_sha256 -isnot [pscustomobject]) {
        throw 'Malformed package file inventory'
    }
    $entries = @($manifest.files_sha256.PSObject.Properties)
    if ($entries.Count -ne __FILE_COUNT__) { throw 'Incomplete package file inventory' }
    foreach ($required in @('__ENGINE__', '__GUI__', 'godot/rapier_synthesis.tscn',
                            'godot/scripts/rapier_synthesis_workshop.gd', 'godot/scripts/rapier_owned_session.gd',
                            'Open Physics Workshop.cmd', 'Start Physics Workshop.ps1')) {
        if ($null -eq $manifest.files_sha256.PSObject.Properties[$required]) {
            throw ('Missing required inventory entry: ' + $required)
        }
    }
    $rootPrefix = [IO.Path]::GetFullPath($root + [IO.Path]::DirectorySeparatorChar)
    foreach ($file in $entries) {
        if ([IO.Path]::IsPathRooted($file.Name)) { throw ('Non-relative inventory path: ' + $file.Name) }
        $path = [IO.Path]::GetFullPath((Join-Path $root $file.Name))
        if (-not $path.StartsWith($rootPrefix, [StringComparison]::OrdinalIgnoreCase)) {
            throw ('Inventory path escapes package: ' + $file.Name)
        }
        if ($file.Value -isnot [string] -or $file.Value -cnotmatch '^[0-9a-f]{64}$') {
            throw ('Malformed file digest: ' + $file.Name)
        }
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw ('Missing package file: ' + $file.Name) }
        if ((Get-PackageSha256 $path) -cne $file.Value) {
            throw ('Package file changed: ' + $file.Name)
        }
    }
    $engine = Join-Path $root '__ENGINE__'
    $engineStarted = $true
    Write-Output 'RAPIER_PACKAGE_ENGINE_START'
    & $engine --headless --audio-driver Dummy --path (Join-Path $root 'godot') --editor --quit
    if ($LASTEXITCODE -ne 0) { throw 'Physics workshop import failed' }
    if ($Smoke) {
        if ($GraphicalSmoke) {
            & $engine --audio-driver Dummy --path (Join-Path $root 'godot') --rendering-method gl_compatibility --resolution 1920x1080 '__SCENE__' -- --rapier-synthesis-smoke
        } else {
            & $engine --headless --audio-driver Dummy --path (Join-Path $root 'godot') '__SCENE__' -- --rapier-synthesis-smoke
        }
    } else {
        & $engine --audio-driver Dummy --path (Join-Path $root 'godot') --rendering-method gl_compatibility --resolution 1920x1080 '__SCENE__'
    }
    exit $LASTEXITCODE
} catch {
    $prefix = if ($engineStarted) { 'RAPIER_PACKAGE_ENGINE_FAILED ' } else { 'RAPIER_PACKAGE_REFUSED ' }
    [Console]::Error.WriteLine($prefix + $_.Exception.Message)
    exit 2
}
"""
    script = (script.replace("__SOURCE__", source).replace("__ENGINE__", console)
                    .replace("__GUI__", console.replace("_console.exe", ".exe")).replace("__SCENE__", scene))
    command = ('@echo off\nsetlocal\n'
               'powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Start Physics Workshop.ps1" %*\n'
               'set "rapier_exit=%errorlevel%"\n'
               'if not "%rapier_exit%"=="0" if /i not "%~1"=="-Smoke" pause\n'
               'exit /b %rapier_exit%\n')
    (root / "Open Physics Workshop.cmd").write_text(command, encoding="utf-8", newline="\r\n")
    # Create the script before counting; metadata files are deliberately separate.
    path = root / "Start Physics Workshop.ps1"
    path.write_text(script, encoding="utf-8", newline="\r\n")
    count = sum(1 for item in root.rglob("*") if item.is_file()
                and item.relative_to(root).as_posix() not in METADATA and ".godot" not in item.parts)
    path.write_text(script.replace("__FILE_COUNT__", str(count)), encoding="utf-8", newline="\r\n")


def launch_command(root, graphical=False):
    command = [os.environ.get("COMSPEC", "cmd.exe"), "/d", "/c",
               str(root / "Open Physics Workshop.cmd"), "-Smoke"]
    if graphical:
        command.append("-GraphicalSmoke")
    return command


def verify_launched_paths(row, root, gui_name):
    terminal = row.get("terminal_report", {})
    def normal(path):
        return os.path.normcase(os.path.abspath(path))
    return (bool(terminal.get("project_path")) and bool(terminal.get("executable_path"))
            and normal(terminal["project_path"]) == normal(root / "godot")
            and normal(terminal["executable_path"]) == normal(root / gui_name))


def review(archive, package, manifest, gui_name, evidence, cleanup):
    destination = package.parent / "fresh physics ZIP with spaces"
    cwd = package.parent / "unrelated physics working directory"
    destination.mkdir(exist_ok=False)
    cwd.mkdir(exist_ok=False)
    record = {"schema": "cybersand-rapier-synthesis-fresh-artifact-review/v1", "ok": False,
              "archive_sha256": sha(archive), "source_commit": manifest["source_commit"],
              "extracted_root": str(destination), "unrelated_cwd": str(cwd),
              "owner_physical_acceptance": False, "cases": []}
    receipt = evidence / "fresh-artifact-review.json"
    def save():
        receipt.write_text(json.dumps(record, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    save()
    try:
        expected_files = set(manifest["files_sha256"]) | METADATA
        with zipfile.ZipFile(archive) as bundle:
            if set(bundle.namelist()) != expected_files or bundle.testzip() is not None:
                raise ValueError("ZIP inventory differs from sealed package")
            digests = {}
            for item in bundle.infolist():
                name = PurePosixPath(item.filename)
                if name.is_absolute() or ".." in name.parts or ":" in item.filename:
                    raise ValueError("ZIP has a non-local path")
                payload = bundle.read(item)
                target = destination / item.filename
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(payload)
                digests[item.filename] = hashlib.sha256(payload).hexdigest()
        record["extracted_file_sha256"] = digests
        row = qualify.execute("fresh-zip-launch", launch_command(destination), evidence, 240,
                              "RAPIER_SYNTHESIS_WORKSHOP_SMOKE", cwd=cwd)
        valid = row["status"] == "pass" and verify_launched_paths(row, destination, gui_name)
        record["cases"].append({"kind": "fresh_zip_headless_launch", "passed": valid, "process": row})
        save()
        if not valid:
            raise ValueError("Fresh ZIP did not launch its own intended engine/project")
        cleanup(destination, manifest["files_sha256"])

        manifest_path, seal_path = destination / MANIFEST, destination / SEAL
        target = destination / "godot/scripts/rapier_owned_session.gd"
        originals = {path: path.read_bytes() for path in [manifest_path, seal_path, target]}
        controls = [
            ("missing-manifest", "Missing package manifest"),
            ("malformed-manifest", "Malformed package manifest JSON"),
            ("changed-manifest", "Manifest hash mismatch"),
            ("missing-manifest-digest", "Missing manifest digest"),
            ("malformed-manifest-digest", "Malformed manifest digest"),
            ("incomplete-inventory", "Incomplete package file inventory"),
            ("malformed-file-digest", "Malformed file digest"),
            ("missing-payload", "Missing package file"),
            ("corrupt-payload", "Package file changed"),
        ]
        for kind, message in controls:
            try:
                if kind == "missing-manifest":
                    manifest_path.unlink()
                elif kind == "malformed-manifest":
                    manifest_path.write_bytes(b"{")
                    reseal(destination)
                elif kind == "changed-manifest":
                    manifest_path.write_bytes(originals[manifest_path] + b" ")
                elif kind == "missing-manifest-digest":
                    seal_path.unlink()
                elif kind == "malformed-manifest-digest":
                    seal_path.write_bytes(b"not-a-sha256\n")
                elif kind in {"incomplete-inventory", "malformed-file-digest"}:
                    changed = json.loads(originals[manifest_path])
                    if kind == "incomplete-inventory":
                        del changed["files_sha256"]["godot/scripts/rapier_owned_session.gd"]
                    else:
                        changed["files_sha256"]["godot/scripts/rapier_owned_session.gd"] = "not-a-sha256"
                    write_manifest(destination, changed)
                elif kind == "missing-payload":
                    target.unlink()
                else:
                    target.write_bytes(originals[target] + b"\n# changed artifact control\n")
                row = qualify.execute(kind, launch_command(destination), evidence, 30, cwd=cwd)
                text = (evidence / (kind + ".log")).read_text(encoding='utf-8', errors="replace")
                valid = (row.get("returncode") == 2 and not row.get("timed_out")
                         and "RAPIER_PACKAGE_REFUSED " in text and message in text
                         and "RAPIER_PACKAGE_ENGINE_START" not in text and "Godot Engine v" not in text)
                record["cases"].append({"kind": kind, "expected": "refusal before engine",
                                        "expected_message": message, "passed": valid, "process": row})
                save()
                if not valid:
                    raise ValueError("Generated launcher did not refuse " + kind + " before engine startup")
            finally:
                for path, payload in originals.items():
                    path.write_bytes(payload)
            cleanup(destination, manifest["files_sha256"])

        # A real engine exit status must cross Godot's console wrapper,
        # PowerShell and the actual CMD. Only this copied extraction is changed.
        workshop = destination / "godot/scripts/rapier_synthesis_workshop.gd"
        saved_workshop = workshop.read_bytes()
        control_source = ("extends Node2D\nfunc _ready() -> void:\n"
            "\tprint(\"RAPIER_PACKAGE_EXIT_CONTROL \", JSON.stringify({\"ok\":true, \"expected_exit\":23, "
            "\"executable_path\":OS.get_executable_path(), \"project_path\":ProjectSettings.globalize_path(\"res://\"), "
            "\"scene_path\":scene_file_path}))\n\tget_tree().quit(23)\n").encode("utf-8")
        try:
            workshop.write_bytes(control_source)
            changed = json.loads(originals[manifest_path])
            changed["files_sha256"]["godot/scripts/rapier_synthesis_workshop.gd"] = sha(workshop)
            write_manifest(destination, changed)
            row = qualify.execute("engine-exit-23", launch_command(destination), evidence, 240, cwd=cwd)
            control_text = (evidence / "engine-exit-23.log").read_text(encoding='utf-8', errors="replace")
            try:
                terminal = qualify.terminal_report(control_text, "RAPIER_PACKAGE_EXIT_CONTROL")
            except ValueError as error:
                terminal = {}
                row["terminal_error"] = str(error)
            valid = (row.get("returncode") == 23 and row.get("joined") and not row.get("timed_out")
                     and not row.get("diagnostics") and "RAPIER_PACKAGE_ENGINE_START" in control_text
                     and "RAPIER_PACKAGE_REFUSED" not in control_text
                     and terminal.get("expected_exit") == 23 and terminal.get("scene_path") == manifest["scene"]
                     and verify_launched_paths({"terminal_report": terminal}, destination, gui_name))
            record["cases"].append({"kind": "engine_exit_status_23", "passed": valid,
                                    "expected": "actual engine status 23 propagated through the generated CMD",
                                    "control_script_sha256": sha(workshop), "control_manifest_sha256": sha(manifest_path),
                                    "process": row, "terminal_report": terminal})
            save()
            if not valid:
                raise ValueError("Generated CMD did not propagate the actual control engine's exit status 23")
            cleanup(destination, changed["files_sha256"])
        finally:
            workshop.write_bytes(saved_workshop)
            for path, payload in originals.items():
                path.write_bytes(payload)
        cleanup(destination, manifest["files_sha256"])

        graphical = qualify.execute("fresh-zip-graphical-launch", launch_command(destination, True),
                                    evidence, 120, "RAPIER_SYNTHESIS_WORKSHOP_SMOKE", cwd=cwd)
        graph_text = (evidence / "fresh-zip-graphical-launch.log").read_text(encoding='utf-8', errors="replace")
        graphic_ok = graphical["status"] == "pass" and verify_launched_paths(graphical, destination, gui_name)
        unsupported = (window_close.unsupported_renderer(graph_text) and graphical.get("joined")
                       and not graphical.get("timed_out") and "RAPIER_PACKAGE_ENGINE_START" in graph_text
                       and "SCRIPT ERROR:" not in graph_text)
        record["graphical"] = {"process": graphical, "qualified": graphic_ok,
                               "unsupported_renderer_reported": unsupported,
                               "scope": "Hosted compatibility-renderer smoke; no owner GPU acceptance"}
        save()
        if not graphic_ok and not unsupported:
            raise ValueError("Graphical launcher smoke failed without a diagnosed unavailable renderer")
        cleanup(destination, manifest["files_sha256"])
        owner = window_close.run(destination, cwd, gui_name, manifest["scene"], evidence)
        record["default_owner"] = {"qualified": owner["ok"], "process": owner,
                                   "unsupported_renderer_reported": owner["unsupported_renderer_reported"]}
        save()
        if not owner["ok"] and not (owner["unsupported_renderer_reported"] and owner["joined"]):
            raise ValueError("Actual no-argument owner CMD failed its READY/window-close contract")
        cleanup(destination, manifest["files_sha256"])
        if any(sha(destination / name) != digest for name, digest in digests.items()):
            raise ValueError("Fresh extraction was not restored to identical delivered bytes")
        if sha(archive) != record["archive_sha256"]:
            raise ValueError("Delivered ZIP changed during artifact qualification")
        record["restored_pristine"] = True
        record["graphical_scope"] = ("Hosted graphical smoke and default owner launch qualified"
            if graphic_ok and owner["ok"] else "Headless launch qualified; hosted graphical support unavailable")
        record["ok"] = all(case["passed"] for case in record["cases"])
    except Exception as error:
        record["error"] = f"{type(error).__name__}: {error}"
    save()
    if not record["ok"]:
        raise RuntimeError("Fresh artifact review failed; see " + str(receipt))
    return record

