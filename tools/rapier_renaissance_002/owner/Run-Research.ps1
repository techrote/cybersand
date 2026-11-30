[CmdletBinding()]
param(
    [string]$Fixture = 'app-water-4-512',
    [switch]$Interactive,
    [switch]$Headless,
    [int]$TimeoutSeconds = 240
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath($PSScriptRoot)
$manifestPath = Join-Path $root 'RR002-RESEARCH-PACKAGE.json'
$manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
if ($manifest.schema -ne 'rr002-windows-research-package-v1' -or
    $manifest.disposition -ne 'Draft/HOLD' -or $manifest.production_qualified -ne $false) {
    throw 'Unrecognized research package or disposition.'
}
function Hash([string]$Path) {
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}
foreach ($entry in $manifest.files_sha256.PSObject.Properties) {
    $relative = [string]$entry.Name
    if ($relative.Contains('..') -or [IO.Path]::IsPathRooted($relative)) { throw 'Invalid manifest path.' }
    $path = Join-Path $root $relative
    if (-not (Test-Path -LiteralPath $path -PathType Leaf) -or (Hash $path) -ne [string]$entry.Value) {
        throw "Package input changed: $relative"
    }
}
if ($Fixture -notmatch '^app-[a-z0-9-]+$' -or $Fixture -notin @($manifest.fixtures)) {
    throw 'Select a fixture listed in the research README.'
}
$stamp = (Get-Date).ToUniversalTime().ToString('yyyyMMddTHHmmssZ') + '-' + [Guid]::NewGuid().ToString('N').Substring(0,8)
$out = Join-Path $root ('diagnostics/' + $stamp)
New-Item -ItemType Directory -Path $out | Out-Null
$project = Join-Path $out 'project'
# Import and user files belong to this new run, never the sealed source.
Copy-Item -LiteralPath (Join-Path $root 'source/godot') -Destination $project -Recurse
$fixturePath = Join-Path $root ('source/tools/rapier_renaissance_002/fixtures/application/' + $Fixture + '.json')
$config = Get-Content -LiteralPath $fixturePath -Raw | ConvertFrom-Json
if ($Fixture -eq 'app-water-impact-longitudinal-512' -and -not $PSBoundParameters.ContainsKey('TimeoutSeconds')) {
    $TimeoutSeconds = 6000
}
if ($Interactive) {
    $config | Add-Member -NotePropertyName owner_hold_seconds -NotePropertyValue 300 -Force
    $TimeoutSeconds = [Math]::Max($TimeoutSeconds,600)
}
$configPath = Join-Path $out 'config.json'
[IO.File]::WriteAllText($configPath,($config | ConvertTo-Json -Depth 20),[Text.UTF8Encoding]::new($false))
$godot = Join-Path $root 'Godot_v4.7-stable_win64_console.exe'
$probe = Join-Path $root 'source/tools/rapier_renaissance_002/application_probe.gd'
$resultPath = Join-Path $out 'result.json'
$old = @{}
foreach ($key in @('APPDATA','LOCALAPPDATA','XDG_DATA_HOME','XDG_CONFIG_HOME','RR002_APP_SOURCE')) {
    $old[$key] = [Environment]::GetEnvironmentVariable($key,'Process')
}
$env:APPDATA = Join-Path $out 'profile/roaming'
$env:LOCALAPPDATA = Join-Path $out 'profile/local'
$env:XDG_DATA_HOME = Join-Path $out 'profile/data'
$env:XDG_CONFIG_HOME = Join-Path $out 'profile/config'
$env:RR002_APP_SOURCE = [string]$manifest.application_source
function Quote([string]$Value) {
    if ($Value.Contains('"')) { throw 'A path containing a quote is unsupported.' }
    return '"' + $Value + '"'
}
function Run-Bounded([string[]]$Arguments,[string]$Name,[int]$Seconds) {
    $stdout = Join-Path $out ($Name + '-stdout.txt')
    $stderr = Join-Path $out ($Name + '-stderr.txt')
    $watch = [Diagnostics.Stopwatch]::StartNew()
    $argumentText = (@($Arguments | ForEach-Object { Quote $_ }) -join ' ')
    $process = Start-Process -FilePath $godot -ArgumentList $argumentText -WorkingDirectory $out -PassThru -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    $timedOut = -not $process.WaitForExit($Seconds*1000)
    if ($timedOut) { Stop-Process -Id $process.Id -Force; $process.WaitForExit() }
    $watch.Stop()
    $diagnostics = (Get-Content -LiteralPath $stdout -Raw) + "`n" + (Get-Content -LiteralPath $stderr -Raw)
    $errorLines = @($diagnostics -split '\r?\n' | Where-Object { $_ -match 'SCRIPT ERROR:|ERROR:' })
    return [ordered]@{ arguments=$Arguments; exit_code=$process.ExitCode; timed_out=$timedOut;
        wall_seconds=$watch.Elapsed.TotalSeconds; stdout_sha256=(Hash $stdout); stderr_sha256=(Hash $stderr);
        runtime_error_lines=$errorLines }
}
$record = [ordered]@{
    schema='rr002-windows-owner-run-v1'; disposition='Draft/HOLD'; owner_physical_acceptance_recorded=$false;
    application_source=$manifest.application_source; research_source=$manifest.research_source;
    started_at_utc=(Get-Date).ToUniversalTime().ToString('o'); fixture=$Fixture;
    interactive=[bool]$Interactive; headless=[bool]$Headless; private_profile=$env:APPDATA;
    timeout_seconds=$TimeoutSeconds;
    godot_sha256=(Hash $godot); apparatus_sha256=(Hash $probe); config_sha256=(Hash $configPath);
    native_sha256=$manifest.runtime.native; rapier_sha256=$manifest.runtime.rapier;
    processors=@(Get-CimInstance Win32_Processor | Select-Object Name,NumberOfCores,NumberOfLogicalProcessors);
    graphics=@(Get-CimInstance Win32_VideoController | Select-Object Name);
    os=[Environment]::OSVersion.VersionString; checks_passed=$false
}
try {
    $record.import = Run-Bounded @('--headless','--audio-driver','Dummy','--path',$project,'--editor','--import','--quit') 'import' 180
    if ($record.import.exit_code -ne 0 -or $record.import.timed_out -or @($record.import.runtime_error_lines).Count -gt 0) { throw 'Research project import failed.' }
    $arguments = @('--audio-driver','Dummy','--render-thread','safe','--path',$project,'--script',$probe)
    if ($Headless) { $arguments = @('--headless') + $arguments }
    $arguments += @('--',('--rr002-config=' + $configPath),('--rr002-output=' + $resultPath))
    Write-Host 'Running an isolated research fixture. No accepted installation is modified.'
    if ($Interactive) { Write-Host 'After the initial measurement, the Workbench pauses for a five-minute owner interval. Use its ordinary controls.' }
    $record.execution = Run-Bounded $arguments 'research' $TimeoutSeconds
    if (Test-Path -LiteralPath $resultPath) {
        $result = Get-Content -LiteralPath $resultPath -Raw | ConvertFrom-Json
        $record.result_sha256 = Hash $resultPath
        $complete = $true
        if ($config.PSObject.Properties.Name -contains 'terrain_edit' -and $config.terrain_edit) {
            $complete = ($result.terrain_edit.PSObject.Properties.Name -contains 'completed' -and $result.terrain_edit.completed)
        }
        if ($Interactive) { $complete = ($complete -and $result.owner_interactive.PSObject.Properties.Name -contains 'manual_end') }
        if ($config.PSObject.Properties.Name -contains 'longitudinal_cycles' -and $config.longitudinal_cycles -gt 0) {
            $complete = ($complete -and $result.PSObject.Properties.Name -contains 'longitudinal' -and $result.longitudinal.completed)
        }
        $record.requested_procedures_complete = $complete
        $record.checks_passed = ($record.execution.exit_code -eq 0 -and -not $record.execution.timed_out -and @($result.failures).Count -eq 0 -and $result.worker_joined -and @($record.execution.runtime_error_lines).Count -eq 0 -and $complete)
    }
} catch {
    $record.failure = $_.Exception.Message
} finally {
    foreach ($key in $old.Keys) { [Environment]::SetEnvironmentVariable($key,$old[$key],'Process') }
    [IO.File]::WriteAllText((Join-Path $out 'launch.json'),($record | ConvertTo-Json -Depth 30),[Text.UTF8Encoding]::new($false))
}
Write-Host ('Research output: ' + $out)
if (-not $record.checks_passed) { throw 'Research checks did not complete; retain launch.json and original output.' }
