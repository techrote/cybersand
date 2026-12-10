#!/usr/bin/env python3
"""Describe executable loop bodies from retained D3DDisassemble text.

This does not compile, infer execution latency, authenticate a producer or
decode source-level function ownership. Pair with the separate source/process/
whole-DXBC custody review. Nested-loop totals include nested body instructions;
the nesting depth and complete line intervals make that inclusion explicit.
"""
from __future__ import annotations

import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path
import re


def describe(raw: bytes) -> dict:
    text = raw.decode("utf-8").replace("\0", "")
    declarations = re.findall(r"^dcl_temps (\d+)\s*$", text, re.M)
    if len(declarations) != 1:
        raise ValueError("Exactly one temporary declaration required")
    stack = []
    loops = []
    for number, line in enumerate(text.splitlines(), 1):
        stripped = line.strip()
        if not stripped or stripped.startswith(("//", "dcl_", "ps_")):
            continue
        opcode = stripped.split()[0].split("(", 1)[0]
        if opcode == "loop":
            stack.append({"begin_line": number, "depth": len(stack) + 1,
                          "instructions": [], "raw_lines": []})
        for entry in stack:
            entry["instructions"].append(opcode)
            entry["raw_lines"].append(stripped)
        if opcode == "endloop":
            if not stack:
                raise ValueError("Unmatched executable endloop")
            entry = stack.pop()
            counts = Counter(entry.pop("instructions"))
            body = "\n".join(entry.pop("raw_lines")).encode()
            entry.update(end_line=number, normalized_body_sha256=hashlib.sha256(body).hexdigest(),
                         instructions=sum(counts.values()), opcodes=dict(sorted(counts.items())),
                         conditional_if_instructions=counts["if_nz"] + counts["if_z"],
                         dp3_instructions=counts["dp3"], sqrt_instructions=counts["sqrt"],
                         explicit_lod_samples=counts["sample_l_indexable"])
            loops.append(entry)
    if stack:
        raise ValueError("Unclosed executable loop")
    return {"schema": "cybersand.006a.executable-loop-structure.v1",
            "assembly_sha256": hashlib.sha256(raw).hexdigest(),
            "declared_temporary_registers": int(declarations[0]),
            "loops": sorted(loops, key=lambda value: value["begin_line"]),
            "nested_totals_include_inner_instructions": True,
            "producer_custody_verified_here": False,
            "dynamic_iteration_count_or_latency_inferred": False}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--assembly", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    report = describe(args.assembly.read_bytes())
    report["reader_sha256"] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
    args.output.write_text(json.dumps(report, indent=2, sort_keys=True) + "\n")
    print(json.dumps({"loops": len(report["loops"]),
                      "assembly_sha256": report["assembly_sha256"]}))
