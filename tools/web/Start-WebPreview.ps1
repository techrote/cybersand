param(
    [int]$Port = 8000,
    [switch]$NoOpen,
    [string]$Root = $PSScriptRoot,
    [ValidateSet('Default','Edge','Chrome','Firefox')][string]$Browser = 'Default'
)
$ErrorActionPreference = 'Stop'
# An external corrected transport can serve an unchanged sealed evaluator.
# The default remains this script's directory; all payload validation follows.
$root = [IO.Path]::GetFullPath($Root).TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar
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
    # Plain printable ASCII paths dominate the inventory. Avoid thousands
    # of per-character PowerShell switch operations in the common case.
    if ($Value -cnotmatch '[^ -~]|["\\]') { return '"' + $Value + '"' }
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
        (Quote-CanonicalJson $key) + ':"' + $hash + '"'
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
        if ($null -ne $shell.inputs.'browser_startup.js') {
            $html = [IO.File]::ReadAllText((Get-PayloadFile 'index.html')).Replace("`r`n","`n").Replace("`r","`n")
            $begin = "/* CYBERSAND_STARTUP_BEGIN */`n"
            $end = "`n/* CYBERSAND_STARTUP_END */"
            $first = $html.IndexOf($begin,[StringComparison]::Ordinal)
            $last = $html.IndexOf($end,[StringComparison]::Ordinal)
            if ($first -lt 0 -or $last -lt $first + $begin.Length -or
                $first -ne $html.LastIndexOf($begin,[StringComparison]::Ordinal) -or
                $last -ne $html.LastIndexOf($end,[StringComparison]::Ordinal)) { throw 'Invalid browser startup script boundary' }
            $scriptText = $html.Substring($first + $begin.Length,$last - $first - $begin.Length)
            $hasher = [Security.Cryptography.SHA256]::Create()
            try {
                $actual = [BitConverter]::ToString($hasher.ComputeHash([Text.Encoding]::UTF8.GetBytes($scriptText))).Replace('-','').ToLowerInvariant()
            } finally { $hasher.Dispose() }
            if ($actual -cne $shell.inputs.'browser_startup.js') { throw 'Browser startup script differs from declared source' }
        }
    }
} catch { throw "Preview refused: $($_.Exception.Message). Extract the complete matching evaluator again." }
# HTTP.sys URL registration requires URLACL rights. Ordinary loopback sockets do not.
if ($Port -lt 1 -or $Port -gt 65535) { throw 'Port must be between 1 and 65535.' }
$serverSource = @'
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Text;
using System.Threading;

