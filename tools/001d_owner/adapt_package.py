#!/usr/bin/env python3
"""Keep the exact portable payload immutable; launch an isolated disposable copy."""
import hashlib
import json
from pathlib import Path
import sys

def hashes(root):
    return {p.relative_to(root).as_posix():hashlib.sha256(p.read_bytes()).hexdigest()
            for p in sorted(root.rglob("*")) if p.is_file() and p.name!="candidate-manifest.json"}

def main():
    root=Path(sys.argv[1]).resolve(strict=True)
    path=root/"candidate-manifest.json"
    manifest=json.loads(path.read_text(encoding="utf-8"))
    if hashes(root)!=manifest["files_sha256"]: raise ValueError("original package inventory mismatch")
    source=manifest["source_commit"]
    script=root/"Start-Workbench.ps1"
    launcher=r'''$ErrorActionPreference='Stop'
$root=$PSScriptRoot
$source='__WORKBENCH_SOURCE_PIN__'
& "$root/tools/acceptance/gentek80_owner.ps1" -Action VerifyPayload -PackagePath $root -ExpectedSource $source
$base=Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) ('CyberSand-001D-Workbench-'+$source.Substring(0,12))
$run=Join-Path $base ('run-'+[Guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($run)|Out-Null
$env:LOCALAPPDATA=Join-Path $base 'Local'
$env:APPDATA=Join-Path $base 'Roaming'
[IO.Directory]::CreateDirectory($env:LOCALAPPDATA)|Out-Null
[IO.Directory]::CreateDirectory($env:APPDATA)|Out-Null
$env:CYBERSAND_SOURCE_REVISION=$source
try {
    Copy-Item -LiteralPath (Join-Path $root 'godot') -Destination $run -Recurse
    $project=Join-Path $run 'godot'
    $console=Join-Path $root 'Godot_v4.7-stable_win64_console.exe'
    & $console --headless --path $project --editor --quit
    if($LASTEXITCODE -ne 0){throw 'Candidate import failed'}
    $gui=Join-Path $root 'Godot_v4.7-stable_win64.exe'
    $p=Start-Process -FilePath $gui -WorkingDirectory $run -ArgumentList @('--path',('"'+$project+'"'),'--','--workbench') -PassThru
    Write-Output "PACKAGED WORKBENCH STARTED: PID=$($p.Id)"
    $p.WaitForExit()
    Write-Output "PACKAGED WORKBENCH EXITED: PID=$($p.Id); exit=$($p.ExitCode)"
    if($p.ExitCode -ne 0){throw "Workbench exited with $($p.ExitCode)"}
} finally {
    # Only this invocation's generated project copy; saves live separately.
    Remove-Item -LiteralPath $run -Recurse -Force
}
'''.replace("__WORKBENCH_SOURCE_PIN__",source)
    if "$env:CYBERSAND_SOURCE_REVISION=$source" not in launcher or "__WORKBENCH_SOURCE_PIN__" in launcher:
        raise ValueError("launcher source pin substituted incorrectly")
    script.write_text(launcher,encoding="utf-8")
    (root/"Verify and Open Workbench.cmd").write_text(
        '@echo off\ncd /d "%~dp0"\npowershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Start-Workbench.ps1"\nexit /b %errorlevel%\n',
        encoding="utf-8",newline="\r\n")
    (root/"READ-ME.md").write_text("# CyberSand 001D — Workbench owner evaluator\nEvaluation only / Draft HOLD. Source 9db74559980b7e4b2f44f8c2f46e154431f0d1c4. This is #979 alone, not 001C or 001A. The pinned 001B helper supplies licensed dependencies only.\nExtract the complete inner ZIP into a fresh directory. Double-click Open Workbench.cmd. The launcher verifies the payload, uses a disposable project copy, and keeps saves in a separate local profile. Close normally.\n1. At 1920x1080, inspect FPS, frame time, actual completed tick Hz, simulation/worker-step time, render exchange/copy/upload, applied Water identity and requested/capacity/observed workers. Playing should show positive sampled rate; pause or preparation resets to zero. Details enables observed participation samples.\n2. Pause, choose Taper Line in PAINT, choose a solid material, radius 4 or larger, then drag from wide base to thin tip. Reverse drag direction. Exact bounded preview should match application; large previews are labelled bounds-only. Right mouse remains ordinary erase.\n3. Undo/Redo, save a named authored start, close and reopen, load it and verify retained shape, then resume simulation.\n4. Check ordinary, ocean and vehicle Water settings remain accessible and unchanged; verify toolbar fits your display. Hover for full metrics if wrapped.\n5. Report preview, readback, persistence, layout, normal exit and physical performance observations. No merge, runtime promotion or default change is authorized. Hosted qualification is not physical owner acceptance.\n",encoding="utf-8")
    manifest.update(purpose="001D Workbench Taper Line and live metrics Draft/HOLD owner candidate",files_sha256=hashes(root))
    path.write_text(json.dumps(manifest,indent=2,sort_keys=True)+"\n",encoding="utf-8")
    print("Bound Workbench portable launch to",source,len(manifest["files_sha256"]),"files")

if __name__=="__main__": main()
