param(
    [string]$PackageRoot = '',
    [switch]$Choose,
    [switch]$VerifyOnly,
    [switch]$PlanOnly,
    [switch]$RequireTitanRTX,
    [ValidateSet('all','coverage','oriented')][string]$Fixture = 'all',
    [Alias('Profile')][ValidateSet('both','paired','rgba')][string]$Presentation = 'both',
    [ValidateRange(10,300)][int]$Seconds = 30,
    [ValidateSet(1,4,6)][int]$Workers = 1,
    [string]$Output = '',
    [switch]$NoMetrics
)
$ErrorActionPreference = 'Stop'
$rendererOverrideNames = @('ANGLE_DEFAULT_PLATFORM','LIBGL_ALWAYS_SOFTWARE','GALLIUM_DRIVER','MESA_LOADER_DRIVER_OVERRIDE')
$expectedNativeSource = '7e7eb82e0294cef0bb77d38a621ee171d1de5427'
$expectedNativeSha = '275aaca6e86d6db783e089e7cc3dd9030db19fa52a0fe38aa4f6834b668ce94e'
$expectedManifest = '160e4b9fae2d0aad281439115c0584db650367240d2cc78a7c460a04694e50ef'
$expectedSource = '8eed45faa2033888e109a1a907e84950cec386f6'
$expectedTree = '9c38075f3ed762ff246de1948956bdb9801c70ed'
$expectedHelperBlob = '349dac2059400c519b05592c852ad199e5d929bb'
$helper = Join-Path $PSScriptRoot 'gameplay_waterlab_probe.gd'

