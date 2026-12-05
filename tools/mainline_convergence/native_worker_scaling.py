#!/usr/bin/env python3
"""Complete native worker windows using authenticated main/cumulative controls."""
from __future__ import annotations
import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import subprocess

from verify_windows_results import native_metrics

ACCEPTED_MAIN = "7b991938a2b66e3d82e062873eac654eada02282"
ROLES = ("accepted_main", "cumulative")
WORKERS = (1, 2, 4, 6)
REPEATS = 3


def inventory() -> list[tuple]:
    return [(workload, side, workers, warmup, ticks, repeat, role)
            for workload, side, ticks in (("wave_dam", 512, 300), ("game_mixed", 2048, 120))
            for warmup in (0, 250) for workers in WORKERS for repeat in range(REPEATS)
            for role in (ROLES if repeat % 2 == 0 else tuple(reversed(ROLES)))]


def validate_identity(identity: dict, source: str) -> dict:
    if (not re.fullmatch(r"[0-9a-f]{40}", source) or identity.get("source_sha") != source
            or identity.get("status") != "verified" or identity.get("platform") not in ("linux", "windows")):
        raise ValueError("Missing exact-source control identity")
    controls = identity.get("controls", {})
    for role, expected in (("accepted_main", ACCEPTED_MAIN), ("cumulative", source)):
        value = controls.get(role, {})
        digest = value.get("executables", {}).get("engine_bench", "")
        if value.get("source_commit") != expected or value.get("mode") != "release" or not re.fullmatch(r"[0-9a-f]{64}", digest):
            raise ValueError("Foreign or non-release worker control: " + role)
    return controls


def check_rows(rows: list[dict], identity: dict, source: str) -> int:
    controls = validate_identity(identity, source)
    if len(rows) != len(inventory()):
        raise ValueError("Incomplete native worker inventory")
    for row, expected in zip(rows, inventory()):
        workload, side, workers, warmup, ticks, repeat, role = expected
        if (row.get("role") != role or row.get("repeat") != repeat or row.get("harness_sha") != source
                or row.get("source_sha") != controls[role]["source_commit"] or row.get("passed") is not True
                or row.get("exit") != 0 or row.get("executable_sha256") != controls[role]["executables"]["engine_bench"]
                or row.get("environment") != {"ENGINE_BENCH_PJT": "2"}
                or row.get("command", [])[1:] != [workload, str(side), str(workers), str(warmup), str(ticks), "--diag"]):
            raise ValueError("Unsuccessful, reordered or foreign native worker observation")
        measured = row.get("measurement", {})
        fields = dict(workload=workload, side=side, workers=workers, warmup=warmup,
                      ticks=ticks, completed_ticks=warmup + ticks)
        if any(measured.get(key) != value for key, value in fields.items()):
            raise ValueError("Incomplete or mismatched native worker semantic window")
        native_metrics(measured)
    return len(rows)


def host_metadata(source: str) -> dict:
    result = {"source_sha": source, "observed_at_utc": datetime.now(timezone.utc).isoformat(),
              "system": platform.system(), "release": platform.release(), "machine": platform.machine(),
              "logical_processors": os.cpu_count(), "processor": platform.processor(),
              "scope": "Execution host observation, not owner hardware or graphical performance"}
    if platform.system() == "Linux":
        cpu = Path("/proc/cpuinfo").read_text(encoding="utf-8")
        result["cpu_models"] = sorted(set(re.findall(r"^model name\s*:\s*(.+)$", cpu, re.MULTILINE)))
        for line in Path("/proc/meminfo").read_text().splitlines():
            if line.startswith(("MemTotal:", "MemAvailable:")):
                name, value, unit = line.split()
                result[name.rstrip(":") + "_" + unit] = int(value)
    elif platform.system() == "Windows":
        command = ("$p=@(Get-CimInstance Win32_Processor | Select-Object Name,Manufacturer,"
                   "NumberOfCores,NumberOfLogicalProcessors);$o=Get-CimInstance Win32_OperatingSystem;"
                   "@{processors=$p;caption=$o.Caption;total_visible_memory_kib=$o.TotalVisibleMemorySize;"
                   "free_physical_memory_kib=$o.FreePhysicalMemory}|ConvertTo-Json -Depth 5 -Compress")
        try:
            result["windows"] = json.loads(subprocess.check_output(
                ["powershell.exe", "-NoLogo", "-NoProfile", "-NonInteractive", "-Command", command],
                text=True, timeout=30))
        except (OSError, ValueError, subprocess.SubprocessError) as error:
            result["hardware_query_error"] = str(error)
    return result


def execute(controls_path: Path, identity: dict, source: str, output: Path) -> None:
    controls = validate_identity(identity, source)
    suffix = ".exe" if identity["platform"] == "windows" else ""
    binaries = {role: (controls_path / role / ("engine_bench" + suffix)).resolve() for role in ROLES}
    for role, binary in binaries.items():
        if hashlib.sha256(binary.read_bytes()).hexdigest() != controls[role]["executables"]["engine_bench"]:
            raise ValueError("Worker executable differs from authenticated build: " + role)
    output.parent.mkdir(parents=True, exist_ok=True)
    output.with_suffix(".host.json").write_text(json.dumps(host_metadata(source), indent=2) + "\n", encoding="utf-8")
    rows = []
    with output.open("x", encoding="utf-8") as stream:
        for workload, side, workers, warmup, ticks, repeat, role in inventory():
            command = [str(binaries[role]), workload, str(side), str(workers), str(warmup), str(ticks), "--diag"]
            row = dict(role=role, repeat=repeat, harness_sha=source, source_sha=controls[role]["source_commit"],
                       executable_sha256=controls[role]["executables"]["engine_bench"], command=command,
                       environment={"ENGINE_BENCH_PJT": "2"})
            env = {key: value for key, value in os.environ.items() if not key.startswith("ENGINE_BENCH_")}
            env.update(row["environment"])
            try:
                result = subprocess.run(command, env=env, capture_output=True, text=True, timeout=180)
                row["exit"] = result.returncode
                measured = [json.loads(line) for line in result.stdout.splitlines() if line.startswith("{")]
                if result.returncode != 0 or len(measured) != 1:
                    raise ValueError(f"exit={result.returncode}; JSON rows={len(measured)}; {result.stderr[-1000:]}")
                row.update(measurement=measured[0], passed=True)
            except (OSError, ValueError, subprocess.TimeoutExpired) as error:
                row.update(passed=False, error=str(error))
            rows.append(row)
            stream.write(json.dumps(row, sort_keys=True) + "\n")
            stream.flush()
            print(json.dumps(row, sort_keys=True), flush=True)
    for role, binary in binaries.items():
        if hashlib.sha256(binary.read_bytes()).hexdigest() != controls[role]["executables"]["engine_bench"]:
            raise ValueError("Worker executable changed during measurement: " + role)
    count = check_rows(rows, identity, source)
    output.with_suffix(".verified.json").write_text(json.dumps({"source_sha": source,
        "status": "passed", "observations": count, "workers": WORKERS, "repeats": REPEATS,
        "scope": "Native semantic ticks only; Mixed has zero transient masks and no physical actors"}, indent=2) + "\n", encoding="utf-8")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--controls", type=Path, required=True)
    parser.add_argument("--identity", type=Path, required=True)
    parser.add_argument("--source-sha", required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    execute(args.controls, json.loads(args.identity.read_text(encoding="utf-8")), args.source_sha, args.out)


if __name__ == "__main__":
    main()
