param([Parameter(Mandatory)][string] $Engine)
$ErrorActionPreference = 'Stop'
$logs = New-Item -ItemType Directory -Force 'build/deckwalker'
$env:APPDATA = (New-Item -ItemType Directory -Force "$logs/Data").FullName
$env:LOCALAPPDATA = (New-Item -ItemType Directory -Force "$logs/Local").FullName
$retained = 'handling','traversal','kit','rules','input','authoring','coexistence','workbench_traversal','deck_release','equipment_play','rope','play'
$cases = @($retained | ForEach-Object { "deckwalker_$_" })
$cases += Get-ChildItem -Path godot/tests/test_industry*.gd | ForEach-Object { $_.BaseName.Substring(5) }
$cases += 'industry_grip_lab'
$cases += Get-ChildItem -Path godot/tests/test_pressure*.gd | ForEach-Object { $_.BaseName.Substring(5) }
foreach ($case in $cases) {
    $test = $case -replace '^deckwalker_', ''
    $options = @('--pilot-by-instance','--desk','--lighting','--independent-simulation','--yard-workers=6')
    if ($test -in 'equipment_play','rope','play') { $options = @('--map=deckwalker','--pilot-by-instance','--desk','--lighting') }
    if ($test -in 'play','coexistence') { $options += '--guest' }
    if ($test -match '^industry_(.*_district|machine_author|play)$') {
        $options = @('--map=industry','--pilot-by-instance','--desk','--lighting')
    }
    if ($test -match '^pressure_(access|activity|alternatives|clearance|containment|district_release|exit|fleet_district|lifts|play|rules|transit|watch)$') {
        $options = @('--map=pressure','--pilot-by-instance','--desk','--lighting')
    }
    if ($test -eq 'pressure_play') { $options += '--guest' }
    if ($case -eq 'industry_grip_lab') {
        $case = 'industry_grip_district'
        $options = @('--map=equipment-lab','--pilot-by-instance','--desk','--lighting')
    }
    Write-Output "Testing $test"
    $log = "$logs/$test.log"
    & $Engine --headless --path godot --script "res://tests/test_$case.gd" -- @options *> $log
    $code = $LASTEXITCODE
    Get-Content $log -Tail 4 | ForEach-Object { $_.Substring(0,[Math]::Min(700,$_.Length)) }
    if ($code -or (Select-String -Path $log -Pattern 'SCRIPT ERROR|^ERROR:|"ok":false') -or
        !(Select-String -Path $log -Pattern '"failures":\[\]|\b0 failures$|\bfailures=0$')) {
        Get-Content $log -Tail 40
        throw "Failed $test ($code)"
    }
}
