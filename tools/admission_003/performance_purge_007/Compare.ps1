param(
    [string]$Arm = 'selected-007',
    [string]$Profile = '',
    [switch]$Choose,
    [switch]$Benchmark,
    [switch]$All,
    [string]$Fixture = 'water',
    [string]$View = 'source-default',
    [int]$Seconds = 30,
    [int]$Repetitions = 2,
    [int]$Workers = 6
)
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$path = Join-Path $root 'COMPARISON.json'
if ((Get-FileHash -Algorithm SHA256 -LiteralPath $path).Hash.ToLowerInvariant() -ne
    (Get-Content (Join-Path $root 'COMPARISON.sha256') -Raw).Trim()) { throw 'Comparison index changed.' }
$bundle = Get-Content $path -Raw | ConvertFrom-Json
Write-Host 'CyberSand 007 physical comparison | Experimental / Draft / HOLD'
Write-Host 'No mainline promotion or hardware performance acceptance is asserted.'
$arms = @($bundle.arms)
$script:comparisonRecord = $null
$script:comparisonPath = $null
function Save-ComparisonRecord {
    if ($null -ne $script:comparisonRecord) {
        $script:comparisonRecord | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath $script:comparisonPath -Encoding utf8
    }
}
if ($Benchmark) {
    if ($Workers -notin @(1,4,6) -or $Repetitions -lt 1 -or $Repetitions -gt 10 -or $Seconds -lt 5 -or $Seconds -gt 300) {
        throw 'Workers must be 1/4/6, repetitions 1..10 and measured seconds 5..300.'
    }
    $campaigns = Join-Path $root 'campaigns'
    New-Item -ItemType Directory -Force -Path $campaigns | Out-Null
    $script:comparisonPath = Join-Path $campaigns ((Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + [guid]::NewGuid().ToString('N').Substring(0,8) + '.json')
    $script:comparisonRecord = [ordered]@{ schema='cybersand007.physical-campaign.v1';
        begun_utc=(Get-Date).ToUniversalTime().ToString('o'); comparison_sha256=(Get-FileHash $path -Algorithm SHA256).Hash.ToLowerInvariant();
        fixture=$Fixture; view=$View; seconds=$Seconds; repetitions=$Repetitions; workers=$Workers; runs=@();
        physical_acceptance=$false; ok=$false }
    Save-ComparisonRecord
}
if ($Choose) {
    for ($index = 0; $index -lt $arms.Count; $index++) {
        Write-Host ('{0}: {1} | app {2} | native {3}' -f ($index+1),$arms[$index].label,$arms[$index].source,$arms[$index].compiled_native_source)
    }
    $number = 0
    if (-not [int]::TryParse((Read-Host 'Enter the source arm number'),[ref]$number) -or $number -lt 1 -or $number -gt $arms.Count) { throw 'Unknown source arm.' }
    $Arm = $arms[$number-1].name
}
function Invoke-Arm($selected, [string]$selectedProfile, [bool]$measuring, [bool]$chooseProfile, [int]$repeats) {
    $armRoot = Join-Path $root $selected.path
    $manifest = Join-Path $armRoot 'PACKAGE.json'
    if ((Get-FileHash -Algorithm SHA256 -LiteralPath $manifest).Hash.ToLowerInvariant() -ne $selected.package_sha256) { throw ('Source package identity changed: '+$selected.name) }
    $arguments = @('-NoLogo','-NoProfile','-ExecutionPolicy','Bypass','-File',(Join-Path $armRoot 'Launch.ps1'))
    if ($selectedProfile) { $arguments += @('-Profile',$selectedProfile) }
    if ($chooseProfile) { $arguments += '-SelectProfile' }
    if ($measuring) { $arguments += @('-Benchmark','-Fixture',$Fixture,'-View',$View,'-Seconds',[string]$Seconds,'-Repetitions',[string]$repeats,'-Workers',[string]$Workers) }
    $run = $null
    $knownDirectories = @()
    $resultsPath = Join-Path $armRoot 'results'
    if ($measuring) {
        if (Test-Path $resultsPath) { $knownDirectories = @(Get-ChildItem -LiteralPath $resultsPath -Directory | ForEach-Object { $_.Name }) }
        $run = [ordered]@{ arm=$selected.name; source=$selected.source; requested_profile=$selectedProfile;
            profile_selected_interactively=$chooseProfile; package_sha256=$selected.package_sha256;
            begun_utc=(Get-Date).ToUniversalTime().ToString('o'); completed_utc=$null; return_code=$null;
            result_directories=@(); status='running' }
        $script:comparisonRecord.runs += $run
        Save-ComparisonRecord
    }
    $applicationExit = -1
    $inheritedModulePath = $env:PSModulePath
    try {
        Remove-Item Env:PSModulePath -ErrorAction SilentlyContinue
        & powershell.exe @arguments
        $applicationExit = $LASTEXITCODE
    } finally {
        $env:PSModulePath = $inheritedModulePath
        if ($null -ne $run) {
            $run.completed_utc = (Get-Date).ToUniversalTime().ToString('o')
            $run.return_code = $applicationExit
            $run.status = if ($applicationExit -eq 0) { 'completed' } else { 'failed-or-interrupted' }
            if (Test-Path $resultsPath) {
                $run.result_directories = @(Get-ChildItem -LiteralPath $resultsPath -Directory |
                    Where-Object { $_.Name -notin $knownDirectories } |
                    ForEach-Object { $selected.path + '/results/' + $_.Name })
            }
            Save-ComparisonRecord
        }
    }
    if ($applicationExit -ne 0) { throw ('Arm failed; preserve its original results and logs: '+$selected.name) }
}
if ($All) {
    if (-not $Benchmark) { throw 'All arms is available only for the benchmark launcher.' }
    $campaign = @($bundle.physical_campaign)
    for ($repeat = 1; $repeat -le $Repetitions; $repeat++) {
        $sequence = @($campaign)
        if ($repeat % 2 -eq 0) { [array]::Reverse($sequence) }
        foreach ($item in $sequence) {
            $selected = @($arms | Where-Object { $_.name -eq $item.arm })
            if ($selected.Count -ne 1) { throw 'Campaign names an unknown source arm.' }
            Write-Host ('Comparison '+$repeat+': '+$selected[0].label+' / '+$item.profile+' / '+$Workers+' workers')
            Invoke-Arm $selected[0] $item.profile $true $false 1
        }
    }
} else {
    $selected = @($arms | Where-Object { $_.name -eq $Arm })
    if ($selected.Count -ne 1) { throw 'Unknown source arm.' }
    Invoke-Arm $selected[0] $Profile ([bool]$Benchmark) ([bool]$Choose) $Repetitions
}
if ($Benchmark) {
    $script:comparisonRecord.completed_utc = (Get-Date).ToUniversalTime().ToString('o')
    $script:comparisonRecord.ok = $true
    Save-ComparisonRecord
    Write-Host ('Comparison sequence and result directories: '+$script:comparisonPath)
}
