# Production convergence: verify sealed source, then launch a private copy.
[CmdletBinding()]
param(
 [Parameter(Mandatory=$true)][string]$PackageRoot,
 [Parameter(Mandatory=$true)][string]$ExpectedSource,
 [ValidateSet('PRODUCTION-CONVERGENCE-CLOSEOUT-001','MAINLINE-CONVERGENCE-002')]
 [string]$ExpectedMission = 'PRODUCTION-CONVERGENCE-CLOSEOUT-001',
 [switch]$HeadlessSmoke,
 [switch]$GraphicalSmoke
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$package = [IO.Path]::GetFullPath($PackageRoot)
$verifier = Join-Path $package 'tools/acceptance/gentek80_owner.ps1'
& $verifier -Action VerifyPayload -PackagePath $package -ExpectedSource $ExpectedSource
if (-not $?) { throw 'Sealed evaluator verification failed' }
$manifest = Get-Content -LiteralPath (Join-Path $package 'candidate-manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json
if ($manifest.mission -cne $ExpectedMission -or $manifest.owner_acceptance -cne 'HOLD') {
 throw 'Unexpected evaluator mission or acceptance state'
}
$tag = $ExpectedSource.Substring(0,12) + '-' + $manifest.native_sha256.Substring(0,12)
$runRoot = Join-Path ([IO.Path]::GetDirectoryName($package.TrimEnd('\'))) ('CyberSand-Runs-' + $tag)
[IO.Directory]::CreateDirectory($runRoot) | Out-Null
$run = Join-Path $runRoot ([DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss') + '-' + [Guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($run) | Out-Null
$project = Join-Path $run 'godot'
Copy-Item -LiteralPath (Join-Path $package 'godot') -Destination $project -Recurse
foreach ($name in @('APPDATA','LOCALAPPDATA')) {
 $profile = Join-Path $runRoot ('profile/' + $name)
 [IO.Directory]::CreateDirectory($profile) | Out-Null
 [Environment]::SetEnvironmentVariable($name,$profile,'Process')
}
# The inherited application defaults remain authoritative. Prevent another
# CyberSand launcher's experimental environment from entering this evaluator.
Get-ChildItem Env: | Where-Object { $_.Name.StartsWith('CYBERSAND_') } | ForEach-Object {
 [Environment]::SetEnvironmentVariable($_.Name,$null,'Process')
}
$env:CYBERSAND_SOURCE_REVISION = $ExpectedSource
$console = Join-Path $package 'Godot_v4.7-stable_win64_console.exe'
Write-Output "Application source: $ExpectedSource"
Write-Output "Native runtime SHA-256: $($manifest.native_sha256)"
Write-Output "Private execution and logs: $run"
# Windows PowerShell 5.1 represents redirected native stderr as error records.
# Retain those diagnostics without turning a successful native process into a
# PowerShell exception; process exit codes remain authoritative.
function Invoke-Godot([string[]]$Arguments, [string]$LogPath) {
 $savedPreference = $ErrorActionPreference
 try {
  $ErrorActionPreference = 'Continue'
  & $console @Arguments 2>&1 | Tee-Object -FilePath $LogPath -ErrorAction Stop | Out-Host
  $code = $LASTEXITCODE
 } finally {
  $ErrorActionPreference = $savedPreference
 }
 return $code
}
$importResult = Invoke-Godot @('--headless','--audio-driver','Dummy','--path',$project,'--editor','--import') (Join-Path $run 'import.log')
if ($importResult -ne 0) { throw 'Private project import failed' }
if ($HeadlessSmoke) {
 $result = Invoke-Godot @('--headless','--audio-driver','Dummy','--path',$project,'--quit-after','120','--','--workbench') (Join-Path $run 'application.log')
} elseif ($GraphicalSmoke) {
 $result = Invoke-Godot @('--rendering-method','gl_compatibility','--rendering-driver','opengl3_angle','--audio-driver','Dummy','--path',$project,'--quit-after','120','--','--workbench') (Join-Path $run 'application.log')
} else {
 $result = Invoke-Godot @('--path',$project,'--','--workbench') (Join-Path $run 'application.log')
}
& $verifier -Action VerifyPayload -PackagePath $package -ExpectedSource $ExpectedSource
if (-not $?) { throw 'Delivered source changed during execution' }
exit $result
