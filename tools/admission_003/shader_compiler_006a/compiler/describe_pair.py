#!/usr/bin/env python3
"""Disassemble actual standalone palette programs after application clocks.

Consumes only the standalone adapter's natural successful extraction, preserving
its distinct scope. Reuses the existing pinned D3DDisassemble implementation;
does not call D3DCompile, execute a shader, or infer actual compile flags. All
complete pixel bytecodes and extraction/source identities are checked before
and after readback. No Main/cold, numerical or performance credit is granted.
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import subprocess

import describe_dxbc as existing

ROOT = existing.ROOT
probe = existing.probe
require = existing.require
MAX_PROGRAMS = 32
MAX_TOTAL_ASSEMBLY = 64 * 1024 * 1024


def collect(folder: Path, expected_source: str) -> list[dict]:
    results = []
    receipts = sorted(folder.glob("*/emitted-programs/extraction.json"))
    require(1 <= len(receipts) <= 4, "Missing or excessive standalone arm receipts")
    for receipt_path in receipts:
        receipt = json.loads(receipt_path.read_text(encoding="utf-8"))
        require(receipt.get("schema") == "cybersand.006a.standalone-pair-emission.v1"
                and receipt.get("status") == "extracted",
                "Natural standalone extraction required")
        process = receipt.get("producer_process", {})
        require(process.get("exit_code") == 0 and process.get("timed_out") is False
                and process.get("completed_before_watchdog") is True
                and process.get("tree_closed") is True and process.get("had_survivors") is False,
                "Original standalone natural-zero owned-process contract failed")
        require(receipt.get("angle_revision") == probe.ANGLE
                and receipt.get("actual_compile_flags_observed") is False,
                "Pinned standalone representation metadata missing")
        inputs = receipt.get("observer_inputs", {})
        require(inputs and all(isinstance(key, str) and not Path(key).is_absolute()
                               and ".." not in Path(key).parts for key in inputs),
                "Explicit repository observer inventory required")
        for name, digest in inputs.items():
            raw = subprocess.check_output(["git", "show", expected_source + ":" + name],
                                          cwd=ROOT, timeout=30)
            require(probe.sha(raw) == digest, "Standalone observer differs from requested source")
        require(receipt.get("palette_program_count") == len(receipt.get("programs", [])),
                "Standalone program population differs")
        expected_files = set()
        for program in receipt["programs"]:
            for pixel in program["pixels"]:
                path = Path(pixel["file"]).resolve(strict=True)
                require(path.is_relative_to(receipt_path.parent.resolve()) and not path.is_symlink(),
                        "Pixel executable escaped the owned extraction")
                identity = probe.identity(path)
                require(identity["sha256"] == pixel["sha256"] and identity["bytes"] == pixel["bytes"],
                        "Actual complete pixel executable differs from extraction")
                require(path not in expected_files, "Duplicate standalone pixel executable")
                expected_files.add(path)
                results.append({"path": path, "identity": identity,
                                "receipt": probe.identity(receipt_path),
                                "arm": receipt_path.parent.parent.name,
                                "fragment_workarounds_raw": program["fragment_workarounds_raw"],
                                "fragment_workarounds": program["fragment_workarounds"],
                                "input": program["input"]})
        actual_files = {path.resolve() for path in receipt_path.parent.glob("program-*/pixels-*.dxbc")}
        require(actual_files == expected_files, "Uninventoried or missing actual standalone DXBC")
    require(1 <= len(results) <= MAX_PROGRAMS, "Standalone pixel population exceeded bounded capacity")
    return results


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--results", type=Path, required=True,
                        help="Cohort root containing baseline/pair arm directories")
    args = parser.parse_args(argv)
    require(os.name == "nt", "Actual pinned Windows disassembler required")
    source = probe.source_identity(args.expected_source)
    observer = {}
    for path in (Path(__file__), Path(existing.__file__), Path(probe.__file__),
                 Path(__file__).with_name("specimens.py")):
        name = path.resolve().relative_to(ROOT).as_posix()
        require(path.read_bytes() == subprocess.check_output(
            ["git", "show", args.expected_source + ":" + name], cwd=ROOT, timeout=30),
            "Disassembly helper is not source pinned")
        observer[name] = probe.identity(path)
    folder = args.results.resolve(strict=True)
    output = folder / "standalone-dxbc-structure.json"
    require(not output.exists(), "Standalone disassembly receipt already exists")
    inputs = collect(folder, args.expected_source)
    compiler = Path(os.environ["SystemRoot"]) / "System32/D3DCompiler_47.dll"
    compiler_identity = probe.identity(compiler)
    require(compiler_identity["sha256"] == existing.COMPILER_SHA256, "Original E37A module required")
    report = {"schema": "cybersand.006a.standalone-dxbc-structure.v1", "source": source,
              "observer_inputs": observer, "compiler": compiler_identity,
              "disassembly_flags": 0, "actual_compile_flags_observed": False,
              "performance_credit": False, "numerical_credit": False,
              "application_admission": False, "scope": __doc__, "programs": []}
    total = 0
    for item in inputs:
        path = item["path"]
        target = path.with_suffix(".asm")
        require(not target.exists(), "Actual-program assembly already exists")
        assembly, container = existing.disassemble(path, compiler)
        total += len(assembly)
        require(total <= MAX_TOTAL_ASSEMBLY, "Total standalone disassembly exceeded capacity")
        target.write_bytes(assembly)
        report["programs"].append({key: value for key, value in item.items() if key != "path"} | {
            "container": container, "assembly": probe.identity(target, existing.MAX_ASSEMBLY),
            "structure": existing.decode_structure(assembly)})
        require(probe.identity(path) == item["identity"]
                and probe.identity(item["receipt"]["path"]) == item["receipt"]
                and probe.identity(compiler) == compiler_identity,
                "Actual program, extraction receipt or disassembler changed")
        output.write_text(json.dumps(report, indent=2, allow_nan=False) + "\n")
    require(probe.source_identity(args.expected_source) == source, "Observer source changed")
    report.update(status="observed actual standalone DXBC structure only", total_assembly_bytes=total)
    output.write_text(json.dumps(report, indent=2, allow_nan=False) + "\n")
    print(json.dumps({"status": report["status"], "programs": len(report["programs"]),
                      "receipt": str(output)}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
