#!/usr/bin/env python3
"""Independently encode default policy identity from exact Git source headers.

This reads source and writes evidence only. It neither constructs a native World
nor changes the historical acceptance predicates or their expected identities.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import re
import struct
import subprocess

HEADER = "native/include/cybersand/liquid_policy_catalogue.hpp"
POLICY = "native/include/cybersand/liquid_solver_policy.hpp"
SOURCES = {
    "historical_default_off": "018bd09503d7f079ddac52e225c2f7daf8d678bf",
    "historical_base": "c7386cfb33721e9294d0ec82bbeed9b97bd12414",
    "historical_stream": "68e0db19531b1b699e99a7fd564d0dc632c0e6c8",
    "material_renaissance_001_parent": "9c7a8743b9ac33cd1b11d2c5e83f9da49954ad55^",
    "material_renaissance_001": "9c7a8743b9ac33cd1b11d2c5e83f9da49954ad55",
    "material_renaissance_002": "c402baed7b7dabb1f0d249ac7105fac22932b623",
    "megaflora_001": "672338a4fdf7f39b66c08c00cff796dc06759fa8",
    "megaflora_families": "7c5b8a51a68f9f61a3cac3057ac9f7a9df1233e5",
    "P": "4ef3b80abec9ffb29186467ba11258abb538ef3b",
}


def read(repo: Path, *args: str) -> bytes:
    return subprocess.check_output(["git", "-C", str(repo), *args])


def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def reconstruct(data: bytes) -> dict:
    text = data.decode()
    digests = []
    for name in ("kCatalogueDigest", "kCapabilityMatrixDigest"):
        matches = re.findall(r"\b"+name+r"\s*\{([^}]+)\}", text)
        if len(matches) != 1:
            raise ValueError(f"ambiguous catalogue field: {name}")
        value = bytes(int(token, 16) for token in re.findall(r"0x([0-9a-fA-F]{2})\b", matches[0]))
        if len(value) != 32:
            raise ValueError(f"invalid digest size: {name}")
        digests.append(value)
    rows = [(int(material), int(family)) for material, family in
            re.findall(r'^\s*\{(\d+),\s*(\d+),\s*"', text, re.MULTILINE)]
    declared = int(re.search(r"std::array<LiquidRow, (\d+)> kLiquidRows", text)[1])
    if len(rows) != declared or sorted(rows) != rows or len({row[0] for row in rows}) != len(rows):
        raise ValueError("missing, duplicate or noncanonical liquid assignments")
    # kPolicyVersion=1; Reference variant=0; no default parameter blocks.
    canonical = (b"lcb-liquid-policy\0" + struct.pack("<H", 1) + b"".join(digests)
                 + struct.pack("<H", len(rows))
                 + b"".join(struct.pack("<HBB", material, family, 0) for material, family in rows)
                 + struct.pack("<BH", 0, 0))
    return {
        "catalogue_header_sha256": sha(data),
        "materials": int(re.search(r"kMaterialDescriptorCount = (\d+)", text)[1]),
        "assignments": rows,
        "catalogue_digest": digests[0].hex(),
        "capability_digest": digests[1].hex(),
        "canonical_hex": canonical.hex(),
        "canonical_bytes": len(canonical),
        "policy_hash": sha(canonical),
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    result = {"schema": "cybersand.completion004.independent-policy-ancestry.v1",
              "method": "Independent Python canonical-byte encoding from exact committed headers; all default assignments retained.",
              "sources": {}}
    for name, ref in SOURCES.items():
        source = read(args.repo, "rev-parse", ref).decode().strip()
        row = reconstruct(read(args.repo, "show", source+":"+HEADER))
        row.update(source=source,
                   tree=read(args.repo, "rev-parse", source+"^{tree}").decode().strip(),
                   policy_implementation_sha256=sha(read(args.repo, "show", source+":"+POLICY)))
        result["sources"][name] = row
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True)+"\n")
    print(json.dumps({name: {key: row[key] for key in ("source", "materials", "policy_hash")}
                      for name, row in result["sources"].items()}, indent=2))


if __name__ == "__main__":
    main()
