#!/usr/bin/env python3
"""Generate one authenticated, relocatable PowerShell owner entry point.

Run only after original owner_batch.prepare has sealed real final-source inputs.
The recipe is derived from actual original archives, provider/job metadata and
upload logs. It accepts no placeholder IDs and does not edit runtime manifests.
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import sys
import tempfile

from recovery_acquire import SCHEMA, REPOSITORY, ENGINE_URL, digest, require, safe_member, producer_matches, upload_matches


def prepare(args):
    repo, packet_path, inputs = args.repo.resolve(), args.packet.resolve(), args.inputs.resolve()
    sys.path[:0] = [str(repo / "tools/admission_003/completion_002/qualification"),
                   str(repo / "tools/ci"), str(repo / "tools/rapier_production")]
    import owner_batch
    import download_godot_custody as downloader
    import runtime_publication
    packet = owner_batch.strict_json(packet_path)
    owner_batch.source_identity(repo, packet["source"], packet["tree"])
    owner_batch.verify_input_files(inputs, packet["inputs"])
    recipe = {"schema": SCHEMA, "repository": REPOSITORY, "source": packet["source"], "tree": packet["tree"],
        "owner_packet_sha256": digest(packet_path), "engine_url": ENGINE_URL, "artifacts": {}, "members": {},
        "scope": "Fixed original provider artifacts and original owner packet; no admission, runtime substitution or new build"}
    with tempfile.TemporaryDirectory(prefix="owner-acquisition-review-") as temporary:
        roots = {}
        for kind in ("evaluator", "native"):
            metadata_path, producer_path, log_path, archive_path = (
                getattr(args, kind + suffix).resolve() for suffix in ("_metadata", "_producer", "_log", "_archive"))
            metadata = owner_batch.strict_json(metadata_path)
            producer = owner_batch.strict_json(producer_path)
            runtime_publication.original_archive(metadata, packet["source"])
            require(metadata.get("expired") is False, "Original artifact has expired")
            row = {"artifact_id": metadata["id"], "name": metadata["name"], "api_head_sha": packet["source"],
                "artifact_digest": metadata["digest"], "bytes": metadata["size_in_bytes"],
                "run_id": metadata["workflow_run"]["id"],
                "producer": {key: producer[key] for key in ("id", "run_id", "run_attempt", "name")},
                "provider_metadata_sha256": digest(metadata_path), "original_producer_log_sha256": digest(log_path)}
            producer_matches(producer, row["producer"], packet["source"])
            require(producer["run_id"] == row["run_id"], "Original producer and artifact runs differ")
            upload_matches(log_path.read_bytes(), row)
            raw = archive_path.read_bytes()
            require(len(raw) == row["bytes"] and hashlib.sha256(raw).hexdigest() == row["artifact_digest"][7:],
                    "Original archive hash or size differs")
            roots[kind] = Path(temporary) / kind
            roots[kind].mkdir()
            downloader.extract(raw, roots[kind])
            recipe["artifacts"][kind] = row
        for name, expected in packet["inputs"].items():
            safe_member(name)
            if name == "godot-windows.zip":
                continue
            kind = "native" if name.startswith("native-candidate/") else "evaluator"
            matches = [path for path in roots[kind].rglob("*") if path.is_file()
                and path.stat().st_size == expected["bytes"] and digest(path) == expected["sha256"]]
            require(len(matches) == 1, "Original input member missing or ambiguous: " + name)
            recipe["members"][name] = {"kind": kind, "member": matches[0].relative_to(roots[kind]).as_posix()}
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    target_packet = output / "owner-packet.json"
    if target_packet != packet_path:
        require(not target_packet.exists(), "Recovery packet destination already exists")
        shutil.copyfile(packet_path, target_packet)
    recipe_path = output / "owner-acquisition.json"
    require(not recipe_path.exists(), "Recovery recipe destination already exists")
    recipe_path.write_text(json.dumps(recipe, indent=2, sort_keys=True) + "\n")
    helper = output / "recovery_acquire.py"
    require(not helper.exists(), "Recovery helper destination already exists")
    shutil.copyfile(Path(__file__).with_name("recovery_acquire.py"), helper)
    script = POWERSHELL.replace("__PACKET_SHA256__", digest(target_packet)).replace(
        "__RECIPE_SHA256__", digest(recipe_path)).replace("__HELPER_SHA256__", digest(helper))
    (output / "Run-Owner-Batch.ps1").write_text(script, encoding="utf-8")
    files = {path.name: {"sha256": digest(path), "bytes": path.stat().st_size}
             for path in (target_packet, recipe_path, helper, output / "Run-Owner-Batch.ps1")}
    (output / "RECOVERY-MANIFEST.json").write_text(json.dumps({"source": packet["source"], "tree": packet["tree"],
        "scope": "Prepared acquisition and execution only; no owner hardware was accessed", "files": files}, indent=2, sort_keys=True) + "\n")
    print(json.dumps({"ok": True, "source": packet["source"], "files": files}, indent=2))


POWERSHELL = r'''param(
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
foreach ($entry in @(@($packetPath,"__PACKET_SHA256__"), @($recipePath,"__RECIPE_SHA256__"), @($helper,"__HELPER_SHA256__"))) {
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
'''


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("repo", "packet", "inputs", "output"):
        parser.add_argument("--" + name, type=Path, required=True)
    for kind in ("evaluator", "native"):
        for suffix in ("archive", "metadata", "producer", "log"):
            parser.add_argument("--" + kind + "-" + suffix, type=Path, required=True)
    prepare(parser.parse_args())


if __name__ == "__main__":
    main()
