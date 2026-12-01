$ErrorActionPreference = 'Stop'
$Stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$Output = Join-Path $PSScriptRoot ('PixelFlyers-Diagnostics-' + $Stamp + '.zip')
$Paths = @((Join-Path $PSScriptRoot 'PIXELFLYERS-MANIFEST.json'), (Join-Path $PSScriptRoot 'NATIVE-CANDIDATE.json'))
$Logs = Join-Path $PSScriptRoot 'diagnostics'
if (Test-Path -LiteralPath $Logs) { $Paths += $Logs }
Compress-Archive -LiteralPath $Paths -DestinationPath $Output -CompressionLevel Optimal
Write-Host ('Created ' + $Output)
Write-Host 'Attach this archive to the Draft PR with your physical evaluation notes. Nothing was uploaded automatically.'
