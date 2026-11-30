param([int]$Port = 8000, [switch]$NoOpen)
$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath($PSScriptRoot) + [IO.Path]::DirectorySeparatorChar
foreach ($required in @('index.html','index.js','index.wasm','index.pck')) {
    if (-not [IO.File]::Exists((Join-Path $root $required))) { throw "Incomplete export: $required is missing. Extract the entire ZIP first." }
}
$listener = [Net.HttpListener]::new()
$url = "http://localhost:$Port/"
$listener.Prefixes.Add($url)
$listener.Start()
Write-Host "CyberSand Web preview: $url"
Write-Host 'Leave this window open. Press Ctrl+C to stop.'
if (-not $NoOpen) { Start-Process $url }
$types = @{ '.html'='text/html; charset=utf-8'; '.js'='text/javascript'; '.css'='text/css; charset=utf-8'; '.json'='application/json'; '.wasm'='application/wasm'; '.pck'='application/octet-stream'; '.png'='image/png'; '.svg'='image/svg+xml'; '.ico'='image/x-icon'; '.txt'='text/plain'; '.md'='text/plain; charset=utf-8' }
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
