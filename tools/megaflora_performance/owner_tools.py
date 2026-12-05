#!/usr/bin/env python3
"""Local owner verification, bounded diagnostics and ready native comparison."""
from __future__ import annotations
import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import platform
import subprocess
import sys
sys.dont_write_bytecode = True

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("verify", "diagnostics", "compare", "exercise"))
    parser.add_argument("--package", type=Path, required=True)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--workers", nargs="+", type=int, choices=range(1, 17), default=[1, 4])
    parser.add_argument("--full", action="store_true")
    parser.add_argument("--noninteractive", action="store_true", help="Used by extracted-delivery qualification")
    args = parser.parse_args()
    package = args.package.resolve(strict=True)
    script = package / "source/tools/megaflora_performance/package.py"
    if args.command == "verify":
        raise SystemExit(subprocess.call([sys.executable, "-B", str(script), "verify", "--output", str(package)]))
    stamp = datetime.now(timezone.utc).strftime("%Y%m%d-%H%M%S-%f")
    output = (args.output or package.parent / ("CyberSand-Megaflora-" + args.command + "-" + stamp)).resolve()
    if output.exists() or output.is_relative_to(package):
        parser.error("Use a new output directory outside the verified package")
    if args.command == "compare":
        command = [sys.executable, "-B", str(script.with_name("timing.py")), "--bundle", str(package / "native-comparison"),
                   "--output", str(output), "--full" if args.full else "--quick", "--workers", *map(str, args.workers)]
        print("Running original complete ABBA workloads. Results:", output, flush=True)
        raise SystemExit(subprocess.call(command))
    if args.command == "exercise":
        command = [sys.executable, "-B", str(script.with_name("app.py")), "--root", str(package / "source"),
                   "--candidate", str(package / "qualification/candidate"),
                   "--godot", str(package / "Godot_v4.7-stable_win64_console.exe"), "--evidence", str(output)]
        print("Opening the bounded ordinary Workbench forest exercise. Results:", output, flush=True)
        raise SystemExit(subprocess.call(command))
    output.mkdir(parents=True)
    manifest_path = package / "material-audition-evaluator.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    report = {"schema": "cybersand.megaflora-performance.owner-diagnostics.v1",
        "collected_utc": datetime.now(timezone.utc).isoformat(), "source_commit": manifest["source_commit"],
        "native_sha256": manifest["native_sha256"], "manifest_sha256": hashlib.sha256(manifest_path.read_bytes()).hexdigest(),
        "platform": platform.platform(), "machine": platform.machine(), "logical_cpus": os.cpu_count(),
        "physical_owner_acceptance": False, "scope": "Hardware and delivered identities only; no personal files or environment inventory"}
    if os.name == "nt":
        query = ("$ErrorActionPreference='Stop'; @{ cpu=@(Get-CimInstance Win32_Processor | "
            "Select-Object Name,NumberOfCores,NumberOfLogicalProcessors,MaxClockSpeed); "
            "gpu=@(Get-CimInstance Win32_VideoController | Select-Object Name,DriverVersion,CurrentHorizontalResolution,CurrentVerticalResolution); "
            "memory_bytes=(Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory } | ConvertTo-Json -Depth 5")
        try:
            powershell = Path(os.environ.get("SystemRoot", r"C:\Windows")) / "System32/WindowsPowerShell/v1.0/powershell.exe"
            result = subprocess.run([str(powershell), "-NoProfile", "-NonInteractive", "-Command", query],
                                    capture_output=True, text=True, timeout=30)
            report["hardware"] = json.loads(result.stdout) if result.returncode == 0 else {"query_exit_code": result.returncode}
        except (OSError, subprocess.SubprocessError, ValueError) as error:
            report["hardware_query_error"] = type(error).__name__
    target = output / "diagnostics.json"
    target.write_text(json.dumps(report, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    print("Local diagnostics saved:", target)

if __name__ == "__main__":
    main()
