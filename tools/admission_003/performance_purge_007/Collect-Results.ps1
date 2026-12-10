param()
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$comparisonPath = Join-Path $root 'COMPARISON.json'
$comparisonSha = (Get-Content (Join-Path $root 'COMPARISON.sha256') -Raw).Trim()
if ((Get-FileHash $comparisonPath -Algorithm SHA256).Hash.ToLowerInvariant() -ne $comparisonSha) { throw 'Comparison index changed.' }
$comparison = Get-Content $comparisonPath -Raw | ConvertFrom-Json
$stamp = (Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + [guid]::NewGuid().ToString('N').Substring(0,8)
$staging = Join-Path $root ('exports\CYBERSAND-007-Results-' + $stamp)
New-Item -ItemType Directory -Path $staging | Out-Null
$record = [ordered]@{ schema='cybersand007.collected-results.v1'; created_utc=(Get-Date).ToUniversalTime().ToString('o');
    comparison_sha256=$comparisonSha; sources=@(); files_sha256=[ordered]@{}; gameplay_populations=0;
    uploaded=$false; physical_acceptance=$false;
    scope='Original benchmark populations, screenshots, host samples, logs and exact package/configuration identities. Saves and game binaries excluded.' }
function Copy-ResultFile([string]$Source, [string]$Relative) {
    $target = Join-Path $staging $Relative
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $target) | Out-Null
    Copy-Item -LiteralPath $Source -Destination $target
    $script:record.files_sha256[$Relative.Replace('\','/')] = (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash.ToLowerInvariant()
    if ((Split-Path -Leaf $target) -eq 'gameplay.json') { $script:record.gameplay_populations++ }
}
foreach ($name in @('COMPARISON.json','COMPARISON.sha256','README-COMPARISON.md')) { Copy-ResultFile (Join-Path $root $name) $name }
if (Test-Path (Join-Path $root 'campaigns')) {
    foreach ($file in Get-ChildItem -LiteralPath (Join-Path $root 'campaigns') -File) { Copy-ResultFile $file.FullName ('campaigns/'+$file.Name) }
}
foreach ($arm in $comparison.arms) {
    $armRoot = Join-Path $root $arm.path
    $manifest = Join-Path $armRoot 'PACKAGE.json'
    if ((Get-FileHash -LiteralPath $manifest -Algorithm SHA256).Hash.ToLowerInvariant() -ne $arm.package_sha256) { throw ('Source package identity changed: '+$arm.name) }
    $record.sources += [ordered]@{ arm=$arm.name; source=$arm.source; tree=$arm.tree;
        compiled_native_source=$arm.compiled_native_source; native_sha256=$arm.native_sha256; package_sha256=$arm.package_sha256 }
    foreach ($name in @('PACKAGE.json','PACKAGE.sha256','profiles.json')) { Copy-ResultFile (Join-Path $armRoot $name) ($arm.path+'/'+$name) }
    foreach ($folder in @('results','logs')) {
        $source = Join-Path $armRoot $folder
        if (Test-Path $source) {
            foreach ($file in Get-ChildItem -LiteralPath $source -Recurse -File) {
                $relative = $file.FullName.Substring($armRoot.Length+1)
                Copy-ResultFile $file.FullName ($arm.path+'/'+$relative.Replace('\','/'))
            }
        }
    }
}
$record | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath (Join-Path $staging 'COLLECTED-RESULTS.json') -Encoding utf8
$archive = $staging + '.zip'
Compress-Archive -Path (Join-Path $staging '*') -DestinationPath $archive -CompressionLevel Optimal
$digest = (Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash.ToLowerInvariant()
Set-Content -LiteralPath ($archive+'.sha256') -Value ($digest+'  '+(Split-Path -Leaf $archive)) -Encoding ascii
Write-Host ('Collected '+$record.gameplay_populations+' original gameplay populations with all retained logs and identities.')
Write-Host ('Results ZIP: '+$archive)
Write-Host ('SHA256: '+$digest)
Write-Host 'No files were uploaded. Return this results ZIP with your observations.'
