param([switch]$CheckOnly,
    [ValidateSet('aerolab','skyline','stratos','archipelago','tempest','velocity_range','relay','canyon_run','thermal_frontier','firewatch','airframe_range','alpine_soaring','canyon_descent','thermal_archipelago','storm_corridor','industrial_airlift','mountain_wave')]
    [string]$Environment = 'aerolab',
    [ValidateSet('pxf_wisp','pxf_albatross','pxf_kestrel','pxf_stratus','pxf_helix','pxf_atlas','pxf_nimbus','pxf_pelican','pxf_icarus','pxf_zephyr')]
    [string]$Aircraft = 'pxf_wisp')
$ErrorActionPreference = 'Stop'
& (Join-Path $PSScriptRoot 'Verify-Package.ps1') -PackagePath $PSScriptRoot
$Manifest = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'PIXELFLYERS-MANIFEST.json') -Raw | ConvertFrom-Json
$Engine = Join-Path $PSScriptRoot 'Godot_v4.7-stable_win64_console.exe'
$Project = Join-Path $PSScriptRoot 'godot'
$Logs = Join-Path $PSScriptRoot 'diagnostics'
[void][IO.Directory]::CreateDirectory($Logs)
$env:CYBERSAND_SOURCE_REVISION = $Manifest.source_commit
& $Engine --headless --path $Project --editor --quit *> (Join-Path $Logs 'import.log')
if ($LASTEXITCODE -ne 0 -or (Select-String -LiteralPath (Join-Path $Logs 'import.log') -Pattern 'SCRIPT ERROR|Parse Error|Failed to load' -Quiet)) { throw 'Project import failed; see diagnostics/import.log' }
if ($CheckOnly) { Write-Host 'Package and project import verified'; exit 0 }
& $Engine --path $Project --rendering-method gl_compatibility --render-thread safe --log-file (Join-Path $Logs 'pixel-flyers.log') -- --pixelflyers "--pixelflyers-environment=$Environment" "--pixelflyers-aircraft=$Aircraft"
if ($LASTEXITCODE -ne 0) { throw ('PixelFlyers exited with code ' + $LASTEXITCODE + '; diagnostic logs retained') }