function Assert-Control($Condition, [string]$Message) {
    if (-not $Condition) { throw $Message }
}
function File-Sha([string]$Path) {
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash.ToLowerInvariant()
}
function Write-Receipt([string]$Path, $Value) {
    $Value | ConvertTo-Json -Depth 100 | Set-Content -LiteralPath $Path -Encoding utf8
}
function Json-Text($Value) {
    return ConvertTo-Json -InputObject $Value -Compress -Depth 100
}
function Addon-Integrity($Index, [string]$ExpectedIndexSha) {
    $changed = @()
    foreach ($entry in $Index.files_sha256.PSObject.Properties) {
        Assert-Control ($entry.Name -notmatch '(^/|\\|(^|/)\.\.(/|$)|:)') 'Unsafe add-on path.'
        $path = Join-Path $PSScriptRoot $entry.Name
        if (-not (Test-Path -LiteralPath $path -PathType Leaf) -or (File-Sha $path) -ne $entry.Value) {
            $changed += $entry.Name
        }
    }
    if ((File-Sha (Join-Path $PSScriptRoot 'SUPPLEMENT.json')) -ne $ExpectedIndexSha -or
        (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'SUPPLEMENT.sha256') -Raw).Trim() -ne $ExpectedIndexSha) {
        $changed += 'SUPPLEMENT.json / SUPPLEMENT.sha256'
    }
    return [ordered]@{ status = $(if ($changed.Count -eq 0) {'PASS'} else {'FAIL'}); changed = $changed;
        files = @($Index.files_sha256.PSObject.Properties).Count }
}
function Requested-Environment($Candidate, [bool]$RGBA) {
    $result = [ordered]@{}
    foreach ($entry in $Candidate.environment.PSObject.Properties) {
        Assert-Control ($entry.Name -match '^CYBERSAND_[A-Z0-9_]+$') 'Invalid packaged profile key.'
        $result[$entry.Name] = [string]$entry.Value
    }
    $overrides = [ordered]@{
        CYBERSAND_PALETTE_RGBA_CACHE = $(if ($RGBA) {'1'} else {'0'});
        CYBERSAND_WATER_NEIGHBOUR_REUSE_006A='0'; CYBERSAND_EXACT_MATERIAL_UPLOAD='0';
        CYBERSAND_EXPERIMENTAL_EMISSION_REUSE='0'; CYBERSAND_PALETTE_STATIC_REGION_CACHE='0';
        CYBERSAND_PROFILE_PRESENTATION_BOUNDARIES='0'; CYBERSAND_PALETTE_FULL_HISTORY='0';
        CYBERSAND_PALETTE_CACHE='1'; CYBERSAND_PALETTE_STATIC_REGION_TRACE='0'; CYBERSAND_EMISSION_REUSE_TRACE='0'
    }
    foreach ($entry in $overrides.GetEnumerator()) { $result[$entry.Key] = $entry.Value }
    return $result
}
function Helper-GitBlob([string]$Path) {
    $bytes = [IO.File]::ReadAllBytes($Path)
    $header = [Text.Encoding]::UTF8.GetBytes(('blob ' + $bytes.Length + [char]0))
    $sha1 = [Security.Cryptography.SHA1]::Create()
    try { return ([BitConverter]::ToString($sha1.ComputeHash([byte[]]($header + $bytes)))).Replace('-','').ToLowerInvariant() }
    finally { $sha1.Dispose() }
}
function Is-Compatible([string]$Root) {
    $path = Join-Path $Root 'PACKAGE.json'
    $checksum = Join-Path $Root 'PACKAGE.sha256'
    if (-not (Test-Path -LiteralPath $path -PathType Leaf) -or
        -not (Test-Path -LiteralPath $checksum -PathType Leaf)) { return $false }
    try {
        return ((File-Sha $path) -eq $expectedManifest) -and
            ((Get-Content -LiteralPath $checksum -Raw).Trim() -eq $expectedManifest)
    } catch { return $false }
}
function Verify-Inputs([string]$Root, $Manifest) {
    $changed = @()
    foreach ($entry in $Manifest.files_sha256.PSObject.Properties) {
        $path = Join-Path $Root $entry.Name
        try {
            if (-not (Test-Path -LiteralPath $path -PathType Leaf) -or (File-Sha $path) -ne $entry.Value) {
                $changed += $entry.Name
            }
        } catch { $changed += ($entry.Name + ' [read failed: ' + $_.Exception.Message + ']') }
    }
    return [ordered]@{ status = $(if ($changed.Count -eq 0) {'PASS'} else {'FAIL'});
        files = @($Manifest.files_sha256.PSObject.Properties).Count; changed = $changed }
}
function Clear-ComparisonEnvironment {
    foreach ($entry in @(Get-ChildItem Env:)) {
        if ($entry.Name -match '^(CYBERSAND_|MEGAFLORA_|ARCHITECTURE_)' -or $entry.Name -in $rendererOverrideNames) {
            [Environment]::SetEnvironmentVariable($entry.Name, $null, 'Process')
        }
    }
}
function Read-ActualControl([string]$Directory, [string]$CaseFixture, [bool]$RGBA, $Manifest,
                            [string]$HelperSha, $ExpectedEnvironment) {
    $rawPath = Join-Path $Directory 'gameplay.json'
    $data = Get-Content -LiteralPath $rawPath -Raw | ConvertFrom-Json
    Assert-Control ($data.schema -eq 'cybersand.performance-purge007.gameplay.v1' -and
        $data.ok -eq $true -and @($data.failures).Count -eq 0 -and -not $data.unsupported) 'The actual Water Feel helper reported a failure.'
    Assert-Control ($data.source -eq $expectedSource -and $data.arm -eq 'selected-007' -and
        $data.fixture -eq $CaseFixture -and $data.observer_sha256 -eq $HelperSha) 'Actual fixture/source/helper identity differs.'
    Assert-Control ($data.main_sha256 -eq $Manifest.files_sha256.'godot/scripts/main.gd' -and
        $data.native_sha256 -eq $Manifest.runtime.native.sha256 -and
        $data.engine_file_sha256 -eq $Manifest.engine.'Godot_v4.7-stable_win64.exe'.sha256) 'Actual application/runtime bytes differ.'
    Assert-Control ($data.driver -eq 'opengl3_angle' -and $data.rendering_method -eq 'gl_compatibility' -and
        $data.os -eq 'Windows' -and $data.display -ne 'headless' -and $data.adapter) 'Actual Windows ANGLE/Compatibility renderer is missing.'
    Assert-Control ($data.window_size[0] -eq 1920 -and $data.window_size[1] -eq 1080 -and
        $data.physics_hz -eq 60 -and $data.rectangle_cap -eq 32768 -and $data.max_fps -eq 0 -and
        $data.workers -eq $Workers -and $data.effective_workers -eq $Workers) 'Actual output, native workers, cadence or cap differs.'
    $lab = $data.waterlab_supplement
    $mode = if ($CaseFixture -eq 'waterlab-oriented') {2} else {1}
    Assert-Control ($lab.schema -eq 'cybersand007.water-feel-coverage.v1' -and $lab.installed -eq $true -and
        $lab.expected_mode -eq $mode -and $lab.helper_sha256 -eq $HelperSha -and
        $lab.base_observer_sha256 -eq $Manifest.files_sha256.'godot/mission007/gameplay_probe.gd') 'Water Feel/base-observer receipt differs.'
    foreach ($entry in $ExpectedEnvironment.GetEnumerator()) {
        $actualProperty = $lab.selected_environment.PSObject.Properties[$entry.Key]
        Assert-Control ($null -ne $actualProperty -and [string]$actualProperty.Value -eq [string]$entry.Value) ('Actual effective option differs: ' + $entry.Key)
    }
    Assert-Control ($data.effective_water_options.constructor_scope -eq 'original_water_feel_lab' -and
        $data.effective_water_options.policy_hash -eq $lab.expected_policy_hash -and
        $data.effective_recipe.policy_hash -eq $lab.expected_policy_hash -and
        $data.effective_recipe.recipe_hash -eq $lab.expected_recipe_hash) 'Effective policy still describes a different constructor.'
    $installations = @($lab.installations)
    Assert-Control ($installations.Count -eq 2 -and $installations[0].phase -eq 'initial_apply' -and
        $installations[1].phase -eq 'warmup_reset') 'Both public Apply/reset acknowledgements are required.'
    foreach ($install in $installations) {
        $actual = $install.actual
        Assert-Control ($install.status -eq 'acknowledged' -and $actual.generation -gt $install.previous_generation -and
            $actual.tick -eq 0 -and $actual.snapshot_tick -eq 0 -and $actual.host_paused -eq $true -and
            $actual.paused -eq $true -and $actual.snapshot_paused -eq $true -and
            $actual.snapshot_generation -eq $actual.generation -and $actual.uploaded_generation -eq $actual.generation -and
            $actual.uploaded_revision -eq $actual.revision -and $actual.uploaded_serial -gt $install.previous_uploaded_serial -and
            $actual.policy_hash -eq $lab.expected_policy_hash -and $actual.recipe_hash -eq $lab.expected_recipe_hash -and
            $actual.mode -eq $mode) 'Public native/image/pause/policy acknowledgement differs.'
    }
    Assert-Control ($data.profile -eq $(if ($RGBA) {'waterlab-rgba'} else {'waterlab-paired'}) -and
        $data.physical_acceptance -eq $false -and $data.requested_seconds -eq $Seconds -and
        $data.view_request -eq 'source-default' -and $data.warmup_frames -ge 60 -and
        $data.warmup_simulation_reset_before_timing -eq $true) 'Actual observation scope or excluded warmup differs.'
    Assert-Control ($data.initial.worker_failed -eq $false -and $data.final.worker_failed -eq $false) 'Native worker failure was recorded.'
    Assert-Control ($data.engine -eq '4.7-stable (official)' -and
        $data.engine_details.hash -eq '5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88') 'Actual pinned engine identity differs.'
    foreach ($pair in @(@('profiles_source_sha256','water_experiment_profiles.gd'),
        @('scenario_source_sha256','water_feel_scenarios.gd'),@('panel_source_sha256','water_experiment_panel.gd'))) {
        $sourceKey = 'godot/scripts/' + $pair[1]
        Assert-Control ($lab.($pair[0]) -eq $Manifest.files_sha256.PSObject.Properties[$sourceKey].Value) 'Original public control source differs.'
    }
    $recipe = $data.recipe
    $policy = $recipe.policy
    Assert-Control ($recipe.kind -eq 'original_water_feel_lab' -and $recipe.scenario -eq 'fast-dump' -and
        $recipe.seed -eq 441 -and (Json-Text $data.effective_recipe) -ceq (Json-Text $recipe) -and
        $policy.scenario_id -eq 'fast-dump' -and $policy.seed -eq 441 -and $policy.mass_bits -eq 5 -and
        $policy.coherence_ticks -eq 7 -and $policy.interface_mode -eq $(if ($mode -eq 2) {'oriented'} else {'coverage'}) -and
        $recipe.policy_hash -match '^[0-9a-f]{64}$' -and $recipe.recipe_hash -match '^[0-9a-f]{64}$' -and
        $recipe.policy_hash -eq $lab.expected_policy_hash -and $recipe.recipe_hash -eq $lab.expected_recipe_hash) 'Original Water Feel policy/recipe differs.'
    Assert-Control ((Json-Text $data.effective_water_options.policy) -ceq (Json-Text $policy) -and
        $data.effective_water_options.ordinary_workbench_bootstrap_replaced -eq $true -and
        $null -ne $data.bootstrap_workbench_water_options -and $null -ne $data.bootstrap_effective_recipe) 'Bootstrap replacement evidence is missing.'
    foreach ($actual in @($installations[0].actual,$installations[1].actual,$data.waterlab_before,$data.waterlab_after)) {
        Assert-Control ($actual.water_active -eq $true -and
            (Json-Text $actual.policy) -ceq (Json-Text $policy) -and
            $actual.policy_hash -eq $lab.expected_policy_hash -and $actual.recipe_hash -eq $lab.expected_recipe_hash -and
            $actual.mode -eq $mode -and $actual.logical_view[0] -eq 480 -and $actual.logical_view[1] -eq 270 -and
            $actual.world_extent[0] -eq 1024 -and $actual.world_extent[1] -eq 1024 -and
            $actual.camera[0] -eq 0 -and $actual.camera[1] -eq 0 -and $actual.camera_follow -eq $false -and
            $actual.pending_apply -eq $false -and $actual.panel_visible -eq $false) 'Actual Water Feel World, camera or public control state differs.'
    }
    foreach ($install in $installations) {
        $actual = $install.actual
        Assert-Control ($actual.bench_busy -eq $false -and $actual.bench_applied_empty -eq $false -and
            (Json-Text $actual.pending_microscenario_apply) -ceq '{}' -and
            (Json-Text $actual.pending_water_apply) -ceq '{}' -and
            $actual.native_paint_state.busy -eq $false -and $actual.native_paint_state.receipt_ready -eq $false -and
            $actual.native_paint_state.legacy_busy -eq $false) 'Public owner/reset lifecycle did not become quiescent.'
    }
    Assert-Control ($installations[1].previous_generation -eq $installations[0].actual.generation) 'Unexpected replacement between controlled installations.'
    foreach ($actual in @($data.waterlab_before,$data.waterlab_after)) {
        Assert-Control ($actual.generation -eq $installations[1].actual.generation -and
            $actual.snapshot_generation -eq $actual.generation -and $actual.uploaded_generation -eq $actual.generation) 'Timed Water Feel generation differs.'
    }
    foreach ($upload in @($data.timed_upload_calls)) {
        Assert-Control ($upload.end_usec - $upload.start_usec -eq $upload.elapsed_usec -and
            $upload.elapsed_usec -ge 0 -and $upload.accepted -eq $true) 'A timed publication was refused or its CPU timing is invalid.'
    }
    Assert-Control ($data.initial.tick -eq 0 -and $data.final.tick -gt 0 -and
        $data.initial.generation -eq $data.final.generation -and
        $data.initial.generation -eq $installations[1].actual.generation) 'Timed native work did not stay in the reset World.'
    foreach ($context in @($data.presentation_before, $data.presentation_after)) {
        Assert-Control ($context.water_presentation_mode -eq $mode -and
            $context.logical_view[0] -eq 480 -and $context.logical_view[1] -eq 270 -and
            $context.camera_origin[0] -eq 0 -and $context.camera_origin[1] -eq 0 -and
            $context._palette_cache_requested -eq $true -and
            $context.palette_cache.rgba_payload_requested -eq $RGBA) 'Actual coverage mode, camera or cache request differs.'
        if ($RGBA) {
            Assert-Control ($context.palette_cache.active -eq $true -and
                $context.palette_cache.rgba_payload_active -eq $true -and
                $context.palette_cache.rgba_writer_source_bound -eq $true) 'Requested compact RGBA writer did not activate with its source proof.'
        } else {
            Assert-Control ($context.palette_cache.rgba_payload_active -eq $false) 'Paired control used compact RGBA.'
        }
    }
    $frames = @($data.frames)
    Assert-Control ($frames.Count -ge 2) 'Incomplete raw draw population.'
    for ($index = 0; $index -lt $frames.Count; $index++) {
        $frame = $frames[$index]
        Assert-Control (($frame.interval_usec -is [int] -or $frame.interval_usec -is [long]) -and $frame.interval_usec -gt 0 -and $frame.uploaded_generation -eq $data.initial.generation) 'Invalid natural frame interval/world.'
        if ($index -gt 0) {
            $previous = $frames[$index - 1]
            Assert-Control ($frame.timestamp_usec - $previous.timestamp_usec -eq $frame.interval_usec -and
                $frame.drawn_frame - $previous.drawn_frame -eq 1 -and $frame.native_tick -ge $previous.native_tick) 'Draw population is incomplete or unordered.'
        }
    }
    $intervals = @($frames | ForEach-Object { [double]$_.interval_usec / 1000.0 } | Sort-Object)
    $total = ($intervals | Measure-Object -Sum).Sum
    Assert-Control ($total -ge $Seconds * 800.0) 'Recorded draw population ended early.'
    foreach ($label in @('before','after')) {
        $image = $data.$label
        Assert-Control ($image.file -eq ($label + '.png') -and $image.size[0] -eq 1920 -and $image.size[1] -eq 1080 -and
            (File-Sha (Join-Path $Directory $image.file)) -eq $image.sha256) 'Actual framebuffer evidence differs.'
    }
    return [ordered]@{
        schema = 'cybersand007.physical-comparison-supplement.v1';
        status = 'recorded'; validation = 'Helper authority assertions and owner-launcher readback passed; full independent Python reader remains separate';
        base_package = $baseIdentity; helper_sources_sha256 = $sourceHashes;
        requested_environment = $ExpectedEnvironment; effective_environment = $lab.selected_environment;
        fixture = [ordered]@{ name = $CaseFixture; policy_hash = $lab.expected_policy_hash; recipe_hash = $lab.expected_recipe_hash;
            mode = $mode; logical_view = $data.presentation_after.logical_view; camera = $data.presentation_after.camera_origin };
        profile = $(if ($RGBA) {'waterlab-rgba'} else {'waterlab-paired'});
        raw_path = 'gameplay.json'; raw_sha256 = (File-Sha $rawPath);
        frames = $frames.Count; mean_draw_callback_fps = 1000.0 * $frames.Count / $total;
        mean_frame_ms = $total / $frames.Count;
        p50_frame_ms = ($intervals[[Math]::Floor(($intervals.Count - 1) / 2)] + $intervals[[Math]::Floor($intervals.Count / 2)]) / 2.0;
        p95_frame_ms = $intervals[[Math]::Ceiling($intervals.Count * 0.95) - 1];
        p99_frame_ms = $intervals[[Math]::Ceiling($intervals.Count * 0.99) - 1];
        worst_frame_ms = $intervals[-1]; native_ticks = $data.final.tick; requested_workers = $Workers; effective_workers = $data.effective_workers;
        adapter = $data.adapter; driver = $data.driver;
        hardware = [ordered]@{ actual_adapter = $data.adapter;
            titan_rtx = ([string]$data.adapter -match '(?i)\bTITAN\s+RTX\b');
            known_software_adapter = ([string]$data.adapter -match '(?i)(Microsoft Basic Render Driver|\bWARP\b|SwiftShader|llvmpipe|softpipe|Software Rasterizer)');
            require_titan_rtx = [bool]$RequireTitanRTX; physical_acceptance = $false };
        observer_arm = $data.arm; package_arm = $Manifest.arm;
        cache_before = $data.presentation_before.palette_cache; cache_after = $data.presentation_after.palette_cache;
        metric_scope = 'Complete natural post-draw callback intervals; no scanout or GPU-execution measurement; startup and the original warmup excluded';
        physical_acceptance = $false; original_gate_acceptance = $false; merge_authorized = $false
    }
}

