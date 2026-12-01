[CmdletBinding()]
param(
    [switch]$VerifyOnly,
    [switch]$HeadlessSmoke,
    [string]$Capture = '',
    [string]$Output = '',
    [string]$SmokeCase = 'flat',
    [ValidateSet('raycast', 'wheels', 'bogie', 'continuous', 'articulated')]
    [string]$Architecture = 'raycast',
    [string]$Course = 'bumps'
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath($PSScriptRoot)
$expectedManifest = '__MANIFEST_SHA256__'
$expectedSource = '__SOURCE_SHA__'
$expectedVersion = '__ENGINE_VERSION__'

function Get-Sha([string]$Path) {
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

function Quote-Argument([string]$Text) {
    $escaped = [regex]::Replace($Text, '(\\*)"', '$1$1\"')
    $escaped = [regex]::Replace($escaped, '(\\+)$', '$1$1')
    return '"' + $escaped + '"'
}

function Invoke-Godot([string[]]$Arguments, [string]$Label) {
    $start = [Diagnostics.ProcessStartInfo]::new()
    $start.FileName = Join-Path $root 'Godot_v4.7-stable_win64_console.exe'
    $start.WorkingDirectory = $root
    $start.Arguments = ($Arguments | ForEach-Object { Quote-Argument $_ }) -join ' '
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $process = [Diagnostics.Process]::new()
    $process.StartInfo = $start
    $null = $process.Start()
    $stdoutTask = $process.StandardOutput.ReadToEndAsync()
    $stderrTask = $process.StandardError.ReadToEndAsync()
    $process.WaitForExit()
    $stdout = $stdoutTask.Result
    $stderr = $stderrTask.Result
    $code = $process.ExitCode
    $process.Dispose()
    [IO.File]::WriteAllText((Join-Path $logs ($Label + '.stdout.log')), $stdout)
    [IO.File]::WriteAllText((Join-Path $logs ($Label + '.stderr.log')), $stderr)
    [Console]::Write($stdout)
    [Console]::Error.Write($stderr)
    if ($code -eq 0 -and ($stdout + $stderr) -match '(?im)^(?:\x1b\[[0-9;]*m)*(SCRIPT ERROR:|ERROR:|.*Parse Error:|.*ObjectDB instances leaked|.*resources still in use at exit)') {
        return 3
    }
    return $code
}

try {
    if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) {
        throw 'This evaluator package requires Windows x64.'
    }
    $manifestPath = Join-Path $root 'package-manifest.json'
    if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf)) {
        throw 'Missing package manifest.'
    }
    if ((Get-Sha $manifestPath) -ne $expectedManifest) {
        throw 'Package manifest hash mismatch.'
    }
    $manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
    if ($manifest.schema -ne 1 -or $manifest.source_sha -ne $expectedSource -or
            $manifest.engine.version -ne $expectedVersion) {
        throw 'Package source or engine identity mismatch.'
    }
    $entries = @($manifest.files_sha256.PSObject.Properties)
    if ($entries.Count -lt 20) { throw 'Package manifest is incomplete.' }
    foreach ($entry in $entries) {
        $relative = [string]$entry.Name
        $target = [IO.Path]::GetFullPath((Join-Path $root $relative))
        if (-not $target.StartsWith($root.TrimEnd('\') + '\', [StringComparison]::OrdinalIgnoreCase)) {
            throw ('Manifest path escapes package: ' + $relative)
        }
        if (-not (Test-Path -LiteralPath $target -PathType Leaf)) {
            throw ('Missing package file: ' + $relative)
        }
        if ((Get-Sha $target) -ne [string]$entry.Value) {
            throw ('Package file hash mismatch: ' + $relative)
        }
    }
    [Console]::WriteLine('TRACK_LAB_PACKAGE_VERIFIED ' + (@{
        source_sha = $expectedSource
        files = $entries.Count
        manifest_sha256 = $expectedManifest
    } | ConvertTo-Json -Compress))
    if ($VerifyOnly) { exit 0 }
    $logs = Join-Path $root 'logs'
    $null = New-Item -ItemType Directory -Path $logs -Force
    $project = Join-Path $root 'project'
    $env:TRACK_LAB_SOURCE_SHA = $expectedSource
    $env:GODOT_SILENCE_ROOT_WARNING = '1'
    $code = Invoke-Godot @('--headless', '--path', $project, '--editor', '--import', '--quit') 'import'
    if ($code -ne 0) { exit $code }
    if ($HeadlessSmoke) {
        if (-not $Output) { $Output = Join-Path $logs 'smoke.json' }
        $code = Invoke-Godot @('--headless', '--path', $project, '--script',
            'res://track_lab/run_campaign.gd', '--', ('--architecture=' + $Architecture),
            '--suite=smoke', ('--case=' + $SmokeCase), ('--output=' + $Output)) 'smoke'
        exit $code
    }
    $arguments = @('--audio-driver', 'Dummy', '--path', $project, '--rendering-method', 'gl_compatibility', '--rendering-driver', 'opengl3_angle',
        'res://track_lab/evaluator.tscn', '--', ('--architecture=' + $Architecture), ('--course=' + $Course))
    if ($Capture) { $arguments += @(('--capture=' + $Capture), '--quit-after-capture') }
    $code = Invoke-Godot $arguments 'evaluator'
    exit $code
}
catch {
    [Console]::Error.WriteLine('TRACK_LAB_LAUNCH_REFUSED ' + $_.Exception.Message)
    exit 2
}
