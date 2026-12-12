#!/usr/bin/env python3
"""Prepare and execute one fail-closed physical batch for an exact candidate.

Preparation requires actual source-matched evaluator/native/engine bytes and
uses the original validators. It cannot manufacture a package identity from a
plan. Execution preserves original commands and watchdogs and records failure
without preventing independent later gates from running.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import time
import zipfile

from coverage_inventory import RUNTIME_PATHS, digest, require, strict_json, untracked_source
import owner_adjudication

BASE = Path(__file__).resolve().parents[4]
SELF = "tools/admission_003/completion_002/qualification/owner_batch.py"
ADAPTER = "tools/admission_003/completion_002/qualification/isolated_cli.py"
DEPENDENCY = "tools/admission_003/completion_002/qualification/coverage_inventory.py"
NATIVE = "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"
RAPIER = "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"

# These are the original supervisors' generated framebuffer directories, not
# arbitrary PNGs found inside the evaluator, imported project or user profiles.
PNG_EVIDENCE_DIRECTORIES = frozenset({
    "independent-evaluator/execution/cumulative-workbench-images",
    "independent-evaluator/execution/collision-images",
    "independent-evaluator/execution/fresh-zip-mechanical-consumers-images",
    "independent-evaluator/execution/fresh-zip-objectshard-images",
    "water-mature-original/test_workbench_water_composition_native-artifacts",
    "water-mature-original/test_megaflora_performance_app-artifacts",
    "mature-repeat/test_megaflora_performance_app-artifacts",
    "main-complete-shader-off/01-test_cumulative_mechanical_workbench/captures",
})
PNG_EVIDENCE_FILES = frozenset({
    "owner-main1080/main1080/owner-main1080-after-timing.png",
})


def return_manifest(output):
    """Hash only evidence files, including the explicitly generated witnesses."""
    output = Path(output)
    retained = {}
    for path in sorted(output.rglob("*")):
        relative = path.relative_to(output)
        # A symlink anywhere below the output root cannot import outside data.
        if (not path.is_file() or path.is_symlink()
                or any(parent.is_symlink() for parent in path.parents if parent != output and output in parent.parents)
                or any(part in {"profiles","profile","standalone","user-data"} for part in relative.parts)
                or relative.parts[:2] == ("independent-evaluator","fresh physics ZIP with spaces")
                or any(part.endswith(("-user","-profile")) or part.startswith("userdata") for part in relative.parts)):
            continue
        extension = path.suffix.lower()
        explicit_png = extension == ".png" and (relative.parent.as_posix() in PNG_EVIDENCE_DIRECTORIES
            or relative.as_posix() in PNG_EVIDENCE_FILES)
        if extension not in (".json", ".jsonl", ".log", ".txt", ".csv") and not explicit_png:
            continue
        if relative.as_posix() == "RETURN-MANIFEST.json":
            continue
        retained[relative.as_posix()] = {"sha256": digest(path), "bytes": path.stat().st_size}
    return retained


def source_identity(repo, source, tree):
    def git(*command):
        return subprocess.check_output(["git", "-C", str(repo), *command], timeout=60).decode().strip()
    require(git("rev-parse", "HEAD") == source and git("rev-parse", "HEAD^{tree}") == tree,
            "Source checkout differs from the frozen candidate")
    require(not git("diff", "--name-only", "HEAD", "--", ".", ":!godot/.godot",
                    *(":!" + path for path in RUNTIME_PATHS)),
            "Tracked candidate inputs differ outside separately authenticated desktop runtimes")
    sys.path.insert(0, str(repo / "tools/ci"))
    require(not untracked_source(repo),
            "Untracked or ignored source could change the sealed owner execution")


def commands(source, inputs, output, extraction, evaluator_name):
    """No smoke-only population, timeout override or source substitution option."""
    common = ["--expected-source", source]
    engine = ["--godot-archive", str(inputs / "godot-windows.zip")]
    native = ["--native-candidate", str(inputs / "native-candidate")]
    require(Path(evaluator_name).name == evaluator_name and "/" not in evaluator_name and "\\" not in evaluator_name,
            "Evaluator must keep its original safe basename")
    archive = ["--archive", str(inputs / evaluator_name), "--delivery-receipt", str(inputs / "delivery-receipt.json")]
    rows = []
    for repeat in range(1, 4):
        label = f"portable-cold-{repeat}"
        rows.append({"label": label, "script": "tools/ci/foundation_portable_readback.py",
            "arguments": [*archive, *common, "--output", str(output / label),
                          "--extraction-root", str(extraction / label)],
            "gate": "Original three CMD90 routes, natural retirement; fresh profile is not shader-cache cold proof"})
    rows.append({"label": "independent-evaluator", "script": "tools/rapier_production/review_evaluator.py",
        "arguments": [*archive, *common, "--output", str(output / "independent-evaluator")],
        "gate": "Original complete extracted evaluator reviewer, including functional installed-world Main60"})
    rows.append({"label": "main-complete-shader-off",
        "script": "tools/admission_003/completion_002/qualification/run_candidate_controls.py",
        "arguments": ["--platform", "windows", "--group", "main", "--material-domain", "off",
                      "--static-region-cache", "off", *common, *engine, *native,
                      "--output", str(output / "main-complete-shader-off")],
        "gate": "Original actual Main complete-shader functional population; fixture-local Main60 readiness and separate original600 process watchdog; seven fresh profile roots, regional OFF",
        "clock_receipts": {
            "process": "scoped-candidate.json cases[].process.seconds and timeout_seconds",
            "requested_world": "Original raw WORKBENCH_LAUNCH_PROGRESS elapsed_msec for requested-world submission/return; engine clock, not fixture-local elapsed time",
            "readiness_predicate": "Unchanged original fixture until() 60000ms; original terminal checks/failures remain authoritative"}})
    for label, selection in (("water-mature-original", "both"), ("mature-repeat", "megaflora")):
        rows.append({"label": label, "script": "tools/ci/run_foundation_regressions.py",
            "arguments": ["--platform", "windows", "--case", selection, *common, *engine, *native,
                          "--output", str(output / label)],
            "gate": "Original literal 1200-second case watchdog, full scientific population and natural completion"})
    controls = (("palette", ["--standalone-palette", "--candidate-palette"]),
                ("prepass", ["--cache-probe"]), ("sampling", ["--sampling-probe"]),
                ("emission", ["--emission-probe"]), ("history", ["--history-probe"]),
                ("particles", ["--particle-probe", *native]))
    for label, flags in controls:
        rows.append({"label": label, "script": "tools/ci/probe_foundation_display_split.py",
            "arguments": [*common, *engine, *flags, "--output", str(output / label)],
            "gate": "Original complete registered component population and strict unchanged oracle"})
    rows.append({"label": "main-cache-abba", "script": "tools/ci/probe_foundation_main_frames.py",
        "arguments": [*common, *engine, *native, "--output", str(output / "main-cache-abba")],
        "gate": "Original ON/OFF/OFF/ON natural Main frames at its registered 1280x900; not owner1080p acceptance"})
    rows.append({"label": "owner-main1080", "script": "tools/admission_003/completion_002/qualification/run_owner_main1080.py",
        "arguments": [*common, *engine, *native, "--output", str(output / "owner-main1080")],
        "gate": "Additional1920x1080 ordinary Main raw frames/tails over unchanged original producer/World/Midge; actual adapter/VSync recorded"})
    rows.append({"label":"material-domain-render-controls",
        "script":"tools/admission_003/completion_002/qualification/run_candidate_controls.py",
        "arguments":["--platform","windows","--group","render-controls","--material-domain","default",
                     *common,*engine,*native,"--output",str(output/"material-domain-render-controls")],
        "gate":"Actual owner ANGLE complete registered domain59 plus all additional masks/fallback and exact HDR/adverse controls"})
    rows.append({"label":"static-region-render-controls",
        "script":"tools/admission_003/completion_002/qualification/run_candidate_controls.py",
        "arguments":["--platform","windows","--group","region-render-controls","--material-domain","default",
                     "--static-region-cache","on",*common,*engine,*native,"--output",str(output/"static-region-render-controls")],
        "gate":"Additional complete owner ANGLE static-region HDR, history, alpha and lifetime controls; original oracle and 1200-second watchdog"})
    rows.append({"label": "static-region-abba",
        "script": "tools/admission_003/completion_002/presentation/run_domain_abba.py",
        "arguments": ["--mode", "region", *common, *engine, *native,
                      "--output", str(output / "static-region-abba")],
        "gate": "Existing complete same-host regional ON/OFF/OFF/ON observation with ordinary startup policy and literal1200 supervisor; no Mature-rest or production-default promotion"})
    for mode in ("visual", "natural", "cold"):
        label = "full-history-" + mode
        rows.append({"label": label, "script": f"tools/ci/probe_foundation_full_history_{mode}.py",
            "arguments": [*common, *engine, "--output", str(output / label)],
            "gate": "Original explicit full-history experiment; visual retains106 rows/212 comparisons; no ordinary Main promotion"})
    return rows


def verify_input_files(inputs, files):
    for name, item in files.items():
        path = (inputs / name).resolve(strict=True)
        require(path.is_relative_to(inputs.resolve()), "Input escaped root")
        require(path.stat().st_size == item["bytes"] and digest(path) == item["sha256"],
                "Input differs from sealed packet: " + name)


def prepare(args):
    repo, inputs = args.repo.resolve(strict=True), args.inputs.resolve(strict=True)
    source_identity(repo, args.expected_source, args.expected_tree)
    sys.path[:0] = [str(repo / "tools/ci"), str(repo / "tools/rapier_production"),
                   str(repo / "tools/rapier_synthesis")]
    import native_candidate_identity as native_identity
    import run_windows_godot_regressions as windows
    import foundation_portable_readback as portable
    import review_evaluator as review
    native = native_identity.verify(repo, inputs / "native-candidate")
    require(native["source_commit"] == args.expected_source and native["source_tree"] == args.expected_tree,
            "Final native producer must match this exact source")
    windows.verify_retained_runtime(repo, native_candidate=inputs / "native-candidate")
    delivery = strict_json(inputs / "delivery-receipt.json")
    evaluator_name = delivery.get("zip", "")
    require(evaluator_name and Path(evaluator_name).name == evaluator_name and "/" not in evaluator_name and "\\" not in evaluator_name,
            "Evaluator must retain the original delivery basename")
    archive, engine = inputs / evaluator_name, inputs / "godot-windows.zip"
    manifest = review.validate_archive(archive, delivery, args.expected_source, args.expected_tree)
    portable.verify_source_manifest(manifest, args.expected_source, args.expected_tree, windows.GODOT_VERSION)
    require(native["sha256"] == manifest["runtime"]["native"]["runtime_sha256"],
            "Delivered native runtime differs from the fresh final-source producer")
    sha512 = hashlib.sha512()
    with engine.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            sha512.update(block)
    require(sha512.hexdigest() == windows.GODOT_SHA512, "Windows engine archive differs from original pin")
    with zipfile.ZipFile(engine) as bundle:
        require(bundle.testzip() is None, "Engine archive CRC failure")
        for engine_member, expected in ((portable.GUI, manifest["engine"]["runtime_sha256"]),
                               (portable.CONSOLE, manifest["engine"]["console_sha256"])):
            require(len([entry for entry in bundle.infolist() if entry.filename == engine_member]) == 1,
                    "Engine archive member missing or duplicated")
            require(hashlib.sha256(bundle.read(engine_member)).hexdigest() == expected,
                    "Delivered engine differs from the pinned official archive")
    paths = [archive, engine, inputs / "delivery-receipt.json"]
    paths += [path for path in sorted((inputs / "native-candidate").rglob("*")) if path.is_file()]
    files = {path.relative_to(inputs).as_posix(): {"sha256": digest(path), "bytes": path.stat().st_size}
             for path in paths}
    support = {name: digest(repo / name) for name in (SELF, ADAPTER, DEPENDENCY,
        "tools/admission_003/completion_002/qualification/owner_adjudication.py",
        "tools/admission_003/completion_002/qualification/owner_cache_custody.py",
        "tools/admission_003/completion_002/qualification/run_candidate_controls.py",
        "tools/admission_003/completion_002/qualification/static_region_readback.py",
        "tools/admission_003/completion_002/qualification/run_owner_main1080.py",
        "tools/admission_003/completion_002/qualification/owner_main_1080.gd",
        "tools/admission_003/completion_002/presentation/run_domain_abba.py",
        "tools/admission_003/completion_002/presentation/region_abba.gd",
        "tools/admission_003/completion_002/presentation/readback_region.py",
        "tools/admission_003/completion_002/presentation/readback.py")}
    packet = {"schema": "cybersand.admission003.owner-batch.v1", "source": args.expected_source,
        "tree": args.expected_tree, "inputs": files, "support": support, "evaluator_name": evaluator_name,
        "native_sha256": native["sha256"], "engine": manifest["engine"],
        "rapier_sha256": manifest["runtime"]["rapier"]["runtime_sha256"],
        "rectangle_cap": 32768, "godot_version": windows.GODOT_VERSION,
        "owner_platform": "Windows11, Ryzen5 5600X, TITAN RTX,1920x1080,ANGLE/D3D11",
        "required_physical_configuration": owner_adjudication.OWNER_CONFIGURATION,
        "disposition": "Experimental / Draft / HOLD", "physical_acceptance": False,
        "uncovered_physical_gates": ["Authenticate shader/driver-cache coldness; fresh profiles alone are insufficient",
            "Assess actual1920x1080 Main600-sample windows against60FPS and required frame tails; orbital workload scope is explicit",
            "Owner configuration accessibility and interactive visual acceptance"],
        "scope": "Sealed inputs and unchanged original commands; final original readers and physical evidence remain authoritative"}
    args.output.mkdir(parents=True, exist_ok=False)
    (args.output / "owner-packet.json").write_text(json.dumps(packet, indent=2, sort_keys=True) + "\n")
    (args.output / "Run-Owner-Batch.ps1").write_text(POWERSHELL, encoding="utf-8")
    print("Prepared exact-source owner batch:", args.output / "Run-Owner-Batch.ps1")


def run(args):
    require(os.name == "nt", "Physical batch execution requires actual Windows")
    packet = strict_json(args.packet)
    require(packet.get("schema") == "cybersand.admission003.owner-batch.v1", "Owner packet schema differs")
    repo, inputs, output = args.repo.resolve(strict=True), args.inputs.resolve(strict=True), args.output.resolve()
    source_identity(repo, packet["source"], packet["tree"])
    verify_input_files(inputs, packet["inputs"])
    for name, expected in packet["support"].items():
        require(digest(repo / name) == expected, "Owner support changed: " + name)
    require(digest(repo / NATIVE) == packet["native_sha256"], "Checkout native runtime differs")
    require(digest(repo / RAPIER) == packet["rapier_sha256"], "Checkout Rapier runtime differs")
    require(" " not in str(args.extraction_root), "Cold short-path extraction parent must not contain spaces")
    require(not args.extraction_root.exists(), "Extraction parent must be new")
    output.mkdir(parents=True, exist_ok=False)
    results = {"schema": "cybersand.admission003.owner-batch-results.v1", "source": packet["source"],
        "tree": packet["tree"], "packet_sha256": digest(args.packet), "rows": [],
        "disposition": "Experimental / Draft / HOLD", "physical_acceptance": False,
        "driver_cache_coldness": "unverified", "complete": False,
        "uncovered_physical_gates": packet["uncovered_physical_gates"]}
    results["hardware_census"] = owner_adjudication.retain_hardware(args.hardware_receipt,output)
    def save():
        (output / "batch-results.json").write_text(json.dumps(results, indent=2, sort_keys=True) + "\n")
    save()
    for entry in commands(packet["source"], inputs, output, args.extraction_root, packet["evaluator_name"]):
        source_identity(repo, packet["source"], packet["tree"])
        label = entry["label"]
        command = [sys.executable, "-B", str(repo / ADAPTER), "--repo", str(repo),
            "--expected-source", packet["source"], "--expected-tree", packet["tree"],
            "--profile-root", str(output / (label + "-children")), "--script", entry["script"],
            "--", *entry["arguments"]]
        row = {**entry, "command": command, "status": "running", "returncode": None}
        results["rows"].append(row)
        save()
        print("Running", label, flush=True)
        start = time.monotonic()
        with (output / (label + "-supervisor.log")).open("w", encoding="utf-8") as log:
            # The original supervisors retain their literal per-process clocks,
            # Windows process-tree ownership and timeout cleanup. No added grace.
            process = subprocess.run(command, cwd=repo, stdout=log, stderr=subprocess.STDOUT)
        row.update(returncode=process.returncode, seconds=time.monotonic() - start,
            status="returned_zero; original evidence review required" if process.returncode == 0 else "failed",
            log_sha256=digest(output / (label + "-supervisor.log")))
        if label.startswith("portable-cold-"):
            try:
                row["owner_adjudication"]=owner_adjudication.portable(output/label,packet["source"],
                    cache_directory=output/(label+"-children"),tree=packet["tree"])
            except Exception as error:
                row["owner_adjudication"]={"ok":False,"error":type(error).__name__+": "+str(error)}
                row["status"]="failed additive owner adjudication; original process status retained"
        if label == "owner-main1080":
            try:
                row["physical_configuration"] = owner_adjudication.physical_configuration(
                    output / label, output / results["hardware_census"]["file"], results["hardware_census"], packet)
            except Exception as error:
                row["physical_configuration"] = {"ok": False, "error": type(error).__name__ + ": " + str(error)}
                row["status"] = "failed physical configuration identity; original process status retained"
        try:
            row["cache_custody"] = owner_adjudication.cache_before_launches(
                output/(label+"-children"),packet["source"],packet["tree"])
        except Exception as error:
            row["cache_custody"] = {"ok":False,"error":type(error).__name__+": "+str(error)}
            row["status"] = "failed additive cache custody; original process status retained"
        save()
    source_identity(repo, packet["source"], packet["tree"])
    verify_input_files(inputs, packet["inputs"])
    results["complete"] = True
    results["all_commands_returned_zero"] = all(row["returncode"] == 0 for row in results["rows"])
    results["all_additive_owner_checks_passed"] = all(row.get("owner_adjudication",{}).get("ok",True)
        and row.get("physical_configuration",{}).get("ok",True)
        and row.get("cache_custody",{}).get("ok") is True for row in results["rows"])
    save()
    # Only generated evidence is enumerated. User profiles, imported projects,
    # runtime copies and compiler artifacts are deliberately not return payloads.
    retained = return_manifest(output)
    (output / "RETURN-MANIFEST.json").write_text(json.dumps(retained, indent=2, sort_keys=True) + "\n")
    return 0 if results["all_commands_returned_zero"] and results["all_additive_owner_checks_passed"] else 1


POWERSHELL = r'''param(
    [Parameter(Mandatory=$true)][string]$SourceRoot,
    [Parameter(Mandatory=$true)][string]$InputsRoot,
    [Parameter(Mandatory=$true)][string]$OutputRoot,
    [Parameter(Mandatory=$true)][string]$ExtractionRoot,
    [string]$Python = "python"
)
$ErrorActionPreference = "Stop"
$packet = Join-Path $PSScriptRoot "owner-packet.json"
$script = Join-Path $SourceRoot "tools/admission_003/completion_002/qualification/owner_batch.py"
# Run serially on the idle owner machine. No timer, power, driver or cache policy
# is changed. The source and every package/runtime digest are checked in Python.
$hardwarePath = $OutputRoot + "-hardware.json"
if (Test-Path $hardwarePath) { throw "Hardware receipt already exists" }
@{ cpu=@(Get-CimInstance Win32_Processor | Select-Object Name,NumberOfCores,NumberOfLogicalProcessors);
   gpu=@(Get-CimInstance Win32_VideoController | Select-Object Name,PNPDeviceID,DriverVersion,CurrentHorizontalResolution,CurrentVerticalResolution);
   os=@(Get-CimInstance Win32_OperatingSystem | Select-Object Caption,Version,BuildNumber);
   physicalAcceptance=$false; driverCacheColdness="unverified" } |
    ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $hardwarePath -Encoding UTF8
& $Python -B $script run --packet $packet --repo $SourceRoot --inputs $InputsRoot --output $OutputRoot --extraction-root $ExtractionRoot --hardware-receipt $hardwarePath
$result = $LASTEXITCODE
Write-Output ("Original batch exit: " + $result + "; inspect all original receipts and RETURN-MANIFEST.json")
exit $result
'''


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)
    for name in ("prepare", "run"):
        command = sub.add_parser(name)
        command.add_argument("--repo", type=Path, required=True)
        command.add_argument("--inputs", type=Path, required=True)
        command.add_argument("--output", type=Path, required=True)
        if name == "prepare":
            command.add_argument("--expected-source", required=True)
            command.add_argument("--expected-tree", required=True)
        else:
            command.add_argument("--packet", type=Path, required=True)
            command.add_argument("--extraction-root", type=Path, required=True)
            command.add_argument("--hardware-receipt", type=Path, required=True)
    args = parser.parse_args(argv)
    return prepare(args) if args.command == "prepare" else run(args)


if __name__ == "__main__":
    raise SystemExit(main())
