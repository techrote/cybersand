param([Parameter(Mandatory=$true)][string]$Package,[Parameter(Mandatory=$true)][string]$Evidence,[Parameter(Mandatory=$true)][string]$Source,[switch]$Headless)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$root=(Resolve-Path -LiteralPath $Package).Path
$e=[IO.Path]::GetFullPath($Evidence)
if(Test-Path -LiteralPath $e){throw 'Evidence directory must be new'}
New-Item -ItemType Directory -Path $e | Out-Null
$profile=Join-Path $e 'isolated-profile'
$oldApp=$env:APPDATA
$oldLocal=$env:LOCALAPPDATA
$env:APPDATA=Join-Path $profile 'Roaming'
$env:LOCALAPPDATA=Join-Path $profile 'Local'
New-Item -ItemType Directory -Force $env:APPDATA,$env:LOCALAPPDATA | Out-Null
$env:CYBERSAND_SOURCE_REVISION=$Source
if($Headless){Remove-Item Env:PAINT_CAPTURE_DIR -ErrorAction SilentlyContinue}else{$env:PAINT_CAPTURE_DIR=Join-Path $e 'frames'}
$console=Join-Path $root 'Godot_v4.7-stable_win64_console.exe'
$project=Join-Path $root 'godot'
function Invoke-Checked([string]$label,[string[]]$argv,[int]$limit){
    $std=Join-Path $e "$label.stdout.log"
    $err=Join-Path $e "$label.stderr.log"
    $p=Start-Process -FilePath $console -WorkingDirectory $e -ArgumentList $argv -PassThru -RedirectStandardOutput $std -RedirectStandardError $err
    try{
        if(-not $p.WaitForExit($limit*1000)){throw "$label timed out"}
        $p.Refresh()
        if($p.ExitCode -ne 0){Get-Content $std,$err -Tail 60;throw "$label exited $($p.ExitCode)"}
        if(Select-String -Path $std,$err -Pattern 'SCRIPT ERROR:|Parse Error:|Failed to load script' -Quiet){throw "$label emitted script/load error"}
    }finally{
        if(-not $p.HasExited){Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue}
    }
    Write-Host "$label completed naturally"
}
try{
    Invoke-Checked 'import' @('--headless','--path',('"'+$project+'"'),'--editor','--quit') 1200
    $rows=@()
    foreach($phase in @('author','reopen')){
        if($phase -eq 'reopen'){$env:PAINT_REOPEN='1';$min=15}else{Remove-Item Env:PAINT_REOPEN -ErrorAction SilentlyContinue;$min=if($Headless){81}else{83}}
        # Explicit ANGLE selection is the original successful 001C Windows displayed route.
        # It avoids OpenGL auto-fallback without changing the 001D product or its deadlines.
        $flags=if($Headless){@('--headless')}else{@('--rendering-driver','opengl3_angle')}
        $argv=@($flags)+@('--path',('"'+$project+'"'),'--script','res://tests/test_paint_editor_workbench.gd')
        Invoke-Checked $phase $argv 1800
        $terminal=@(Get-Content (Join-Path $e "$phase.stdout.log") | Where-Object {$_ -match '^PAINT_EDITOR_WORKBENCH \{'})
        if($terminal.Count -ne 1){throw "$phase terminal receipt missing or ambiguous"}
        $row=$terminal[0].Substring('PAINT_EDITOR_WORKBENCH '.Length) | ConvertFrom-Json
        if($row.checks -lt $min -or @($row.failures).Count -ne 0 -or ($phase -eq 'reopen' -and $row.reopen -ne '1') -or ($phase -eq 'author' -and $row.reopen -ne '')){throw "$phase failed original/additive assertion floor"}
        $rows+=@{phase=$phase;receipt=$row;natural_exit=0}
    }
    $hashes=@{}
    if(-not $Headless){
        $frames=@(Get-ChildItem -LiteralPath $env:PAINT_CAPTURE_DIR -Filter '*.png' -File)
        if($frames.Count -lt 2){throw 'Displayed authoring captures missing'}
        foreach($f in $frames){$hashes[$f.Name]=(Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256).Hash.ToLowerInvariant()}
    }
    @{source=$Source;success=$true;displayed=(-not $Headless);rows=$rows;frames_sha256=$hashes;renderer_request=$(if($Headless){'headless'}else{'opengl3_angle'})}|ConvertTo-Json -Depth 9|Set-Content -LiteralPath (Join-Path $e 'paint-receipt.json') -Encoding UTF8
}finally{
    $env:APPDATA=$oldApp
    $env:LOCALAPPDATA=$oldLocal
    Remove-Item Env:PAINT_REOPEN,Env:PAINT_CAPTURE_DIR -ErrorAction SilentlyContinue
}
