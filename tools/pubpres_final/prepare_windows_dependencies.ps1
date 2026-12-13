param([Parameter(Mandatory=$true)][string]$Output)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
if (Test-Path -LiteralPath $Output) { throw 'Preserve dependency evidence: output must be new' }
$Root = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
[void][IO.Directory]::CreateDirectory($Output)
$Notices = Join-Path $Output 'notices'
[void][IO.Directory]::CreateDirectory($Notices)
function Fetch([string]$Url,[string]$File) {
    curl.exe --fail --location --retry 3 --max-time 300 --output $File $Url
    if ($LASTEXITCODE -ne 0) { throw ('Dependency capture failed: '+$Url) }
}
foreach ($Name in @('LICENSE.txt','COPYRIGHT.txt')) {
    Fetch ('https://raw.githubusercontent.com/godotengine/godot/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/'+$Name) (Join-Path $Notices $Name)
}
$RuntimeLicense = Join-Path $Notices 'Microsoft-Visual-C-Runtime-LICENSE.docx'
$DeveloperLicense = Join-Path $Notices 'Microsoft-Visual-Studio-2022-LICENSE.docx'
# Preserve the exact Microsoft licence bytes already authenticated by the 007
# delivery capture. The old runtime licence URL now returns 404. The unchanged
# runtime staging guard below rechecks both original licence sizes and hashes,
# then discovers and verifies this host's signed release VS2022 redistributable.
$RetainedLicenses = Join-Path $PSScriptRoot 'dependency-capture'
$Record = Get-Content -LiteralPath (Join-Path $RetainedLicenses 'LICENSE-RECOVERY.json') -Raw | ConvertFrom-Json
foreach ($Target in @($RuntimeLicense,$DeveloperLicense)) {
    $Capture = Join-Path $RetainedLicenses ((Split-Path -Leaf $Target)+'.base64')
    $Name = Split-Path -Leaf $Target
    $Expected = $Record.files.PSObject.Properties[$Name].Value
    if ((Get-FileHash -Algorithm SHA256 -LiteralPath $Capture).Hash.ToLowerInvariant() -ne $Expected.capture_sha256) { throw ('Retained licence capture hash mismatch: '+$Name) }
    $Bytes = [Convert]::FromBase64String((Get-Content -LiteralPath $Capture -Raw))
    [IO.File]::WriteAllBytes([IO.Path]::GetFullPath($Target),$Bytes)
}
Copy-Item -LiteralPath (Join-Path $RetainedLicenses 'LICENSE-RECOVERY.json') -Destination (Join-Path $Output 'LICENSE-RECOVERY.json')
& (Join-Path $Root 'tools/ci/stage_windows_vc_runtime.ps1') -Output (Join-Path $Output 'vc') -License $RuntimeLicense -DeveloperLicense $DeveloperLicense
if (-not (Test-Path -LiteralPath (Join-Path $Output 'vc/vc-runtime-provenance.json'))) { throw 'Missing signed VC custody' }
