# Source-matched Pixelboats owner entry. Windows PowerShell 5.1; no Python needed.
[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$ExpectedSource,
    [ValidateSet('Boat','Workbench')][string]$Mode='Boat',
    [switch]$VerifyOnly
)
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$global:LASTEXITCODE = 0
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
$verifier = Join-Path $root 'tools/acceptance/gentek80_owner.ps1'
& $verifier -Action VerifyPayload -PackagePath $root -ExpectedSource $ExpectedSource
if ($LASTEXITCODE -ne 0) { throw 'Pixelboats payload verification failed' }
if ($VerifyOnly) { exit 0 }
$manifest = Get-Content -LiteralPath (Join-Path $root 'candidate-manifest.json') -Raw | ConvertFrom-Json
$console = Join-Path $root 'Godot_v4.7-stable_win64_console.exe'
$gui = Join-Path $root 'Godot_v4.7-stable_win64.exe'
$project = Join-Path $root 'godot'
$version = (& $console --version | Out-String).Trim()
if ($LASTEXITCODE -ne 0 -or $version -cne $manifest.godot_version) { throw 'Bundled Godot identity differs' }
$userBase = [Environment]::GetFolderPath('LocalApplicationData')
if ([string]::IsNullOrWhiteSpace($userBase)) { throw 'Windows user data directory is unavailable' }
$profile = Join-Path $userBase ('CyberSand-Pixelboats-'+$ExpectedSource.Substring(0,12))
$env:LOCALAPPDATA = Join-Path $profile 'Local'
$env:APPDATA = Join-Path $profile 'Roaming'
[IO.Directory]::CreateDirectory($env:LOCALAPPDATA) | Out-Null
[IO.Directory]::CreateDirectory($env:APPDATA) | Out-Null
$env:CYBERSAND_SOURCE_REVISION = $ExpectedSource
& $console --headless --path $project --editor --quit
if ($LASTEXITCODE -ne 0) { throw 'Bundled project import failed' }
$route = '--pixelboats'
if ($Mode -eq 'Workbench') { $route = '--workbench' }
Write-Output "Pixelboats source: $ExpectedSource"
Write-Output "Saved starts and settings: $profile"
$process = Start-Process -FilePath $gui -WorkingDirectory $root -ArgumentList @(
    '--rendering-method','gl_compatibility','--rendering-driver','opengl3_angle',
    '--path',('"'+$project+'"'),'--',$route) -PassThru
$process.WaitForExit()
exit $process.ExitCode
