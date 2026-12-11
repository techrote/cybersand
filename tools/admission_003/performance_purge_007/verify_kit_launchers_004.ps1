param([Parameter(Mandatory=$true)][string]$Kit,[Parameter(Mandatory=$true)][string]$Output)
$ErrorActionPreference='Stop'
$root=[IO.Path]::GetFullPath($Kit)
$index=Get-Content (Join-Path $root 'COMPARISON.json') -Raw | ConvertFrom-Json
$rows=@()
foreach($arm in $index.arms) {
    $armRoot=Join-Path $root $arm.path
    $manifest=Get-Content (Join-Path $armRoot 'PACKAGE.json') -Raw | ConvertFrom-Json
    $profiles=Get-Content (Join-Path $armRoot 'profiles.json') -Raw | ConvertFrom-Json
    if(@($profiles | Where-Object {$_.name -eq $manifest.default_profile}).Count -ne 1) { throw 'Default profile is absent or ambiguous' }
    $names=@()
    foreach($profile in $profiles) {
        if($profile -is [array] -or $profile.name -notmatch '^[a-z0-9-]+$') { throw 'Nested or invalid profile' }
        if($profile.name -in $names) { throw 'Duplicate profile' }
        $names+=$profile.name
        $keys=@()
        foreach($property in $profile.environment.PSObject.Properties) {
            if($property.Name -notmatch '^CYBERSAND_[A-Z0-9_]+$' -or $property.Value -isnot [string]) { throw 'Invalid profile environment mapping' }
            $keys+=$property.Name
        }
        $rows+=[ordered]@{arm=$arm.name;profile=$profile.name;environment=$profile.environment;environment_keys=$keys;status='PASS'}
    }
    foreach($name in @('Launch.ps1','collect_windows_metrics.ps1')) {
        $tokens=$null;$errors=$null
        [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $armRoot $name),[ref]$tokens,[ref]$errors) | Out-Null
        if($errors.Count) { throw ('PowerShell parse failure: '+$arm.name+'/'+$name) }
    }
}
foreach($name in @('Compare.ps1','Collect-Results.ps1')) {
    $tokens=$null;$errors=$null
    [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $root $name),[ref]$tokens,[ref]$errors) | Out-Null
    if($errors.Count) { throw ('PowerShell parse failure: '+$name) }
}
$record=[ordered]@{schema='cybersand007.kit004.ps5-profiles.v1';status='PASS';powershell_version=$PSVersionTable.PSVersion.ToString();profiles=$rows;application_execution=$false;physical_acceptance=$false;merge_authorized=$false}
$record | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath $Output -Encoding utf8
Write-Host ('KIT004_PS5_PROFILES PASS '+$rows.Count)
