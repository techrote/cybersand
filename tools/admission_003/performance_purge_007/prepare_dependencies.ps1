param([Parameter(Mandatory=$true)][string]$Output)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
if (Test-Path -LiteralPath $Output) { throw 'Preserve dependency evidence: output must be new' }
$repository = (Resolve-Path (Join-Path $PSScriptRoot '../../..')).Path
[void][IO.Directory]::CreateDirectory($Output)
$notices = Join-Path $Output 'notices'
[void][IO.Directory]::CreateDirectory($notices)
foreach ($name in @('LICENSE.txt','COPYRIGHT.txt')) {
    curl.exe --fail --location --retry 3 --max-time 300 --output (Join-Path $notices $name) ('https://raw.githubusercontent.com/godotengine/godot/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/'+$name)
    if ($LASTEXITCODE -ne 0) { throw 'Pinned Godot notice acquisition failed' }
}
$capture = Join-Path $PSScriptRoot 'dependency-capture'
$record = Get-Content (Join-Path $capture 'LICENSE-RECOVERY.json') -Raw | ConvertFrom-Json
foreach ($entry in $record.files.PSObject.Properties) {
    $encoded = Join-Path $capture ($entry.Name+'.base64')
    $actualCaptureHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $encoded).Hash.ToLowerInvariant()
    if ($actualCaptureHash -ne $entry.Value.capture_sha256) {
        throw ('Original licence capture changed: '+$entry.Name+' actual='+$actualCaptureHash+' expected='+$entry.Value.capture_sha256+' bytes='+(Get-Item $encoded).Length)
    }
    $target = Join-Path $notices $entry.Name
    [IO.File]::WriteAllBytes($target,[Convert]::FromBase64String((Get-Content $encoded -Raw).Trim()))
    if ((Get-Item $target).Length -ne $entry.Value.size -or
        (Get-FileHash -Algorithm SHA256 -LiteralPath $target).Hash.ToLowerInvariant() -ne $entry.Value.sha256) {
        throw ('Original licence bytes changed: '+$entry.Name)
    }
}
Copy-Item -LiteralPath (Join-Path $capture 'LICENSE-RECOVERY.json') -Destination (Join-Path $Output 'LICENSE-RECOVERY.json')
# Existing original verifier still enforces exact licence bytes, the installed
# licensed VS2022 release location, AMD64 PE and valid Microsoft Authenticode.
& (Join-Path $repository 'tools/ci/stage_windows_vc_runtime.ps1') -Output (Join-Path $Output 'vc') -License (Join-Path $notices 'Microsoft-Visual-C-Runtime-LICENSE.docx') -DeveloperLicense (Join-Path $notices 'Microsoft-Visual-Studio-2022-LICENSE.docx')
if (-not (Test-Path -LiteralPath (Join-Path $Output 'vc/vc-runtime-provenance.json'))) { throw 'Missing signed VC custody' }
