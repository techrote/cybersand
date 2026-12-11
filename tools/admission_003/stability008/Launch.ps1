param(
    [switch]$SelectProfile,
    [switch]$Benchmark,
    [switch]$VerifyOnly,
    [string]$Profile = '',
    [string]$Fixture = 'ordinary',
    [ValidateSet('source-default','overview')][string]$View = 'source-default',
    [ValidateRange(5,300)][int]$Seconds = 30,
    [ValidateRange(1,10)][int]$Repetitions = 1,
    [ValidateSet(1,4,6)][int]$Workers = 6,
    [ValidateRange(0,5000)][int]$MinimumTicks = 0,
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
foreach ($file in $manifest.files_sha256.PSObject.Properties) {
    $path = Join-Path $root $file.Name
    if (-not (Test-Path -LiteralPath $path -PathType Leaf) -or
        (Get-FileHash -Algorithm SHA256 -LiteralPath $path).Hash.ToLowerInvariant() -ne $file.Value) {
        throw ('A packaged input is missing or changed: ' + $file.Name)
    }
}
Write-Host ('CyberSand 008 | ' + $manifest.source_commit)
Write-Host 'Draft / HOLD. Hosted execution does not establish physical acceptance.'
if ($VerifyOnly) { Write-Host 'All delivered file hashes match.'; exit 0 }
$profiles = Get-Content (Join-Path $root 'profiles.json') -Raw | ConvertFrom-Json
$settingsPath = Join-Path $root 'user-data\selection.json'
if ($Profile -eq '') {
    $Profile = [string]$manifest.default_profile
    if (Test-Path -LiteralPath $settingsPath) {
        $settings = Get-Content $settingsPath -Raw | ConvertFrom-Json
        $Profile = [string]$settings.profile
    }
}
if ($SelectProfile) {
    for ($index = 0; $index -lt $profiles.Count; $index++) {
        Write-Host ('{0}: {1} - {2}' -f ($index+1),$profiles[$index].name,$profiles[$index].description)
    }
    $number = 0
    if (-not [int]::TryParse((Read-Host 'Select a configuration'),[ref]$number) -or
        $number -lt 1 -or $number -gt $profiles.Count) { throw 'Invalid configuration.' }
    $Profile = [string]$profiles[$number-1].name
    New-Item -ItemType Directory -Force -Path (Split-Path $settingsPath) | Out-Null
    @{profile=$Profile} | ConvertTo-Json | Set-Content -LiteralPath $settingsPath -Encoding utf8
    Write-Host 'Configuration saved. Opening ordinary Workbench; Water Lab remains available.'
}
$selected = @($profiles | Where-Object { $_.name -eq $Profile })
if ($selected.Count -ne 1) { throw ('Unknown configuration: ' + $Profile) }
$capacity = [int]$selected[0].gas_capacity
if ($capacity -notin @(1024,2048)) { throw 'Invalid explicit PressureFlow capacity.' }
foreach ($entry in @(Get-ChildItem Env:)) {
    if ($entry.Name -match '^(CYBERSAND_|MEGAFLORA_|ARCHITECTURE_)') {
        [Environment]::SetEnvironmentVariable($entry.Name,$null,'Process')
    }
}
foreach ($entry in $selected[0].environment.PSObject.Properties) {
    if ($entry.Name -notmatch '^CYBERSAND_[A-Z0-9_]+$') { throw 'Invalid profile environment name.' }
    [Environment]::SetEnvironmentVariable($entry.Name,[string]$entry.Value,'Process')
}
$env:CYBERSAND_SOURCE_REVISION = $manifest.source_commit
$env:CYBERSAND_007_ARM = $manifest.arm
$env:CYBERSAND_007_PROFILE = $Profile
$env:CYBERSAND_007_VIEW = $View
$env:CYBERSAND_007_WORKERS = [string]$Workers
$env:CYBERSAND_008_GAS_CAPACITY = [string]$capacity
$env:CYBERSAND_008_MINIMUM_TICKS = [string]$MinimumTicks
$env:GODOT_SILENCE_ROOT_WARNING = '1'
$env:APPDATA = Join-Path $root 'user-data\AppData'
$env:LOCALAPPDATA = Join-Path $root 'user-data\LocalAppData'
New-Item -ItemType Directory -Force -Path $env:APPDATA,$env:LOCALAPPDATA | Out-Null
$engine = Join-Path $root 'Godot_v4.7-stable_win64_console.exe'
$project = Join-Path $root 'godot'
$logs = Join-Path $root 'logs'
New-Item -ItemType Directory -Force -Path $logs | Out-Null

# Native stderr is redirected by the process API, never piped into PowerShell's
# ErrorRecord stream. This works under Windows PowerShell 5.1 with Stop enabled.
function Invoke-CyberProcess([string[]]$Arguments,[string]$Output,[int]$TimeoutSeconds = 1800) {
    New-Item -ItemType Directory -Force -Path $Output | Out-Null
    $stdout = Join-Path $Output 'stdout.log'
    $stderr = Join-Path $Output 'stderr.log'
    $quoted = @($Arguments | ForEach-Object {
        if ($_ -match '["\r\n]') { throw 'Unsupported quote or newline in process argument.' }
        '"' + $_ + '"'
    })
    $began = Get-Date
    # Own the Process handle from creation through exit. PS5.1 Start-Process
    # without -Wait can lose ExitCode after WaitForExit (observed null in the
    # retained first-import control), so do not infer success from that wrapper.
    $startInfo = New-Object System.Diagnostics.ProcessStartInfo
    $startInfo.FileName = $engine
    $startInfo.Arguments = $quoted -join ' '
    $startInfo.WorkingDirectory = $root
    $startInfo.UseShellExecute = $false
    $startInfo.CreateNoWindow = $true
    $startInfo.RedirectStandardOutput = $true
    $startInfo.RedirectStandardError = $true
    $process = New-Object System.Diagnostics.Process
    $process.StartInfo = $startInfo
    if (-not $process.Start()) { throw 'Native process could not be started.' }
    # Drain both pipes concurrently; a full stderr pipe cannot block the child.
    $stdoutTask = $process.StandardOutput.ReadToEndAsync()
    $stderrTask = $process.StandardError.ReadToEndAsync()
    $timedOut = -not $process.WaitForExit($TimeoutSeconds*1000)
    if ($timedOut) {
        $killer = Start-Process -FilePath 'taskkill.exe' -ArgumentList @('/PID',[string]$process.Id,'/T','/F') `
            -NoNewWindow -Wait -PassThru -RedirectStandardOutput (Join-Path $Output 'termination.stdout.log') `
            -RedirectStandardError (Join-Path $Output 'termination.stderr.log')
        $process.WaitForExit()
    }
    $encoding = New-Object System.Text.UTF8Encoding($false)
    [IO.File]::WriteAllText($stdout,$stdoutTask.Result,$encoding)
    [IO.File]::WriteAllText($stderr,$stderrTask.Result,$encoding)
    $exitCode = $process.ExitCode
    if ($null -eq $exitCode) { throw 'Native exit status was unavailable; success cannot be inferred.' }
    $receipt = [ordered]@{process_id=$process.Id; exit_code=[int]$exitCode; timed_out=$timedOut;
        elapsed_seconds=((Get-Date)-$began).TotalSeconds; arguments=$Arguments;
        stdout='stdout.log'; stderr='stderr.log'; started_utc=$began.ToUniversalTime().ToString('o')}
    $receipt | ConvertTo-Json -Depth 8 | Set-Content (Join-Path $Output 'process.json') -Encoding utf8
    # Preserve the separate authoritative streams and provide a convenience log.
    @('=== stdout ==='; Get-Content -LiteralPath $stdout; '=== stderr ==='; Get-Content -LiteralPath $stderr) |
        Set-Content (Join-Path $Output 'process.log') -Encoding utf8
    return [pscustomobject]$receipt
}

$importStamp = Join-Path $root 'user-data\imported-source.txt'
if (-not (Test-Path $importStamp) -or (Get-Content $importStamp -Raw).Trim() -ne $manifestSha) {
    Write-Host 'Preparing the packaged project for first use...'
    $importOutput = Join-Path $logs 'first-import'
    $imported = Invoke-CyberProcess @('--headless','--editor','--path',$project,'--import','--quit') $importOutput 600
    if ($imported.exit_code -ne 0 -or $imported.timed_out -or
        (Select-String -Path (Join-Path $importOutput 'process.log') -Pattern '^\s*(SCRIPT ERROR:|FATAL:)' -Quiet)) {
        throw ('Project import failed. Retain ' + $importOutput)
    }
    Set-Content -Path $importStamp -Value $manifestSha -Encoding ascii
}
$baseArguments = @('--audio-driver','Dummy','--path',$project,'--rendering-method','gl_compatibility',
    '--rendering-driver','opengl3_angle','--resolution','1920x1080')
if ($Benchmark) {
    $ordinary = @('empty','gameplay-water','gameplay-mixed','mechanical','editing','reopen')
    $stress = @('empty','settled','water','sandwater','ocean','botanical','catalogue','mechanical','camera','editing','reopen')
    $fixtures = switch ($Fixture) {
        'ordinary' { $ordinary }
        'stress' { $stress }
        'all' { $ordinary + @($stress | Where-Object { $_ -notin $ordinary }) }
        'capacity' { @('capacity-control','empty') }
        default { @($Fixture -split ',') }
    }
    $allowed = @($ordinary + $stress + @('capacity-control','controlled-failure'))
    foreach ($case in $fixtures) { if ($case -notin $allowed) { throw ('Unknown fixture: ' + $case) } }
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
    $campaign = Join-Path $root ('results\'+$stamp+'-'+$Profile+'-'+$View+'-w'+$Workers)
    New-Item -ItemType Directory -Force -Path $campaign | Out-Null
    $hostRecord = [ordered]@{timestamp=(Get-Date).ToUniversalTime().ToString('o'); source=$manifest.source_commit;
        tree=$manifest.source_tree; native=$manifest.runtime.native; engine=$manifest.engine; profile=$Profile;
        package_sha256=$manifestSha; duration_seconds=$Seconds; minimum_ticks=$MinimumTicks;
        repetitions=$Repetitions; requested_workers=$Workers; requested_gas_capacity=$capacity;
        operating_system=[Environment]::OSVersion.VersionString; processor_count=[Environment]::ProcessorCount;
        cpu=@(Get-CimInstance Win32_Processor | Select-Object Name,NumberOfCores,NumberOfLogicalProcessors);
        gpu=@(Get-CimInstance Win32_VideoController | Select-Object Name,DriverVersion,AdapterRAM);
        environment=$selected[0].environment; fixtures=$fixtures;
        metric='Natural post-draw intervals; rendering FPS and native ticks/s are separate'; physical_acceptance=$false}
    $hostRecord | ConvertTo-Json -Depth 14 | Set-Content (Join-Path $campaign 'host.json') -Encoding utf8
    $caseResults = @()
    $campaignFailed = $false
    for ($repeat=1; $repeat -le $Repetitions; $repeat++) {
        foreach ($case in $fixtures) {
            $output = Join-Path $campaign ('{0:00}-{1}' -f $repeat,$case)
            New-Item -ItemType Directory -Path $output | Out-Null
            $env:CYBERSAND_007_OUTPUT = $output
            $env:CYBERSAND_007_FIXTURE = $case
            $env:CYBERSAND_007_SECONDS = [string]$Seconds
            $env:CYBERSAND_008_GAS_CAPACITY = if ($case -eq 'capacity-control') { '1024' } else { [string]$capacity }
            $summary = [ordered]@{source=$manifest.source_commit; native_sha256=$manifest.runtime.native.sha256;
                profile=$Profile; view=$View; fixture=$case; repetition=$repeat; outcome='FAIL';
                failure_class='runner_exception'; error=''; process_exit_code=$null; timed_out=$false;
                requested_workers=$Workers; effective_workers=$null; requested_gas_capacity=[int]$env:CYBERSAND_008_GAS_CAPACITY;
                applied_gas_capacity=$null; applied_solver=$null; renderer=$null; adapter=$null;
                frames=0; mean_fps=$null; mean_ms=$null; p95_ms=$null; p99_ms=$null; native_ticks=$null;
                native_ticks_per_second=$null; failed_tick_index=$null; tick_failure_count=$null; last_tick_error=$null;
                observation_complete=$false; physical_acceptance=$false}
            $collector = $null
            Write-Host ('Measuring '+$case+', repetition '+$repeat+' (C'+$env:CYBERSAND_008_GAS_CAPACITY+')')
            try {
                $collector = Start-Job -FilePath (Join-Path $root 'collect_windows_metrics.ps1') -ArgumentList $output
                $process = Invoke-CyberProcess ($baseArguments+@('--script','res://mission008/gameplay_probe.gd')) $output 1800
                $summary.process_exit_code = $process.exit_code
                $summary.timed_out = $process.timed_out
                $summary.failure_class = if ($process.timed_out) { 'process_timeout' } else { 'missing_observation' }
                $observationPath = Join-Path $output 'gameplay.json'
                if (Test-Path -LiteralPath $observationPath) {
                    $observation = Get-Content -LiteralPath $observationPath -Raw | ConvertFrom-Json
                    $summary.adapter = $observation.adapter
                    $summary.renderer = $observation.driver
                    $summary.effective_workers = $observation.effective_workers
                    $summary.applied_gas_capacity = $observation.applied_gas_capacity
                    $summary.applied_solver = $observation.applied_solver
                    $summary.native_ticks = $observation.final.tick-$observation.initial.tick
                    $summary.observation_complete = [bool]$observation.observation_complete
                    if ($observation.native_observation_window_usec -gt 0) {
                        $summary.native_ticks_per_second = $summary.native_ticks*1000000.0/$observation.native_observation_window_usec
                    }
                    $intervals = @($observation.frames | ForEach-Object { [double]$_.interval_usec/1000.0 } | Sort-Object)
                    $summary.frames = $intervals.Count
                    if ($intervals.Count -ge 2) {
                        $total = ($intervals | Measure-Object -Sum).Sum
                        $summary.mean_fps = 1000.0*$intervals.Count/$total
                        $summary.mean_ms = $total/$intervals.Count
                        $summary.p95_ms = $intervals[[Math]::Ceiling($intervals.Count*0.95)-1]
                        $summary.p99_ms = $intervals[[Math]::Ceiling($intervals.Count*0.99)-1]
                    }
                    $summary.error = @($observation.failures) -join '; '
                    if ($observation.source -ne $manifest.source_commit -or $observation.native_sha256 -ne $manifest.runtime.native.sha256) {
                        $summary.failure_class = 'identity_mismatch'
                    } elseif ($observation.unsupported) {
                        $summary.failure_class = 'required_fixture_unsupported'
                    } elseif ($null -eq $summary.applied_gas_capacity -and ($process.exit_code -ne 0 -or -not $observation.ok)) {
                        # A refused recipe has no applied world. Preserve its real
                        # application error instead of claiming a capacity mismatch.
                        $summary.failure_class = 'application_failure'
                    } elseif ($summary.applied_gas_capacity -ne $summary.requested_gas_capacity) {
                        $summary.failure_class = 'capacity_application_mismatch'
                    } elseif ($process.exit_code -ne 0 -or -not $observation.ok) {
                        $summary.failure_class = 'application_failure'
                    } elseif (-not $observation.observation_complete -or $intervals.Count -lt 2) {
                        $summary.failure_class = 'incomplete_observation'
                    } else {
                        $summary.outcome = 'PASS'; $summary.failure_class = ''
                    }
                }
                $faultPath = Join-Path $output 'native-fault.json'
                if (Test-Path -LiteralPath $faultPath) {
                    $fault = Get-Content -LiteralPath $faultPath -Raw | ConvertFrom-Json
                    $summary.outcome = 'FAIL'; $summary.failure_class = 'native_tick_failure'
                    $summary.failed_tick_index = $fault.failed_tick_index
                    $summary.tick_failure_count = $fault.tick_failure_count
                    $summary.last_tick_error = $fault.last_tick_error
                    $summary.error = $fault.last_tick_error
                }
                if ($process.timed_out) { $summary.outcome='FAIL'; $summary.failure_class='process_timeout' }
            } catch {
                $summary.outcome='FAIL'; $summary.error=$_.Exception.Message
            } finally {
                # Persist each fixture's result before any optional collector cleanup.
                $summary | ConvertTo-Json -Depth 10 | Set-Content (Join-Path $output 'summary.json') -Encoding utf8
                Set-Content -Path (Join-Path $output 'metrics.stop') -Value 'complete' -Encoding ascii
                if ($null -ne $collector) {
                    try {
                        $collector | Wait-Job -Timeout 10 | Out-Null
                        if ($collector.State -eq 'Running') { $collector | Stop-Job }
                        $collector | Receive-Job -ErrorAction Continue 2>&1 | Out-File (Join-Path $output 'collector.log') -Encoding utf8
                    } catch {
                        $_.Exception.Message | Set-Content (Join-Path $output 'collector-error.log') -Encoding utf8
                    } finally { $collector | Remove-Job -Force -ErrorAction SilentlyContinue }
                }
            }
            if ($summary.outcome -ne 'PASS') { $campaignFailed=$true }
            $caseResults += [pscustomobject]$summary
            [pscustomobject]$summary | Export-Csv -Path (Join-Path $campaign 'SUMMARY.csv') -NoTypeInformation -Append
            @{schema='cybersand008.campaign.v1';complete=$false;failed=$campaignFailed;cases=$caseResults} |
                ConvertTo-Json -Depth 12 | Set-Content (Join-Path $campaign 'campaign.json') -Encoding utf8
            Write-Host ('{0}: {1} {2}; {3} intervals; {4} native ticks' -f $case,$summary.outcome,$summary.failure_class,$summary.frames,$summary.native_ticks)
        }
    }
    @{schema='cybersand008.campaign.v1';complete=$true;failed=$campaignFailed;cases=$caseResults} |
        ConvertTo-Json -Depth 12 | Set-Content (Join-Path $campaign 'campaign.json') -Encoding utf8
    Write-Host ('All independent fixtures finished. Evidence: '+$campaign)
    if ($campaignFailed) { exit 1 }
    exit 0
}
$ordinaryArguments = $baseArguments
if ($Smoke) {
    $env:CYBERSAND_LAUNCH_READY_RECEIPT = Join-Path $logs 'ordinary-play-ready.json'
    $env:CYBERSAND_LAUNCH_QUIT_AFTER_READY = '1'
    $ordinaryArguments += @('--quit-after','300')
}
$ordinaryArguments += @('--','--workbench',('--workbench-pressure-gas-capacity='+$capacity))
$play = Invoke-CyberProcess $ordinaryArguments (Join-Path $logs ('play-'+(Get-Date -Format 'yyyyMMdd-HHmmss-fff'))) 86400
exit $play.exit_code