namespace CyberSandPreview {
    public sealed class LoopbackServer {
        private const int HeaderLimit = 16384;
        private const int ActiveTransfers = 8;
        private const int PendingCapacity = 64;
        // A short worker-start burst may wait; an unadmitted socket cannot
        // occupy the queue behind slow transfers indefinitely. Receive and
        // transfer deadlines below begin only after a worker takes the socket.
        private const int PendingMilliseconds = 5000;
        private const int HeaderMilliseconds = 5000;
        // Deadline for network writes in the file transfer loop; filesystem calls can block independently.
        private const int TransferMilliseconds = 30000;
        private readonly string root;
        private readonly int port;
        private readonly HashSet<string> files;
        private readonly List<TcpListener> listeners = new List<TcpListener>();
        private readonly List<Thread> acceptors = new List<Thread>();
        private readonly List<Thread> workers = new List<Thread>();
        private sealed class PendingClient {
            public readonly TcpClient Client;
            public readonly long AcceptedMilliseconds;
            public PendingClient(TcpClient client, long acceptedMilliseconds) {
                Client = client;
                AcceptedMilliseconds = acceptedMilliseconds;
            }
        }
        private readonly Queue<PendingClient> pending = new Queue<PendingClient>();
        private readonly Stopwatch admissionClock = Stopwatch.StartNew();
        private Timer pendingTimer;
        private readonly HashSet<TcpClient> clients = new HashSet<TcpClient>();
        private readonly object clientGate = new object();
        private volatile bool running;
        public bool IsRunning { get { return running; } }
        public string Failure { get; private set; }
        private static readonly Dictionary<string, string> Types =
            new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase) {
                {".html", "text/html; charset=utf-8"}, {".js", "text/javascript"},
                {".mjs", "text/javascript"}, {".css", "text/css; charset=utf-8"},
                {".json", "application/json"}, {".wasm", "application/wasm"},
                {".pck", "application/octet-stream"}, {".png", "image/png"},
                {".svg", "image/svg+xml"}, {".ico", "image/x-icon"},
                {".txt", "text/plain; charset=utf-8"}, {".md", "text/plain; charset=utf-8"}
            };
        public LoopbackServer(string directory, int listenPort, string[] sealedFiles) {
            root = Path.GetFullPath(directory).TrimEnd(Path.DirectorySeparatorChar,
                Path.AltDirectorySeparatorChar) + Path.DirectorySeparatorChar;
            port = listenPort;
            files = new HashSet<string>(sealedFiles, StringComparer.OrdinalIgnoreCase);
            files.Add("SHA256SUMS");
        }
        public void Start() {
            try {
                AddListener(IPAddress.Loopback);
                if (Socket.OSSupportsIPv6) AddListener(IPAddress.IPv6Loopback);
                running = true;
                for (int i = 0; i < ActiveTransfers; i++) {
                    Thread worker = new Thread(ServePending);
                    worker.IsBackground = true;
                    workers.Add(worker);
                    worker.Start();
                }
                pendingTimer = new Timer(delegate(object ignored) { ExpirePending(); }, null, 100, 100);
                foreach (TcpListener listener in listeners) {
                    TcpListener current = listener;
                    Thread thread = new Thread(delegate() { Accept(current); });
                    thread.IsBackground = true;
                    acceptors.Add(thread);
                    thread.Start();
                }
            } catch { Stop(); throw; }
        }
        private void AddListener(IPAddress address) {
            TcpListener listener = new TcpListener(address, port);
            listener.ExclusiveAddressUse = true;
            if (address.AddressFamily == AddressFamily.InterNetworkV6)
                listener.Server.DualMode = false;
            listeners.Add(listener);
            listener.Start(16);
        }
        private void Accept(TcpListener listener) {
            while (running) {
                TcpClient client;
                try { client = listener.AcceptTcpClient(); }
                catch (SocketException error) {
                    if (running) { Failure = error.Message; running = false; }
                    return;
                } catch (ObjectDisposedException) { return; }
                client.NoDelay = true;
                bool admitted = false;
                lock (clientGate) {
                    if (running) {
                        ExpirePendingLocked();
                        if (pending.Count < PendingCapacity) {
                            clients.Add(client);
                            pending.Enqueue(new PendingClient(client, admissionClock.ElapsedMilliseconds));
                            admitted = true;
                            Monitor.Pulse(clientGate);
                        }
                    }
                }
                if (!admitted) {
                    try {
                        using (NetworkStream stream = client.GetStream()) {
                            stream.WriteTimeout = 1000;
                            Error(stream, 503, false);
                        }
                    } catch (IOException) { }
                    finally { client.Close(); }
                    continue;
                }
            }
        }
        private void ServePending() {
            while (true) {
                TcpClient client;
                lock (clientGate) {
                    while (running && pending.Count == 0) Monitor.Wait(clientGate);
                    if (!running) return;
                    ExpirePendingLocked();
                    if (pending.Count == 0) continue;
                    client = pending.Dequeue().Client;
                }
                Serve(client);
            }
        }
        private void ExpirePending() {
            lock (clientGate) {
                if (running) ExpirePendingLocked();
            }
        }
        private void ExpirePendingLocked() {
            long now = admissionClock.ElapsedMilliseconds;
            while (pending.Count != 0 && now - pending.Peek().AcceptedMilliseconds >= PendingMilliseconds) {
                TcpClient expired = pending.Dequeue().Client;
                clients.Remove(expired);
                // No header has been admitted. Close without adding a response
                // writer which could itself make expired admission unbounded.
                expired.Close();
            }
        }
        private static string ReadHeader(NetworkStream stream, Socket socket) {
            byte[] bytes = new byte[HeaderLimit];
            int used = 0;
            Stopwatch clock = Stopwatch.StartNew();
            while (used < bytes.Length) {
                int left = HeaderMilliseconds - (int)clock.ElapsedMilliseconds;
                if (left <= 0) { Error(stream, 408, false); return null; }
                stream.ReadTimeout = left;
                int read;
                try { read = stream.Read(bytes, used, Math.Min(1024, bytes.Length - used)); }
                catch (IOException) { Error(stream, 408, false); return null; }
                if (read == 0) return null;
                int previous = used;
                used += read;
                for (int i = Math.Max(3, previous); i < used; i++) {
                    if (bytes[i - 3] == 13 && bytes[i - 2] == 10 &&
                        bytes[i - 1] == 13 && bytes[i] == 10) {
                        for (int j = 0; j <= i; j++) {
                            byte value = bytes[j];
                            if (value > 126 || (value < 32 && value != 9 && value != 10 && value != 13)) {
                                Error(stream, 400, false); return null;
                            }
                        }
                        return Encoding.ASCII.GetString(bytes, 0, i - 3);
                    }
                }
            }
            Error(stream, 431, false);
            // A close with unread oversized-header bytes can reset the peer
            // before it receives the refusal. Finish sending, then discard a
            // bounded tail; this never admits or parses any additional header.
            socket.Shutdown(SocketShutdown.Send);
            byte[] discard = new byte[1024];
            int remaining = HeaderLimit;
            Stopwatch draining = Stopwatch.StartNew();
            while (remaining > 0) {
                int left = 1000 - (int)draining.ElapsedMilliseconds;
                if (left <= 0) break;
                stream.ReadTimeout = left;
                int read;
                try { read = stream.Read(discard, 0, Math.Min(discard.Length, remaining)); }
                catch (IOException) { break; }
                if (read == 0) break;
                remaining -= read;
            }
            return null;
        }
        private bool LocalHost(string value) {
            if (port == 80 && (value.Equals("localhost", StringComparison.OrdinalIgnoreCase) ||
                value.Equals("127.0.0.1", StringComparison.OrdinalIgnoreCase) ||
                value.Equals("[::1]", StringComparison.OrdinalIgnoreCase))) return true;
            string suffix = ":" + port.ToString(CultureInfo.InvariantCulture);
            return value.Equals("localhost" + suffix, StringComparison.OrdinalIgnoreCase) ||
                value.Equals("127.0.0.1" + suffix, StringComparison.OrdinalIgnoreCase) ||
                value.Equals("[::1]" + suffix, StringComparison.OrdinalIgnoreCase);
        }
        private string Resolve(string target, out int refusal) {
            refusal = 403;
            if (!target.StartsWith("/", StringComparison.Ordinal) ||
                target.StartsWith("//", StringComparison.Ordinal)) return null;
            int query = target.IndexOf('?');
            string encoded = query < 0 ? target : target.Substring(0, query);
            for (int i = 0; i < encoded.Length; i++) {
                if (encoded[i] != '%') continue;
                if (i + 2 >= encoded.Length || !Uri.IsHexDigit(encoded[i + 1]) ||
                    !Uri.IsHexDigit(encoded[i + 2])) { refusal = 400; return null; }
                i += 2;
            }
            string relative = Uri.UnescapeDataString(encoded).TrimStart('/');
            if (relative.IndexOfAny(new char[] {'\\', ':', '\0', '#', '\r', '\n'}) >= 0) return null;
            if (relative.Length == 0) relative = "index.html";
            string path;
            try { path = Path.GetFullPath(Path.Combine(root, relative)); }
            catch (ArgumentException) { refusal = 400; return null; }
            catch (NotSupportedException) { refusal = 400; return null; }
            catch (PathTooLongException) { refusal = 400; return null; }
            if (!path.StartsWith(root, StringComparison.OrdinalIgnoreCase)) return null;
            string name = path.Substring(root.Length).Replace('\\', '/');
            if (!files.Contains(name) || !File.Exists(path)) { refusal = 404; return null; }
            string component = path;
            while (component.Length > root.TrimEnd('\\', '/').Length) {
                if ((File.GetAttributes(component) & FileAttributes.ReparsePoint) != 0) return null;
                component = Path.GetDirectoryName(component);
            }
            return path;
        }
        private void Serve(TcpClient client) {
            try {
                using (client)
                using (NetworkStream stream = client.GetStream()) {
                    stream.WriteTimeout = 5000;
                    string header = ReadHeader(stream, client.Client);
                    if (header == null) return;
                    string[] lines = header.Split(new string[] {"\r\n"}, StringSplitOptions.None);
                    string[] request = lines[0].Split(' ');
                    bool head = request.Length > 0 && request[0] == "HEAD";
                    if (request.Length != 3 || (request[2] != "HTTP/1.1" && request[2] != "HTTP/1.0")) {
                        Error(stream, 400, head); return;
                    }
                    if (request[0] != "GET" && !head) { Error(stream, 405, false); return; }
                    string host = null;
                    bool contentLengthSeen = false;
                    for (int i = 1; i < lines.Length; i++) {
                        int colon = lines[i].IndexOf(':');
                        if (colon < 1 || lines[i][0] == ' ' || lines[i][0] == '\t') {
                            Error(stream, 400, head); return;
                        }
                        string name = lines[i].Substring(0, colon);
                        foreach (char ch in name) {
                            if (ch <= 32 || ch >= 127 || "()<>@,;:\\\"/[]?={}".IndexOf(ch) >= 0) {
                                Error(stream, 400, head); return;
                            }
                        }
                        string value = lines[i].Substring(colon + 1).Trim();
                        if (name.Equals("Host", StringComparison.OrdinalIgnoreCase)) {
                            if (host != null) { Error(stream, 400, head); return; }
                            host = value;
                        }
                        if (name.Equals("Transfer-Encoding", StringComparison.OrdinalIgnoreCase)) {
                            Error(stream, 400, head); return;
                        }
                        if (name.Equals("Content-Length", StringComparison.OrdinalIgnoreCase)) {
                            if (contentLengthSeen || value != "0") { Error(stream, 400, head); return; }
                            contentLengthSeen = true;
                        }
                    }
                    if (host == null || !LocalHost(host)) { Error(stream, 403, head); return; }
                    int refusal;
                    string path = Resolve(request[1], out refusal);
                    if (path == null) { Error(stream, refusal, head); return; }
                    string type;
                    if (!Types.TryGetValue(Path.GetExtension(path), out type)) type = "application/octet-stream";
                    using (FileStream file = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.Read)) {
                        Headers(stream, 200, type, file.Length);
                        if (head) return;
                        byte[] buffer = new byte[65536];
                        Stopwatch clock = Stopwatch.StartNew();
                        int count;
                        while ((count = file.Read(buffer, 0, buffer.Length)) > 0) {
                            int remaining = TransferMilliseconds - (int)clock.ElapsedMilliseconds;
                            if (remaining <= 0) return;
                            stream.WriteTimeout = Math.Min(5000, remaining);
                            stream.Write(buffer, 0, count);
                        }
                    }
                }
            } catch (IOException) { }
              catch (SocketException) { }
              catch (ObjectDisposedException) { }
              catch (UnauthorizedAccessException) { }
            finally {
                client.Close();
                lock (clientGate) { clients.Remove(client); }
            }
        }
        private static void Headers(NetworkStream stream, int status, string type, long length) {
            string text = "HTTP/1.1 " + status.ToString(CultureInfo.InvariantCulture) + " " + Reason(status) +
                "\r\nContent-Type: " + type +
                "\r\nContent-Length: " + length.ToString(CultureInfo.InvariantCulture) +
                "\r\nConnection: close\r\nCache-Control: no-store" +
                "\r\nCross-Origin-Opener-Policy: same-origin" +
                "\r\nCross-Origin-Embedder-Policy: require-corp" +
                "\r\nCross-Origin-Resource-Policy: same-origin" +
                (status == 405 ? "\r\nAllow: GET, HEAD" : "") + "\r\n\r\n";
            byte[] bytes = Encoding.ASCII.GetBytes(text);
            stream.Write(bytes, 0, bytes.Length);
        }
        private static string Reason(int status) {
            switch (status) {
                case 200: return "OK";
                case 400: return "Bad Request";
                case 403: return "Forbidden";
                case 404: return "Not Found";
                case 405: return "Method Not Allowed";
                case 408: return "Request Timeout";
                case 431: return "Request Header Fields Too Large";
                default: return "Service Unavailable";
            }
        }
        private static void Error(NetworkStream stream, int status, bool head) {
            byte[] body = Encoding.UTF8.GetBytes(Reason(status) + "\n");
            Headers(stream, status, "text/plain; charset=utf-8", body.Length);
            if (!head) stream.Write(body, 0, body.Length);
        }
        public void Stop() {
            running = false;
            if (pendingTimer != null) pendingTimer.Dispose();
            foreach (TcpListener listener in listeners) listener.Stop();
            lock (clientGate) {
                foreach (TcpClient client in clients) client.Close();
                pending.Clear();
                Monitor.PulseAll(clientGate);
            }
            foreach (Thread thread in acceptors) thread.Join(1000);
            Stopwatch joining = Stopwatch.StartNew();
            foreach (Thread worker in workers) {
                int remaining = 1000 - (int)joining.ElapsedMilliseconds;
                if (remaining <= 0) break;
                worker.Join(remaining);
            }
        }
    }
}
'@
Add-Type -TypeDefinition $serverSource -Language CSharp -ReferencedAssemblies @('System.dll', 'System.Core.dll')
$url = "http://localhost:$Port/"
$server = [CyberSandPreview.LoopbackServer]::new($root, $Port, [string[]]@($sealed.Keys))
try { $server.Start() }
catch {
    $reason = $_.Exception.GetBaseException().Message
    throw "Cannot bind the loopback preview at $url. Close another preview on this port, or check local socket restrictions. No administrator token or URLACL change is required. Changing hostname or port changes the browser storage origin. $reason"
}
function Open-PreviewBrowser([string]$Choice, [string]$Address) {
    if ($Choice -eq 'Default') {
        Start-Process -FilePath $Address
        return
    }
    $relative = @{
        Firefox = 'Mozilla Firefox\firefox.exe'
        Chrome = 'Google\Chrome\Application\chrome.exe'
        Edge = 'Microsoft\Edge\Application\msedge.exe'
    }[$Choice]
    foreach ($base in @($env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:LOCALAPPDATA)) {
        if ([string]::IsNullOrEmpty($base)) { continue }
        $exe = Join-Path $base $relative
        if ([IO.File]::Exists($exe)) {
            Start-Process -FilePath $exe -ArgumentList $Address
            return
        }
    }
    Write-Warning "Could not locate $Choice. Open $Address in your preferred browser."
}
Write-Host "CyberSand Web preview: $url / $($identity.profile) / $($identity.source_commit)"
Write-Host 'This preview listens only on this computer. Leave this window open. Press Ctrl+C to stop.'
try {
    if (-not $NoOpen) {
        try { Open-PreviewBrowser $Browser $url }
        catch { Write-Warning "Could not start $Browser. Open $url in a browser. $($_.Exception.Message)" }
    }
    while ($server.IsRunning) { Start-Sleep -Milliseconds 200 }
    if ($server.Failure) { throw "Loopback listener stopped: $($server.Failure)" }
} finally { $server.Stop() }
