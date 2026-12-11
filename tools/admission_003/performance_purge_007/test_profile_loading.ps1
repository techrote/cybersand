param(
    [Parameter(Mandatory=$true)][string]$Profiles,
    [Parameter(Mandatory=$true)][string]$ResolvedRequest,
    [Parameter(Mandatory=$true)][string]$Output
)
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -ne 5) { throw 'The causal control requires the actual Windows PowerShell 5 launcher runtime.' }
$original = @(Get-Content -LiteralPath $Profiles -Raw | ConvertFrom-Json)
$originalSelected = @($original | Where-Object { $_.name -eq 'candidate' })
$originalNames = @($originalSelected[0].environment.PSObject.Properties | ForEach-Object { $_.Name })
$originalRejected = @($originalNames | Where-Object { $_ -notmatch '^CYBERSAND_[A-Z0-9_]+$' })
$fixed = Get-Content -LiteralPath $Profiles -Raw | ConvertFrom-Json
$request = Get-Content -LiteralPath $ResolvedRequest -Raw | ConvertFrom-Json
$arm = @($request.arms | Where-Object { $_.name -eq 'selected-007' })
if ($arm.Count -ne 1) { throw 'No unique selected source in original resolved request.' }
$expected = @{}
$expected['literal'] = $arm[0].literal_environment
foreach ($profile in $arm[0].profiles) { $expected[$profile.name] = $profile.environment }
if ($fixed.Count -ne $expected.Count -or $fixed.Count -ne 10) { throw 'Declared profile population differs.' }
$checks = @()
foreach ($profile in $fixed) {
    if (-not $expected.ContainsKey([string]$profile.name)) { throw 'Unexpected profile identity.' }
    $selected = @($fixed | Where-Object { $_.name -eq $profile.name })
    if ($selected.Count -ne 1) { throw 'Corrected lookup is ambiguous.' }
    $actualNames = @($selected[0].environment.PSObject.Properties | ForEach-Object { $_.Name } | Sort-Object)
    $expectedNames = @($expected[$profile.name].PSObject.Properties | ForEach-Object { $_.Name } | Sort-Object)
    if (($actualNames -join '|') -cne ($expectedNames -join '|')) { throw 'Environment property inventory differs.' }
    foreach ($entry in $selected[0].environment.PSObject.Properties) {
        if ($entry.Name -notmatch '^CYBERSAND_[A-Z0-9_]+$') { throw 'Corrected profile still exposes a non-environment property.' }
        if ([string]$entry.Value -cne [string]$expected[$profile.name].($entry.Name)) { throw 'Effective profile value differs from original resolved request.' }
    }
    $checks += [ordered]@{ profile=$profile.name; count=$actualNames.Count; names=$actualNames; status='PASS' }
}
$receipt = [ordered]@{
    schema='cybersand.windows-recovery.profile-loader-control.v1'
    powershell_version=$PSVersionTable.PSVersion.ToString()
    source=$arm[0].source
    original_outer_count=$original.Count
    original_first_type=$original[0].GetType().FullName
    original_environment_type=$originalSelected[0].environment.GetType().FullName
    original_selected_count=$originalSelected.Count
    original_exposed_environment_properties=$originalNames
    original_invalid_properties=$originalRejected
    original_failure_reproduced=($originalRejected.Count -gt 0)
    corrected_count=$fixed.Count
    corrected_profile_checks=$checks
    profiles_sha256=(Get-FileHash -LiteralPath $Profiles -Algorithm SHA256).Hash.ToLowerInvariant()
    resolved_request_sha256=(Get-FileHash -LiteralPath $ResolvedRequest -Algorithm SHA256).Hash.ToLowerInvariant()
    environment_values_preserved=$true
    merge_authorized=$false
    physical_acceptance=$false
}
$receipt | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $Output -Encoding utf8
$receipt | ConvertTo-Json -Depth 10 | Write-Host
if ($originalRejected.Count -eq 0) { throw 'Original failure did not reproduce; do not claim the hypothesis established.' }
