# The private-copy launch sequence follows the independently executed #878
# desktop custodian. The existing verifier owns the sealed payload contract.
[CmdletBinding()]
param(
 [Parameter(Mandatory=$true)][string]$PackageRoot,
 [Parameter(Mandatory=$true)][string]$ExpectedSource,
 [switch]$QualificationProbe
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$package = [IO.Path]::GetFullPath($PackageRoot)
$verifier = Join-Path $package 'tools/acceptance/gentek80_owner.ps1'
& $verifier -Action VerifyPayload -PackagePath $package -ExpectedSource $ExpectedSource
if (-not $?) { throw 'Sealed material evaluator verification failed' }
$manifest = Get-Content -LiteralPath (Join-Path $package 'candidate-manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json
if ($manifest.mission -cne 'MATERIAL-RENAISSANCE-PERFORMANCE-CLOSURE-004' -or $manifest.owner_acceptance -cne 'HOLD') {
 throw 'Unexpected evaluator mission or acceptance state'
}
$tag = $ExpectedSource.Substring(0,12) + '-' + $manifest.native_sha256.Substring(0,12)
$runRoot = Join-Path ([IO.Path]::GetDirectoryName($package.TrimEnd('\'))) ('CyberSand-Material-Runs-' + $tag)
[IO.Directory]::CreateDirectory($runRoot) | Out-Null
$run = Join-Path $runRoot ([DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss') + '-' + [Guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($run) | Out-Null
foreach ($name in @('godot','examples','materials')) {
 Copy-Item -LiteralPath (Join-Path $package $name) -Destination (Join-Path $run $name) -Recurse
}
$project = Join-Path $run 'godot'
foreach ($name in @('APPDATA','LOCALAPPDATA')) {
 $profile = Join-Path $runRoot ('profile/' + $name)
 [IO.Directory]::CreateDirectory($profile) | Out-Null
 [Environment]::SetEnvironmentVariable($name,$profile,'Process')
}
Get-ChildItem Env: | Where-Object { $_.Name.StartsWith('CYBERSAND_') } | ForEach-Object {
 [Environment]::SetEnvironmentVariable($_.Name,$null,'Process')
}
$env:CYBERSAND_SOURCE_REVISION = $ExpectedSource
$console = Join-Path $package 'Godot_v4.7-stable_win64_console.exe'
Write-Output "Application source: $ExpectedSource"
Write-Output "Native runtime SHA-256: $($manifest.native_sha256)"
Write-Output "Private execution and logs: $run"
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
$importResult = Invoke-Godot @('--headless','--audio-driver','Dummy','--path',$project,'--editor','--import','--quit') (Join-Path $run 'import.log')
if ($importResult -ne 0) { throw 'Private project import failed' }
$arguments = @('--rendering-method','gl_compatibility','--rendering-driver','opengl3_angle','--path',$project)
if ($QualificationProbe) {
 if ([string]::IsNullOrWhiteSpace($env:MAT_AUDITION_LAUNCHER_RECEIPT) -or $env:MAT_AUDITION_LAUNCHER_NONCE -cnotmatch '^[0-9a-f]{32}$') {
  throw 'Qualification requires the existing nonce-bound native Workbench witness'
 }
 $witnessDirectory = [IO.Path]::GetDirectoryName([IO.Path]::GetFullPath($env:MAT_AUDITION_LAUNCHER_RECEIPT))
 $arguments += @('--max-fps','30','--audio-driver','Dummy','--log-file',(Join-Path $witnessDirectory 'shipped-launcher-engine.log'))
} else {
 Remove-Item Env:MAT_AUDITION_LAUNCHER_RECEIPT -ErrorAction SilentlyContinue
 Remove-Item Env:MAT_AUDITION_LAUNCHER_NONCE -ErrorAction SilentlyContinue
}
$arguments += @('--','--workbench')
$result = Invoke-Godot $arguments (Join-Path $run 'application.log')
& $verifier -Action VerifyPayload -PackagePath $package -ExpectedSource $ExpectedSource
if (-not $?) { throw 'Delivered source changed during execution' }
exit $result
