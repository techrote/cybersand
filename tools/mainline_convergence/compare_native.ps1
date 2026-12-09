param(
    [Parameter(Mandatory=$true)][string]$PackageRoot,
    [Parameter(Mandatory=$true)][ValidatePattern('^[0-9a-f]{40}$')][string]$ExpectedSource,
    [switch]$WorkerScaling,
    [switch]$Smoke
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = (Resolve-Path -LiteralPath $PackageRoot).Path.TrimEnd('\')
$manifest = Get-Content -LiteralPath (Join-Path $root 'native-benchmark-manifest.json') -Raw | ConvertFrom-Json
$roles = @('accepted_main', 'native_donor', 'admission_donor', 'cumulative')
$sources = @{accepted_main='7b991938a2b66e3d82e062873eac654eada02282';
    native_donor='dcb3d450e14232cea143ff8b2227b9e9f2792c05';
    admission_donor='485cb89e7e50bdddb7681abfc6b271ed430cfc84'; cumulative=$ExpectedSource}
$targets = @('engine_bench','world_lifecycle','test_epoch_wrap','test_wave_mask_extremes')

function Get-NativeHash([string]$Path) {
    # Match the ordinary evaluator: no PowerShell module autoload dependency.
    $stream = [IO.File]::OpenRead($Path)
    $algorithm = [Security.Cryptography.SHA256]::Create()
    try { return ([BitConverter]::ToString($algorithm.ComputeHash($stream))).Replace('-', '').ToLowerInvariant() }
    finally { $algorithm.Dispose(); $stream.Dispose() }
}

function Assert-Package {
    if ($manifest.schema -cne 'mainline-native-owner-benchmark-v1' -or
        $manifest.source_sha -cne $ExpectedSource -or
        $manifest.scope -cne 'native-only; no graphical or coupled actor claim') {
        throw 'Native comparison source or scope differs'
    }
    $expected = @($manifest.files_sha256.PSObject.Properties.Name | Sort-Object)
    $actual = @(Get-ChildItem -LiteralPath $root -Recurse -File | Where-Object {
        $_.FullName -ne (Join-Path $root 'native-benchmark-manifest.json')
    } | ForEach-Object { $_.FullName.Substring($root.Length + 1).Replace('\', '/') } | Sort-Object)
    if (@(Compare-Object $expected $actual).Count -ne 0) { throw 'Native comparison inventory differs' }
    foreach ($entry in $manifest.files_sha256.PSObject.Properties) {
        $observed = Get-NativeHash (Join-Path $root $entry.Name)
        if ($observed -cne $entry.Value) { throw ('Payload bytes differ: ' + $entry.Name) }
    }
    if (@(Compare-Object ($roles | Sort-Object) @($manifest.controls.PSObject.Properties.Name | Sort-Object)).Count -ne 0) {
        throw 'Comparative source inventory differs'
    }
    foreach ($role in $roles) {
        $control = $manifest.controls.PSObject.Properties[$role].Value
        if ($control.source_commit -cne $sources[$role] -or
            @(Compare-Object ($targets | Sort-Object) @($control.executables.PSObject.Properties.Name | Sort-Object)).Count -ne 0) {
            throw ('Incomplete or foreign control: ' + $role)
        }
        $build = Get-Content -LiteralPath (Join-Path $root ($role + '/build.json')) -Raw | ConvertFrom-Json
        if ($build.source_commit -cne $control.source_commit -or $build.harness_commit -cne $ExpectedSource -or
            $build.mode -cne 'release' -or $build.status -cne 'passed' -or $build.target_platform -cne 'windows') {
            throw ('Build identity differs: ' + $role)
        }
        foreach ($binary in $control.executables.PSObject.Properties) {
            $observed = Get-NativeHash (Join-Path $root ($role + '/' + $binary.Name + '.exe'))
            if ($observed -cne $binary.Value -or $build.executables.PSObject.Properties[$binary.Name].Value -cne $binary.Value) {
                throw ('Executable identity differs: ' + $role + '/' + $binary.Name)
            }
        }
    }
    if ($manifest.controls.cumulative.source_commit -cne $ExpectedSource) { throw 'Cumulative source differs' }
}

Assert-Package
$resultRoot = Join-Path (Split-Path -Parent $root) ('CyberSand-native-results-' + [DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss-fff'))
if (Test-Path -LiteralPath $resultRoot) { throw 'Result directory already exists' }
New-Item -ItemType Directory -Path $resultRoot | Out-Null
$resultFile = Join-Path $resultRoot 'measurements.jsonl'
$utf8 = New-Object System.Text.UTF8Encoding($false)
$summary = New-Object System.Collections.Generic.List[object]
# Change only this launched PowerShell process and its benchmark children.
Get-ChildItem Env: | Where-Object { $_.Name -like 'ENGINE_BENCH_*' } | ForEach-Object {
    Remove-Item -LiteralPath ('Env:' + $_.Name)
}
$env:ENGINE_BENCH_PJT = '2'
$workers = if ($WorkerScaling) { @(1,2,4,6) } else { @(6) }
$repetitions = 2
$cases = @(
    @{Name='Mixed2048 masks0'; Workload='game_mixed'; Side=2048; Masks=0; Ticks=120},
    @{Name='Mixed2048 masks1'; Workload='game_mixed'; Side=2048; Masks=1; Ticks=120},
    @{Name='Mixed2048 masks5'; Workload='game_mixed'; Side=2048; Masks=5; Ticks=120},
    @{Name='Mixed2048 masks10'; Workload='game_mixed'; Side=2048; Masks=10; Ticks=120},
    @{Name='Wave512'; Workload='wave_dam'; Side=512; Masks=0; Ticks=300}
)
$warmups = @(0,250)
if ($Smoke) {
    $cases = @(@{Name='package smoke only'; Workload='wave_dam'; Side=128; Masks=0; Ticks=4})
    $warmups = @(0); $workers = @(1); $repetitions = 1
}
$index = 0
foreach ($case in $cases) {
    foreach ($worker in $workers) {
        foreach ($warmup in $warmups) {
            for ($repeat = 0; $repeat -lt $repetitions; $repeat++) {
                $order = @($roles)
                if ($repeat % 2) { [array]::Reverse($order) }
                foreach ($role in $order) {
                    $index++
                    $binary = Join-Path $root ($role + '/engine_bench.exe')
                    $arguments = @($case.Workload, [string]$case.Side, [string]$worker, [string]$warmup, [string]$case.Ticks, '--diag')
                    if ($case.Masks -gt 0) { $arguments += @('--bodies', [string]$case.Masks) }
                    $prefix = Join-Path $resultRoot ('{0:D4}-{1}' -f $index, $role)
                    Write-Host ($role + ': ' + $case.Name + ', workers ' + $worker + ', warmup ' + $warmup)
                    # Own the native process and its exit handle directly.
                    $start = New-Object System.Diagnostics.ProcessStartInfo
                    $start.FileName = $binary
                    $start.Arguments = [string]::Join(' ', [string[]]$arguments)
                    $start.UseShellExecute = $false
                    $start.CreateNoWindow = $true
                    $start.RedirectStandardOutput = $true
                    $start.RedirectStandardError = $true
                    $process = New-Object System.Diagnostics.Process
                    $process.StartInfo = $start
                    $timedOut = $false
                    $started = $false
                    try {
                        if (-not $process.Start()) { throw 'Native benchmark process did not start' }
                        $started = $true
                        $childPid = $process.Id
                        $stdoutTask = $process.StandardOutput.ReadToEndAsync()
                        $stderrTask = $process.StandardError.ReadToEndAsync()
                        if (-not $process.WaitForExit(600000)) {
                            $timedOut = $true
                            $process.Kill()
                        }
                        $process.WaitForExit()
                        $exitCode = $process.ExitCode
                        [IO.File]::WriteAllText(($prefix + '.stdout'), $stdoutTask.GetAwaiter().GetResult(), $utf8)
                        [IO.File]::WriteAllText(($prefix + '.stderr'), $stderrTask.GetAwaiter().GetResult(), $utf8)
                        [ordered]@{process_id=$childPid; exit_code=$exitCode; timed_out=$timedOut;
                            source_sha=$sources[$role]; command_arguments=$arguments} |
                            ConvertTo-Json | Set-Content -LiteralPath ($prefix + '.process.json') -Encoding UTF8
                    } finally {
                        if ($started -and -not $process.HasExited) {
                            $process.Kill()
                            $process.WaitForExit()
                        }
                        $process.Dispose()
                    }
                    if ($timedOut) { throw ('Benchmark exceeded its ten-minute process limit; evidence retained at ' + $prefix) }
                    if ($exitCode -ne 0) {
                        Get-Content -LiteralPath ($prefix + '.stderr') | Write-Host
                        throw ('Benchmark exited ' + $exitCode + '; evidence retained at ' + $prefix)
                    }
                    $lines = @(Get-Content -LiteralPath ($prefix + '.stdout') | Where-Object { $_.Trim().Length -gt 0 })
                    if ($lines.Count -ne 1) { throw 'Expected exactly one native measurement' }
                    $row = $lines[0] | ConvertFrom-Json
                    if ($row.completed_ticks -ne ($warmup + $case.Ticks) -or $row.warmup -ne $warmup -or
                        $row.ticks -ne $case.Ticks -or $row.workers -ne $worker -or $row.side -ne $case.Side -or
                        $row.workload -cne $case.Workload) { throw 'Incomplete or mismatched semantic work' }
                    $control = $manifest.controls.PSObject.Properties[$role].Value
                    $record = [ordered]@{role=$role; source_sha=$control.source_commit; harness_sha=$ExpectedSource;
                        executable_sha256=$control.executables.engine_bench; repeat=$repeat; fixture=$case.Name;
                        native_transient_masks=$case.Masks; smoke_only=[bool]$Smoke; exit_code=$exitCode; measurement=$row}
                    [IO.File]::AppendAllText($resultFile, (($record | ConvertTo-Json -Depth 10 -Compress) + "`n"), $utf8)
                    $summary.Add([pscustomobject]@{source=$role; fixture=$case.Name; workers=$worker; warmup=$warmup;
                        repeat=$repeat; p50_ms=$row.tick_p50_ms; p95_ms=$row.tick_p95_ms; p99_ms=$row.tick_p99_ms;
                        worst_ms=$row.tick_max_ms; native_ticks_per_second=$row.ticks_per_s;
                        cpu_seconds=$row.process_cpu_seconds; live_rss_mb=$row.rss_mb; peak_mb=$row.peak_mb;
                        after_destroy_mb=$row.rss_after_destroy_mb; completed_ticks=$row.completed_ticks})
                }
            }
        }
    }
}
Assert-Package
$summary | Export-Csv -LiteralPath (Join-Path $resultRoot 'observations.csv') -NoTypeInformation
[ordered]@{source_sha=$ExpectedSource; measurements=$index; smoke_only=[bool]$Smoke;
    status='passed'; scope='native only'; result_directory=$resultRoot} |
    ConvertTo-Json | Set-Content -LiteralPath (Join-Path $resultRoot 'complete.json') -Encoding UTF8
Write-Host ('Completed native comparison: ' + $resultRoot)
