#!/usr/bin/env python3
"""Disassemble retained DXBC after timed trials with the same pinned compiler.

This is an off-line structure observation, not execution, GPU register pressure,
performance or numerical evidence. It never changes input programs or runs a
compiler optimization pass. The Microsoft D3DDisassemble API returns text through
ID3DBlob: https://learn.microsoft.com/windows/win32/api/d3dcompiler/nf-d3dcompiler-d3ddisassemble
ID3DBlob inherits IUnknown, then GetBufferPointer/GetBufferSize:
https://learn.microsoft.com/windows/win32/api/d3dcommon/nn-d3dcommon-id3d10blob
"""
from __future__ import annotations

import argparse
from collections import Counter
import ctypes
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / "tools/admission_003/material_domain"))
import angle_program_probe as probe
from specimens import COMPILER_SHA256, require

MAX_ASSEMBLY = 64 * 1024 * 1024
CONTROL_OPS = {"if_nz", "if_z", "else", "endif", "loop", "endloop", "break",
               "breakc_nz", "breakc_z", "continue", "continuec_nz", "continuec_z",
               "switch", "case", "default", "endswitch", "ret", "retc_nz", "retc_z",
               "call", "callc_nz", "callc_z", "label"}


def decode_structure(raw):
    text = raw.rstrip(b"\x00").decode("utf-8")
    lines = [line.strip() for line in text.splitlines()]
    code = [line for line in lines if line and not line.startswith("//")]
    profiles = [line for line in code if re.fullmatch(r"[a-z]{2}_[0-9]+_[0-9]+", line)]
    require(profiles == ["ps_5_0"], "Expected one exact pixel shader profile")
    temps = [int(m.group(1)) for line in code if (m := re.fullmatch(r"dcl_temps\s+(\d+)", line))]
    require(len(temps) <= 1, "Duplicate temporary-register declaration")
    opcodes = Counter()
    for line in code:
        match = re.match(r"([A-Za-z][A-Za-z0-9_]*)(?:\s|\(|$)", line)
        require(match is not None, "Unexpected disassembly instruction format")
        op = match.group(1)
        if op != "ps_5_0" and not op.startswith("dcl_"):
            opcodes[op] += 1
    return {"profile": profiles[0], "declared_temporary_registers": temps[0] if temps else 0,
            "parsed_instruction_lines": sum(opcodes.values()),
            "control_flow": {key: opcodes.get(key, 0) for key in sorted(CONTROL_OPS)},
            "opcodes": dict(sorted(opcodes.items())),
            "limitation": "Static declarations and textual opcode counts; no physical occupancy, GPU latency or performance inference"}


def disassemble(path, compiler):
    raw = path.read_bytes()
    container = probe.dxbc(raw)
    require(container["stage"] == "pixel", "Only retained pixel specimens admitted")
    # Same absolute compiler module and secure DLL search policy as original
    # helper. No untrusted loader paths or compiler substitution.
    module = ctypes.WinDLL(str(compiler), winmode=0x100 | 0x800)
    function = module.D3DDisassemble
    function.argtypes = [ctypes.c_void_p, ctypes.c_size_t, ctypes.c_uint,
                         ctypes.c_char_p, ctypes.POINTER(ctypes.c_void_p)]
    function.restype = ctypes.c_long
    blob = ctypes.c_void_p()
    source = ctypes.create_string_buffer(raw)
    result = function(source, len(raw), 0, None, ctypes.byref(blob))
    require(result >= 0 and blob.value is not None, "Pinned D3DDisassemble failed")
    # ID3DBlob vtable: QueryInterface, AddRef, Release, GetBufferPointer,
    # GetBufferSize. Keep object alive until all returned bytes have been copied.
    table = ctypes.cast(blob, ctypes.POINTER(ctypes.POINTER(ctypes.c_void_p))).contents
    release = ctypes.WINFUNCTYPE(ctypes.c_ulong, ctypes.c_void_p)(table[2])
    pointer = ctypes.WINFUNCTYPE(ctypes.c_void_p, ctypes.c_void_p)(table[3])
    size = ctypes.WINFUNCTYPE(ctypes.c_size_t, ctypes.c_void_p)(table[4])
    try:
        length = size(blob)
        address = pointer(blob)
        require(address and 0 < length <= MAX_ASSEMBLY, "Assembly exceeds bounded output capacity")
        assembly = ctypes.string_at(address, length)
    finally:
        release(blob)
    return assembly, container


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--compiler-source", help="Exact compile-job source; defaults to observer source")
    parser.add_argument("--results", type=Path, required=True)
    args = parser.parse_args()
    require(os.name == "nt", "Pinned Windows D3DDisassemble required")
    source = probe.source_identity(args.expected_source)
    rel = Path(__file__).relative_to(ROOT).as_posix()
    require(Path(__file__).read_bytes() == subprocess.check_output(
        ["git", "show", args.expected_source+":"+rel], cwd=ROOT, timeout=30),
        "Disassembly observer source is not committed")
    folder = args.results.resolve(strict=True)
    receipt = json.loads((folder / "specimens.json").read_text(encoding="utf-8"))
    require(receipt.get("observer_source", {}).get("commit") == (args.compiler_source or args.expected_source),
            "Retained compiler-job source differs from requested exact source")
    retained = {f"{t['ordinal']:02d}-{t['arm']}": t["compiled"]
                for t in receipt["trials"] if "compiled" in t}
    report_path = folder / "dxbc-structure.json"
    require(not report_path.exists(), "Disassembly destination already exists")
    inputs = sorted(folder.glob("[0-9][0-9]-*/compiled.dxbc"))
    require(1 <= len(inputs) <= probe.MAX_TRIALS, "Missing or excessive retained bytecode population")
    require({p.parent.name for p in inputs} == set(retained), "Retained receipt/bytecode population differs")
    compiler = Path(os.environ["SystemRoot"]) / "System32/D3DCompiler_47.dll"
    compiler_identity = probe.identity(compiler)
    require(compiler_identity["sha256"] == COMPILER_SHA256, "Pinned compiler identity changed")
    report = {"schema": "cybersand.shader-compiler-006a.dxbc-structure.v1", "scope": __doc__,
              "source": source, "observer": probe.identity(__file__), "compiler": compiler_identity,
              "compiler_receipt": probe.identity(folder / "specimens.json"),
              "compiler_source": receipt["observer_source"],
              "disassembly_flags": 0, "performance_credit": False, "numerical_credit": False,
              "programs": []}
    for path in inputs:
        before = probe.identity(path)
        require(before["sha256"] == retained[path.parent.name]["sha256"]
                and before["bytes"] == retained[path.parent.name]["bytes"],
                "Retained compiled output differs from original trial receipt")
        output = path.with_suffix(".asm")
        require(not output.exists(), "Assembly output already exists")
        assembly, container = disassemble(path, compiler)
        output.write_bytes(assembly)
        report["programs"].append({"trial": path.parent.name, "dxbc": before,
            "container": container, "assembly": probe.identity(output, MAX_ASSEMBLY),
            "structure": decode_structure(assembly)})
        require(probe.identity(path) == before and probe.identity(compiler) == compiler_identity,
                "Source bytecode or compiler changed during disassembly")
        report_path.write_text(json.dumps(report, indent=2, allow_nan=False)+"\n", encoding="utf-8")
    require(probe.source_identity(args.expected_source) == source, "Original diagnostic source changed")
    report["status"] = "OBSERVED retained bytecode structure only"
    report_path.write_text(json.dumps(report, indent=2, allow_nan=False)+"\n", encoding="utf-8")
    print(json.dumps({"status": report["status"], "programs": len(inputs)}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