$indexPath = Join-Path $PSScriptRoot 'SUPPLEMENT.json'
$indexSha = (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'SUPPLEMENT.sha256') -Raw).Trim()
Assert-Control ((File-Sha $indexPath) -eq $indexSha) 'Add-on manifest differs.'
$addonIndex = Get-Content -LiteralPath $indexPath -Raw | ConvertFrom-Json
Assert-Control ($addonIndex.schema -eq 'cybersand007.waterlab-owner-addon.v1' -and
    $addonIndex.package.manifest_sha256 -eq $expectedManifest -and
    $addonIndex.package.source_commit -eq $expectedSource) 'Wrong add-on/package binding.'
$addonBefore = Addon-Integrity $addonIndex $indexSha
Assert-Control ($addonBefore.status -eq 'PASS') 'An add-on source input changed.'
Assert-Control (Test-Path -LiteralPath $helper -PathType Leaf) 'The exact additive helper is missing.'
Assert-Control ((Helper-GitBlob $helper) -eq $expectedHelperBlob) 'The Water Feel helper bytes differ from the reviewed source.'
if (-not $PackageRoot) {
    $parent = Split-Path $PSScriptRoot -Parent
    $candidates = @($parent)
    $candidates += @(Get-ChildItem -LiteralPath $parent -Directory | ForEach-Object { $_.FullName })
    $compatibleRoots = @($candidates | Select-Object -Unique | Where-Object { Is-Compatible $_ })
    if ($compatibleRoots.Count -eq 1) { $PackageRoot = $compatibleRoots[0] }
    else {
        Add-Type -AssemblyName System.Windows.Forms
        $picker = New-Object System.Windows.Forms.FolderBrowserDialog
        $picker.Description = 'Choose the Workbench WaterLab Candidate portable folder containing 000PLAY.bat (standalone ZIP e737eadc...).'
        $picker.ShowNewFolderButton = $false
        try {
            if ($picker.ShowDialog() -ne [Windows.Forms.DialogResult]::OK) { throw 'No evaluator folder was selected.' }
            $PackageRoot = $picker.SelectedPath
        } finally { $picker.Dispose() }
    }
}
$PackageRoot = [IO.Path]::GetFullPath($PackageRoot)
Assert-Control (Is-Compatible $PackageRoot) 'This add-on requires the exact Workbench WaterLab Candidate with PACKAGE.json SHA160e4b9f...; older evaluators and Kit004 have separate manifests.'
$manifest = Get-Content -LiteralPath (Join-Path $PackageRoot 'PACKAGE.json') -Raw | ConvertFrom-Json
Assert-Control ($manifest.source_commit -eq $expectedSource -and $manifest.source_tree -eq $expectedTree -and
    $manifest.arm -eq 'water-transition-007' -and $manifest.merge_authorized -eq $false -and
    $manifest.physical_gpu_acceptance -eq $false -and -not $manifest.bundle_engine_relative) 'Experimental standalone package identity differs.'
