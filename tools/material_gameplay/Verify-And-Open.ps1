[CmdletBinding()]
param([switch]$VerifyOnly, [switch]$PrepareOnly, [string]$ResultsDirectory)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

# A PowerShell 7 parent can pass its module search path to powershell.exe.
# Resolve only this executing shell's built-in modules; do not rewrite the
# owner's environment or depend on command discovery in another installation.
$BuiltInModuleManifests = @()
foreach ($BuiltInName in @('Microsoft.PowerShell.Management', 'Microsoft.PowerShell.Utility')) {
    $BuiltInManifest = [IO.Path]::Combine($PSHOME, 'Modules', $BuiltInName, ($BuiltInName + '.psd1'))
    Import-Module -Name $BuiltInManifest -Force -ErrorAction Stop
    $BuiltInModuleManifests += $BuiltInManifest
}
function Get-LaboratorySha256([string]$Path) {
    $Stream = [IO.File]::OpenRead($Path)
    $Algorithm = [Security.Cryptography.SHA256]::Create()
    try {
        return [BitConverter]::ToString($Algorithm.ComputeHash($Stream)).Replace('-', '').ToLowerInvariant()
    }
    finally {
        $Algorithm.Dispose()
        $Stream.Dispose()
    }
}

$ManifestPath = Join-Path $PSScriptRoot 'PACKAGE.json'
$ExpectedManifest = (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'PACKAGE.sha256') -Raw).Trim()
if ($ExpectedManifest -notmatch '^[0-9a-f]{64}$' -or
    (Get-LaboratorySha256 $ManifestPath) -ne $ExpectedManifest) {
    throw 'Laboratory package manifest hash differs.'
}
$Manifest = Get-Content -LiteralPath $ManifestPath -Raw | ConvertFrom-Json
if ($Manifest.schema -ne 'cybersand-material-gameplay-windows-package-v1' -or
    $Manifest.owner_physical_acceptance -ne $false -or $Manifest.runtime_publication -ne $false) {
    throw 'Unexpected laboratory package identity.'
}
$Prefix = [IO.Path]::GetFullPath($PSScriptRoot).TrimEnd('\') + '\'
function Assert-Payload {
    if ((Get-LaboratorySha256 $ManifestPath) -ne $ExpectedManifest -or
        (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'PACKAGE.sha256') -Raw).Trim() -ne $ExpectedManifest) {
        throw 'Laboratory manifest changed during owner preparation.'
    }
    $Count = 0
    foreach ($Entry in $Manifest.files_sha256.PSObject.Properties) {
        if ($Entry.Name -match '(^/|\\|:|(^|/)\.\.(/|$))' -or $Entry.Value -notmatch '^[0-9a-f]{64}$') {
            throw ('Unsafe package entry: ' + $Entry.Name)
        }
        $Target = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot $Entry.Name))
        if (-not $Target.StartsWith($Prefix, [StringComparison]::OrdinalIgnoreCase) -or
            -not (Test-Path -LiteralPath $Target -PathType Leaf) -or
            (Get-LaboratorySha256 $Target) -ne $Entry.Value) {
            throw ('Missing or changed laboratory file: ' + $Entry.Name)
        }
        $Count += 1
    }
    if ($Count -lt 100) { throw 'Laboratory package inventory is incomplete.' }
    return $Count
}
if ($VerifyOnly -and $PrepareOnly) { throw 'Choose verification or preparation, not both.' }
$Count = Assert-Payload
Write-Output ('MIG001_PACKAGE_VERIFIED ' + $Manifest.application_source + ' files=' + $Count)
if ($VerifyOnly) { exit 0 }
$env:CYBERSAND_SOURCE_REVISION = $Manifest.application_source
$Project = Join-Path $PSScriptRoot 'godot'
$Engine = Join-Path $PSScriptRoot 'Godot_v4.7-stable_win64.exe'
$Console = Join-Path $PSScriptRoot 'Godot_v4.7-stable_win64_console.exe'
$QuotedProject = '"' + $Project + '"'
# Import is part of the ordinary owner launch, including the first cold launch.
# Run it on later launches too so a removed cache never leaves a stale success
# receipt as authority. It only regenerates Godot's ordinary project cache.
if ([string]::IsNullOrWhiteSpace($ResultsDirectory)) {
    $Tag = [DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss') + '-' + [Guid]::NewGuid().ToString('N')
    $ResultsDirectory = Join-Path $PSScriptRoot ('owner-preparation/' + $Tag)
}
$ResultsDirectory = [IO.Path]::GetFullPath($ResultsDirectory)
if (Test-Path -LiteralPath $ResultsDirectory) { throw 'Preserve previous owner preparation results.' }
[void][IO.Directory]::CreateDirectory($ResultsDirectory)
$Stdout = Join-Path $ResultsDirectory 'import.stdout.log'
$Stderr = Join-Path $ResultsDirectory 'import.stderr.log'
$ImportArguments = @('--headless', '--path', $QuotedProject, '--editor', '--import', '--quit')
$Record = [ordered]@{
    schema = 'cybersand-material-gameplay-owner-preparation-v1'
    status = 'RUNNING'
    application_source = $Manifest.application_source
    package_manifest_sha256 = $ExpectedManifest
    console_sha256 = (Get-LaboratorySha256 $Console)
    powershell_version = $PSVersionTable.PSVersion.ToString()
    powershell_home = $PSHOME
    builtin_module_manifests = $BuiltInModuleManifests
    project = $Project
    arguments = $ImportArguments
    cache_present_before = (Test-Path -LiteralPath (Join-Path $Project '.godot'))
    started_utc = [DateTime]::UtcNow.ToString('o')
    timeout_seconds = 600
    timed_out = $false
    process_id = $null
    exit_code = $null
    elapsed_seconds = 0
    immutable_verified_before = $true
    immutable_verified_after = $false
    owner_physical_acceptance = $false
    logs = @{}
    error = $null
}
$Clock = [Diagnostics.Stopwatch]::StartNew()
try {
    $Import = Start-Process -FilePath $Console -ArgumentList $ImportArguments -WorkingDirectory $PSScriptRoot -NoNewWindow -PassThru -RedirectStandardOutput $Stdout -RedirectStandardError $Stderr
    # Retain the native process handle before waiting so Windows PowerShell can
    # still read the exit code after a fast successful import.
    $null = $Import.Handle
    $Record.process_id = $Import.Id
    if (-not $Import.WaitForExit(600000)) {
        $Record.timed_out = $true
        # The pinned console owns the engine's kill-on-close Windows job.
        Stop-Process -Id $Import.Id -Force -ErrorAction Stop
        [void]$Import.WaitForExit(10000)
        throw 'Bundled Godot import exceeded its 600-second bound; no GUI started.'
    }
    $Import.WaitForExit()
    $Record.exit_code = $Import.ExitCode
    if ($Import.ExitCode -ne 0) { throw ('Bundled Godot import failed with exit ' + $Import.ExitCode + '; no GUI started.') }
    $ImportOutput = (Get-Content -LiteralPath $Stdout -Raw) + (Get-Content -LiteralPath $Stderr -Raw)
    if ($ImportOutput -match 'SCRIPT ERROR:|ERROR:') { throw 'Bundled Godot import reported an error; no GUI started.' }
    $null = Assert-Payload
    $Record.immutable_verified_after = $true
    $Record.status = 'PASS'
}
catch {
    $Record.status = 'FAIL'
    $Record.error = $_.Exception.Message
    throw
}
finally {
    $Record.elapsed_seconds = $Clock.Elapsed.TotalSeconds
    foreach ($Path in @($Stdout, $Stderr)) {
        if (Test-Path -LiteralPath $Path -PathType Leaf) {
            $Record.logs[(Split-Path -Leaf $Path)] = (Get-LaboratorySha256 $Path)
        }
    }
    $Record | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $ResultsDirectory 'PREPARATION.json') -Encoding utf8
}
Write-Output ('MIG001_OWNER_PREPARED ' + $Manifest.application_source + ' results=' + $ResultsDirectory)
if ($PrepareOnly) { exit 0 }
Start-Process -FilePath $Engine -ArgumentList @('--path', $QuotedProject, '--', '--workbench') -WorkingDirectory $PSScriptRoot | Out-Null
