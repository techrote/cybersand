"""Build and qualify a source-bound, self-contained Windows Atmosphere Lab ZIP."""
from __future__ import annotations

import argparse
from contextlib import contextmanager
import json
import os
from pathlib import Path, PurePosixPath
import shutil
import subprocess
import time
import zipfile

import runtime
from stage import ROOT, sha, stage

SCHEMA = "atmosphere-lab-windows-package-v1"
MANIFEST = "atmosphere-package.json"
COMMAND = "Open Atmosphere Lab.cmd"
POWERSHELL = "Launch-Atmosphere-Lab.ps1"
CONSOLE = "Godot_v4.7-stable_win64_console.exe"
SCENE = "res://scenes/atmosphere_lab.tscn"

PS_LAUNCHER = r'''[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][ValidatePattern('^[0-9a-f]{64}$')][string]$ExpectedManifestHash,
    [switch]$VerifyOnly,
    [switch]$Smoke,
    [switch]$HeadlessSmoke,
    [switch]$Editor,
    [switch]$EditorSmoke,
    [switch]$ProbeExit
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
try {
    $modeCount = 0
    foreach ($mode in @($VerifyOnly, $Smoke, $HeadlessSmoke, $Editor, $EditorSmoke, $ProbeExit)) {
        if ([bool]$mode) { $modeCount++ }
    }
    if ($modeCount -gt 1) { throw 'Choose at most one launch mode.' }
    $root = [IO.Path]::GetFullPath($PSScriptRoot)
    $manifestPath = Join-Path $root 'atmosphere-package.json'
    if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf)) { throw 'Missing package manifest: atmosphere-package.json. Extract the complete ZIP again.' }
    $manifestHash = (Get-FileHash -LiteralPath $manifestPath -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($manifestHash -cne $ExpectedManifestHash) { throw 'Package manifest hash mismatch. Extract the complete original ZIP again.' }
    $sidecarPath = $manifestPath + '.sha256'
    if (-not (Test-Path -LiteralPath $sidecarPath -PathType Leaf)) { throw 'Missing package manifest hash sidecar. Extract the complete ZIP again.' }
    if ((Get-Content -LiteralPath $sidecarPath -Raw).Trim() -cne $ExpectedManifestHash) { throw 'Package manifest hash sidecar mismatch.' }
    $manifest = Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($manifest.schema -cne 'atmosphere-lab-windows-package-v1') { throw 'Unsupported package manifest schema.' }
    $prefix = $root.TrimEnd([char]'\', [char]'/') + [IO.Path]::DirectorySeparatorChar
    $fileCount = 0
    foreach ($property in $manifest.files_sha256.PSObject.Properties) {
        $relative = [string]$property.Name
        if ($relative.StartsWith('/') -or $relative.Contains('\') -or $relative.Contains(':') -or $relative.Contains('//')) { throw ('Unsafe packaged path: ' + $relative) }
        foreach ($part in $relative.Split('/')) {
            if ($part -eq '' -or $part -eq '.' -or $part -eq '..') { throw ('Unsafe packaged path: ' + $relative) }
        }
        $path = [IO.Path]::GetFullPath((Join-Path $root $relative))
        if (-not $path.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) { throw ('Packaged path leaves its folder: ' + $relative) }
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw ('Missing packaged file: ' + $relative + '. Extract the complete ZIP again.') }
        if ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant() -cne [string]$property.Value) { throw ('Packaged file hash mismatch: ' + $relative + '. Extract the complete original ZIP again.') }
        $fileCount++
    }
    if ($fileCount -lt 5) { throw 'Package manifest file inventory is incomplete.' }
    $project = Join-Path $root 'project'
    $engine = Join-Path $root 'runtime/Godot_v4.7-stable_win64_console.exe'
    $verified = [ordered]@{ source_commit = $manifest.source_commit; manifest_sha256 = $manifestHash; project = $project; files = $fileCount }
    Write-Output ('ATMOSPHERE_PACKAGE_VERIFIED:' + ($verified | ConvertTo-Json -Compress))
    if ($VerifyOnly) { exit 0 }
    $versionOutput = @(& $engine --version)
    $versionExit = $LASTEXITCODE
    $version = ($versionOutput -join [Environment]::NewLine).Trim()
    if ($versionExit -ne 0 -or $version -cne $manifest.godot_version) { throw ('Packaged Godot version check failed: ' + $version) }
    $engineArguments = @('--path', $project, '--audio-driver', 'Dummy')
    if ($ProbeExit) {
        $engineArguments += @('--headless', '--script', 'res://launcher_exit_probe.gd')
    } elseif ($EditorSmoke) {
        $engineArguments += @('--headless', '--editor', '--quit-after', '8', 'res://scenes/atmosphere_lab.tscn')
    } elseif ($Editor) {
        $engineArguments += @('--editor', '--rendering-driver', 'opengl3_angle', 'res://scenes/atmosphere_lab.tscn')
    } elseif ($HeadlessSmoke) {
        $engineArguments += @('--headless', '--quit-after', '16')
    } else {
        $engineArguments += @('--rendering-driver', 'opengl3_angle')
        if ($Smoke) { $engineArguments += @('--quit-after', '16') }
    }
    $launch = [ordered]@{ engine = $engine; project = $project; scene = 'res://scenes/atmosphere_lab.tscn'; arguments = $engineArguments }
    Write-Output ('ATMOSPHERE_PACKAGE_LAUNCH:' + ($launch | ConvertTo-Json -Compress))
    & $engine @engineArguments
    $engineExit = $LASTEXITCODE
    if ($null -eq $engineExit) { throw 'Packaged Godot returned no exit status.' }
    exit ([int]$engineExit)
} catch {
    [Console]::Error.WriteLine('Atmosphere Lab could not start: ' + $_.Exception.Message)
    exit 2
}
'''

