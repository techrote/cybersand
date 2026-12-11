param(
    [string]$KitRoot = '',
    [string]$Choice = 'selected-cache-pair',
    [ValidateSet('all','cache')][string]$Category = 'all',
    [switch]$Choose,
    [switch]$VerifyOnly,
    [switch]$PlanOnly,
    [switch]$RequireTitanRTX,
    [ValidateSet('empty','settled','water','sandwater','ocean','botanical','catalogue','mechanical','camera','editing','reopen')][string]$Fixture = 'water',
    [ValidateSet('source-default','overview')][string]$View = 'source-default',
    [ValidateSet(1,4,6)][int]$Workers = 6,
    [ValidateRange(5,300)][int]$Seconds = 30,
    [ValidateRange(1,10)][int]$Repetitions = 2
)
$ErrorActionPreference = 'Stop'
$addon = $PSScriptRoot
$rendererOverrideNames = @('ANGLE_DEFAULT_PLATFORM','LIBGL_ALWAYS_SOFTWARE','GALLIUM_DRIVER','MESA_LOADER_DRIVER_OVERRIDE')
function Require([bool]$Condition, [string]$Message) {
    if (-not $Condition) { throw $Message }
}
function Sha([string]$Path) {
    Require (Test-Path -LiteralPath $Path -PathType Leaf) ('Missing file: ' + $Path)
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash.ToLowerInvariant()
}
function Read-Json([string]$Path) {
    return Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json
}
function Write-Json([string]$Path, $Value) {
    $text = $Value | ConvertTo-Json -Depth 32
    [IO.File]::WriteAllText($Path, $text + [Environment]::NewLine, (New-Object Text.UTF8Encoding($false)))
}
function Json-Text($Value) {
    return ConvertTo-Json -InputObject $Value -Compress -Depth 32
}
$indexPath = Join-Path $addon 'SUPPLEMENT.json'
$indexSha = (Get-Content -LiteralPath (Join-Path $addon 'SUPPLEMENT.sha256') -Raw -Encoding ASCII).Trim()
Require ((Sha $indexPath) -eq $indexSha) 'Add-on index differs; extract a fresh copy.'
$index = Read-Json $indexPath
Require ($index.schema -eq 'cybersand007.kit004.physical-supplement.v1') 'Wrong add-on schema.'
foreach ($file in $index.files_sha256.PSObject.Properties) {
    Require ($file.Name -notmatch '(^/|\\|(^|/)\.\.(/|$)|:)') 'Unsafe add-on path.'
    Require ((Sha (Join-Path $addon $file.Name)) -eq $file.Value) ('Add-on helper differs: ' + $file.Name)
}
if (-not $KitRoot) {
    $nearby = Split-Path $addon -Parent
    if (Test-Path -LiteralPath (Join-Path $nearby 'COMPARISON.json')) { $KitRoot = $nearby }
    else { $KitRoot = Read-Host 'Enter the extracted Kit004 folder containing COMPARISON.json and arms' }
}
$KitRoot = [IO.Path]::GetFullPath($KitRoot.Trim('"'))
Require (Test-Path -LiteralPath (Join-Path $KitRoot 'COMPARISON.json')) 'This is not an extracted comparison kit.'
$comparisonPath = Join-Path $KitRoot 'COMPARISON.json'
Require ((Sha $comparisonPath) -eq (Get-Content -LiteralPath (Join-Path $KitRoot 'COMPARISON.sha256') -Raw -Encoding ASCII).Trim()) 'Comparison index differs.'
$comparison = Read-Json $comparisonPath
$engineNames = @('Godot_v4.7-stable_win64.exe','Godot_v4.7-stable_win64_console.exe','vcruntime140.dll',
    'vc-runtime-provenance.json','Godot-LICENSE.txt','Godot-COPYRIGHT.txt',
    'Microsoft-Visual-C-Runtime-LICENSE.docx','Microsoft-Visual-Studio-2022-LICENSE.docx')
