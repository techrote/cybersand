[CmdletBinding()]
param(
    [ValidateSet("Original","Busy","Before","After","Both")] [string]$Side = "Both",
    [ValidateSet("glasshouse","workbench","history","spillway","flood","wide","acid","dense","dry","water","shutter","theatre","extreme","bay","span","district","shelter","scale","all")] [string]$Case = "scale",
    [ValidateSet("performance","balanced","high")] [string]$Quality = "balanced",
    [ValidateSet(0,1,2,4,6)] [int]$Workers = 0,
    [switch]$Reverse, [switch]$Play, [switch]$Pictures, [switch]$Ledger, [switch]$CompactSpans, [switch]$AgainstBusy
)
$ErrorActionPreference = "Stop"
Set-Location -LiteralPath $PSScriptRoot
$Case = $Case.ToLowerInvariant()
$Quality = $Quality.ToLowerInvariant()
$binding = Get-Content -LiteralPath binding.json -Raw | ConvertFrom-Json
$engine = "$PSScriptRoot\Engine\Godot_v4.7-stable_win64"
Get-ChildItem Env:CYBERSAND_* | ForEach-Object { Remove-Item -LiteralPath ("Env:\" + $_.Name) }
# The portable comparison retains its measured transport. The direct
# checks must let the player choose the backend without an override.
$direct = $Case -in "workbench","history","glasshouse"
if ($direct) {
    if ($Side -ne "After" -or $Play -or $Pictures -or $Ledger -or $CompactSpans -or $Workers) {
        throw "Use -Side After with default settings for Workbench or Vulkan history"
    }
} else {
    $env:CYBERSAND_MATERIAL_PUBLICATION = "blit"
}
$env:PHOTOS = [int]$Pictures.IsPresent
$env:LEDGER = [int]$Ledger.IsPresent
$env:CASCADE_WORKERS = "$Workers"
if ($Pictures -and $Ledger) { throw "Take pictures and timing traces separately" }
$cases = if ($Case -eq "scale") { "shelter","extreme","acid","water","spillway","flood","shutter" } elseif ($Case -eq "all") { "spillway","flood","shutter","dry","water","wide","acid","dense","theatre","extreme","shelter","bay","span","district" } else { $Case }
if ($AgainstBusy -and $Side -ne "Both") { throw "-AgainstBusy requires -Side Both" }
$reference = if ($AgainstBusy) { "Busy" } else { "Before" }
$sides = if ($Side -eq "Both") { $reference,"After" } else { $Side }
if ($Reverse -and $Side -eq "Both") { [array]::Reverse($sides) }
$starts = @{}
$falls = @{}
$base = "$PSScriptRoot\Runs\$(Get-Date -Format yyyyMMdd-HHmmss)-$PID"
$game = @("--desk","--pilot-by-instance","--lighting","--picture=$Quality")
if ($CompactSpans) { $game += "--compact-spans" }
$video = @("--rendering-method","forward_plus","--rendering-driver","vulkan","--windowed","--resolution","1920x1080")
function Assert-Identity([string]$PathName,[string]$Expected) {
    if ((Get-FileHash -LiteralPath $PathName -Algorithm SHA256).Hash -ne $Expected) { throw "Runtime mismatch in $PathName" }
}
Assert-Identity "$engine.exe" $binding.engine
Assert-Identity "$($engine)_console.exe" $binding.console
Assert-Identity "capture.gd" $binding.capture
Assert-Identity "bays.gd" $binding.bays
# Gate publication of paired statistics, regardless of which side ran first.
function Get-FallWitness($row) {
    $events = @($row.events | Where-Object { $_ } | Select-Object * -ExcludeProperty usec)
    $floors = @($events | Where-Object {
        $_.kind -eq "cut" -and $_.gone -contains "L0" -and $_.gone -contains "R0" -and
        $_.waited.Count -eq $_.gone.Count -and $_.waited[$_.gone.IndexOf("L0")] -eq 0 -and $_.waited[$_.gone.IndexOf("R0")] -eq 0
    } | ForEach-Object { $_.tick })
    $valid = $true
    if ($row.case -eq "extreme") { $valid = ($floors.Count -eq 1 -and $floors[0] -eq 242) }
    if ($row.case -in "spillway","flood") {
        $valid = $row.initial_water.total -gt 0 -and $row.initial_water.total -eq $row.final_water.total -and
            $row.final_water.water_integer + $row.final_water.airborne -eq $row.final_water.total -and
            $row.surge.gate -gt 0 -and $row.surge.slab -gt 0 -and $row.surge.crest -gt 0 -and $row.surge.pool -gt 0
    }
    if ($row.case -eq "flood") {
        $valid = $valid -and $row.removed -eq 15632 -and $row.initial_water.total -eq 354984480 -and
            $row.final_water.airborne -gt 0 -and $row.final_water.vented -eq 0 -and $row.releases.Count -eq 2 -and
            ($row.releases[0] -join ",") -eq "1,1,5184,679,393" -and ($row.releases[1] -join ",") -eq "1,2,5184,2139,393"
    }
    return @{
        turns = @($row.turns | ForEach-Object { $_[0,2,3,4,5,6,7] -join "," })
        releases = @($row.releases | ForEach-Object { $_ -join "," }) -join "|"
        events = ConvertTo-Json -InputObject @($events,$row.surge,$row.initial_water,$row.final_water) -Depth 10 -Compress
        floors = $floors -join ","
        valid = $valid
    }
}
function Compare-Falls($a,$b) {
    $first = $null
    $count = [Math]::Min($a.turns.Count,$b.turns.Count)
    for ($j = 0; $j -lt $count; $j++) {
        if ($a.turns[$j] -ne $b.turns[$j]) { $first = $j+1; break }
    }
    if (!$first -and $a.turns.Count -ne $b.turns.Count) { $first = $count+1 }
    $same = $count -gt 0 -and !$first -and $a.releases -ceq $b.releases -and $a.events -ceq $b.events -and $a.valid -and $b.valid
    return [pscustomobject]@{
        status=$(if ($same) { "COMPARABLE" } else { "NON-COMPARABLE" })
        first_changed_census=$first; same_releases=($a.releases -ceq $b.releases)
        same_events=($a.events -ceq $b.events); first_floor_turns=$a.floors; second_floor_turns=$b.floors
        controls_passed=($a.valid -and $b.valid)
    }
}

foreach ($name in $cases) {
    $samples = [ordered]@{}
    foreach ($edition in $sides) {
        $project = "$PSScriptRoot\$edition\godot"
        $record = $binding.$edition
        $env:CYBERSAND_SOURCE_REVISION = $record.commit
        Assert-Identity "$project\addons\cybersand_native\bin\cybersand_native.windows.x86_64.dll" $record.native
        Assert-Identity "$project\addons\godot-rapier2d\bin\libgodot_rapier.windows.x86_64-pc-windows-msvc.dll" $record.rapier
        Assert-Identity "$project\tools\gentek_reciprocal.exe" $record.gentek
        $profile = "$PSScriptRoot\Profiles\$edition"
        $env:APPDATA = (New-Item -ItemType Directory -Force "$profile\Data").FullName
        $env:LOCALAPPDATA = (New-Item -ItemType Directory -Force "$profile\Local").FullName
        $env:TEMP = (New-Item -ItemType Directory -Force "$profile\Temp").FullName
        $env:TMP = $env:TEMP
        if ($name -eq "glasshouse") {
            & "$engine.exe" --path $project @video --log-file "$profile\glasshouse.log" -- --map=glasshouse --breakable @game --preserve-window-geometry --rapier-production-owned
            return
        }
        if ($name -eq "workbench") {
            & "$engine.exe" --path $project @video --log-file "$profile\workbench.log" -- --workbench --preserve-window-geometry --lighting --rapier-production-owned
            return
        }
        if ($name -eq "history") {
            $ErrorActionPreference = "Continue"
            & "$($engine)_console.exe" --path $project @video --audio-driver Dummy --log-file "$profile\history.log" --script res://tests/verify_sparse_material_history.gd -- @game
            exit $LASTEXITCODE
        }
        if ($Play) {
            if ($Side -eq "Both" -or $name -notin "acid","shutter","theatre","extreme","shelter") { throw "Choose one side and a playable map" }
            # The desktop launcher recognizes a map shortcut only as its first argument.
            $launch = switch ($name) {
                "acid" { "--map=acidfall","--breakable" }
                "shelter" { "--map=bunker-xl","--breakable" }
                "shutter" { "--map=shutter","--breakable" }
                "theatre" { "--workbench","--collapse-theatre","--theatre-water=wave","--theatre-show=west","--theatre-tier=show" }
                "extreme" { "--workbench","--collapse-theatre","--theatre-water=wave","--theatre-show=west","--theatre-tier=extreme" }
            }
            & "$engine.exe" --path $project @video --log-file "$profile\play.log" -- @launch @game
            return
        }
        $env:CASCADE_OUT = (New-Item -ItemType Directory -Force "$base\$edition").FullName
        $env:CASCADE = $name
        $log = "$env:CASCADE_OUT\$name.log"
        $script = "$PSScriptRoot\capture.gd"
        $extra = @()
        if ($name -in "bay","span","district") {
            $script = "$PSScriptRoot\bays.gd"
            $extra += "--capture=$env:CASCADE_OUT"
            if ($name -ne "bay") { $extra += "--$name" }
            if ($edition -eq "Original") { $extra += "--baseline" }
        }
        Write-Host "$edition  $name  $Quality  $($record.commit)"
        try {
            # Windows PowerShell 5.1 turns even benign native stderr into ErrorRecords.
            $ErrorActionPreference = "Continue"
            & "$($engine)_console.exe" --path $project @video --audio-driver Dummy --script $script -- @game @extra > $log 2>&1
            $status = $LASTEXITCODE
        } finally {
            $ErrorActionPreference = "Stop"
        }
        $json = "$env:CASCADE_OUT\$name.json"
        if ($status -or !(Test-Path -LiteralPath $json) -or (Select-String -LiteralPath $log -Pattern '\bERROR:')) {
            throw "Incomplete run. See $log"
        }
        $row = Get-Content -Raw -LiteralPath $json | ConvertFrom-Json
        if ($name -notin "bay","span","district") {
            if ($row.revision -ne $record.commit -or $row.camera -ne $row.final_camera -or $row.view -ne $row.final_view) {
                throw "Source or camera changed. See $json"
            }
            $key = @($row.adapter,$row.driver,$row.godot,$row.resolution,$row.camera,$row.view,$row.wave,$row.quality,
                $row.lamps,$row.lit,$row.slots,$row.workers,$row.worker_request,$row.actor,$row.removed,$row.photos,$row.profile) -join "|"
            if ($Workers -and $row.worker_request -ne $Workers) { throw "Requested pool unavailable in $name. See $json" }
            if ($starts.ContainsKey($name) -and $starts[$name] -ne $key) { throw "Incompatible starts for $name" }
            $starts[$name] = $key
            if (!$Pictures -and !$row.summary.frames) { throw "Missing timing window in $json" }
            if ($name -ne "wide" -and (!$row.lit -or !$row.final_lit)) { throw "Lighting absent. See $log" }
            $samples[$edition] = $row
            $falls[$edition] = Get-FallWitness $row
        } else {
            if ($row.native -ne $record.native -or $row.driver -ne "vulkan" -or !$row.lit -or $row.start -ne 61) {
                throw "Unexpected bay fixture runtime or intervention. See $json"
            }
            $key = @($row.camera,$row.view,$row.quality,$row.start,$row.span) -join "|"
            if ($starts.ContainsKey($name) -and $starts[$name] -ne $key) { throw "Incompatible starts for $name" }
            $starts[$name] = $key
        }
    }
    if (!$samples.Count) { continue }
    $status = "UNPAIRED"
    if ($samples.Count -eq 2) {
        $result = Compare-Falls $falls[$sides[0]] $falls[$sides[1]]
        $status = $result.status
        $result | Select-Object @{n="scene";e={$name}},@{n="first";e={$sides[0]}},@{n="second";e={$sides[1]}},* |
            Export-Csv -NoTypeInformation -Append -LiteralPath "$base\falls.csv"
        if ($status -ne "COMPARABLE") {
            Write-Warning "$name NON-COMPARABLE. Check falls.csv for the first changed turn, releases and event controls."
        }
    }
    Write-Host "$name $status"
    if ($Pictures) { continue }
    foreach ($edition in $samples.Keys) {
        $row = $samples[$edition]
        $fields = @(@{n="build";e={$edition}},@{n="scene";e={$name}},@{n="comparison";e={$status}},@{n="instrumented";e={$row.profile}},@{n="requested_compact_spans";e={$CompactSpans.IsPresent}})
        if ($status -ne "COMPARABLE") {
            $row.summary | Select-Object -Property ($fields + "*") |
                Export-Csv -NoTypeInformation -Append -LiteralPath "$base\exploratory.csv"
            continue
        }
        $row.summary | Select-Object -Property ($fields + "*") |
            Export-Csv -NoTypeInformation -Append -LiteralPath "$base\summary.csv"
        foreach ($window in $row.windows.PSObject.Properties) {
            $window.Value | Select-Object -Property ($fields + @{n="window";e={$window.Name}} + "*") |
                Export-Csv -NoTypeInformation -Append -LiteralPath "$base\windows.csv"
        }
        Write-Host ("{0} {1:N1} / {2:N1} ms p95/p99   {3:N1} turns/s worst second" -f $edition,$row.summary.p95,$row.summary.p99,$row.summary.worst_second_tps)
    }
}
Copy-Item binding.json -Destination $base
Write-Host "Saved runs in $base"
