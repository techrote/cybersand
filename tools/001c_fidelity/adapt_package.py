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
    if source!="676dc22503259c91a481960459f607027d270d0f": raise ValueError("not the corrected 001C exact candidate")
    fixture=Path(sys.argv[2]).resolve(strict=True)
    recipe=json.loads(fixture.read_text(encoding="utf-8"))
    if recipe.get("extent")!=[1280,1024] or len(recipe.get("edits",[]))!=1530: raise ValueError("owner recipe extent or population differs")
    directory=root/"owner-fixtures"
    directory.mkdir()
    (directory/"setup-claude-water-silly-adv2.json").write_bytes(fixture.read_bytes())
    script=root/"Start-WaterLab.ps1"
    launcher=r'''$ErrorActionPreference='Stop'
$root=$PSScriptRoot
$source='__WATER_SOURCE_PIN__'
& "$root/tools/acceptance/gentek80_owner.ps1" -Action VerifyPayload -PackagePath $root -ExpectedSource $source
$base=Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) ('CyberSand-001C-ClaudeFidelity-'+$source.Substring(0,12))
$run=Join-Path $base ('run-'+[Guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($run)|Out-Null
$env:LOCALAPPDATA=Join-Path $base 'Local'
$env:APPDATA=Join-Path $base 'Roaming'
[IO.Directory]::CreateDirectory($env:LOCALAPPDATA)|Out-Null
[IO.Directory]::CreateDirectory($env:APPDATA)|Out-Null
$env:CYBERSAND_SOURCE_REVISION=$source
$fixtureDir=Join-Path $env:APPDATA 'Godot/app_userdata/Cyber Sand Reference Sandbox/workbench'
[IO.Directory]::CreateDirectory($fixtureDir)|Out-Null
$fixturePath=Join-Path $fixtureDir 'setup-claude-water-silly-adv2.json'
if(-not(Test-Path -LiteralPath $fixturePath)){Copy-Item -LiteralPath (Join-Path $root 'owner-fixtures/setup-claude-water-silly-adv2.json') -Destination $fixturePath}
try {
    Copy-Item -LiteralPath (Join-Path $root 'godot') -Destination $run -Recurse
    $project=Join-Path $run 'godot'
    $console=Join-Path $root 'Godot_v4.7-stable_win64_console.exe'
    & $console --headless --path $project --editor --quit
    if($LASTEXITCODE -ne 0){throw 'Candidate import failed'}
    $gui=Join-Path $root 'Godot_v4.7-stable_win64.exe'
    $p=Start-Process -FilePath $gui -WorkingDirectory $run -ArgumentList @('--path',('"'+$project+'"'),'--','--workbench','--claude-fast-lip') -PassThru
    Write-Output "PACKAGED WORKBENCH STARTED: PID=$($p.Id)"
    $p.WaitForExit()
    Write-Output "PACKAGED WORKBENCH EXITED: PID=$($p.Id); exit=$($p.ExitCode)"
    if($p.ExitCode -ne 0){throw "Workbench exited with $($p.ExitCode)"}
} finally {
    # Only this invocation's generated project copy; saves live separately.
    Remove-Item -LiteralPath $run -Recurse -Force
}
'''.replace("__WATER_SOURCE_PIN__",source)
    if "$env:CYBERSAND_SOURCE_REVISION=$source" not in launcher or "__WATER_SOURCE_PIN__" in launcher:
        raise ValueError("launcher source pin substituted incorrectly")
    script.write_text(launcher,encoding="utf-8")
    (root/"Verify and Open Workbench.cmd").write_text(
        '@echo off\ncd /d "%~dp0"\npowershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Start-WaterLab.ps1"\nexit /b %errorlevel%\n',
        encoding="utf-8",newline="\r\n")
    manifest.update(purpose="001C Claude fidelity Draft/HOLD owner candidate",files_sha256=hashes(root))
    path.write_text(json.dumps(manifest,indent=2,sort_keys=True)+"\n",encoding="utf-8")
    print("Bound Water Lab portable launch to",source,len(manifest["files_sha256"]),"files")

if __name__=="__main__": main()