Assert-Control ($manifest.runtime.native.original_compiled_source -eq $expectedNativeSource -and
    $manifest.runtime.native.sha256 -eq $expectedNativeSha -and
    $manifest.runtime.native.explicit_producer_overlay.complete_scope_equivalent -eq $true -and
    $manifest.runtime.native.explicit_producer_overlay.complete_scope_input_count -eq 163) 'Genuine fresh native runtime or complete input custody differs.'
$before = Verify-Inputs $PackageRoot $manifest
Assert-Control ($before.status -eq 'PASS' -and $before.files -eq 1955) 'A delivered immutable input changed. Re-extract the exact standalone evaluator.'
if ($VerifyOnly) {
    Write-Host 'Exact standalone package and all add-on helper hashes match; no application executed.'
    exit 0
}
if ($Choose) {
    $menu = @(
        @{fixture='all';presentation='both';label='Both Water Feel modes, paired and RGBA'},
        @{fixture='coverage';presentation='both';label='Coverage mode: paired versus RGBA'},
        @{fixture='oriented';presentation='both';label='Oriented mode: paired versus RGBA'},
        @{fixture='coverage';presentation='paired';label='Coverage, paired only'},
        @{fixture='coverage';presentation='rgba';label='Coverage, RGBA only'},
        @{fixture='oriented';presentation='paired';label='Oriented, paired only'},
        @{fixture='oriented';presentation='rgba';label='Oriented, RGBA only'}
    )
    for ($i=0; $i -lt $menu.Count; $i++) { Write-Host ('{0}: {1}' -f ($i+1),$menu[$i].label) }
    $number = 0
    Assert-Control ([int]::TryParse((Read-Host 'Choose a benchmark comparison'),[ref]$number) -and
        $number -ge 1 -and $number -le $menu.Count) 'Unknown comparison choice.'
    $Fixture = $menu[$number-1].fixture; $Presentation = $menu[$number-1].presentation
}
if (-not $Output) { $Output = Join-Path $PSScriptRoot ('results\' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff')) }
$Output = [IO.Path]::GetFullPath($Output)
Assert-Control (-not (Test-Path -LiteralPath $Output)) 'Preserve existing results; choose a new output folder.'
New-Item -ItemType Directory -Path $Output | Out-Null
$profilesRoot = $Output + '-profiles'
Assert-Control (-not (Test-Path -LiteralPath $profilesRoot)) 'Fresh user profiles are required.'
New-Item -ItemType Directory -Path $profilesRoot | Out-Null
$baseIdentity = [ordered]@{ arm = $manifest.arm; source_commit = $manifest.source_commit; source_tree = $manifest.source_tree;
    manifest_sha256 = $expectedManifest; immutable_files = 1955;
    native_compiled_source = $manifest.runtime.native.original_compiled_source;
    native_sha256 = $manifest.runtime.native.sha256;
    complete_native_inputs = $manifest.runtime.native.explicit_producer_overlay.complete_scope_input_count;
    engine_sha256 = $manifest.engine.'Godot_v4.7-stable_win64.exe'.sha256;
    rapier_compiled_source = $manifest.runtime.rapier.original_compiled_source;
    rapier_sha256 = $manifest.runtime.rapier.sha256;
    archive_sha256 = 'e737eadc28ec42373fb333511e13c1713294f30eb83f3328467d0e0f751c18cd' }
