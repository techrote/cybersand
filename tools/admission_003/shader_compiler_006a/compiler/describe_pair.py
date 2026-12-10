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
import sys

import describe_dxbc as existing

ROOT = existing.ROOT
sys.path.insert(0, str(ROOT / "tools/ci"))
import performance_history as custody

probe = existing.probe
require = existing.require
MAX_PROGRAMS = 32
MAX_TOTAL_ASSEMBLY = 64 * 1024 * 1024


def collect(folder: Path, expected_source: str) -> list[dict]:
    results = []
    receipts = sorted(folder.glob("*/emitted-programs/extraction.json"))
    require(1 <= len(receipts) <= 4, "Missing or excessive standalone arm receipts")
    for receipt_path in receipts:
        receipt = custody.strict_json(receipt_path.read_bytes())
        require(receipt.get("schema") == "cybersand.006a.standalone-pair-emission.v1"
                and receipt.get("status") == "extracted",
                "Natural standalone extraction required")
        process = receipt.get("producer_process", {})
        require(process.get("exit_code") == 0 and process.get("timed_out") is False
                and process.get("completed_before_watchdog") is True
                and process.get("tree_closed") is True and process.get("had_survivors") is False,
                "Original standalone natural-zero owned-process contract failed")
        arm_root = receipt_path.parent.parent
        process_path, stage_path = arm_root / "process.json", arm_root / "stage.json"
        process_record = custody.strict_json(process_path.read_bytes())
        stage = custody.strict_json(stage_path.read_bytes())
        require(process_record.get("schema") == "cybersand.006a.draw-pair-process.v1"
                and process_record.get("status") == "completed"
                and process_record.get("application") == process
                and process_record.get("emission") == receipt,
                "Standalone extraction is not joined to its actual process receipt")
        require(stage.get("schema") == "cybersand.006a.draw-pair-stage.v1"
                and stage.get("observer") == expected_source
                and stage.get("observer_source_pin") == expected_source,
                "Standalone stage source does not match the exact requested source")
        require(process.get("log") == "application.log", "Unexpected standalone log path")
        log_path = arm_root / "application.log"
        log_identity = probe.identity(log_path)
        require(log_identity["sha256"] == process.get("log_sha256"),
                "Standalone actual application log differs from the process receipt")
        request_path = arm_root / "request.json"
        request_identity = probe.identity(request_path)
        require(request_identity["sha256"] == stage.get("request_sha256")
                and custody.strict_json(request_path.read_bytes()) == stage.get("request"),
                "Standalone request differs from its source-pinned stage")
        require(receipt.get("angle_revision") == probe.ANGLE
                and receipt.get("actual_compile_flags_observed") is False,
                "Pinned standalone representation metadata missing")
        inputs = {}
        for inventory in (receipt.get("observer_inputs"), stage.get("observer_inputs"),
                          stage.get("explicit_source_inputs"), process_record.get("observer_inputs_before"),
                          process_record.get("observer_inputs_after"), process.get("observer_inputs")):
            require(isinstance(inventory, dict) and inventory, "Missing standalone source inventory")
            for name, digest in inventory.items():
                require(name not in inputs or inputs[name] == digest, "Conflicting standalone observer hashes")
                inputs[name] = digest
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
                raw_path = Path(pixel["file"])
                require(not raw_path.is_symlink(), "Standalone pixel path is a symlink")
                path = raw_path.resolve(strict=True)
                require(path.is_relative_to(receipt_path.parent.resolve()),
                        "Pixel executable escaped the owned extraction")
                identity = probe.identity(path)
                require(identity["sha256"] == pixel["sha256"] and identity["bytes"] == pixel["bytes"],
                        "Actual complete pixel executable differs from extraction")
                require(path not in expected_files, "Duplicate standalone pixel executable")
                input_path = Path(program["input"]["path"])
                require(not input_path.is_symlink() and input_path.resolve(strict=True) == path.parent / "input.hlsl",
                        "Actual HLSL path escaped its owned program")
                input_identity = probe.identity(input_path)
                require(input_identity == program["input"], "Actual HLSL bytes differ from extraction")
                expected_files.add(path)
                results.append({"path": path, "identity": identity,
                                "receipt": probe.identity(receipt_path),
                                "custody_records": [probe.identity(process_path), probe.identity(stage_path),
                                                    log_identity, request_identity, input_identity],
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
                 Path(__file__).with_name("specimens.py"), Path(custody.__file__)):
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
                and all(probe.identity(value["path"]) == value for value in item["custody_records"])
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
