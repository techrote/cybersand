param(
 [ValidateSet('Verify','Open','Science','Compare','Qualification')][string]$Mode='Open',
 [Parameter(Mandatory=$true)][string]$ExpectedSource,
 [string]$Evidence=''
)
$ErrorActionPreference='Stop'
$package=$PSScriptRoot
$m=Get-Content -LiteralPath (Join-Path $package 'candidate-manifest.json') -Raw | ConvertFrom-Json
if ($m.source_commit -cne $ExpectedSource -or $m.disposition -cne 'Draft/HOLD') {throw 'Source or disposition mismatch'}
if ($m.presentation_policy.id -cne 'existing-absence-bounds-v1' -or $m.presentation_policy.environment.CYBERSAND_WORKBENCH_EMPTY_EFFECTS -cne '1' -or $m.presentation_policy.source_commit -cne $ExpectedSource) {throw 'Frozen conservative presentation policy differs'}
function Get-PayloadSHA256([string]$Path) {
 # The shipped launcher uses Windows PowerShell. A caller may supply a
 # PowerShell Core module path where Get-FileHash cannot be auto-loaded.
 # SHA-256 remains a streaming framework operation, independent of modules.
 $stream=[System.IO.File]::OpenRead($Path)
 $algorithm=[System.Security.Cryptography.SHA256]::Create()
 try {
  return [System.BitConverter]::ToString($algorithm.ComputeHash($stream)).Replace('-','').ToLowerInvariant()
 } finally {
  $algorithm.Dispose()
  $stream.Dispose()
 }
}
function Verify-Package {
 $expected=@($m.files_sha256.PSObject.Properties.Name)
 $actual=@(Get-ChildItem -LiteralPath $package -Recurse -File | ForEach-Object {$_.FullName.Substring($package.Length+1).Replace('\','/')} | Where-Object {$_ -cne 'candidate-manifest.json'})
 if ($actual.Count -ne $expected.Count -or @(Compare-Object $expected $actual -CaseSensitive).Count -ne 0) {throw 'Inventory differs'}
 foreach ($p in $m.files_sha256.PSObject.Properties) {
  $f=Join-Path $package $p.Name
  if ((Get-PayloadSHA256 $f) -cne $p.Value) {throw "Payload changed: $($p.Name)"}
 }
}
Verify-Package
if ($Mode -eq 'Verify') {Write-Output 'Payload verified; Draft/HOLD';exit 0}
$runRoot=Join-Path (Split-Path -Parent $package) ('CyberSand-008-runs-'+$ExpectedSource.Substring(0,12))
$run=Join-Path $runRoot ([Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $run -Force | Out-Null
if ($Mode -in @('Science','Compare')) {
 $n=Join-Path $package 'native-comparison'
 $labels=Get-Content (Join-Path $n 'source-labels.json') -Raw | ConvertFrom-Json
 foreach ($role in @('control','candidate')) {
  foreach ($workers in @(1,4)) {
   if ($Mode -eq 'Science') {
    foreach ($protocol in @('fixed-time-disturbance','matched-post-damage')) {
     $dest=Join-Path $run "$role-w$workers-$protocol"
     & (Join-Path $n "$role-recovery.exe") $dest $workers $labels.$role $protocol
     if ($LASTEXITCODE -ne 0) {throw 'Scientific process failed; partial raw evidence retained'}
    }
   } else {
    $dest=Join-Path $run "$role-w$workers"
    & (Join-Path $n "historical/$role-megaflora-scale.exe") $dest --case botanical-forest-512x512 --workers $workers --seconds 600 --source-label $labels.$role --no-captures
    if ($LASTEXITCODE -ne 0) {throw 'Native comparison failed; partial raw evidence retained'}
   }
  }
 }
 Verify-Package
 Write-Output "Raw observations: $run"
 exit 0
}
foreach ($name in @('godot','examples','materials')) {Copy-Item -LiteralPath (Join-Path $package $name) -Destination (Join-Path $run $name) -Recurse}
$project=Join-Path $run 'godot'
$profile=if ($Mode -eq 'Qualification') {Join-Path $run 'profile'} else {Join-Path $runRoot 'profile'}
New-Item -ItemType Directory -Force $profile | Out-Null
$env:APPDATA=$profile
$env:LOCALAPPDATA=$profile
Get-ChildItem Env: | Where-Object {$_.Name.StartsWith('CYBERSAND_')} | ForEach-Object {[Environment]::SetEnvironmentVariable($_.Name,$null,'Process')}
$env:CYBERSAND_SOURCE_REVISION=$ExpectedSource
# Existing frozen-source conservative absence/bounds certificate. Live effects
# retain the ordinary fallback; source, rectangle cap and watchdogs are unchanged.
$env:CYBERSAND_WORKBENCH_EMPTY_EFFECTS='1'
$env:MEGAFLORA_SOURCE_SHA=$ExpectedSource
$env:MEGAFLORA_EXPECTED_NATIVE_SHA256=$m.native_sha256
# A caller's diagnostic scene filter must never narrow portable qualification.
Remove-Item Env:MEGAFLORA_007_SCENE -ErrorAction SilentlyContinue
if ($Mode -eq 'Qualification') {
 # A hosted machine also has development toolchains. Its PATH must not supply
 # missing compiler runtimes or tools to the extracted owner application.
 $env:PATH=(@($package,(Join-Path $env:SystemRoot 'System32'),$env:SystemRoot,
  (Join-Path $env:SystemRoot 'System32\Wbem'),
  (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0')) -join ';')
}
$effectiveSelectors=[ordered]@{}
foreach ($selector in $m.presentation_policy.observed_environment_selectors) {
 $effectiveSelectors[$selector]=[Environment]::GetEnvironmentVariable($selector,'Process')
}
$effective=[ordered]@{
 source_commit=$ExpectedSource
 mode=$Mode
 policy=$m.presentation_policy
 effective_environment=$effectiveSelectors
 application_process_path=$env:PATH
 profile=$profile
 working_directory=(Get-Location).Path
 private_project=$project
 native_sha256=$m.native_sha256
}
$effective | ConvertTo-Json -Depth 8 | Set-Content (Join-Path $run 'effective-environment.json')
if ($Mode -eq 'Qualification') {
 New-Item -ItemType Directory -Force $Evidence | Out-Null
 $effective | ConvertTo-Json -Depth 8 | Set-Content (Join-Path $Evidence 'effective-environment.json')
}
$engine=Join-Path $package 'Godot_v4.7-stable_win64_console.exe'
& $engine --headless --audio-driver Dummy --path $project --editor --import --quit *> (Join-Path $run 'import.log')
if ($LASTEXITCODE -ne 0) {throw 'Private import failed'}
if ($Mode -eq 'Open') {
 & $engine --rendering-method gl_compatibility --rendering-driver opengl3_angle --path $project -- --workbench
 $code=$LASTEXITCODE
 Verify-Package
 exit $code
}
New-Item -ItemType Directory -Force $Evidence | Out-Null
$results=[ordered]@{}
$results.application_process_path=$env:PATH
$results.presentation_policy=$m.presentation_policy.id
$results.effective_environment=$effectiveSelectors
# Retain the original ten and thirteen authored starts as explicit source-
# matched recipe consumers. These short checks are separate from the eight
# displayed Living Landscapes; their exit codes cannot imply graphical renewal.
& $engine --headless --audio-driver Dummy --path $project --script res://tests/test_megaflora_starts.gd *> (Join-Path $Evidence 'recipes-original-10.log')
$results.recipes_original_10=$LASTEXITCODE
& $engine --headless --audio-driver Dummy --path $project --script res://tests/test_megaflora002_starts.gd *> (Join-Path $Evidence 'recipes-original-13.log')
$results.recipes_original_13=$LASTEXITCODE
& $engine --headless --audio-driver Dummy --path $project --script res://tests/test_living_landscapes_006.gd *> (Join-Path $Evidence 'recipes.log')
$results.recipes=$LASTEXITCODE
$results.authored_recipe_population=[ordered]@{
 original_001=10
 original_002=13
 living_landscapes_006=8
 scope='31 authored recipe consumers; displayed native evolution is the separate eight-landscape application result'
}
# 007 inherits the complete 006 application witness for all eight starts, then
# adds live cut/undo and authored save/reopen. The historical 006 hosted
# deadline failure remains retained evidence; do not execute the whole campaign
# twice or turn that historical throughput watchdog into a second functional gate.
$test=if ($m.graphical_apparatus) {'008'} else {'007'}
$env:MEGAFLORA_APP_EVIDENCE_DIR=Join-Path $Evidence "frames-$test"
$effectiveSelectors['MEGAFLORA_APP_EVIDENCE_DIR']=$env:MEGAFLORA_APP_EVIDENCE_DIR
$effective | ConvertTo-Json -Depth 8 | Set-Content (Join-Path $run 'effective-environment.json')
$effective | ConvertTo-Json -Depth 8 | Set-Content (Join-Path $Evidence 'effective-environment.json')
New-Item -ItemType Directory -Force $env:MEGAFLORA_APP_EVIDENCE_DIR | Out-Null
& $engine --audio-driver Dummy --rendering-method gl_compatibility --rendering-driver opengl3_angle --max-fps 30 --path $project --script "res://tests/test_living_landscapes_$($test)_app.gd" *> (Join-Path $Evidence "app-$test.log")
$results["app_$test"]=$LASTEXITCODE
$results.historical_app_006='FAIL_RETAINED_A50E9AAD_3870_OF_4096_AT_1200_749S'
# 007 adds cut/Undo/reopen under a longer functional watchdog. Admission still
# requires the original 006 deadlines, independently reduced from actual rows.
$results.original_deadlines=1
try {
 $observed=Get-Content -LiteralPath (Join-Path $env:MEGAFLORA_APP_EVIDENCE_DIR 'megaflora-app-readback.json') -Raw | ConvertFrom-Json
 if (-not $observed.ok -or -not $observed.native_backend -or $observed.display -eq 'headless' -or $observed.failures.Count -ne 0) {throw 'Actual graphical Workbench did not pass'}
 if ($observed.source_identity.source_sha -cne $ExpectedSource -or $observed.source_identity.native_sha256 -cne $m.native_sha256) {throw 'Graphical source/runtime identity differs'}
 $retainedTest='godot/tests/test_living_landscapes_007_app.gd'
 if ($observed.source_identity.living_landscapes_007_app_sha256 -cne $m.files_sha256.PSObject.Properties[$retainedTest].Value) {throw 'Retained cut/Undo/reopen assertion source differs'}
 if ($m.graphical_apparatus -and $observed.source_identity.living_landscapes_008_app_sha256 -cne $m.graphical_apparatus.sha256) {throw 'Additional graphical apparatus identity differs'}
 if ($m.graphical_apparatus -and $observed.source_identity.living_landscapes_008_witnesses_sha256 -cne $m.graphical_apparatus.witness_helper_sha256) {throw 'Graphical witness helper identity differs'}
 $rows=@($observed.workbench_frame_observations)
 $scenes=@($observed.landscapes)
 if ($rows.Count -ne 8 -or $scenes.Count -ne 8 -or $observed.frames.Count -ne 8 -or $observed.comparison_frames.Count -ne 8) {throw 'Incomplete eight-landscape graphical population'}
 if (@($rows.scene | Select-Object -Unique).Count -ne 8 -or @(Compare-Object @($rows.scene | Sort-Object) @($scenes.scene | Sort-Object) -CaseSensitive).Count -ne 0) {throw 'Landscape population identity differs'}
 foreach ($row in $rows) {
  $large=$row.scene -in @('megaflora006-redwood-valley','megaflora006-redwood-ravine')
  $ticks=if ($large) {4096} else {2048}
  $deadline=if ($large) {1200} else {600}
  if (-not $row.completed_window -or $row.target_semantic_ticks -ne $ticks -or $row.semantic_ticks -lt $ticks -or $row.historical_deadline_seconds -ne $deadline -or $row.elapsed_seconds -gt $deadline -or -not $row.historical_deadline_passed) {throw "Original graphical deadline failed: $($row.scene)"}
 }
 foreach ($scene in $scenes) {
  if (-not $scene.ordinary_workbench) {throw 'Landscape did not execute in ordinary Workbench'}
  $reopens=@($observed.authored_transitions | Where-Object {$_.scene -ceq ($scene.scene+'-authored-reopen')})
  if ($reopens.Count -ne 1 -or -not $reopens[0].request_applied -or $reopens[0].request_serial -le 0 -or $reopens[0].request_serial -ne $reopens[0].applied_request_serial -or $reopens[0].world_generation -le $scene.world_generation -or $reopens[0].native_tick -ne 0) {throw 'Missing exact native authored-reopen receipt'}
  if ($m.graphical_apparatus) {
   if (-not $scene.authored_save_reopen -or -not $scene.ordinary_eraser_cut.undo_restored_material -or $scene.ordinary_eraser_cut.after_material -ne 0) {throw 'Incomplete serialized cut/Undo/authored-reopen witness'}
   $reopen=$scene.post_reopen_evolution
   $evolved=$false
   for ($material=167;$material -le 197;$material++) {
    if ($reopen.counts_before.counts[$material] -ne $reopen.counts_after.counts[$material]) {$evolved=$true}
   }
   if ($reopen.native_backend -cne 'CyberNativeCellWorld' -or $reopen.world_generation -ne $reopens[0].world_generation -or $reopen.requested_ticks -ne $m.graphical_apparatus.post_reopen_ticks -or ($reopen.last_tick-$reopen.first_tick) -lt $m.graphical_apparatus.post_reopen_ticks -or $reopen.elapsed_seconds -gt $m.graphical_apparatus.post_reopen_watchdog_seconds -or $reopen.counts_before.megaflora_cells -gt $scene.seed_edits -or -not $evolved -or -not $reopen.biological_population_changed -or $reopen.exact_live_state_continuation_claimed) {throw 'Incomplete native biological evolution after authored reopen'}
  }
 }
 if (-not $m.graphical_apparatus) {
  # Retained007 executes cut/Undo assertions and records all eight native
  # reopens, but writes cut metadata on non-scene capture rows omitted from JSON.
  $results.cut_receipt_scope='007 source-bound assertions passed; per-scene cut metadata not serialized'
 }
 $results.original_deadlines=0
} catch {
 $_ | Out-String | Set-Content (Join-Path $Evidence 'graphical-reduction-error.txt')
}
$results | ConvertTo-Json | Set-Content (Join-Path $Evidence 'execution.json')
Verify-Package
# Historical annotations retain their failures without becoming executable
# exit codes. Only the actual current process/reduction results gate this run.
if ($results.recipes_original_10 -ne 0 -or $results.recipes_original_13 -ne 0 -or $results.recipes -ne 0 -or $results["app_$test"] -ne 0 -or $results.original_deadlines -ne 0) {throw 'One or more independent graphical/recipe gates failed'}