$sourceHashes = [ordered]@{ helper = (File-Sha $helper); owner_launcher = (File-Sha $PSCommandPath);
    packaged_observer = $manifest.files_sha256.'godot/mission007/gameplay_probe.gd'; helper_git_blob = $expectedHelperBlob }
$report = [ordered]@{ schema = 'cybersand007.physical-comparison-supplement.v1'; status = 'running';
    base_package = $baseIdentity; helper_sources_sha256 = $sourceHashes; source_integrity_before = $before;
    requested_seconds = $Seconds; workers = $Workers; cases = @();
    physical_acceptance = $false; original_gate_acceptance = $false; merge_authorized = $false;
    scope = 'Additive original Water Feel coverage/oriented controls; ordinary PressureFlow mode0 is a different workload' }
$profiles = Get-Content -LiteralPath (Join-Path $PackageRoot 'profiles.json') -Raw | ConvertFrom-Json
$candidate = @($profiles | Where-Object { $_.name -eq 'candidate' })
Assert-Control ($candidate.Count -eq 1) 'Unique packaged candidate profile is required.'
$allCases = @(@{fixture='coverage';rgba=$false}, @{fixture='coverage';rgba=$true},
              @{fixture='oriented';rgba=$true}, @{fixture='oriented';rgba=$false})
