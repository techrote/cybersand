param([string]$PackagePath = $PSScriptRoot)
$ErrorActionPreference = 'Stop'
$Root = [IO.Path]::GetFullPath($PackagePath).TrimEnd('\','/')
$Manifest = Get-Content -LiteralPath (Join-Path $Root 'PIXELFLYERS-MANIFEST.json') -Raw | ConvertFrom-Json
if ($Manifest.schema -ne 'pixelflyers-windows-evaluator-v1' -or $Manifest.source_commit -notmatch '^[0-9a-f]{40}$') { throw 'Invalid PixelFlyers package identity' }
foreach ($Entry in $Manifest.files_sha256.PSObject.Properties) {
    $Relative = $Entry.Name
    if ($Relative -match '(^/|\\|(^|/)\.\.(/|$)|:)' -or $Entry.Value -notmatch '^[0-9a-f]{64}$') { throw 'Unsafe manifest path or hash' }
    $Path = [IO.Path]::GetFullPath((Join-Path $Root $Relative))
    if (-not $Path.StartsWith($Root + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) { throw 'Manifest escaped package' }
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { throw ('Missing file: ' + $Relative) }
    if ((Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant() -ne $Entry.Value) { throw ('Changed file: ' + $Relative) }
}
Write-Host ('Verified PixelFlyers source ' + $Manifest.source_commit)
