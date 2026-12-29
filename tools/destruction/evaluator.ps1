[CmdletBinding()]
param(
    [ValidateSet("Original","Before","After","Both")] [string]$Side = "Both",
    [ValidateSet("wide","acid","dense","dry","water","shutter","theatre","extreme","bay","span","shelter","scale","all")] [string]$Case = "scale",
    [ValidateSet("performance","balanced","high")] [string]$Quality = "balanced",
    [ValidateSet(0,1,2,4,6)] [int]$Workers = 0,
    [switch]$Reverse, [switch]$Play, [switch]$Pictures, [switch]$Ledger
)
$ErrorActionPreference = "Stop"
Set-Location -LiteralPath $PSScriptRoot
$Case = $Case.ToLowerInvariant()
$Quality = $Quality.ToLowerInvariant()
$binding = Get-Content -LiteralPath binding.json -Raw | ConvertFrom-Json
$engine = "$PSScriptRoot\Engine\Godot_v4.7-stable_win64"
Get-ChildItem Env:CYBERSAND_* | ForEach-Object { Remove-Item -LiteralPath ("Env:\" + $_.Name) }
$env:CYBERSAND_MATERIAL_PUBLICATION = "blit"
$env:PHOTOS = [int]$Pictures.IsPresent
$env:LEDGER = [int]$Ledger.IsPresent
$env:CASCADE_WORKERS = "$Workers"
if ($Pictures -and $Ledger) { throw "Take pictures and timing traces separately" }
$cases = if ($Case -eq "scale") { "acid","extreme","shelter","shutter" } elseif ($Case -eq "all") { "shutter","dry","water","wide","acid","dense","theatre","extreme","shelter","bay","span" } else { $Case }
$sides = if ($Side -eq "Both") { "Before","After" } else { $Side }
if ($Reverse -and $Side -eq "Both") { [array]::Reverse($sides) }
$starts = @{}
$falls = @{}
$base = "$PSScriptRoot\Runs\$(Get-Date -Format yyyyMMdd-HHmmss)-$PID"
$game = @("--desk","--pilot-by-instance","--lighting","--picture=$Quality")
$video = @("--rendering-method","forward_plus","--rendering-driver","vulkan","--windowed","--resolution","1920x1080")
function Assert-Identity([string]$PathName,[string]$Expected) {
    if ((Get-FileHash -LiteralPath $PathName -Algorithm SHA256).Hash -ne $Expected) { throw "Runtime mismatch in $PathName" }
}
Assert-Identity "$engine.exe" $binding.engine
Assert-Identity "$($engine)_console.exe" $binding.console
Assert-Identity "capture.gd" $binding.capture
Assert-Identity "bays.gd" $binding.bays
foreach ($name in $cases) {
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
        if ($name -in "bay","span") {
            $script = "$PSScriptRoot\bays.gd"
            $extra += "--capture=$env:CASCADE_OUT"
            if ($name -eq "span") { $extra += "--span" }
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
        if ($name -notin "bay","span") {
            if ($row.revision -ne $record.commit -or $row.camera -ne $row.final_camera -or $row.view -ne $row.final_view) {
                throw "Source or camera changed. See $json"
            }
            $key = @($row.adapter,$row.driver,$row.godot,$row.resolution,$row.camera,$row.view,$row.wave,$row.quality,
                $row.lamps,$row.lit,$row.slots,$row.workers,$row.worker_request,$row.actor,$row.publication,$row.removed) -join "|"
            if ($Workers -and $row.worker_request -ne $Workers) { throw "Requested pool unavailable in $name. See $json" }
            if ($starts.ContainsKey($name) -and $starts[$name] -ne $key) { throw "Incompatible starts for $name" }
            $starts[$name] = $key
            if (!$Pictures -and !$row.summary.frames) { throw "Missing timing window in $json" }
            # Ignore timestamps. Compare the visible census and the sequence of
            # new loose bodies, even in reverse order. Keep unmatched runs.
            $turns = @($row.turns | ForEach-Object { $_[2..7] -join "," })
            $released = @($row.releases | ForEach-Object { $_ -join "," }) -join "|"
            $floors = @($row.events | Where-Object { $_.kind -eq "cut" -and $_.gone -contains "L0" -and $_.gone -contains "R0" } | ForEach-Object { $_.tick })
            if ($name -eq "extreme" -and $edition -ne "Original" -and $floors -notcontains 242) {
                Write-Warning "The two extra floors did not release together at 242. Inspect $json before comparing performance."
            }
            if ($falls.ContainsKey($name)) {
                $prior = $falls[$name]
                $different = $null
                $count = [Math]::Min($turns.Count,$prior.turns.Count)
                for ($j = 0; $j -lt $count; $j++) {
                    if ($turns[$j] -ne $prior.turns[$j]) { $different = $j+1; break }
                }
                if (!$different -and $turns.Count -ne $prior.turns.Count) { $different = $count+1 }
                [pscustomobject]@{
                    scene=$name; first=$prior.side; second=$edition; first_changed_census=$different
                    same_releases=($released -eq $prior.released)
                    first_floor_turns=$prior.floors; second_floor_turns=($floors -join ",")
                } | Export-Csv -NoTypeInformation -Append -LiteralPath "$base\falls.csv"
                if ($different -or $released -ne $prior.released) { Write-Warning "Fall changed in $name. See falls.csv." }
            } else {
                $falls[$name] = @{side=$edition; turns=$turns; released=$released; floors=($floors -join ",")}
            }
        } else {
            if ($row.native -ne $record.native -or $row.driver -ne "vulkan" -or !$row.lit -or $row.start -ne 61) {
                throw "Unexpected bay fixture runtime or intervention. See $json"
            }
            $key = @($row.camera,$row.view,$row.quality,$row.start,$row.span) -join "|"
            if ($Workers -and $row.worker_request -ne $Workers) { throw "Requested pool unavailable in $name. See $json" }
            if ($starts.ContainsKey($name) -and $starts[$name] -ne $key) { throw "Incompatible starts for $name" }
            $starts[$name] = $key
        }
        if ($row.summary) {
            if ($name -ne "wide" -and (!$row.lit -or !$row.final_lit)) { throw "Lighting absent. See $log" }
            $row.summary | Select-Object @{n="build";e={$edition}},@{n="scene";e={$name}},* |
                Export-Csv -NoTypeInformation -Append -LiteralPath "$base\summary.csv"
            foreach ($window in $row.windows.PSObject.Properties) {
                $window.Value | Select-Object @{n="build";e={$edition}},@{n="scene";e={$name}},@{n="window";e={$window.Name}},* |
                    Export-Csv -NoTypeInformation -Append -LiteralPath "$base\windows.csv"
            }
            Write-Host ("{0:N1} ms/turn   {1:N1} / {2:N1} ms p95/p99   {3:N1} turns/s worst second" -f $row.summary.ms_per_turn,$row.summary.p95,$row.summary.p99,$row.summary.worst_second_tps)
        }
    }
}
Copy-Item binding.json -Destination $base
Write-Host "Saved runs in $base"