$selectedCases = @($allCases | Where-Object {
    ($Fixture -eq 'all' -or $_.fixture -eq $Fixture) -and
    ($Presentation -eq 'both' -or ($Presentation -eq 'rgba' -and $_.rgba) -or ($Presentation -eq 'paired' -and -not $_.rgba))
})
$report.addon_manifest_sha256 = $indexSha
$report.addon_integrity_before = $addonBefore
$report.observer_arm = 'selected-007'
$report.observer_arm_scope = 'Historical supplemental observer label retained for the unchanged strict reader; base_package records the actual delivered arm.'
$report.plan = @($selectedCases | ForEach-Object {
    [ordered]@{ fixture = ('waterlab-' + $_.fixture); rgba = [bool]$_.rgba;
        requested_environment = (Requested-Environment $candidate[0] ([bool]$_.rgba));
        view = 'source-default'; workers = $Workers; seconds = $Seconds;
        rendering_method = 'gl_compatibility'; rendering_driver = 'opengl3_angle'; resolution = @(1920,1080) }
})
if ($PlanOnly) {
    $report.status = 'planned'; $report.application_executed = $false
    $report.source_integrity_after = Verify-Inputs $PackageRoot $manifest
    $report.source_integrity_after.manifest_identity_unchanged = Is-Compatible $PackageRoot
    if (-not $report.source_integrity_after.manifest_identity_unchanged) { $report.source_integrity_after.status = 'FAIL' }
    $report.addon_integrity_after = Addon-Integrity $addonIndex $indexSha
    Assert-Control ($report.source_integrity_after.status -eq 'PASS' -and $report.addon_integrity_after.status -eq 'PASS') 'Plan source integrity changed.'
    Write-Receipt (Join-Path $Output 'comparison.json') $report
    Write-Host ('Verified plan only; no application executed: ' + $Output)
    exit 0
}
$savedEnvironment = [Environment]::GetEnvironmentVariables('Process')
$imported = $false
$exitCode = 1
try {
    Write-Host 'CyberSand Water Feel comparison | Experimental / Draft / HOLD'
    Write-Host ('Using exact standalone Workbench WaterLab Candidate: ' + $PackageRoot)
    Write-Host 'Actual coverage/oriented Apply and reset; source-default view; paired and compact RGBA choices.'
    $hostIdentity = [ordered]@{ timestamp_utc = (Get-Date).ToUniversalTime().ToString('o');
        os = [Environment]::OSVersion.VersionString; processor_count = [Environment]::ProcessorCount;
        source = $expectedSource; physical_acceptance = $false }
    try {
        $hostIdentity.cpu = @(Get-CimInstance Win32_Processor | Select-Object Name, NumberOfCores, NumberOfLogicalProcessors)
        $hostIdentity.gpu = @(Get-CimInstance Win32_VideoController | Select-Object Name, DriverVersion, AdapterRAM)
    } catch { $hostIdentity.utilization_inventory_error = $_.Exception.Message }
    Write-Receipt (Join-Path $Output 'host.json') $hostIdentity
    $index = 0
    foreach ($case in $selectedCases) {
        $index++
        $name = 'waterlab-' + $case.fixture
        $rgba = [bool]$case.rgba
        $profileName = if ($rgba) {'waterlab-rgba'} else {'waterlab-paired'}
        $label = '{0:00}-{1}-{2}' -f $index, $name, $(if ($rgba) {'rgba'} else {'paired'})
        $directory = Join-Path $Output $label
        New-Item -ItemType Directory -Path $directory | Out-Null
        Clear-ComparisonEnvironment
        $requested = Requested-Environment $candidate[0] $rgba
        foreach ($entry in $requested.GetEnumerator()) {
            [Environment]::SetEnvironmentVariable($entry.Key, [string]$entry.Value, 'Process')
        }
        $expected = [ordered]@{}
        foreach ($key in @('CYBERSAND_PALETTE_RGBA_CACHE','CYBERSAND_VAPOUR_SEED_SCAN',
            'CYBERSAND_RENDER_PADDED_COPY','CYBERSAND_PROFILE_PRESENTATION_BOUNDARIES',
            'CYBERSAND_WATER_NEIGHBOUR_REUSE_006A','CYBERSAND_EXACT_MATERIAL_UPLOAD',
            'CYBERSAND_EXPERIMENTAL_EMISSION_REUSE','CYBERSAND_NATIVE_OWNER_POLICY',
            'CYBERSAND_NATIVE_CADENCE_MODE','CYBERSAND_NATIVE_STEP_QUIESCENCE','CYBERSAND_NATIVE_STEP_STATUS',
            'CYBERSAND_PALETTE_CACHE','CYBERSAND_PALETTE_MATERIAL_DOMAIN',
            'CYBERSAND_PALETTE_STATIC_REGION_CACHE','CYBERSAND_PALETTE_FULL_HISTORY')) {
            $expected[$key] = [string][Environment]::GetEnvironmentVariable($key, 'Process')
        }
        $env:CYBERSAND_SOURCE_REVISION = $expectedSource
        $env:CYBERSAND_007_ARM = 'selected-007'; $env:CYBERSAND_007_PROFILE = $profileName
        $env:CYBERSAND_007_FIXTURE = $name; $env:CYBERSAND_007_VIEW = 'source-default'
        $env:CYBERSAND_007_SECONDS = [string]$Seconds; $env:CYBERSAND_007_WORKERS = [string]$Workers
        $env:CYBERSAND_007_OUTPUT = $directory; $env:GODOT_SILENCE_ROOT_WARNING = '1'
        $env:APPDATA = Join-Path $profilesRoot ($label + '\AppData')
        $env:LOCALAPPDATA = Join-Path $profilesRoot ($label + '\LocalAppData')
        New-Item -ItemType Directory -Force -Path $env:APPDATA, $env:LOCALAPPDATA | Out-Null
        $row = [ordered]@{ case = $label; status = 'failed'; base_package = $baseIdentity;
            helper_sources_sha256 = $sourceHashes; requested_environment = $expected; launched_environment = $requested;
            removed_inherited_renderer_override_names = @($savedEnvironment.Keys | Where-Object { $_ -in $rendererOverrideNames });
            launched_renderer_override_values = [ordered]@{} }
        foreach ($key in $rendererOverrideNames) {
            $row.launched_renderer_override_values[$key] = [string][Environment]::GetEnvironmentVariable($key, 'Process')
        }
        Write-Receipt (Join-Path $directory 'configuration.json') $row
        $collector = $null
        try {
            Write-Host ('Observing ' + $name + ' / ' + $profileName + ' for ' + $Seconds + ' seconds after warmup.')
            $engine = Join-Path $PackageRoot 'Godot_v4.7-stable_win64_console.exe'
            if (-not $imported) {
                $importLog = Join-Path $directory 'import.log'
                & $engine --headless --editor --path (Join-Path $PackageRoot 'godot') --import --quit 2>&1 |
                    Out-File -LiteralPath $importLog -Encoding UTF8
                Assert-Control ($LASTEXITCODE -eq 0 -and -not
                    (Select-String -LiteralPath $importLog -Pattern '^\s*(SCRIPT ERROR:|ERROR:|FATAL:)' -Quiet)) 'Project import failed; retain the full log.'
                $row.import = [ordered]@{ outside_measurement = $true; log_sha256 = (File-Sha $importLog);
                    ordinary_smoke_reexecuted = $false }
                $imported = $true
            }
            if (-not $NoMetrics) {
                try { $collector = Start-Job -FilePath (Join-Path $PackageRoot 'collect_windows_metrics.ps1') -ArgumentList $directory }
                catch { $row.metrics_start_error = $_.Exception.Message }
            }
            $engine = Join-Path $PackageRoot 'Godot_v4.7-stable_win64_console.exe'
            $arguments = @('--audio-driver','Dummy','--path',(Join-Path $PackageRoot 'godot'),
                '--rendering-method','gl_compatibility','--rendering-driver','opengl3_angle',
                '--resolution','1920x1080','--script',$helper,'--','--workbench')
            $began = [Diagnostics.Stopwatch]::StartNew()
            & $engine @arguments 2>&1 | Tee-Object -FilePath (Join-Path $directory 'process.log')
            $applicationExit = $LASTEXITCODE
            $began.Stop()
            $row.process = [ordered]@{ exit_code = $applicationExit; elapsed_seconds = $began.Elapsed.TotalSeconds;
                command = @($engine) + $arguments; outer_watchdog = 'none in owner launcher; original helper acknowledgement limits remain' }
            Assert-Control ($applicationExit -eq 0) 'Water Feel process failed.'
            Assert-Control (-not (Select-String -LiteralPath (Join-Path $directory 'process.log') -Pattern '^\s*(SCRIPT ERROR:|ERROR:|FATAL:)' -Quiet)) 'Godot reported an error; retain its full log.'
            $summary = Read-ActualControl $directory $name $rgba $manifest $sourceHashes.helper $expected
            foreach ($entry in $summary.GetEnumerator()) { $row[$entry.Key] = $entry.Value }
            $row.hardware.classification = if ($row.hardware.known_software_adapter) {'software'} elseif ($row.hardware.titan_rtx) {'owner-target-adapter'} else {'off-target-adapter'}
            if ($RequireTitanRTX) {
                Assert-Control ($row.hardware.titan_rtx -and -not $row.hardware.known_software_adapter) 'The requested TITAN RTX adapter was not used; retain this off-target result.'
            }
            Write-Receipt (Join-Path $directory 'summary.json') $row
            Write-Host ('Draw callback FPS {0:F2}; p95 {1:F2} ms; p99 {2:F2} ms; native ticks {3}; adapter {4}' -f
                $row.mean_draw_callback_fps, $row.p95_frame_ms, $row.p99_frame_ms, $row.native_ticks, $row.adapter)
        } catch { $row.status = 'failed'; $row.error = $_.Exception.Message; Write-Host $row.error -ForegroundColor Red }
        finally {
            if ($collector) {
                Set-Content -LiteralPath (Join-Path $directory 'metrics.stop') -Value 'complete' -Encoding ascii
                try {
                    $collector | Wait-Job -Timeout 10 | Out-Null
                    if ($collector.State -eq 'Running') { $collector | Stop-Job }
                    $collector | Receive-Job 2>&1 | Out-File -LiteralPath (Join-Path $directory 'collector.log') -Encoding utf8
                } catch { $row.metrics_error = $_.Exception.Message }
                finally { $collector | Remove-Job -Force -ErrorAction SilentlyContinue }
            }
        }
        Write-Receipt (Join-Path $directory 'summary.json') $row
        $report.cases += ,$row
        Write-Receipt (Join-Path $Output 'comparison.json') $report
    }
    $failed = @($report.cases | Where-Object { $_.status -ne 'recorded' })
    Assert-Control ($report.cases.Count -eq $selectedCases.Count -and $failed.Count -eq 0) 'One or more actual controls failed; complete raw evidence has been retained.'
    foreach ($name in @('waterlab-coverage','waterlab-oriented')) {
        $pair = @($report.cases | Where-Object { $_.fixture.name -eq $name })
        if ($pair.Count -eq 2) {
            Assert-Control ($pair[0].fixture.policy_hash -eq $pair[1].fixture.policy_hash -and
                $pair[0].fixture.recipe_hash -eq $pair[1].fixture.recipe_hash) 'Matched paired/RGBA policy or recipe differs.'
        }
    }
    $report.status = 'recorded'
    $exitCode = 0
} catch { $report.status = 'failed'; $report.error = $_.Exception.Message; Write-Host $report.error -ForegroundColor Red }
finally {
    $after = Verify-Inputs $PackageRoot $manifest
    $after.manifest_identity_unchanged = Is-Compatible $PackageRoot
    if (-not $after.manifest_identity_unchanged) { $after.status = 'FAIL' }
    $report.source_integrity_after = $after
    $report.addon_integrity_after = Addon-Integrity $addonIndex $indexSha
    if ($report.addon_integrity_after.status -ne 'PASS') {
        $report.status = 'failed'; $report.integrity_error = 'An additive helper changed.'; $exitCode = 1
    }
    $report.helper_integrity_after = [ordered]@{ helper_sha256 = ''; helper_git_blob = ''; owner_launcher_sha256 = '' }
    try {
        $report.helper_integrity_after.helper_sha256 = File-Sha $helper
        $report.helper_integrity_after.helper_git_blob = Helper-GitBlob $helper
        $report.helper_integrity_after.owner_launcher_sha256 = File-Sha $PSCommandPath
    } catch { $report.helper_integrity_after.error = $_.Exception.Message }
    if ($after.status -ne 'PASS' -or $report.helper_integrity_after.helper_sha256 -ne $sourceHashes.helper -or
        $report.helper_integrity_after.helper_git_blob -ne $expectedHelperBlob -or
        $report.helper_integrity_after.owner_launcher_sha256 -ne $sourceHashes.owner_launcher) {
        $report.status = 'failed'; $report.integrity_error = 'A source input changed during observation.'; $exitCode = 1
    }
    Write-Receipt (Join-Path $Output 'comparison.json') $report
    Clear-ComparisonEnvironment
    foreach ($key in @('APPDATA','LOCALAPPDATA','GODOT_SILENCE_ROOT_WARNING')) {
        [Environment]::SetEnvironmentVariable($key, $null, 'Process')
    }
    foreach ($key in $savedEnvironment.Keys) {
        if ([string]$key -match '^(CYBERSAND_|MEGAFLORA_|ARCHITECTURE_|APPDATA$|LOCALAPPDATA$|GODOT_SILENCE_ROOT_WARNING$)' -or $key -in $rendererOverrideNames) {
            [Environment]::SetEnvironmentVariable([string]$key, [string]$savedEnvironment[$key], 'Process')
        }
    }
    Write-Host ('Complete raw results: ' + $Output)
    Write-Host 'The fixture records actual gameplay observations. Original qualification and owner admission remain separate.'
}
exit $exitCode