EXIT_PROBE = '''extends SceneTree

func _initialize() -> void:
    print("ATMOSPHERE_EXIT_PROBE:23")
    quit(23)
'''


def command(manifest_hash: str) -> bytes:
    text = f'''@echo off
setlocal
set "PSModulePath=%SystemRoot%\\System32\\WindowsPowerShell\\v1.0\\Modules"
if not exist "%~dp0{POWERSHELL}" (
  echo Atmosphere Lab could not start: missing {POWERSHELL}. Extract the complete ZIP again. 1>&2
  exit /b 2
)
"%SystemRoot%\\System32\\WindowsPowerShell\\v1.0\\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%~dp0{POWERSHELL}" -ExpectedManifestHash {manifest_hash} %*
set "ATMOSPHERE_EXIT=%errorlevel%"
if not "%ATMOSPHERE_EXIT%"=="0" if "%~1"=="" pause
exit /b %ATMOSPHERE_EXIT%
'''
    return text.replace("\n", "\r\n").encode("ascii")


def safe_name(name: str) -> bool:
    return (bool(name) and not name.startswith("/") and "\\" not in name and ":" not in name
            and all(part not in ("", ".", "..") for part in name.split("/")))


def write_json(path: Path, value: dict) -> None:
    path.write_bytes((json.dumps(value, indent=2, sort_keys=True) + "\n").encode("utf-8"))


def readme(source: dict) -> str:
    return f'''# CyberSand Atmosphere Laboratory — Windows evaluator

Source commit: {source["source_commit"]}. Source had local changes: {source["source_dirty"]}.
Disposition: Research / Draft-HOLD. Native-independent atmosphere proxies only.

Extract the complete ZIP to a writable folder, then double-click **{COMMAND}**.
The launcher verifies the packaged files and starts the included exact Godot 4.7
runtime. Python, the repository checkout, a separate Godot installation and Rapier
are not required. Keep the project, runtime, manifest and launchers together.
The package can be moved after extraction and launched from a different directory.

The evaluator offers 13 atmospheric specimens. Use the on-screen controls;
SPACE pauses, R resets, TAB changes specimen, V toggles vectors, and T toggles
the lattice. Middle-drag pans and the wheel zooms. Use the Traverse button to
start or stop the traversal proxy. Shift-click seeds a material source.
Read docs/operations/atmosphere-lab-evaluation.md for the
complete controls and the limits of this evidence.

From a command prompt, "{COMMAND}" -VerifyOnly verifies the payload without
starting Godot. -Editor opens the shipped scene in the included editor.
CI-only modes are -Smoke (graphical), -HeadlessSmoke, -EditorSmoke, and
-ProbeExit (deliberately returns exit status 23 to test propagation).
Choose at most one mode. Normal interactive launch takes no arguments.

Verification fails with a specific missing-file or hash-mismatch message. Extract
the complete original ZIP again; do not disable the checks. Generated Godot editor
cache under project/.godot is outside the immutable payload inventory.
Payload hashes detect incomplete extraction and changed packaged files. Compare
the ZIP SHA256 sidecar from the same published evidence for whole-archive
integrity. These hashes are not signatures or proof of authenticity if both the
package and its bootstrap are replaced.

This cloud artifact does not establish physical Windows flight feel, owner
acceptance, aircraft force interpretation or Material Renaissance integration.
Runtime redistribution notices are in runtime/notices. Repository license and
third-party status files are copied alongside this document.
'''


