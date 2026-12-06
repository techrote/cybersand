param(
 [ValidateSet('Verify','Open','Science','Compare','Qualification')][string]$Mode='Open',
 [Parameter(Mandatory=$true)][string]$ExpectedSource,
 [string]$Evidence=''
)
$ErrorActionPreference='Stop'
$package=$PSScriptRoot
$m=Get-Content -LiteralPath (Join-Path $package 'candidate-manifest.json') -Raw | ConvertFrom-Json
if ($m.source_commit -cne $ExpectedSource -or $m.disposition -cne 'Draft/HOLD') {throw 'Source or disposition mismatch'}
function Verify-Package {
 $expected=@($m.files_sha256.PSObject.Properties.Name)
 $actual=@(Get-ChildItem -LiteralPath $package -Recurse -File | ForEach-Object {$_.FullName.Substring($package.Length+1).Replace('\','/')} | Where-Object {$_ -cne 'candidate-manifest.json'})
 if ($actual.Count -ne $expected.Count -or @(Compare-Object $expected $actual -CaseSensitive).Count -ne 0) {throw 'Inventory differs'}
 foreach ($p in $m.files_sha256.PSObject.Properties) {
  $f=Join-Path $package $p.Name
  if ((Get-FileHash -LiteralPath $f -Algorithm SHA256).Hash.ToLowerInvariant() -cne $p.Value) {throw "Payload changed: $($p.Name)"}
 }
}
Verify-Package
if ($Mode -eq 'Verify') {Write-Output 'Payload verified; Draft/HOLD';exit 0}
$runRoot=Join-Path (Split-Path -Parent $package) ('CyberSand-007-runs-'+$ExpectedSource.Substring(0,12))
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
$env:MEGAFLORA_SOURCE_SHA=$ExpectedSource
$env:MEGAFLORA_EXPECTED_NATIVE_SHA256=$m.native_sha256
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
& $engine --headless --audio-driver Dummy --path $project --script res://tests/test_living_landscapes_006.gd *> (Join-Path $Evidence 'recipes.log')
$results.recipes=$LASTEXITCODE
# 007 inherits the complete 006 application witness for all eight starts, then
# adds live cut/undo and authored save/reopen. The historical 006 hosted
# deadline failure remains retained evidence; do not execute the whole campaign
# twice or turn that historical throughput watchdog into a second functional gate.
$test='007'
$env:MEGAFLORA_APP_EVIDENCE_DIR=Join-Path $Evidence "frames-$test"
New-Item -ItemType Directory -Force $env:MEGAFLORA_APP_EVIDENCE_DIR | Out-Null
& $engine --audio-driver Dummy --rendering-method gl_compatibility --rendering-driver opengl3_angle --max-fps 30 --path $project --script "res://tests/test_living_landscapes_$($test)_app.gd" *> (Join-Path $Evidence "app-$test.log")
$results["app_$test"]=$LASTEXITCODE
$results.historical_app_006='FAIL_RETAINED_A50E9AAD_3870_OF_4096_AT_1200_749S'
$results | ConvertTo-Json | Set-Content (Join-Path $Evidence 'execution.json')
Verify-Package
if (@($results.Values | Where-Object {$_ -ne 0}).Count -ne 0) {throw 'One or more independent graphical/recipe gates failed'}
