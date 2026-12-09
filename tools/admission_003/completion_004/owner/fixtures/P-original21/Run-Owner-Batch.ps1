param(
    [string]$WorkRoot,
    [string]$SourceRoot,
    [string]$InputsRoot,
    [string]$OutputRoot,
    [string]$ExtractionRoot,
    [string]$Python = "python"
)
$ErrorActionPreference = "Stop"
$packetPath = Join-Path $PSScriptRoot "owner-packet.json"
$recipePath = Join-Path $PSScriptRoot "owner-acquisition.json"
$helper = Join-Path $PSScriptRoot "recovery_acquire.py"
foreach ($entry in @(@($packetPath,"acde80928fe8bed912e5837de36a63712dbe3933a4f7b5b22800eb611a2723ad"), @($recipePath,"1ba4c3aa5c3abd60628301b61352376c03c3c6c4bda057ac90f3b2e797012095"), @($helper,"163e9ba518d798c0a98575d642aea7ad0e469aff01978527fd3ea93095a40a5f"))) {
    if ((Get-FileHash -LiteralPath $entry[0] -Algorithm SHA256).Hash.ToLowerInvariant() -cne $entry[1]) {
        throw "The authenticated owner packet, acquisition recipe or helper changed"
    }
}
$packet = Get-Content -LiteralPath $packetPath -Raw | ConvertFrom-Json
if ($packet.source -cnotmatch '^[0-9a-f]{40}$' -or $packet.tree -cnotmatch '^[0-9a-f]{40}$') {
    throw "Exact source and tree are required"
}
& $Python -c "import sys; assert sys.version_info >= (3,11), 'Python 3.11 or newer is required'"
if ($LASTEXITCODE -ne 0) { throw "Working Python 3.11 or newer is required" }
$savedToken = $env:GITHUB_TOKEN
try {
    if ($WorkRoot) {
        if ($SourceRoot -or $InputsRoot -or $OutputRoot -or $ExtractionRoot) {
            throw "Use one fresh WorkRoot, or provide all four prepared paths"
        }
        $WorkRoot = [IO.Path]::GetFullPath($WorkRoot)
        if ($WorkRoot.Contains(' ') -or (Test-Path -LiteralPath $WorkRoot)) {
            throw "WorkRoot must be a new short path without spaces, for example C:\cs-final"
        }
        if (-not (Get-Command git -ErrorAction SilentlyContinue)) { throw "Git is required for exact source/history custody" }
        if (-not $env:GITHUB_TOKEN) { $env:GITHUB_TOKEN = $env:GH_TOKEN }
        if (-not $env:GITHUB_TOKEN -and (Get-Command gh -ErrorAction SilentlyContinue)) {
            $existingToken = & gh auth token 2>$null
            if ($LASTEXITCODE -eq 0) { $env:GITHUB_TOKEN = ($existingToken | Out-String).Trim() }
        }
        if (-not $env:GITHUB_TOKEN) { throw "Exact Actions archive access requires GITHUB_TOKEN, GH_TOKEN or an already authenticated gh session" }
        New-Item -ItemType Directory -Path $WorkRoot | Out-Null
        $SourceRoot = Join-Path $WorkRoot "source"
        $InputsRoot = Join-Path $WorkRoot "inputs"
        $OutputRoot = Join-Path $WorkRoot "results"
        $ExtractionRoot = Join-Path $WorkRoot "extract"
        $gitLog = Join-Path $WorkRoot "source-acquisition.log"
        $savedSmudge = $env:GIT_LFS_SKIP_SMUDGE
        try {
            $env:GIT_LFS_SKIP_SMUDGE = "1"
            & git -c core.autocrlf=false -c core.eol=lf clone --filter=blob:none --no-checkout https://github.com/techrote/cybersand.git $SourceRoot *> $gitLog
            if ($LASTEXITCODE -ne 0) { throw "Exact source clone failed; retain source-acquisition.log" }
            & git -C $SourceRoot config core.autocrlf false
            & git -C $SourceRoot config core.eol lf
            & git -C $SourceRoot config core.longpaths true
            & git -C $SourceRoot fetch origin $packet.source *>> $gitLog
            if ($LASTEXITCODE -ne 0) { throw "Exact candidate fetch failed" }
            & git -C $SourceRoot -c filter.lfs.process= -c filter.lfs.smudge= -c filter.lfs.required=false checkout --detach $packet.source *>> $gitLog
            if ($LASTEXITCODE -ne 0) { throw "Exact candidate checkout failed" }
        } finally { $env:GIT_LFS_SKIP_SMUDGE = $savedSmudge }
        $actualSource = (& git -C $SourceRoot rev-parse HEAD | Out-String).Trim()
        $actualTree = (& git -C $SourceRoot rev-parse 'HEAD^{tree}' | Out-String).Trim()
        if ($actualSource -cne $packet.source -or $actualTree -cne $packet.tree) { throw "Source/tree lease differs" }
        & $Python -B $helper --repo $SourceRoot --packet $packetPath --recipe $recipePath --inputs $InputsRoot --evidence (Join-Path $WorkRoot "acquisition")
        if ($LASTEXITCODE -ne 0) { throw "Exact original input acquisition failed; retain acquisition receipts" }
    } elseif (-not ($SourceRoot -and $InputsRoot -and $OutputRoot -and $ExtractionRoot)) {
        throw "Supply -WorkRoot C:\cs-final, or all four existing prepared paths"
    }
    $dependencyEvidence = $OutputRoot + "-source-dependencies"
    & $Python -B $helper --repo $SourceRoot --packet $packetPath --dependency-evidence $dependencyEvidence
    if ($LASTEXITCODE -ne 0) { throw "Full original source compatibility/dependency preparation failed; retain its raw receipt" }
    $script = Join-Path $SourceRoot "tools/admission_003/completion_002/qualification/owner_batch.py"
    $hardwarePath = $OutputRoot + "-hardware.json"
    if (Test-Path -LiteralPath $hardwarePath) { throw "Hardware receipt already exists" }
    @{ cpu=@(Get-CimInstance Win32_Processor | Select-Object Name,NumberOfCores,NumberOfLogicalProcessors);
       gpu=@(Get-CimInstance Win32_VideoController | Select-Object Name,PNPDeviceID,DriverVersion,CurrentHorizontalResolution,CurrentVerticalResolution);
       os=@(Get-CimInstance Win32_OperatingSystem | Select-Object Caption,Version,BuildNumber);
       physicalAcceptance=$false; driverCacheColdness="unverified" } |
        ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $hardwarePath -Encoding UTF8
    & $Python -B $script run --packet $packetPath --repo $SourceRoot --inputs $InputsRoot --output $OutputRoot --extraction-root $ExtractionRoot --hardware-receipt $hardwarePath
    $result = $LASTEXITCODE
    Write-Output ("Original batch exit: " + $result + "; retain all original receipts and RETURN-MANIFEST.json")
    exit $result
} finally { $env:GITHUB_TOKEN = $savedToken }