def build(runtime_directory: Path, output: Path, require_clean_source: bool = False) -> dict:
    output = output.resolve()
    if output.exists() and any(output.iterdir()):
        raise ValueError("Package output must be empty; previous attempts are retained")
    runtime_directory = runtime_directory.resolve()
    engine = runtime.verify_directory(runtime_directory, "windows")
    commit = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
    output.mkdir(parents=True, exist_ok=True)
    bundle = output / ("CyberSand Atmosphere Lab " + commit[:12])
    bundle.mkdir()
    source = stage(bundle / "project")
    if require_clean_source and source["source_dirty"]:
        raise ValueError("CI packaging requires a clean source checkout; generated evidence must stay outside it")
    if not (bundle / "project/scenes/atmosphere_lab.tscn").is_file():
        raise ValueError("The staged evaluator scene is absent; do not publish an incomplete package")
    if source["source_commit"] != commit:
        raise ValueError("Source commit changed during package construction")
    (bundle / "project/launcher_exit_probe.gd").write_bytes(EXIT_PROBE.encode("utf-8"))
    for name in engine["files_sha256"]:
        destination = bundle / "runtime" / name
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(runtime_directory / name, destination)
    shutil.copyfile(runtime_directory / "ENGINE.json", bundle / "runtime/ENGINE.json")
    (bundle / POWERSHELL).write_bytes(PS_LAUNCHER.replace("\n", "\r\n").encode("utf-8"))
    (bundle / "README.md").write_bytes(readme(source).encode("utf-8"))
    guide = ROOT / "docs/operations/atmosphere-lab-evaluation.md"
    if not guide.is_file():
        raise ValueError("The evaluator guide is absent; the portable package must include its instructions")
    included_docs = [guide]
    included_docs += [ROOT / name for name in ("LICENSE", "LICENSE.md", "LICENSE_STATUS.md", "THIRD_PARTY_NOTICES.md")
                      if (ROOT / name).is_file()]
    for path in included_docs:
        destination = bundle / path.relative_to(ROOT)
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(path, destination)
    files = {path.relative_to(bundle).as_posix(): sha(path) for path in sorted(bundle.rglob("*")) if path.is_file()}
    if len({name.casefold() for name in files}) != len(files):
        raise ValueError("Package paths collide on Windows")
    manifest = {"schema": SCHEMA, "source_commit": commit, "source_dirty": source["source_dirty"],
                "godot_version": engine["expected_version"], "runtime_version_executed": engine["version_executed"],
                "runtime_archive_sha256": engine["archive_sha256"], "project": "project", "scene": SCENE,
                "files_sha256": files, "bootstrap_integrity": "Manifest hash embedded in CMD; whole CMD covered by ZIP SHA256",
                "tools_sha256": {path.relative_to(ROOT).as_posix(): sha(path)
                                  for path in sorted((ROOT / "tools/atmosphere_lab").glob("*.py"))}}
    write_json(bundle / MANIFEST, manifest)
    manifest_hash = sha(bundle / MANIFEST)
    (bundle / (MANIFEST + ".sha256")).write_bytes((manifest_hash + "\n").encode("ascii"))
    (bundle / COMMAND).write_bytes(command(manifest_hash))
    verify_payload(bundle, manifest_hash)
    archive = output / (bundle.name + ".zip")
    with zipfile.ZipFile(archive, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as container:
        for path in sorted(bundle.rglob("*")):
            if not path.is_file():
                continue
            info = zipfile.ZipInfo(bundle.name + "/" + path.relative_to(bundle).as_posix(), (1980, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o100644 << 16
            with path.open("rb") as origin, container.open(info, "w") as destination:
                shutil.copyfileobj(origin, destination)
    archive_hash = runtime.digest(archive)
    (output / (archive.name + ".sha256")).write_bytes((archive_hash + "  " + archive.name + "\n").encode("ascii"))
    receipt = {"schema": SCHEMA, "source_commit": commit, "source_dirty": source["source_dirty"],
               "bundle": str(bundle), "archive": str(archive), "archive_sha256": archive_hash,
               "archive_bytes": archive.stat().st_size, "manifest_sha256": manifest_hash,
               "command_sha256": sha(bundle / COMMAND), "powershell_sha256": sha(bundle / POWERSHELL),
               "runtime": engine, "launcher_qualification": "not executed", "physical_owner_acceptance": False}
    write_json(output / "package-receipt.json", receipt)
    return receipt


def verify_payload(bundle: Path, expected_manifest: str) -> dict:
    if sha(bundle / MANIFEST) != expected_manifest:
        raise ValueError("Package manifest hash mismatch")
    manifest = json.loads((bundle / MANIFEST).read_text(encoding="utf-8"))
    if manifest.get("schema") != SCHEMA:
        raise ValueError("Unexpected package manifest schema")
    if (bundle / (MANIFEST + ".sha256")).read_text(encoding="ascii").strip() != expected_manifest:
        raise ValueError("Package manifest sidecar mismatch")
    if (bundle / COMMAND).read_bytes() != command(expected_manifest):
        raise ValueError("Generated command launcher differs")
    for name, expected in manifest["files_sha256"].items():
        if not safe_name(name) or sha(bundle / name) != expected:
            raise ValueError("Package payload differs: " + name)
    return manifest


def extract_package(receipt: dict, destination: Path) -> Path:
    if destination.exists() and any(destination.iterdir()):
        raise ValueError("Launcher extraction directory must be empty")
    archive = Path(receipt["archive"])
    if runtime.digest(archive) != receipt["archive_sha256"]:
        raise ValueError("Package ZIP changed before launcher qualification")
    destination.mkdir(parents=True, exist_ok=True)
    root_name = Path(receipt["bundle"]).name
    with zipfile.ZipFile(archive) as container:
        infos = container.infolist()
        names = [info.filename for info in infos]
        if len({name.casefold() for name in names}) != len(names):
            raise ValueError("Package ZIP contains duplicate paths")
        if sum(info.file_size for info in infos) > 900_000_000:
            raise ValueError("Package ZIP exceeds its extraction size bound")
        for info in infos:
            if not safe_name(info.filename) or PurePosixPath(info.filename).parts[0] != root_name:
                raise ValueError("Unsafe or unexpected package ZIP path")
            target = destination / info.filename
            target.parent.mkdir(parents=True, exist_ok=True)
            with container.open(info) as origin, target.open("xb") as output:
                shutil.copyfileobj(origin, output)
    bundle = destination / root_name
    verify_payload(bundle, receipt["manifest_sha256"])
    return bundle


@contextmanager
def altered(path: Path, mode: str):
    if mode == "missing":
        saved = path.with_name(path.name + ".qualification-save")
        path.rename(saved)
        try:
            yield
        finally:
            saved.rename(path)
    else:
        original = path.read_bytes()
        path.write_bytes(original + b"\nQUALIFICATION CORRUPTION\n")
        try:
            yield
        finally:
            path.write_bytes(original)


def execute_launcher(launcher: Path, argument: str, cwd: Path, timeout: float = 120) -> dict:
    started = time.perf_counter()
    invocation = ["cmd.exe", "/d", "/c", "call", str(launcher), argument]
    process = subprocess.Popen(invocation, cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                               creationflags=subprocess.CREATE_NEW_PROCESS_GROUP)
    timed_out = False
    try:
        output, _ = process.communicate(timeout=timeout)
    except subprocess.TimeoutExpired:
        timed_out = True
        subprocess.run(["taskkill", "/PID", str(process.pid), "/T", "/F"], capture_output=True, timeout=30, check=False)
        output, _ = process.communicate(timeout=15)
    return {"invocation": invocation, "cwd": str(cwd), "exit_code": process.returncode,
            "timed_out": timed_out, "seconds": time.perf_counter() - started,
            "output": output.decode("utf-8", errors="replace")}


def qualify_launchers(receipt: dict, evidence: Path) -> dict:
    if os.name != "nt":
        raise ValueError("Actual Windows launcher qualification requires Windows; it is not emulated or silently skipped")
    evidence = evidence.resolve()
    if evidence.exists() and any(evidence.iterdir()):
        raise ValueError("Launcher evidence directory must be empty; previous attempts are retained")
    evidence.mkdir(parents=True, exist_ok=True)
    bundle = extract_package(receipt, evidence / "extracted path with spaces")
    foreign = evidence / "unrelated working directory with spaces"
    foreign.mkdir()
    (foreign / "project.godot").write_bytes(b'config_version=5\n[application]\nrun/main_scene="res://decoy.tscn"\n')
    (foreign / "decoy.tscn").write_bytes(b'[gd_scene load_steps=2 format=3]\n[ext_resource type="Script" path="res://decoy.gd" id="1"]\n[node name="ForeignProject" type="Node"]\nscript = ExtResource("1")\n')
    (foreign / "decoy.gd").write_bytes(b'extends Node\nfunc _ready():\n    print("ATMOSPHERE_DECOY_USED")\n    get_tree().quit(99)\n')
    (foreign / "launcher_exit_probe.gd").write_bytes(b'extends SceneTree\nfunc _initialize():\n    print("ATMOSPHERE_DECOY_USED")\n    quit(99)\n')
    result = {"schema": "atmosphere-lab-launcher-qualification-v1", "source_commit": receipt["source_commit"],
              "archive_sha256": receipt["archive_sha256"], "manifest_sha256": receipt["manifest_sha256"],
              "platform": "Windows", "extracted_bundle": str(bundle), "foreign_cwd": str(foreign),
              "physical_owner_acceptance": False, "passed": False, "cases": []}
    write_json(evidence / "receipt.json", result)

    def case(name: str, argument: str, expected_exit: int, expected_text: str | None = None) -> None:
        run = execute_launcher(bundle / COMMAND, argument, foreign)
        text = run.pop("output")
        log = evidence / (name + ".log")
        log.write_bytes(text.encode("utf-8"))
        errors = []
        if run["timed_out"] or run["exit_code"] != expected_exit:
            errors.append(f"Expected exit {expected_exit}; observed {run['exit_code']}; timeout={run['timed_out']}")
        if expected_text is not None and expected_text not in text:
            errors.append("Expected explanatory output is absent: " + expected_text)
        if "ATMOSPHERE_DECOY_USED" in text:
            errors.append("Launcher used the foreign working directory's decoy project")
        verified = [line.partition(":")[2] for line in text.splitlines() if line.startswith("ATMOSPHERE_PACKAGE_VERIFIED:")]
        launches = [line.partition(":")[2] for line in text.splitlines() if line.startswith("ATMOSPHERE_PACKAGE_LAUNCH:")]
        positive = expected_exit in (0, 23)
        if positive:
            if len(verified) != 1:
                errors.append("Exactly one successful payload verification marker is required")
            else:
                try:
                    record = json.loads(verified[0])
                    if (Path(record["project"]).resolve() != (bundle / "project").resolve()
                            or record["source_commit"] != receipt["source_commit"]
                            or record["manifest_sha256"] != receipt["manifest_sha256"]):
                        errors.append("Verification marker does not identify the extracted package")
                except (ValueError, KeyError, TypeError):
                    errors.append("Invalid payload verification marker")
            expected_launches = 0 if argument == "-VerifyOnly" else 1
            if len(launches) != expected_launches:
                errors.append("Unexpected engine launch marker count")
            elif launches:
                try:
                    record = json.loads(launches[0])
                    if (Path(record["project"]).resolve() != (bundle / "project").resolve()
                            or Path(record["engine"]).resolve() != (bundle / "runtime" / CONSOLE).resolve()
                            or record["scene"] != SCENE):
                        errors.append("Launcher did not invoke the extracted engine and intended scene")
                except (ValueError, KeyError, TypeError):
                    errors.append("Invalid engine launch marker")
            if "SCRIPT ERROR:" in text or "ERROR:" in text:
                errors.append("Godot reported an engine or script error")
        elif verified or launches:
            errors.append("A damaged package reached successful verification or engine launch")
        run.update({"name": name, "argument": argument, "expected_exit": expected_exit,
                    "log": log.name, "log_sha256": sha(log), "passed": not errors, "errors": errors})
        result["cases"].append(run)
        write_json(evidence / "receipt.json", result)

    case("verify-from-foreign-cwd", "-VerifyOnly", 0)
    case("main-scene-headless", "-HeadlessSmoke", 0)
    case("main-scene-rendered", "-Smoke", 0)
    case("editor-scene", "-EditorSmoke", 0)
    case("engine-exit-propagation", "-ProbeExit", 23, "ATMOSPHERE_EXIT_PROBE:23")
    damages = [
        ("manifest-corrupt", MANIFEST, "corrupt", "Package manifest hash mismatch"),
        ("manifest-missing", MANIFEST, "missing", "Missing package manifest:"),
        ("sidecar-corrupt", MANIFEST + ".sha256", "corrupt", "Package manifest hash sidecar mismatch"),
        ("sidecar-missing", MANIFEST + ".sha256", "missing", "Missing package manifest hash sidecar"),
        ("source-corrupt", "project/scripts/atmosphere_lab/plume_field.gd", "corrupt", "Packaged file hash mismatch:"),
        ("scene-missing", "project/scenes/atmosphere_lab.tscn", "missing", "Missing packaged file:"),
        ("runtime-missing", "runtime/" + CONSOLE, "missing", "Missing packaged file:"),
        ("powershell-missing", POWERSHELL, "missing", "missing " + POWERSHELL),
    ]
    for name, relative, mode, expected in damages:
        with altered(bundle / relative, mode):
            case(name, "-HeadlessSmoke", 2, expected)
    verify_payload(bundle, receipt["manifest_sha256"])
    result["passed"] = all(item["passed"] for item in result["cases"])
    result["checks"] = len(result["cases"])
    result["failures"] = [item["name"] for item in result["cases"] if not item["passed"]]
    write_json(evidence / "receipt.json", result)
    return result


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--runtime", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--qualify-launchers", action="store_true")
    parser.add_argument("--require-clean-source", action="store_true", help="Refuse a dirty source checkout for CI publication")
    parser.add_argument("--evidence", type=Path, help="Fresh directory for actual Windows launcher results")
    args = parser.parse_args()
    receipt = None
    try:
        if args.qualify_launchers and args.evidence is None:
            raise ValueError("--qualify-launchers requires --evidence")
        receipt = build(args.runtime, args.output, args.require_clean_source)
        passed = True
        if args.qualify_launchers:
            qualification = qualify_launchers(receipt, args.evidence)
            passed = qualification["passed"]
            receipt["launcher_qualification"] = "passed" if passed else "failed"
            receipt["launcher_evidence"] = str(args.evidence.resolve() / "receipt.json")
            receipt["launcher_evidence_sha256"] = sha(args.evidence / "receipt.json")
            write_json(args.output.resolve() / "package-receipt.json", receipt)
        print(json.dumps({"passed": passed, "archive": receipt["archive"], "sha256": receipt["archive_sha256"],
                          "launcher_qualification": receipt["launcher_qualification"]}), flush=True)
        return 0 if passed else 1
    except (OSError, ValueError, KeyError, subprocess.SubprocessError, zipfile.BadZipFile) as error:
        if receipt is not None:
            receipt["launcher_qualification"] = "failed"
            receipt["error"] = str(error)
            write_json(args.output.resolve() / "package-receipt.json", receipt)
        print(json.dumps({"passed": False, "error": str(error)}), flush=True)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
