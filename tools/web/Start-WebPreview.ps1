param([int]$Port = 8000, [switch]$NoOpen)
$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath($PSScriptRoot) + [IO.Path]::DirectorySeparatorChar
function Get-PayloadFile([string]$Name) {
    if ([string]::IsNullOrEmpty($Name) -or $Name.Contains('\') -or $Name.Contains(':') -or $Name.StartsWith('/') -or
        @($Name.Split('/') | Where-Object { $_ -in @('', '.', '..') }).Count -gt 0) { throw "Invalid payload path: $Name" }
    $path = [IO.Path]::GetFullPath((Join-Path $root $Name))
    if (-not $path.StartsWith($root, [StringComparison]::OrdinalIgnoreCase) -or -not [IO.File]::Exists($path)) {
        throw "Export lacks a regular required file: $Name"
    }
    $component = $path
    while ($component.Length -gt $root.TrimEnd('\','/').Length) {
        if (([IO.File]::GetAttributes($component) -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw "Payload path is linked: $Name" }
        $component = [IO.Path]::GetDirectoryName($component)
    }
    return $path
}
function Get-PayloadSha256([string]$Path) {
    # Avoid module auto-loading differences when Windows PowerShell is launched
    # by PowerShell 7. The evaluator only needs the built-in .NET stream API.
    $hasher = [Security.Cryptography.SHA256]::Create()
    $stream = $null
    try {
        $stream = [IO.File]::OpenRead($Path)
        return [BitConverter]::ToString($hasher.ComputeHash($stream)).Replace('-','').ToLowerInvariant()
    } finally {
        if ($null -ne $stream) { $stream.Dispose() }
        $hasher.Dispose()
    }
}
function Read-PayloadObject([string]$Name) {
    $value = Get-Content -LiteralPath (Get-PayloadFile $Name) -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($null -eq $value -or $value -isnot [PSCustomObject]) { throw "$Name must be a JSON object" }
    return $value
}
function Quote-CanonicalJson([string]$Value) {
    # Match Python json.dumps(ensure_ascii=True) for source-inventory path keys.
    $quoted = [Text.StringBuilder]::new()
    [void]$quoted.Append('"')
    foreach ($character in $Value.ToCharArray()) {
        $code = [int]$character
        switch ($code) {
            8 { [void]$quoted.Append('\b'); break }
            9 { [void]$quoted.Append('\t'); break }
            10 { [void]$quoted.Append('\n'); break }
            12 { [void]$quoted.Append('\f'); break }
            13 { [void]$quoted.Append('\r'); break }
            34 { [void]$quoted.Append('\"'); break }
            92 { [void]$quoted.Append('\\'); break }
            default {
                if ($code -lt 32 -or $code -gt 126) { [void]$quoted.Append(('\u{0:x4}' -f $code)) }
                else { [void]$quoted.Append($character) }
            }
        }
    }
    [void]$quoted.Append('"')
    return $quoted.ToString()
}
function Test-SourceFields($Value) {
    if ($Value.profile -isnot [string] -or $Value.profile -cnotin @('compat','threaded') -or $Value.source_commit -isnot [string] -or
        $Value.source_commit -cnotmatch '^[0-9a-f]{40}$') { throw 'Invalid application/profile declaration' }
    if ($null -ne $Value.source_tree -and ($Value.source_tree -isnot [string] -or $Value.source_tree -cnotmatch '^[0-9a-f]{40}$')) {
        throw 'Application source tree must be an exact identity or null'
    }
    if ($null -ne $Value.has_local_changes -and $Value.has_local_changes -isnot [bool]) {
        throw 'Application local-change declaration must be boolean or null'
    }
}
Write-Host 'Checking evaluator files and runtime identity...'
try {
    $requiredFiles = @('index.html','index.js','index.wasm','index.side.wasm','index.pck','build-info.json',
                      'web-application-source.json','SHA256SUMS','THIRD_PARTY_NOTICES.md','LICENSE_STATUS.md')
    foreach ($required in $requiredFiles) { [void](Get-PayloadFile $required) }
    $sealed = [Collections.Generic.Dictionary[string,string]]::new([StringComparer]::Ordinal)
    $windowsNames = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($line in (Get-Content -LiteralPath (Join-Path $root 'SHA256SUMS') -Encoding UTF8)) {
        if ($line -cnotmatch '^([0-9a-f]{64})  (.+)$') { throw 'Invalid checksum manifest line' }
        $expected, $name = $Matches[1], $Matches[2]
        if ($name -ceq 'SHA256SUMS' -or -not $windowsNames.Add($name)) { throw "Duplicate payload path: $name" }
        $actual = Get-PayloadSha256 (Get-PayloadFile $name)
        if ($actual -cne $expected) { throw "Export checksum failed: $name" }
        $sealed.Add($name, $expected)
    }
    foreach ($required in $requiredFiles) {
        if ($required -cne 'SHA256SUMS' -and -not $sealed.ContainsKey($required)) { throw "Required file is not sealed: $required" }
    }
    foreach ($file in (Get-ChildItem -LiteralPath $root -Recurse -File -Force)) {
        $name = $file.FullName.Substring($root.Length).Replace('\','/')
        if ($name -cne 'SHA256SUMS' -and -not $sealed.ContainsKey($name)) { throw "Export contains an unsealed file: $name" }
    }
    $identity = Read-PayloadObject 'build-info.json'
    $application = Read-PayloadObject 'web-application-source.json'
    Test-SourceFields $identity
    Test-SourceFields $application
    if ($identity.application_source_manifest -cne 'web-application-source.json') { throw 'Invalid source manifest declaration' }
    foreach ($key in @('source_commit','source_tree','profile','has_local_changes')) {
        if ($null -eq $identity.PSObject.Properties[$key] -or $null -eq $application.PSObject.Properties[$key] -or
            $identity.$key -cne $application.$key) { throw "Application source/runtime identity mismatch: $key" }
    }
    if ($null -eq $application.inputs -or $application.inputs -isnot [PSCustomObject]) { throw 'Invalid application input inventory' }
    [string[]]$keys = @($application.inputs.PSObject.Properties.Name)
    if (($application.input_count -isnot [int] -and $application.input_count -isnot [long]) -or
        $keys.Count -eq 0 -or $keys.Count -ne $application.input_count) { throw 'Incomplete application input inventory' }
    [Array]::Sort($keys, [StringComparer]::Ordinal)
    $pairs = foreach ($key in $keys) {
        $hash = $application.inputs.$key
        if ($hash -isnot [string] -or $hash -cnotmatch '^[0-9a-f]{64}$') { throw "Invalid application input digest: $key" }
        (Quote-CanonicalJson $key) + ':' + (Quote-CanonicalJson $hash)
    }
    $hasher = [Security.Cryptography.SHA256]::Create()
    try { $inputHash = [BitConverter]::ToString($hasher.ComputeHash([Text.Encoding]::UTF8.GetBytes('{' + ($pairs -join ',') + '}'))).Replace('-','').ToLowerInvariant() }
    finally { $hasher.Dispose() }
    if ($inputHash -cne $application.inputs_sha256 -or $inputHash -cne $identity.application_inputs_sha256) { throw 'Application input digest differs from this runtime' }
    $native = $identity.water_runtime
    $nativeName = if ($identity.profile -ceq 'compat') { 'libcybersand_native.web.nothreads.wasm' } else { 'libcybersand_native.web.threads.wasm' }
    if ($null -eq $native -or $native -isnot [PSCustomObject] -or
        $native.profile -isnot [string] -or $native.source_commit -isnot [string] -or
        $native.artifact -isnot [string] -or $native.sha256 -isnot [string] -or
        $native.profile -cne $identity.profile -or
        $native.source_commit -cne $identity.source_commit -or $native.artifact -cne $nativeName -or
        -not $sealed.ContainsKey($nativeName) -or $native.sha256 -cne $sealed[$nativeName] -or
        ($native.size -isnot [int] -and $native.size -isnot [long]) -or
        $native.size -ne (Get-Item -LiteralPath (Get-PayloadFile $nativeName)).Length) { throw 'Native runtime identity does not match the sealed application/profile' }
    if ($identity.rapier -isnot [string] -or [string]::IsNullOrEmpty($identity.rapier)) { throw 'Invalid Rapier declaration' }
    if ($identity.rapier -cne 'disabled') {
        if ($identity.rapier -isnot [string] -or [string]::IsNullOrEmpty($identity.rapier) -or
            $identity.rapier_sha256 -isnot [string] -or $identity.rapier_sha256 -cnotmatch '^[0-9a-f]{64}$' -or -not $sealed.ContainsKey('godot_rapier.wasm') -or
            $identity.rapier_sha256 -cne $sealed['godot_rapier.wasm']) { throw 'Rapier runtime identity does not match the sealed application' }
    }
    $shell = $identity.browser_shell
    if ($null -ne $shell) {
        if ($shell -isnot [PSCustomObject] -or $shell.schema -cne 'cybersand-web-browser-shell-v1' -or
            $shell.assets -isnot [array] -or $shell.assets.Count -ne 2 -or
            $shell.assets[0] -isnot [string] -or $shell.assets[1] -isnot [string] -or
            ($shell.assets -join '|') -cne 'cybersand-browser.js|cybersand-browser.css' -or
            $null -eq $shell.inputs -or $shell.inputs -isnot [PSCustomObject]) { throw 'Invalid browser shell identity' }
        foreach ($pair in @(@('browser_shell.mjs','cybersand-browser.js'),@('browser_shell.css','cybersand-browser.css'))) {
            if ($shell.inputs.($pair[0]) -isnot [string] -or -not $sealed.ContainsKey($pair[1]) -or $shell.inputs.($pair[0]) -cne $sealed[$pair[1]]) { throw "Browser shell asset differs from declared source: $($pair[1])" }
        }
        $lab = $shell.ux_lab
        if ($null -ne $lab) {
            $labNames = @('ux_lab.mjs','ux_lab.css','ux_display_input.mjs','ux_display_input.css','ux_files.mjs','ux_files.css','ux_offline_share.mjs')
            if ($lab -isnot [PSCustomObject] -or $lab.schema -cne 'cybersand-web-ux-assets-v1' -or
                $lab.enabled_by -cne 'web_ux=1' -or $lab.service_worker -isnot [bool] -or $lab.service_worker -ne $false -or
                $lab.reference_size -isnot [array] -or $lab.reference_size.Count -ne 2 -or
                ($lab.reference_size[0] -isnot [int] -and $lab.reference_size[0] -isnot [long]) -or
                ($lab.reference_size[1] -isnot [int] -and $lab.reference_size[1] -isnot [long]) -or
                $lab.reference_size[0] -ne 1280 -or $lab.reference_size[1] -ne 800 -or
                $lab.assets -isnot [array] -or $lab.assets.Count -ne $labNames.Count -or
                $lab.inputs -isnot [PSCustomObject] -or @($lab.inputs.PSObject.Properties).Count -ne $labNames.Count) { throw 'Invalid browser UX experiment identity' }
            for ($i = 0; $i -lt $labNames.Count; $i++) {
                $name = $labNames[$i]
                if ($lab.assets[$i] -isnot [string] -or $lab.assets[$i] -cne $name -or
                    $lab.inputs.$name -isnot [string] -or $lab.inputs.$name -cnotmatch '^[0-9a-f]{64}$' -or
                    -not $sealed.ContainsKey($name) -or $lab.inputs.$name -cne $sealed[$name]) { throw "Browser UX experiment asset differs from declared source: $name" }
            }
        }
    }
} catch { throw "Preview refused: $($_.Exception.Message). Extract the complete matching evaluator again." }
$listener = [Net.HttpListener]::new()
$url = "http://localhost:$Port/"
$listener.Prefixes.Add($url)
try { $listener.Start() }
catch { throw "Cannot listen on $url. Stop the previous preview. Changing hostname or port changes the browser storage origin. $($_.Exception.Message)" }
Write-Host "CyberSand Web preview: $url / $($identity.profile) / $($identity.source_commit)"
Write-Host 'Leave this window open. Press Ctrl+C to stop.'
if (-not $NoOpen) { Start-Process $url }
$types = @{ '.html'='text/html; charset=utf-8'; '.js'='text/javascript'; '.mjs'='text/javascript'; '.css'='text/css; charset=utf-8'; '.json'='application/json'; '.wasm'='application/wasm'; '.pck'='application/octet-stream'; '.png'='image/png'; '.svg'='image/svg+xml'; '.ico'='image/x-icon'; '.txt'='text/plain'; '.md'='text/plain; charset=utf-8' }
try {
    while ($listener.IsListening) {
        $context = $listener.GetContext()
        $response = $context.Response
        try {
            $response.Headers.Add('Cross-Origin-Opener-Policy','same-origin')
            $response.Headers.Add('Cross-Origin-Embedder-Policy','require-corp')
            $response.Headers.Add('Cross-Origin-Resource-Policy','same-origin')
            $response.Headers.Add('Cache-Control','no-store')
            $relative = [Uri]::UnescapeDataString($context.Request.Url.AbsolutePath).TrimStart('/')
            if ($relative -eq '') { $relative = 'index.html' }
            $path = [IO.Path]::GetFullPath((Join-Path $root $relative))
            $allowed = $path.StartsWith($root,[StringComparison]::OrdinalIgnoreCase) -and [IO.File]::Exists($path)
            if ($allowed) {
                # Refuse junctions/symlinks in every component, including a
                # regular file reached through a linked parent directory.
                $component = $path
                while ($component.Length -gt $root.TrimEnd('\','/').Length) {
                    if (([IO.File]::GetAttributes($component) -band [IO.FileAttributes]::ReparsePoint) -ne 0) { $allowed = $false; break }
                    $component = [IO.Path]::GetDirectoryName($component)
                }
            }
            if (-not $allowed -or $context.Request.HttpMethod -notin @('GET','HEAD')) {
                $response.StatusCode = 404
            } else {
                $extension = [IO.Path]::GetExtension($path).ToLowerInvariant()
                $response.ContentType = if ($types.ContainsKey($extension)) { $types[$extension] } else { 'application/octet-stream' }
                $stream = [IO.File]::OpenRead($path)
                try {
                    $response.ContentLength64 = $stream.Length
                    if ($context.Request.HttpMethod -eq 'GET') { $stream.CopyTo($response.OutputStream) }
                } finally { $stream.Dispose() }
            }
        } catch {
            Write-Warning $_.Exception.Message
        } finally { $response.Close() }
    }
} finally { $listener.Stop(); $listener.Close() }
