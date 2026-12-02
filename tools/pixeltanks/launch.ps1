# Preserve the sealed payload; Godot imports only into a fresh runnable copy.
[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$ExpectedSource,
    [string]$ExpectedManifestSha256,
    [ValidateSet('Tanks','Workbench','TrackLab','MachineryLab')][string]$Mode='Tanks',
    [ValidateSet('expedition','quarry_works','floodplain','vertical_frontier','proving_ground','open_sandbox','mechanogenesis')][string]$World='expedition',
    [switch]$VerifyOnly,
    [switch]$SmokeTest,
    [ValidateSet('None','Create','Reopen')][string]$PersistenceProbe='None'
)
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$global:LASTEXITCODE = 0
# Windows PowerShell can inherit a host PSModulePath that cannot autoload
# Get-FileHash. Match the verifier's streaming .NET SHA-256 implementation.
function Get-PixelTanksSha256([string]$Path) {
    $stream = [IO.File]::OpenRead($Path)
    $hasher = $null
    try {
        $hasher = [Security.Cryptography.SHA256]::Create()
        return ([BitConverter]::ToString($hasher.ComputeHash($stream))).Replace('-','').ToLowerInvariant()
    } finally {
        if ($null -ne $hasher) { $hasher.Dispose() }
        $stream.Dispose()
    }
}
if ($PersistenceProbe -ne 'None' -and (-not $SmokeTest -or $Mode -ne 'Tanks')) { throw 'Continuation probe requires the PixelTanks smoke test' }
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
$verifier = Join-Path $root 'tools/acceptance/gentek80_owner.ps1'
$verifyArgs = @{Action='VerifyPayload';PackagePath=$root;ExpectedSource=$ExpectedSource}
if ($ExpectedManifestSha256) { $verifyArgs.ExpectedManifestSha256=$ExpectedManifestSha256 }
Write-Output "Checking sealed PixelTanks payload: $ExpectedSource"
& $verifier @verifyArgs
if ($LASTEXITCODE -ne 0) { throw 'PixelTanks payload verification failed' }
if ($VerifyOnly) { exit 0 }
$manifest = Get-Content -LiteralPath (Join-Path $root 'candidate-manifest.json') -Raw | ConvertFrom-Json
$manifestHash = Get-PixelTanksSha256 (Join-Path $root 'candidate-manifest.json')
$userBase = [Environment]::GetFolderPath('LocalApplicationData')
if ([string]::IsNullOrWhiteSpace($userBase)) { throw 'Windows user data directory is unavailable' }
$profile = Join-Path $userBase ('CyberSand-PixelTanks-'+$ExpectedSource.Substring(0,12))
$env:CYBERSAND_PIXELTANKS_PROFILE = $profile
$env:LOCALAPPDATA = Join-Path $profile 'Local'
$env:APPDATA = Join-Path $profile 'Roaming'
$logs = Join-Path $profile ('Logs/'+[Guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($env:LOCALAPPDATA) | Out-Null
[IO.Directory]::CreateDirectory($env:APPDATA) | Out-Null
[IO.Directory]::CreateDirectory($logs) | Out-Null
$runtime = Join-Path ([IO.Path]::GetTempPath()) ('pt-'+[Guid]::NewGuid().ToString('N').Substring(0,12))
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
    Write-Output "Importing isolated project; logs: $logs"
    $process = Start-Process -FilePath $console -WorkingDirectory $runtime -ArgumentList @('--headless','--path',('"'+$project+'"'),'--editor','--quit') -RedirectStandardOutput (Join-Path $logs 'import.stdout.log') -RedirectStandardError (Join-Path $logs 'import.stderr.log') -PassThru -Wait
    if ($process.ExitCode -ne 0) { throw "Bundled project import failed: $($process.ExitCode)" }
    $route = '--pixeltanks'
    if ($Mode -eq 'Workbench') { $route = '--workbench' }
    $engine = $gui
    $engineArgs = @('--rendering-method','gl_compatibility','--rendering-driver','opengl3_angle','--path',('"'+$project+'"'))
    if ($SmokeTest) {
        $engine = $console
        $engineArgs += @('--audio-driver','Dummy','--quit-after','300')
    }
    if ($Mode -eq 'TrackLab') { $engineArgs += 'res://track_lab/evaluator.tscn' }
    if ($Mode -eq 'MachineryLab') { $engineArgs += 'res://machinery_lab.tscn' }
    $engineArgs += @('--',$route)
    if ($Mode -eq 'Tanks') { $engineArgs += @('--pixeltanks-mechanogenesis',('--pixeltanks-world='+$World)) }
    if ($SmokeTest -and $Mode -eq 'Tanks') { $engineArgs += '--pixeltanks-smoke' }
    if ($PersistenceProbe -eq 'Create') { $engineArgs += '--pixeltanks-save-on-smoke' }
    if ($PersistenceProbe -eq 'Reopen') { $engineArgs += '--pixeltanks-reopen-on-smoke' }
    Write-Output "Launching $Mode; user data: $profile; logs: $logs"
    $process = Start-Process -FilePath $engine -WorkingDirectory $runtime -ArgumentList $engineArgs -RedirectStandardOutput (Join-Path $logs 'game.stdout.log') -RedirectStandardError (Join-Path $logs 'game.stderr.log') -PassThru -Wait
    if ($process.ExitCode -ne 0) { throw "PixelTanks exited with code $($process.ExitCode)" }
    if ($SmokeTest) {
        $output = (Get-Content -LiteralPath (Join-Path $logs 'game.stdout.log') -Raw) + (Get-Content -LiteralPath (Join-Path $logs 'game.stderr.log') -Raw)
        if ($PersistenceProbe -eq 'Create' -and $output -notmatch 'PIXELTANKS_COLD_SAVE_COMPLETE:') { throw 'Cold continuation was not saved' }
        if ($PersistenceProbe -eq 'Reopen' -and $output -notmatch 'PIXELTANKS_COLD_REOPEN_VERIFIED:') { throw 'Fresh owner process did not verify saved state' }
        if ($output -notmatch 'Rapier2D' -or ($Mode -eq 'Tanks' -and $output -notmatch 'PIXELTANKS_OWNER_LAUNCH_COMPLETE:') -or $output -match '(?im)SCRIPT ERROR:|^ERROR:') { throw 'Owner launch smoke diagnostics failed; inspect logs' }
    }
    & $verifier @verifyArgs
    if ($LASTEXITCODE -ne 0) { throw 'Sealed payload changed during launch' }
    $successful = $true
    Write-Output "PIXELTANKS OWNER LAUNCH COMPLETE: $Mode; logs: $logs"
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
