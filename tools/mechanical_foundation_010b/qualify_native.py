#!/usr/bin/env python3
"""Run original bounded native custody/material/worker controls for 010B."""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import subprocess

from qualify_shared import ROOT, apparatus_identity, m5


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compiler", default="g++-13")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    source, apparatus = m5.source(), apparatus_identity()
    compiler = subprocess.check_output([args.compiler, "--version"], text=True, timeout=30)
    # This gate accompanies the pinned builds. Diagnostic local runs retain
    # their separate compiler-drift receipts and cannot satisfy this gate.
    version = subprocess.check_output([args.compiler, "-dumpfullversion"], text=True, timeout=30).strip()
    m5.require(version == "13.3.0", "Hosted native gate requires pinned GCC 13.3.0")
    m5.write(out / "source.json", source)
    m5.write(out / "apparatus.json", apparatus)
    records = []
    for label, path in (
        ("material-descriptor", "native/tests/test_material_mechanical_descriptor.cpp"),
        ("support-wake-graph", "tools/objectshard_m5/test_support_wake_graph.cpp"),
    ):
        binary = out / label
        records.append(m5.execute(label + "-compile", [args.compiler, "-std=c++20", "-O2",
                       "-Wall", "-Wextra", "-pthread", "-I", "native/include", path, "-o", binary], out, 600))
        records.append(m5.execute_native(label, binary, out, 600))
    build = out / "objects"
    records.append(m5.execute("material-compatibility-compile", ["make", "-j2", "CXX=" + args.compiler,
                   "BUILD_DIR=" + str(build), str(build / "test_object_shard_material_compatibility")], out, 1800))
    records.append(m5.execute_native("material-compatibility", build / "test_object_shard_material_compatibility", out, 600))
    records.append(m5.execute("cumulative-mechanical-compile", ["make", "-j2", "CXX=" + args.compiler,
                   "BUILD_DIR=" + str(build), str(build / "test_cumulative_mechanical_native")], out, 1800))
    records.append(m5.execute_native("cumulative-mechanical", build / "test_cumulative_mechanical_native", out, 600))
    m5.require(m5.source() == source and apparatus_identity() == apparatus,
               "Native source or qualification apparatus changed")
    result = {"schema": "cybersand.mechanical-foundation-010b.native.v1", "source": source["commit"],
              "tree": source["tree"], "ok": True, "compiler": compiler, "toolchain_drift": False,
              "commands": records, "runtime_publication": False, "full_m5_qualification": False}
    m5.write(out / "native-campaign.json", result)
    print(json.dumps({"ok": True, "source": source["commit"], "commands": len(records)}, sort_keys=True))


if __name__ == "__main__":
    main()
