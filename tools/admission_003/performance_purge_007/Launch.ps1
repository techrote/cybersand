param(
    [switch]$SelectProfile,
    [switch]$Benchmark,
    [switch]$VerifyOnly,
    [string]$Profile = '',
    [string]$Fixture = 'all',
    [string]$View = 'source-default',
    [int]$Seconds = 30,
    [int]$Repetitions = 2,
    [int]$Workers = 1,
    [switch]$Smoke
)
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$manifestPath = Join-Path $root 'PACKAGE.json'
$manifestSha = (Get-Content (Join-Path $root 'PACKAGE.sha256') -Raw).Trim()
if ((Get-FileHash -Algorithm SHA256 -LiteralPath $manifestPath).Hash.ToLowerInvariant() -ne $manifestSha) {
    throw 'Package identity was changed. Extract a fresh copy.'
}
$manifest = Get-Content $manifestPath -Raw | ConvertFrom-Json
$sharedEngine = $null
if ($manifest.PSObject.Properties.Name -contains 'bundle_engine_relative') {
    if ($manifest.bundle_engine_relative -ne '../../engine') { throw 'Unknown shared engine location.' }
    $sharedEngine = [IO.Path]::GetFullPath((Join-Path $root $manifest.bundle_engine_relative))
}
$engineNames = @('Godot_v4.7-stable_win64.exe', 'Godot_v4.7-stable_win64_console.exe', 'vcruntime140.dll',
    'vc-runtime-provenance.json', 'Godot-LICENSE.txt', 'Godot-COPYRIGHT.txt',
    'Microsoft-Visual-C-Runtime-LICENSE.docx', 'Microsoft-Visual-Studio-2022-LICENSE.docx')
function Resolve-PackagedInput([string]$Name) {
    $local = Join-Path $root $Name
    if ((Test-Path -LiteralPath $local -PathType Leaf) -or -not $sharedEngine -or $Name -notin $engineNames) { return $local }
    return Join-Path $sharedEngine $Name
}
foreach ($file in $manifest.files_sha256.PSObject.Properties) {
    $path = Resolve-PackagedInput $file.Name
    if (-not (Test-Path -LiteralPath $path -PathType Leaf) -or
        (Get-FileHash -Algorithm SHA256 -LiteralPath $path).Hash.ToLowerInvariant() -ne $file.Value) {
        throw ('A packaged input is missing or changed: ' + $file.Name)
    }
}
Write-Host ('CyberSand 007 | ' + $manifest.arm + ' | ' + $manifest.source_commit)
Write-Host 'Experimental / Draft / HOLD. No merge or physical acceptance is asserted.'
if ($VerifyOnly) { Write-Host 'All delivered file hashes match.'; exit 0 }
$profiles = @(Get-Content (Join-Path $root 'profiles.json') -Raw | ConvertFrom-Json)
if ($Profile -eq '') { $Profile = [string]$manifest.default_profile }
if ($SelectProfile) {
    for ($index = 0; $index -lt $profiles.Count; $index++) {
        Write-Host (('{0}: {1} - {2}' -f ($index + 1), $profiles[$index].name, $profiles[$index].description))
    }
    $answer = Read-Host 'Enter the profile number'
    $number = 0
    if (-not [int]::TryParse($answer, [ref]$number) -or $number -lt 1 -or $number -gt $profiles.Count) {
        throw 'The selected profile number is invalid.'
    }
    $Profile = $profiles[$number - 1].name
}
$selected = @($profiles | Where-Object { $_.name -eq $Profile })
if ($selected.Count -ne 1) { throw ('Unknown or ambiguous profile: ' + $Profile) }
foreach ($entry in @(Get-ChildItem Env:)) {
    if ($entry.Name -match '^(CYBERSAND_|MEGAFLORA_|ARCHITECTURE_)') {
        [Environment]::SetEnvironmentVariable($entry.Name, $null, 'Process')
    }
}
foreach ($entry in $selected[0].environment.PSObject.Properties) {
    if ($entry.Name -notmatch '^CYBERSAND_[A-Z0-9_]+$') { throw 'Invalid profile environment name.' }
    [Environment]::SetEnvironmentVariable($entry.Name, [string]$entry.Value, 'Process')
}
$env:CYBERSAND_SOURCE_REVISION = $manifest.source_commit
$env:CYBERSAND_007_ARM = $manifest.arm
$env:CYBERSAND_007_PROFILE = $Profile
$env:CYBERSAND_007_VIEW = $View
$env:CYBERSAND_007_WORKERS = [string]$Workers
$env:GODOT_SILENCE_ROOT_WARNING = '1'
# Keep each portable arm's authored saves/settings separate from installed copies.
$env:APPDATA = Join-Path $root 'user-data\AppData'
$env:LOCALAPPDATA = Join-Path $root 'user-data\LocalAppData'
New-Item -ItemType Directory -Force -Path $env:APPDATA, $env:LOCALAPPDATA | Out-Null
$engine = Resolve-PackagedInput 'Godot_v4.7-stable_win64_console.exe'
$project = Join-Path $root 'godot'
$logs = Join-Path $root 'logs'
New-Item -ItemType Directory -Force -Path $logs | Out-Null
$importStamp = Join-Path $root 'user-data\imported-source.txt'
if (-not (Test-Path $importStamp) -or (Get-Content $importStamp -Raw).Trim() -ne $manifestSha) {
    Write-Host 'Preparing the packaged project for first use...'
    $importLog = Join-Path $logs 'first-import.log'
    & $engine --headless --editor --path $project --import --quit 2>&1 | Out-File -Encoding utf8 $importLog
    if ($LASTEXITCODE -ne 0 -or (Select-String -Path $importLog -Pattern '^\s*(SCRIPT ERROR:|FATAL:)' -Quiet)) {
        throw ('Project import failed. Retain ' + $importLog)
    }
    Set-Content -Path $importStamp -Value $manifestSha -Encoding ascii
}
$baseArguments = @('--audio-driver', 'Dummy', '--path', $project, '--rendering-method', 'gl_compatibility',
                   '--rendering-driver', 'opengl3_angle', '--resolution', '1920x1080')
