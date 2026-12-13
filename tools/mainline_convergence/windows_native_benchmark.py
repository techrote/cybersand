#!/usr/bin/env python3
"""Package authenticated Windows native controls for compiler-free comparison."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/ci"))
CONTROL_SOURCES = {
    "accepted_main": "7b991938a2b66e3d82e062873eac654eada02282",
    "native_donor": "dcb3d450e14232cea143ff8b2227b9e9f2792c05",
    "admission_donor": "485cb89e7e50bdddb7681abfc6b271ed430cfc84",
}
TARGETS = {"engine_bench", "world_lifecycle", "test_epoch_wrap", "test_wave_mask_extremes"}


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def inventory(root: Path) -> dict[str, str]:
    return {p.relative_to(root).as_posix(): sha(p) for p in sorted(root.rglob("*"))
            if p.is_file() and p != root / "native-benchmark-manifest.json"}


def verify(root: Path, expected_source: str) -> dict:
    value = json.loads((root / "native-benchmark-manifest.json").read_text(encoding="utf-8"))
    if (value.get("schema") != "mainline-native-owner-benchmark-v1"
            or value.get("source_sha") != expected_source
            or value.get("scope") != "native-only; no graphical or coupled actor claim"
            or value.get("files_sha256") != inventory(root)):
        raise ValueError("Native benchmark source or complete payload inventory differs")
    controls = value.get("controls", {})
    if (set(controls) != {"accepted_main", "native_donor", "admission_donor", "cumulative"}
            or controls["cumulative"]["source_commit"] != expected_source):
        raise ValueError("Incomplete or foreign comparative controls")
    for role, control in controls.items():
        build = json.loads((root / role / "build.json").read_text(encoding="utf-8"))
        if (control.get("source_commit") != dict(CONTROL_SOURCES, cumulative=expected_source)[role]
                or set(control.get("executables", {})) != TARGETS
                or build.get("source_commit") != control["source_commit"]
                or build.get("harness_commit") != expected_source
                or build.get("mode") != "release" or build.get("status") != "passed"
                or build.get("target_platform") != "windows"
                or build.get("physical_hash_oracle", False)
                or build.get("executables") != control["executables"]):
            raise ValueError("Control build identity differs: " + role)
        for name, digest in control["executables"].items():
            if sha(root / role / (name + ".exe")) != digest:
                raise ValueError("Control binary identity differs: " + role + "/" + name)
    return value


def package(controls: Path, output: Path, archive: Path, source: str) -> dict:
    import mainline_control_manifest
    identity = mainline_control_manifest.verify(controls, source, "windows", False)
    if output.exists() or archive.exists():
        raise ValueError("Benchmark output and ZIP must be fresh")
    output.mkdir(parents=True)
    for role, control in identity["controls"].items():
        destination = output / role
        destination.mkdir()
        shutil.copy2(controls / role / "build.json", destination / "build.json")
        for name in control["executables"]:
            shutil.copy2(controls / role / (name + ".exe"), destination / (name + ".exe"))
    shutil.copy2(ROOT / "tools/mainline_convergence/compare_native.ps1", output / "compare_native.ps1")
    launcher = ('@echo off\r\nsetlocal\r\n'
        '"%SystemRoot%\\System32\\WindowsPowerShell\\v1.0\\powershell.exe" '
        '-NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0compare_native.ps1" '
        '-PackageRoot "%~dp0." -ExpectedSource ' + source + ' %*\r\nexit /b %errorlevel%\r\n')
    (output / "Compare Native.cmd").write_bytes(launcher.encode("utf-8"))
    sources = "\n".join(f"- {role}: `{control['source_commit']}`"
                        for role, control in identity["controls"].items())
    (output / "README.md").write_text(
        "# CyberSand native comparison\n\n"
        "Extract the whole archive. Close other heavy applications, then run `Compare Native.cmd`. "
        "No source compiler, Python, Git or installation is needed. Results are written beside "
        "the extracted folder, leaving the sealed payload unchanged.\n\n"
        "The default comparison alternates all four sources on Mixed2048 (0, 1, 5 and 10 native "
        "transient masks) and Wave512, separates cold from 250-tick warmup, and records p50/p95/"
        "p99/worst native tick latency, completed ticks, CPU time and process memory. "
        "Use `Compare Native.cmd -WorkerScaling` to compare 1, 2, 4 and 6 workers. "
        "The default uses six workers and two alternating repetitions.\n\n"
        "These are native-only controls. Transient masks are not actual Workbench actors or "
        "Rapier bodies; native ticks/s is not graphical FPS. The 250 ms Workbench admission "
        "objective must be measured separately in the actual application. "
        "The complete archive inventory and each executable are checked before execution.\n\n"
        "For a short package check only, use `Compare Native.cmd -Smoke`; its small fixture is "
        "not a performance result. A nonzero exit or incomplete receipt remains a failure.\n\n"
        "## Exact sources\n\n" + sources + "\n\n"
        "All arms use the current qualification harness. Original donor results retain their "
        "original host and source scope. This package does not modify an installed game, "
        "publish runtimes, grant physical acceptance, or merge any branch.\n", encoding="utf-8")
    manifest = {"schema": "mainline-native-owner-benchmark-v1", "source_sha": source,
                "scope": "native-only; no graphical or coupled actor claim",
                "controls": identity["controls"], "files_sha256": inventory(output)}
    (output / "native-benchmark-manifest.json").write_text(json.dumps(manifest, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    verify(output, source)
    archive.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(archive, "x", compression=zipfile.ZIP_DEFLATED) as zipped:
        for path in sorted(output.rglob("*")):
            if path.is_file():
                zipped.write(path, (Path(output.name) / path.relative_to(output)).as_posix())
    return {"source_sha": source, "archive": archive.name, "sha256": sha(archive),
            "size": archive.stat().st_size, "files": len(manifest["files_sha256"]),
            "status": "packaged-and-verified-not-yet-executed"}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    pack = commands.add_parser("package")
    pack.add_argument("--controls", type=Path, required=True)
    pack.add_argument("--output", type=Path, required=True)
    pack.add_argument("--archive", type=Path, required=True)
    pack.add_argument("--source-sha", required=True)
    pack.add_argument("--receipt", type=Path, required=True)
    check = commands.add_parser("verify")
    check.add_argument("directory", type=Path)
    check.add_argument("--source-sha", required=True)
    args = parser.parse_args()
    if args.command == "package":
        if subprocess.check_output(["git", "-C", str(ROOT), "rev-parse", "HEAD"], text=True).strip() != args.source_sha:
            raise ValueError("Package source differs from checked out harness")
        value = package(args.controls.resolve(), args.output.resolve(), args.archive.resolve(), args.source_sha)
        args.receipt.parent.mkdir(parents=True, exist_ok=True)
        args.receipt.write_text(json.dumps(value, indent=2) + "\n", encoding="utf-8")
    else:
        value = verify(args.directory.resolve(), args.source_sha)
        value = {"source_sha": value["source_sha"], "status": "verified", "files": len(value["files_sha256"])}
    print(json.dumps(value, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
