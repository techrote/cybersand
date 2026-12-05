# Preserve the sealed payload; Godot imports only into a fresh runnable copy.
[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$ExpectedSource,
    [string]$ExpectedManifestSha256,
    [ValidateSet('Boat','Workbench')][string]$Mode='Boat',
    [ValidateSet('','archipelago','coastal_trench','reef_passage','cargo_route')][string]$Expedition='',
    [switch]$VerifyOnly,
    [switch]$SmokeTest
)
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$global:LASTEXITCODE = 0
if ($Expedition -and $Mode -ne 'Boat') { throw 'Expedition requires Boat mode' }
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
$verifier = Join-Path $root 'tools/acceptance/gentek80_owner.ps1'
$verifyArgs = @{Action='VerifyPayload';PackagePath=$root;ExpectedSource=$ExpectedSource}
if ($ExpectedManifestSha256) { $verifyArgs.ExpectedManifestSha256=$ExpectedManifestSha256 }
Write-Output "Checking sealed Pixelboats payload: $ExpectedSource"
& $verifier @verifyArgs
if ($LASTEXITCODE -ne 0) { throw 'Pixelboats payload verification failed' }
if ($VerifyOnly) { exit 0 }
$manifest = Get-Content -LiteralPath (Join-Path $root 'candidate-manifest.json') -Raw | ConvertFrom-Json
# Match the verifier's stock-Windows .NET hash path; module autoload differs
# between Windows PowerShell and the parent hosted PowerShell process.
$manifestHasher = [Security.Cryptography.SHA256]::Create()
try {
    $manifestStream = [IO.File]::OpenRead((Join-Path $root 'candidate-manifest.json'))
    try {
        $manifestHash = ([BitConverter]::ToString($manifestHasher.ComputeHash($manifestStream))).Replace('-','').ToLowerInvariant()
    } finally {
        $manifestStream.Dispose()
    }
} finally {
    $manifestHasher.Dispose()
}
$userBase = [Environment]::GetFolderPath('LocalApplicationData')
if ([string]::IsNullOrWhiteSpace($userBase)) { throw 'Windows user data directory is unavailable' }
$profile = Join-Path $userBase ('CyberSand-Pixelboats-'+$ExpectedSource.Substring(0,12))
if ($Expedition) { $profile = $profile+'-exp-'+$Expedition }
$env:LOCALAPPDATA = Join-Path $profile 'Local'
$env:APPDATA = Join-Path $profile 'Roaming'
$logs = Join-Path $profile ('Logs/'+[Guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($env:LOCALAPPDATA) | Out-Null
[IO.Directory]::CreateDirectory($env:APPDATA) | Out-Null
[IO.Directory]::CreateDirectory($logs) | Out-Null
$runtime = Join-Path ([IO.Path]::GetTempPath()) ('pb-'+[Guid]::NewGuid().ToString('N').Substring(0,12))
$successful = $false
try {
    Write-Output "Creating isolated runnable copy: $runtime"
    Copy-Item -LiteralPath $root -Destination $runtime -Recurse
    & (Join-Path $runtime 'tools/acceptance/gentek80_owner.ps1') -Action VerifyPayload -PackagePath $runtime -ExpectedSource $ExpectedSource -ExpectedManifestSha256 $manifestHash
    if ($LASTEXITCODE -ne 0) { throw 'Runnable copy verification failed' }
    $console = Join-Path $runtime 'Godot_v4.7-stable_win64_console.exe'
    $gui = Join-Path $runtime 'Godot_v4.7-stable_win64.exe'
    $project = Join-Path $runtime 'godot'
    $version = (& $console --version | Out-String).Trim()
    if ($LASTEXITCODE -ne 0 -or $version -cne $manifest.godot_version) { throw "Bundled Godot identity differs: $version" }
    $env:CYBERSAND_SOURCE_REVISION = $ExpectedSource
    $env:CYBERSAND_MATERIAL_PUBLICATION = 'auto'
    Write-Output "Importing isolated project; logs: $logs"
    $process = Start-Process -FilePath $console -WorkingDirectory $runtime -ArgumentList @('--headless','--path',('"'+$project+'"'),'--editor','--quit') -RedirectStandardOutput (Join-Path $logs 'import.stdout.log') -RedirectStandardError (Join-Path $logs 'import.stderr.log') -PassThru -Wait
    if ($process.ExitCode -ne 0) { throw "Bundled project import failed: $($process.ExitCode)" }
    $route = '--pixelboats'
    if ($Mode -eq 'Workbench') { $route = '--workbench' }
    $engine = $gui
    $engineArgs = @('--rendering-method','gl_compatibility','--rendering-driver','opengl3_angle','--path',('"'+$project+'"'))
    if ($SmokeTest) {
        $engine = $console
        $engineArgs += @('--audio-driver','Dummy','--quit-after','300')
    }
    $engineArgs += @('--',$route)
    if ($Expedition) { $engineArgs += @('--pixelboats-expedition',$Expedition) }
    Write-Output "Launching $Mode; saved starts: $profile; logs: $logs"
    $process = Start-Process -FilePath $engine -WorkingDirectory $runtime -ArgumentList $engineArgs -RedirectStandardOutput (Join-Path $logs 'game.stdout.log') -RedirectStandardError (Join-Path $logs 'game.stderr.log') -PassThru -Wait
    if ($process.ExitCode -ne 0) { throw "Pixelboats exited with code $($process.ExitCode)" }
    if ($SmokeTest) {
        $output = (Get-Content -LiteralPath (Join-Path $logs 'game.stdout.log') -Raw) + (Get-Content -LiteralPath (Join-Path $logs 'game.stderr.log') -Raw)
        if ($output -notmatch 'Rapier2D' -or $output -match '(?im)SCRIPT ERROR:|^ERROR:') { throw 'Owner launch smoke diagnostics failed; inspect logs' }
        if ($Expedition) {
            $models = @{archipelago='pixelboat_rescue';coastal_trench='pixelboat_tug';reef_passage='pixelboat_survey';cargo_route='pixelboat_platform'}
            $ready = @($output -split "\r?\n" | Where-Object { $_.StartsWith('PIXELBOATS_SCENE_READY ') } | ForEach-Object { $_.Substring('PIXELBOATS_SCENE_READY '.Length) | ConvertFrom-Json } | Where-Object { $_.scene -ceq $Expedition -and $_.model -ceq $models[$Expedition] -and $_.width -eq 8192 -and $_.height -eq 1024 -and $_.world_generation -gt 0 })
            if ($ready.Count -ne 1) { throw 'Expedition launch did not admit exact native world and vessel' }
        }
    }
    & $verifier @verifyArgs
    if ($LASTEXITCODE -ne 0) { throw 'Sealed payload changed during launch' }
    $successful = $true
    Write-Output "PIXELBOATS OWNER LAUNCH COMPLETE: $Mode; logs: $logs"
} catch {
    Write-Output "Launch failed: $($_.Exception.Message)"
    Write-Output "Diagnostic logs: $logs; runtime copy retained: $runtime"
    throw
} finally {
    if ($successful -and (Test-Path -LiteralPath $runtime)) {
        Remove-Item -LiteralPath $runtime -Recurse -Force
    }
}
exit 0
