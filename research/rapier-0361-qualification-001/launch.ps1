param(
    [Parameter(Mandatory=$true)][ValidateSet('control','candidate')][string]$Backend,
    [Parameter(Mandatory=$true)][ValidateSet('auto','1','2','4','6')][string]$Workers,
    [switch]$Smoke
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
function Hash([string]$Path) {
    $stream = [IO.File]::OpenRead($Path)
    $sha = [Security.Cryptography.SHA256]::Create()
    try { return ([BitConverter]::ToString($sha.ComputeHash($stream))).Replace('-','').ToLowerInvariant() }
    finally { $stream.Dispose(); $sha.Dispose() }
}
try {
    $root = [IO.Path]::GetFullPath($PSScriptRoot)
    $manifestPath = Join-Path $root 'manifest.json'
    $seal = [IO.File]::ReadAllText((Join-Path $root 'manifest.sha256')).Trim()
    if ($seal -notmatch '^[0-9a-f]{64}$' -or (Hash $manifestPath) -ne $seal) { throw 'Manifest seal mismatch' }
    $manifest = [IO.File]::ReadAllText($manifestPath) | ConvertFrom-Json
    if ($manifest.schema -ne 2 -or $manifest.disposition -ne 'experimental-draft-hold') { throw 'Wrong package schema' }
    foreach ($property in $manifest.files.PSObject.Properties) {
        $relative = [string]$property.Name
        if ($relative -notmatch '^[A-Za-z0-9_. /-]+$' -or $relative.StartsWith('/') -or ($relative.Split('/') -contains '..')) {
            throw 'Invalid package path'
        }
        $path = Join-Path $root $relative
        if ((Hash $path) -ne [string]$property.Value) { throw ('Package file mismatch: ' + $relative) }
    }
    if ($Backend -eq 'control' -and $Workers -ne 'auto') { throw 'Control thread count is not configurable' }
    if ($Workers -eq 'auto') { Remove-Item Env:GODOT_RAPIER_NUM_THREADS -ErrorAction SilentlyContinue }
    else { $env:GODOT_RAPIER_NUM_THREADS = $Workers }
    $engine = Join-Path $root 'Godot_v4.7-stable_win64_console.exe'
    $project = Join-Path $root $Backend
    $arguments = @('--path',$project,'--rendering-method','gl_compatibility','--audio-driver','Dummy','--resolution','1280x720')
    if ($Smoke) { $arguments += @('--','--smoke') }
    Write-Output ('MIGRATION_PACKAGE_ENGINE_START ' + $Backend + ' ' + $Workers + ' ' + $seal)
} catch {
    Write-Output ('MIGRATION_PACKAGE_REFUSED ' + $_.Exception.Message)
    exit 23
}
& $engine @arguments
exit $LASTEXITCODE