$armData = @{}
function Input-Path($Arm, [string]$Name) {
    $path = Join-Path $Arm.root $Name
    if ((Test-Path -LiteralPath $path -PathType Leaf) -or $Name -notin $engineNames) { return $path }
    return Join-Path (Join-Path $KitRoot 'engine') $Name
}
function Check-Inputs($Arm) {
    $count = 0
    $changed = @()
    foreach ($file in $Arm.manifest.files_sha256.PSObject.Properties) {
        $path = Input-Path $Arm $file.Name
        if (-not (Test-Path -LiteralPath $path -PathType Leaf) -or (Sha $path) -ne $file.Value) { $changed += $file.Name }
        $count++
    }
    $manifestPath = Join-Path $Arm.root 'PACKAGE.json'
    if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf) -or (Sha $manifestPath) -ne $Arm.binding.manifest_sha256) { $changed += 'PACKAGE.json' }
    $companion = Join-Path $Arm.root 'PACKAGE.sha256'
    if (-not (Test-Path -LiteralPath $companion -PathType Leaf) -or
        [IO.File]::ReadAllText($companion) -cne ($Arm.binding.manifest_sha256 + [char]10)) { $changed += 'PACKAGE.sha256' }
    return [ordered]@{ status = $(if ($changed.Count -eq 0) { 'PASS' } else { 'FAIL' }); immutable_files = $count; changed = $changed }
}
foreach ($binding in $index.packages) {
    $root = Join-Path $KitRoot ('arms/' + $binding.arm)
    $manifestPath = Join-Path $root 'PACKAGE.json'
    Require ((Sha $manifestPath) -eq $binding.manifest_sha256) ('Requires the exact sealed Kit004 ' + $binding.arm + ' manifest.')
    $manifest = Read-Json $manifestPath
    Require ($manifest.arm -eq $binding.arm -and $manifest.source_commit -eq $binding.source_commit -and
        $manifest.source_tree -eq $binding.source_tree -and $manifest.bundle_engine_relative -eq '../../engine') 'Source or engine layout differs.'
    Require ($manifest.runtime.native.sha256 -eq $index.native_sha256 -and
        $manifest.runtime.native.original_compiled_source -eq $index.native_compiled_source) 'Genuine B native identity differs.'
    $registered = @($comparison.arms | Where-Object { $_.name -eq $binding.arm })
    Require ($registered.Count -eq 1 -and $registered[0].package_sha256 -eq $binding.manifest_sha256) 'Kit index disagrees with its package.'
    $arm = @{ root=$root; binding=$binding; manifest=$manifest; profiles=(Read-Json (Join-Path $root 'profiles.json')) }
    $arm.integrity = Check-Inputs $arm
    Require ($arm.integrity.status -eq 'PASS') ('Original packaged inputs differ: ' + $binding.arm)
    $armData[$binding.arm] = $arm
}
Write-Host 'CyberSand 007 independent physical-comparison add-on | Experimental / Draft / HOLD'
Write-Host 'The sealed Kit004 sources, profiles and launchers are unchanged.'
if ($VerifyOnly) {
    Write-Host 'Both exact base packages and every add-on helper match their recorded hashes.'
    exit 0
}
$choices = @($index.choices)
if ($Category -eq 'cache') { $choices = @($choices | Where-Object { $_.kind -eq 'cache' }) }
if ($Choose) {
    for ($i=0; $i -lt $choices.Count; $i++) { Write-Host ('{0}: {1}' -f ($i+1),$choices[$i].description) }
    $number = 0
    Require ([int]::TryParse((Read-Host 'Choose a benchmark comparison'),[ref]$number) -and $number -ge 1 -and $number -le $choices.Count) 'Unknown choice.'
    $Choice = $choices[$number-1].name
}
$selection = @($choices | Where-Object { $_.name -eq $Choice })
Require ($selection.Count -eq 1) 'Unknown or ambiguous add-on choice.'
$selection = $selection[0]
$probePath = Join-Path $addon 'gameplay_probe.gd'
$probeSha = Sha $probePath
$plan = @()
for ($repeat=1; $repeat -le $Repetitions; $repeat++) {
    $sequence = @($selection.sequence)
    if ($repeat % 2 -eq 0) { [array]::Reverse($sequence) }
    foreach ($profileName in $sequence) {
        $definition = @($index.profiles | Where-Object { $_.name -eq $profileName })
        Require ($definition.Count -eq 1) 'Unknown add-on profile.'
        $definition = $definition[0]
        $arm = $armData[$definition.arm]
        $base = @($arm.profiles | Where-Object { $_.name -eq $definition.base_profile })
        Require ($base.Count -eq 1) 'The original packaged base profile is absent.'
        $environment = [ordered]@{}
        foreach ($entry in $base[0].environment.PSObject.Properties) {
            Require ($entry.Name -match '^CYBERSAND_[A-Z0-9_]+$') 'Unsafe original profile key.'
            $environment[$entry.Name] = [string]$entry.Value
        }
        foreach ($entry in $definition.overrides.PSObject.Properties) {
            Require ($entry.Name -in @('CYBERSAND_PALETTE_CACHE','CYBERSAND_PROFILE_PRESENTATION_BOUNDARIES')) 'Unexpected add-on production override.'
            $environment[$entry.Name] = [string]$entry.Value
        }
        $plan += [pscustomobject]@{ repeat=$repeat; profile=$definition.name; arm=$definition.arm;
            base_profile=$definition.base_profile; kind=$definition.kind; requested_environment=$environment }
    }
}
$stamp = (Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + [guid]::NewGuid().ToString('N').Substring(0,8)
$campaign = Join-Path $addon ('results/' + $stamp + '-' + $Choice)
New-Item -ItemType Directory -Path $campaign | Out-Null
$campaignRecord = [ordered]@{
    schema='cybersand007.physical-comparison-supplement-campaign.v1'; status='planned'; choice=$Choice;
    begun_utc=(Get-Date).ToUniversalTime().ToString('o'); supplement_sha256=$indexSha; kit_comparison_sha256=(Sha $comparisonPath);
    fixture=$Fixture; view=$View; workers=$Workers; seconds=$Seconds; repetitions=$Repetitions; plan=$plan; cases=@();
    observer_sha256=$probeSha; observer_source=$index.observer_source; require_titan_rtx=[bool]$RequireTitanRTX; physical_acceptance=$false; merge_authorized=$false
}
$campaignPath = Join-Path $campaign 'CAMPAIGN.json'
Write-Json $campaignPath $campaignRecord
$hostRecord = [ordered]@{ timestamp_utc=(Get-Date).ToUniversalTime().ToString('o'); os=[Environment]::OSVersion.VersionString;
    processor_count=[Environment]::ProcessorCount; powershell=$PSVersionTable.PSVersion.ToString(); physical_acceptance=$false }
try {
    $hostRecord.cpu = @(Get-CimInstance Win32_Processor | Select-Object Name,NumberOfCores,NumberOfLogicalProcessors)
    $hostRecord.gpu = @(Get-CimInstance Win32_VideoController | Select-Object Name,DriverVersion,AdapterRAM)
} catch { $hostRecord.inventory_error=$_.Exception.Message }
Write-Json (Join-Path $campaign 'host.json') $hostRecord
if ($PlanOnly) { Write-Host ('Verified plan only; no application executed: ' + $campaignPath); exit 0 }
$imported = @{}
$matchingInputs = @{}
$caseNumber = 0
try {
    foreach ($item in $plan) {
        $caseNumber++
        $arm = $armData[$item.arm]
        $casePath = Join-Path $campaign ('{0:00}-{1}' -f $caseNumber,$item.profile)
        New-Item -ItemType Directory -Path $casePath | Out-Null
        $before = Check-Inputs $arm
        Require ($before.status -eq 'PASS') 'A source changed before this case.'
        $receipt = [ordered]@{
            schema='cybersand007.physical-comparison-supplement.v1'; status='running';
            base_package=[ordered]@{ arm=$item.arm; source_commit=$arm.manifest.source_commit; source_tree=$arm.manifest.source_tree;
                manifest_sha256=$arm.binding.manifest_sha256; immutable_files=$before.immutable_files };
            helper_sources_sha256=$index.files_sha256; observer_source=$index.observer_source;
            profile=$item.profile; base_profile=$item.base_profile; requested_environment=$item.requested_environment;
            effective_environment=$null; fixture=@{ name=$Fixture; view_request=$View; requested_workers=$Workers; seconds=$Seconds };
            source_integrity_before=$before; source_integrity_after=$null; process=$null; validation=$null;
            metric_scope='Natural application post-draw intervals; CPU wall calls may wait. No GPU execution or scanout measurement.';
            diagnostic_instrumentation=($item.kind -eq 'publication'); physical_acceptance=$false; merge_authorized=$false
        }
        $receiptPath = Join-Path $casePath 'SUPPLEMENT-RECEIPT.json'
        Write-Json $receiptPath $receipt
        $savedEnvironment = @{}
        foreach ($entry in @(Get-ChildItem Env:)) {
            if ($entry.Name -match '^(CYBERSAND_|MEGAFLORA_|ARCHITECTURE_)' -or $entry.Name -in $rendererOverrideNames -or
                $entry.Name -in @('APPDATA','LOCALAPPDATA','GODOT_SILENCE_ROOT_WARNING')) {
                $savedEnvironment[$entry.Name] = $entry.Value
                [Environment]::SetEnvironmentVariable($entry.Name,$null,'Process')
            }
        }
        $receipt.removed_inherited_renderer_override_names = @($savedEnvironment.Keys | Where-Object { $_ -in $rendererOverrideNames })
        $receipt.launched_renderer_override_values = [ordered]@{}
        foreach ($name in $rendererOverrideNames) { $receipt.launched_renderer_override_values[$name]=[string][Environment]::GetEnvironmentVariable($name,'Process') }
        $collector = $null
        try {
            foreach ($entry in $item.requested_environment.GetEnumerator()) {
                [Environment]::SetEnvironmentVariable($entry.Key,[string]$entry.Value,'Process')
            }
            $env:CYBERSAND_SOURCE_REVISION = $arm.manifest.source_commit
            $env:CYBERSAND_007_ARM = $item.arm
            $env:CYBERSAND_007_PROFILE = $item.profile
            $env:CYBERSAND_007_VIEW = $View
            $env:CYBERSAND_007_FIXTURE = $Fixture
            $env:CYBERSAND_007_SECONDS = [string]$Seconds
            $env:CYBERSAND_007_WORKERS = [string]$Workers
            $env:CYBERSAND_007_OUTPUT = $casePath
            $env:GODOT_SILENCE_ROOT_WARNING = '1'
            $profileDirectory = Join-Path $addon ('user-data/' + $stamp + '/case-' + $caseNumber)
            $env:APPDATA = Join-Path $profileDirectory 'AppData'
            $env:LOCALAPPDATA = Join-Path $profileDirectory 'LocalAppData'
            New-Item -ItemType Directory -Force -Path $env:APPDATA,$env:LOCALAPPDATA | Out-Null
            $engine = Input-Path $arm 'Godot_v4.7-stable_win64_console.exe'
            $project = Join-Path $arm.root 'godot'
            if (-not $imported.ContainsKey($item.arm)) {
                $importLog = Join-Path $casePath 'import.log'
                & $engine --headless --editor --path $project --import --quit 2>&1 | Out-File -LiteralPath $importLog -Encoding UTF8
                Require ($LASTEXITCODE -eq 0 -and -not (Select-String -LiteralPath $importLog -Pattern '^\s*(SCRIPT ERROR:|ERROR:|FATAL:)' -Quiet)) 'Project import failed; retain the log.'
                $imported[$item.arm] = $true
                $receipt.import = @{ outside_measurement=$true; log_sha256=(Sha $importLog) }
            }
            try { $collector = Start-Job -FilePath (Join-Path $arm.root 'collect_windows_metrics.ps1') -ArgumentList $casePath }
            catch { $receipt.metrics_start_error = $_.Exception.Message }
            $arguments = @('--audio-driver','Dummy','--path',$project,'--rendering-method','gl_compatibility',
                '--rendering-driver','opengl3_angle','--resolution','1920x1080','--script',$probePath)
            $processLog = Join-Path $casePath 'process.log'
            $start = Get-Date
            & $engine @arguments 2>&1 | Tee-Object -FilePath $processLog
            $exit = $LASTEXITCODE
            $receipt.process = @{ engine=$engine; arguments=$arguments; returncode=$exit;
                begun_utc=$start.ToUniversalTime().ToString('o'); ended_utc=(Get-Date).ToUniversalTime().ToString('o');
                elapsed_seconds=((Get-Date)-$start).TotalSeconds; log_sha256=(Sha $processLog);
                scope='Whole process including warm-up; sustained frames are a separate raw population.' }
            Require ($exit -eq 0) 'Application exited unsuccessfully; retain all evidence.'
            Require (-not (Select-String -LiteralPath $processLog -Pattern '^\s*(SCRIPT ERROR:|ERROR:|FATAL:)' -Quiet)) 'Application reported an error.'
            $rawPath = Join-Path $casePath 'gameplay.json'
            $raw = Read-Json $rawPath
            $receipt.raw_path = 'gameplay.json'
            $receipt.raw_sha256 = Sha $rawPath
            $receipt.effective_environment = $raw.selected_environment
            Require ($raw.ok -eq $true -and @($raw.failures).Count -eq 0 -and
                $raw.PSObject.Properties.Name -notcontains 'unsupported') 'The actual fixture failed or is unsupported.'
            Require ($raw.source -eq $arm.manifest.source_commit -and $raw.arm -eq $item.arm -and
                $raw.profile -eq $item.profile -and $raw.native_sha256 -eq $index.native_sha256 -and
                $raw.observer_sha256 -eq $probeSha -and $raw.main_sha256 -eq $arm.manifest.files_sha256.'godot/scripts/main.gd') 'Actual source, native or observer identity differs.'
            $targetAdapter = [string]$raw.adapter -match '(?i)\bTITAN\s+RTX\b'
            $softwareAdapter = [string]$raw.adapter -match '(?i)(Microsoft Basic Render Driver|\bWARP\b|SwiftShader|llvmpipe|softpipe|Software Rasterizer)'
            $receipt.hardware = @{ actual_adapter=$raw.adapter; titan_rtx=$targetAdapter; required=[bool]$RequireTitanRTX;
                known_software_adapter=$softwareAdapter;
                classification=$(if ($softwareAdapter) {'software'} elseif ($targetAdapter) {'owner-target-adapter'} else {'off-target-adapter'});
                software_renderer_requested=$false; physical_acceptance=$false }
            if ($RequireTitanRTX) { Require ($targetAdapter -and -not $softwareAdapter) 'The requested TITAN RTX adapter was not used. Raw non-target results are retained separately.' }
            Require ($raw.engine_file_sha256 -eq $index.engine_gui_sha256 -and $raw.driver -eq 'opengl3_angle' -and
                $raw.rendering_method -eq 'gl_compatibility') 'The pinned ANGLE engine did not execute.'
            Require ((Json-Text $raw.window_size) -eq '[1920,1080]' -and $raw.physics_hz -eq 60 -and
                $raw.rectangle_cap -eq 32768 -and $raw.workers -eq $Workers -and $raw.effective_workers -eq $Workers -and $raw.max_fps -eq 0 -and
                $raw.fixture -eq $Fixture -and $raw.view_request -eq $View) 'Protected settings or requested fixture differ.'
            foreach ($actual in $raw.selected_environment.PSObject.Properties) {
                $expected = if ($item.requested_environment.Contains($actual.Name)) { $item.requested_environment[$actual.Name] } else { '' }
                Require ([string]$actual.Value -ceq [string]$expected) ('Actual environment differs: ' + $actual.Name)
            }
            foreach ($entry in $item.requested_environment.GetEnumerator()) {
                Require ($raw.selected_environment.PSObject.Properties.Name -contains $entry.Key) ('Observer omitted requested environment: ' + $entry.Key)
            }
            $frames = @($raw.frames)
            Require ($frames.Count -ge 2 -and $raw.initial.worker_failed -eq $false -and $raw.final.worker_failed -eq $false -and $raw.initial.generation -eq $raw.final.generation) 'Incomplete frame population, changed generation or failed native worker.'
            for ($frameIndex=0; $frameIndex -lt $frames.Count; $frameIndex++) {
                $frame = $frames[$frameIndex]
                Require ($frame.interval_usec -gt 0 -and $frame.uploaded_generation -eq $raw.initial.generation) 'Invalid interval or displayed generation.'
                if ($frameIndex -gt 0) {
                    $previous = $frames[$frameIndex-1]
                    Require (($frame.timestamp_usec-$previous.timestamp_usec) -eq $frame.interval_usec -and
                        ($frame.drawn_frame-$previous.drawn_frame) -eq 1 -and
                        $frame.native_tick -ge $previous.native_tick) 'Raw draw population is incomplete or unordered.'
                }
            }
            foreach ($label in @('before','after')) {
                $picture = $raw.$label
                Require ($picture.file -eq ($label+'.png') -and (Json-Text $picture.size) -eq '[1920,1080]' -and
                    (Sha (Join-Path $casePath $picture.file)) -eq $picture.sha256) 'Retained framebuffer evidence differs.'
            }
            $active = $Fixture -in @('water','sandwater','ocean','botanical','mechanical')
            if ($active) {
                Require ($raw.warmup_simulation_reset_before_timing -eq $true -and $raw.initial.tick -eq 0 -and
                    $raw.final.tick -gt $raw.initial.tick) 'The same tick-zero native recipe did not progress.'
            }
            if ($item.kind -eq 'cache') {
                $expectedCache = -not ($item.requested_environment.Contains('CYBERSAND_PALETTE_CACHE') -and $item.requested_environment['CYBERSAND_PALETTE_CACHE'] -eq '0')
                foreach ($context in @($raw.presentation_before,$raw.presentation_after)) {
                    Require ($context.PSObject.Properties.Name -contains '_palette_cache_requested') 'Actual cache request is unavailable.'
                    Require ([bool]$context._palette_cache_requested -eq $expectedCache) 'Actual cache choice differs.'
                    if (-not $expectedCache) { Require (-not $context.palette_cache.active) 'Direct-render choice still has an active grid cache.' }
                }
            }
            $observerFields = @('profiled_publication','profile_observer_started_usec','profile_observer_ended_usec','profile_observer_usec')
            $diagnosticEnabled = $item.requested_environment.Contains('CYBERSAND_PROFILE_PRESENTATION_BOUNDARIES') -and $item.requested_environment['CYBERSAND_PROFILE_PRESENTATION_BOUNDARIES'] -eq '1'
            $profiles = @()
            $progress = @()
            $prior = [long]$raw.presentation_before.material_publication.palette_material_domain.publication_count
            foreach ($row in $raw.timed_upload_calls) {
                Require ($row.accepted -eq $true -and ($row.end_usec-$row.start_usec) -eq $row.elapsed_usec -and $row.elapsed_usec -ge 0) 'Rejected upload or invalid outer upload timer.'
                if (-not $diagnosticEnabled) {
                    foreach ($name in $observerFields) { Require ($row.PSObject.Properties.Name -notcontains $name) 'OFF observer acquired nested diagnostic data.' }
                    continue
                }
                foreach ($name in $observerFields) { Require ($row.PSObject.Properties.Name -contains $name) 'ON observer omitted a diagnostic field.' }
                Require ($row.profile_observer_started_usec -ge $row.end_usec -and
                    ($row.profile_observer_ended_usec-$row.profile_observer_started_usec) -eq $row.profile_observer_usec -and
                    $row.profile_observer_usec -ge 0) 'Observer capture crossed into the outer upload timer.'
                $domain = $row.profiled_publication.palette_material_domain
                $count = [long]$domain.publication_count
                Require ($count -ge $prior) 'Publication count regressed.'
                $nested = $domain.publication_boundaries
                $progress += @{ publication_count=$count; since_prior_observed_return=($count-$prior); nested_complete=($nested.complete -eq $true) }
                if ($count -gt $prior -and $nested.complete -eq $true) {
                    Require ($nested.publication_count -eq $count) 'Nested profile belongs to another publication.'
                    if ($count -eq $prior+1) { Require ($nested.total_usec -le $row.elapsed_usec) 'One-to-one nested span exceeds the enclosing upload.' }
                    $profiles += $nested
                }
                $prior = $count
            }
            if ($diagnosticEnabled) { Require ($profiles.Count -gt 0) 'No completed nested publication was observed.' }
            $inputRecord = @{ recipe=$raw.effective_recipe; water_options=$raw.effective_water_options;
                view=$raw.presentation_before.logical_view; camera=$raw.presentation_before.camera_origin;
                water_mode=$raw.presentation_before.water_presentation_mode; workers=$raw.workers }
            $inputKey = $item.arm + '/' + $item.kind
            $inputText = Json-Text $inputRecord
            if ($matchingInputs.ContainsKey($inputKey)) { Require ($matchingInputs[$inputKey] -ceq $inputText) 'Matched recipe, view, Water mode or worker inputs differ.' }
            else { $matchingInputs[$inputKey] = $inputText }
            $receipt.fixture = $inputRecord
            $receipt.fixture.name = $Fixture
            $receipt.fixture.native_ticks = $raw.final.tick-$raw.initial.tick
            $receipt.fixture.effective_workers = $raw.effective_workers
            $receipt.presentation_before = $raw.presentation_before
            $receipt.presentation_after = $raw.presentation_after
            $intervals = @($raw.frames | ForEach-Object { [double]$_.interval_usec / 1000.0 } | Sort-Object)
            $total = ($intervals | Measure-Object -Sum).Sum
            Require ($total -ge $Seconds*800.0) 'The recorded frame population ended early.'
            $receipt.summary = @{ frames=$intervals.Count; mean_draw_callback_fps=1000.0*$intervals.Count/$total;
                mean_frame_ms=$total/$intervals.Count;
                p50_frame_ms=($intervals[[Math]::Floor(($intervals.Count-1)/2)]+$intervals[[Math]::Floor($intervals.Count/2)])/2;
                p95_frame_ms=$intervals[[Math]::Ceiling($intervals.Count*0.95)-1];
                p99_frame_ms=$intervals[[Math]::Ceiling($intervals.Count*0.99)-1]; worst_frame_ms=$intervals[-1];
                native_ticks=$raw.final.tick-$raw.initial.tick; requested_workers=$Workers; effective_workers=$raw.effective_workers;
                adapter=$raw.adapter; startup_excluded=$true; physical_acceptance=$false }
            $receipt.validation = @{ status='PASS'; frames=@($raw.frames).Count; full_raw_population_retained=$true;
                uploads=@($raw.timed_upload_calls).Count; nested_complete_profiles=$profiles.Count; publication_progress=$progress;
                adapter=$raw.adapter; actual_environment_matches=$true; original_qualification_replacement=$false }
            $receipt.status = 'PASS'
        } catch {
            $receipt.status = 'FAIL'
            $receipt.error = $_.Exception.Message
            throw
        } finally {
            if ($null -ne $collector) {
                try {
                    Set-Content -LiteralPath (Join-Path $casePath 'metrics.stop') -Value 'complete' -Encoding ASCII
                    $collector | Wait-Job -Timeout 10 | Out-Null
                    if ($collector.State -eq 'Running') { $collector | Stop-Job }
                    $collector | Receive-Job 2>&1 | Out-File -LiteralPath (Join-Path $casePath 'collector.log') -Encoding UTF8
                } catch { $receipt.metrics_error = $_.Exception.Message }
                finally { $collector | Remove-Job -Force -ErrorAction SilentlyContinue }
            }
            foreach ($entry in @(Get-ChildItem Env:)) {
                if ($entry.Name -match '^(CYBERSAND_|MEGAFLORA_|ARCHITECTURE_)' -or $entry.Name -in $rendererOverrideNames -or
                    $entry.Name -in @('APPDATA','LOCALAPPDATA','GODOT_SILENCE_ROOT_WARNING')) {
                    [Environment]::SetEnvironmentVariable($entry.Name,$null,'Process')
                }
            }
            foreach ($entry in $savedEnvironment.GetEnumerator()) { [Environment]::SetEnvironmentVariable($entry.Key,$entry.Value,'Process') }
            try { $receipt.source_integrity_after = Check-Inputs $arm }
            catch { $receipt.source_integrity_after = @{ status='FAIL'; error=$_.Exception.Message } }
            if ($receipt.source_integrity_after.status -ne 'PASS') { $receipt.status='FAIL' }
            $receipt.helper_sources_unchanged = $true
            foreach ($file in $index.files_sha256.PSObject.Properties) {
                try {
                    if ((Sha (Join-Path $addon $file.Name)) -ne $file.Value) { $receipt.helper_sources_unchanged=$false; $receipt.status='FAIL' }
                } catch { $receipt.helper_sources_unchanged=$false; $receipt.status='FAIL'; $receipt.helper_integrity_error=$_.Exception.Message }
            }
            if ((Sha $indexPath) -ne $indexSha -or
                (Get-Content -LiteralPath (Join-Path $addon 'SUPPLEMENT.sha256') -Raw -Encoding ASCII).Trim() -ne $indexSha -or
                (Sha $comparisonPath) -ne $campaignRecord.kit_comparison_sha256) {
                $receipt.status='FAIL'; $receipt.index_integrity_error='Add-on or sealed kit index changed.'
            }
            Write-Json $receiptPath $receipt
            $campaignRecord.cases += @{ path=(Split-Path $casePath -Leaf); status=$receipt.status; receipt_sha256=(Sha $receiptPath) }
            Write-Json $campaignPath $campaignRecord
        }
        Require ($receipt.status -eq 'PASS') 'Post-run custody failed.'
        Write-Host ('Completed ' + $item.profile + '; raw frames, native work and configuration: ' + $casePath)
    }
    $campaignRecord.status = 'PASS'
} catch {
    $campaignRecord.status = 'FAIL'
    $campaignRecord.error = $_.Exception.Message
    throw
} finally {
    $campaignRecord.completed_utc = (Get-Date).ToUniversalTime().ToString('o')
    Write-Json $campaignPath $campaignRecord
}
Write-Host ('Complete comparison evidence: ' + $campaign)
