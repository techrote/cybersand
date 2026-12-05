[CmdletBinding()]
param(
    [ValidateSet('Open','Evaluate','Gallery','Verify')][string]$Action='Open',
    [ValidateSet('scalar','single','burst','span')][string]$Mode='burst',
    [ValidateSet('16k','65k','262k','all')][string]$Scenario='262k',
    [Parameter(Mandatory=$true)][string]$ExpectedSource
)
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSCommandPath
$manifest=Get-Content -LiteralPath (Join-Path $root 'candidate-manifest.json') -Raw | ConvertFrom-Json
if ($manifest.schema -ne 'native-creative-evaluator-v1' -or $manifest.source_commit -ne $ExpectedSource) {
    throw 'Unexpected evaluator source or manifest.'
}
if ($manifest.source_commit -notmatch '^[0-9a-f]{40}$' -or $manifest.source_tree -notmatch '^[0-9a-f]{40}$') {
    throw 'Invalid source identity.'
}
# Stock Windows PowerShell can lack the Get-FileHash cmdlet. Match the
# qualified PixelBoats launcher: streaming .NET SHA-256, no module autoload.
function Get-CreativeSha256([string]$path) {
    $hasher=[Security.Cryptography.SHA256]::Create()
    try {
        $stream=[IO.File]::OpenRead($path)
        try {
            return ([BitConverter]::ToString($hasher.ComputeHash($stream))).Replace('-','').ToLowerInvariant()
        } finally { $stream.Dispose() }
    } finally { $hasher.Dispose() }
}
function Verify-Package {
    foreach ($entry in $manifest.files_sha256.PSObject.Properties) {
        $name=[string]$entry.Name
        if ($name -match '(^/|\\|:|(^|/)\.\.(/|$))' -or [string]$entry.Value -notmatch '^[0-9a-f]{64}$') {
            throw "Unsafe inventory entry: $name"
        }
        $path=Join-Path $root $name
        if (!(Test-Path -LiteralPath $path -PathType Leaf)) { throw "Missing file: $name" }
        if ((Get-CreativeSha256 $path) -ne $entry.Value) {
            throw "Immutable package file changed: $name"
        }
    }
    Write-Host ("Verified source " + $manifest.source_commit + " / tree " + $manifest.source_tree)
}
Verify-Package
if ($Action -eq 'Verify') { exit 0 }
$engine=Join-Path $root 'Godot_v4.7-stable_win64_console.exe'
$project=Join-Path $root 'godot'
$diagnostics=Join-Path $root 'diagnostics'
New-Item -ItemType Directory -Force $diagnostics | Out-Null
$runRoot=Join-Path $diagnostics ((Get-Date).ToUniversalTime().ToString('yyyyMMdd-HHmmss')+'-'+[guid]::NewGuid().ToString('N').Substring(0,8))
New-Item -ItemType Directory -Path $runRoot | Out-Null
$env:CYBERSAND_SOURCE_REVISION=$manifest.source_commit
$env:CYBERSAND_SOURCE_TREE=$manifest.source_tree
$env:CYBERSAND_PAINT_CONTRACT_GATES='0'
$env:CYBERSAND_PAINT_CONTRACT_SAME_CYCLE='0'
$env:CYBERSAND_PAINT_PHASE_PROFILE='1'
$env:GODOT_SILENCE_ROOT_WARNING='1'
function Select-Mode([string]$selected) {
    $env:CREATIVE_OWNER_MODE=$selected
    $env:CYBERSAND_PAINT_NATIVE_SLICES=if ($selected -eq 'scalar') {'0'} else {'1'}
    $env:CYBERSAND_PAINT_NATIVE_BURST=if ($selected -in @('burst','span')) {'1'} else {'0'}
    $env:CYBERSAND_PAINT_HOTPATH_004=if ($selected -eq 'span') {'1'} else {'0'}
}
function Select-Profile([string]$directory) {
    $env:APPDATA=Join-Path $directory 'Roaming'
    $env:LOCALAPPDATA=Join-Path $directory 'Local'
    New-Item -ItemType Directory -Force $env:APPDATA,$env:LOCALAPPDATA | Out-Null
}
function Invoke-Godot([string]$label,[string[]]$arguments,[int]$seconds=600) {
    $stdout=Join-Path $runRoot ($label+'.stdout.log')
    $stderr=Join-Path $runRoot ($label+'.stderr.log')
    # All arguments are locally supplied; quote the path with spaces explicitly.
    $child=Start-Process -FilePath $engine -ArgumentList $arguments -PassThru -NoNewWindow -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    try {
        if (!$child.WaitForExit($seconds*1000)) {
            & taskkill.exe /PID $child.Id /T /F | Out-Null
            throw "Godot timeout: $label"
        }
        $child.Refresh()
        if ($child.ExitCode -ne 0) { throw "Godot exit $($child.ExitCode): $label" }
        if (Select-String -Path $stdout,$stderr -Pattern 'SCRIPT ERROR:|Parse Error:|Compile Error:|Failed to load script' -Quiet) {
            throw "Script failure: $label"
        }
        return @($stdout,$stderr)
    } finally {
        if (!$child.HasExited) { & taskkill.exe /PID $child.Id /T /F | Out-Null }
    }
}
$pathArgs=@('--path',('"'+$project+'"'))
Select-Profile (Join-Path $root 'profile')
Select-Mode $Mode
$version=(& $engine --version).Trim()
if ($version -ne $manifest.godot_version) { throw 'Godot version mismatch.' }
$null=Invoke-Godot 'import' (@('--headless','--editor','--import')+$pathArgs) 300
$render=@('--rendering-method','gl_compatibility','--audio-driver','Dummy')+$pathArgs
# Hosted extraction smoke can explicitly select ANGLE. Owner defaults are not altered.
if ($env:CREATIVE_RENDER_DRIVER) { $render+=@('--rendering-driver',$env:CREATIVE_RENDER_DRIVER) }
if ($Action -eq 'Open') {
    $env:CREATIVE_OWNER_DIAGNOSTIC=Join-Path $runRoot 'interactive.json'
    $env:CREATIVE_OWNER_MODE=$Mode
    if ($env:CREATIVE_OWNER_SMOKE_SECONDS) {
        $logs=Invoke-Godot 'interactive' ($render+@('--resolution','1440x900','--script','res://tests/run_native_creative_owner.gd')) 120
        if (!(Select-String -Path $logs -Pattern 'CREATIVE_OWNER_READY ' -Quiet) -or
                !(Select-String -Path $logs -Pattern 'CREATIVE_OWNER_TEARDOWN' -Quiet)) { throw 'Missing actual interactive readiness/teardown receipt.' }
    } else {
        & $engine @render --resolution 1920x1080 --script res://tests/run_native_creative_owner.gd *> (Join-Path $runRoot 'interactive.log')
        if ($LASTEXITCODE -ne 0) { throw "Workbench exited $LASTEXITCODE" }
    }
} elseif ($Action -eq 'Gallery') {
    Select-Mode 'burst'
    Select-Profile (Join-Path $runRoot 'gallery-profile')
    $env:CREATIVE_GALLERY_CAPTURE_DIR=Join-Path $runRoot 'gallery-images'
    foreach ($stage in @('author','reopen')) {
        $env:CREATIVE_GALLERY_REOPEN=if ($stage -eq 'reopen') {'1'} else {'0'}
        $logs=Invoke-Godot ("gallery-"+$stage) ($render+@('--script','res://tests/test_creative_procedural_gallery.gd')) 600
        $rows=@(Select-String -Path $logs -Pattern '^CREATIVE_GALLERY \{' | ForEach-Object { $_.Line.Substring('CREATIVE_GALLERY '.Length) | ConvertFrom-Json })
        if ($rows.Count -ne 1 -or @($rows[0].failures).Count -ne 0) { throw "Missing or failed gallery receipt: $stage" }
        if ($stage -eq 'author' -and @($rows[0].specimens).Count -ne 18) { throw 'Incomplete gallery/tool population.' }
        if ($stage -eq 'reopen' -and @($rows[0].specimens).Count -ne 1) { throw 'Fresh-process continuation absent.' }
    }
} else {
    $order=@('scalar','single','burst','span','span','burst','single','scalar','single','scalar','span','burst','burst','span','scalar','single')
    $cases=if ($Scenario -eq 'all') {@('16k','65k','262k')} else {@($Scenario)}
    $rows=[System.Collections.Generic.List[object]]::new()
    foreach ($case in $cases) {
        $i=0
        foreach ($selected in $order) {
            $i++
            $label="$case-$i-$selected"
            Select-Mode $selected
            Select-Profile (Join-Path $runRoot $label)
            $env:FILL_TOTAL_CASE=$case
            $env:FILL_TOTAL_CAPTURE_DIR=Join-Path $runRoot ("frames-"+$label)
            $logs=Invoke-Godot $label ($render+@('--script','res://tests/bench_native_creative_authoring.gd')) 600
            $found=@(Select-String -Path $logs -Pattern '^NATIVE_CREATIVE_VISIBLE \{' | ForEach-Object { $_.Line.Substring('NATIVE_CREATIVE_VISIBLE '.Length) | ConvertFrom-Json })
            if ($found.Count -ne 1) { throw "Missing actual rendered receipt: $label" }
            $r=$found[0]
            $expectedMode=@{scalar='scalar';single='native-single';burst='native-burst';span='native-span-burst'}[$selected]
            if ($r.status -ne 'passed' -or $r.mode -ne $expectedMode -or $r.scenario -ne $case -or
                !$r.image_pixel_changed -or $r.requested_cells -ne $r.applied -or @($r.failures).Count -ne 0) {
                throw "Invalid rendered receipt: $label"
            }
            $rows.Add($r)
            $rows.ToArray() | ConvertTo-Json -Depth 20 | Set-Content -Encoding UTF8 (Join-Path $runRoot 'raw-trials.json')
        }
    }
    $medians=@()
    foreach ($case in $cases) {
        foreach ($selected in @('scalar','native-single','native-burst','native-span-burst')) {
            $group=@($rows | Where-Object {$_.scenario -eq $case -and $_.mode -eq $selected})
            if ($group.Count -ne 4) { throw 'Incomplete matched campaign.' }
            $times=@($group.request_to_draw_usec | Sort-Object)
            $medians+=@{scenario=$case;mode=$selected;median_usec=($times[1]+$times[2])/2;max_usec=$times[3];
                adapter=$group[0].active_graphics_adapter;renderer=$group[0].rendering_driver}
        }
    }
    @{source=$manifest.source_commit;tree=$manifest.source_tree;scope='Local physical or hosted evidence; human review required';medians=$medians} |
        ConvertTo-Json -Depth 8 | Set-Content -Encoding UTF8 (Join-Path $runRoot 'summary.json')
}
Verify-Package
Write-Host ("Evidence: "+$runRoot)