if ($Benchmark) {
    if ($Seconds -lt 5 -or $Seconds -gt 300 -or $Repetitions -lt 1 -or $Repetitions -gt 10) {
        throw 'Measurement duration must be 5..300 seconds and repetitions 1..10.'
    }
    if ($Workers -notin @(1,4,6)) { throw 'Benchmark workers must be 1, 4 or 6.' }
    $probe = Join-Path $project 'mission007\gameplay_probe.gd'
    if (-not (Test-Path $probe)) { throw 'This early package has no supplemental gameplay probe. Ordinary play remains available.' }
    $fixtures = if ($Fixture -eq 'all') { @('empty', 'settled', 'water', 'sandwater', 'ocean', 'botanical', 'catalogue', 'mechanical', 'camera', 'editing', 'reopen') } else { @($Fixture) }
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    if ($View -notin @('source-default', 'overview')) { throw 'Unknown comparison view.' }
    $campaign = Join-Path $root ('results\' + $stamp + '-' + $Profile + '-' + $View + '-w' + $Workers)
    New-Item -ItemType Directory -Force -Path $campaign | Out-Null
    $hostRecord = [ordered]@{ timestamp = (Get-Date).ToUniversalTime().ToString('o');
        source = $manifest.source_commit; tree = $manifest.source_tree; arm = $manifest.arm; profile = $Profile;
        package_sha256 = $manifestSha; duration_seconds = $Seconds; repetitions = $Repetitions;
        requested_workers = $Workers;
        operating_system = [Environment]::OSVersion.VersionString; processor_count = [Environment]::ProcessorCount;
        cpu = @(Get-CimInstance Win32_Processor | Select-Object Name, NumberOfCores, NumberOfLogicalProcessors);
        gpu = @(Get-CimInstance Win32_VideoController | Select-Object Name, DriverVersion, AdapterRAM);
        environment = $selected[0].environment; metric = 'post-draw callback intervals, not scanout or GPU execution';
        physical_acceptance = $false }
    $hostRecord | ConvertTo-Json -Depth 10 | Set-Content (Join-Path $campaign 'host.json') -Encoding utf8
    for ($repeat = 1; $repeat -le $Repetitions; $repeat++) {
        foreach ($case in $fixtures) {
            $output = Join-Path $campaign (('{0:00}-{1}' -f $repeat, $case))
            New-Item -ItemType Directory -Path $output | Out-Null
            $env:CYBERSAND_007_OUTPUT = $output
            $env:CYBERSAND_007_FIXTURE = $case
            $env:CYBERSAND_007_SECONDS = [string]$Seconds
            Write-Host ('Measuring ' + $case + ', repetition ' + $repeat)
            $collector = Start-Job -FilePath (Join-Path $root 'collect_windows_metrics.ps1') -ArgumentList $output
            try {
                & $engine @baseArguments --script 'res://mission007/gameplay_probe.gd' 2>&1 |
                    Tee-Object -FilePath (Join-Path $output 'process.log')
                $applicationExit = $LASTEXITCODE
            } finally {
                Set-Content -Path (Join-Path $output 'metrics.stop') -Value 'complete' -Encoding ascii
                $collector | Wait-Job -Timeout 10 | Out-Null
                if ($collector.State -eq 'Running') { $collector | Stop-Job }
                $collector | Receive-Job 2>&1 | Out-File (Join-Path $output 'collector.log') -Encoding utf8
                $collector | Remove-Job
            }
            if ($applicationExit -ne 0) { throw ('A comparison case failed. Retain all results: ' + $output) }
            $observation = Get-Content (Join-Path $output 'gameplay.json') -Raw | ConvertFrom-Json
            if (-not $observation.ok -or $observation.source -ne $manifest.source_commit -or
                $observation.native_sha256 -ne $manifest.runtime.native.sha256) { throw 'Actual application identity or completion failed.' }
            if ($observation.PSObject.Properties.Name -contains 'unsupported') {
                Write-Host ($case + ': unavailable in this source: ' + $observation.unsupported)
                continue
            }
            $intervals = @($observation.frames | ForEach-Object { [double]$_.interval_usec / 1000.0 } | Sort-Object)
            if ($intervals.Count -lt 2) { throw 'Incomplete draw population.' }
            $total = ($intervals | Measure-Object -Sum).Sum
            $summary = [ordered]@{ source = $observation.source; arm = $manifest.arm; profile = $Profile; view = $View;
                fixture = $case; frames = $intervals.Count; mean_fps = 1000.0*$intervals.Count/$total;
                mean_ms = $total/$intervals.Count; p50_ms = ($intervals[[Math]::Floor(($intervals.Count-1)/2)] + $intervals[[Math]::Floor($intervals.Count/2)]) / 2.0;
                p95_ms = $intervals[[Math]::Ceiling($intervals.Count*0.95)-1]; p99_ms = $intervals[[Math]::Ceiling($intervals.Count*0.99)-1];
                worst_ms = $intervals[-1]; native_ticks = $observation.final.tick - $observation.initial.tick;
                requested_workers = $observation.workers; effective_workers = $observation.effective_workers;
                adapter = $observation.adapter; physical_acceptance = $false;
                scope = 'Convenience reduction of complete post-draw intervals; independent reader and original qualification remain separate.' }
            $summary | ConvertTo-Json -Depth 6 | Set-Content (Join-Path $output 'summary.json') -Encoding utf8
            [pscustomobject]$summary | Export-Csv -Path (Join-Path $campaign 'SUMMARY.csv') -NoTypeInformation -Append
            Write-Host ('{0}: {1:F2} FPS, p95 {2:F2} ms, p99 {3:F2} ms, {4} native ticks' -f $case,$summary.mean_fps,$summary.p95_ms,$summary.p99_ms,$summary.native_ticks)
        }
    }
    Write-Host ('Complete raw intervals and observations: ' + $campaign)
    exit 0
}
if ($Smoke) {
    $env:CYBERSAND_LAUNCH_READY_RECEIPT = Join-Path $logs 'ordinary-play-ready.json'
    $env:CYBERSAND_LAUNCH_QUIT_AFTER_READY = '1'
    & $engine @baseArguments --quit-after 300 -- --workbench
} else {
    & $engine @baseArguments -- --workbench
}
exit $LASTEXITCODE
