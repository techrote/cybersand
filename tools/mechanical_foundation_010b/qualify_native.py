#!/usr/bin/env python3
"""Run bounded native custody/material/worker and shared boat controls for 010B."""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import subprocess

from qualify_shared import ROOT, apparatus_identity, m5


OBJECT_NAMES = ("world", "material_rules", "scheduler_geometry", "settled_world_discovery",
                "object_shard", "object_shard_coordinator", "c_api", "render_snapshot")
BOAT_CASES = (
    ("mechanical-water-substrate", "native/tests/test_mechanical_water_substrate.cpp"),
    ("hydromechanics", "native/tests/test_hydromechanics.cpp"),
    ("pixelboat-compartments", "native/tests/test_pixelboat_compartments.cpp"),
    ("wave-checkpoint", "native/tests/test_wave_checkpoint.cpp"),
    ("wave-cumulative-material-checkpoint", "native/tests/test_wave_cumulative_material_checkpoint.cpp"),
    ("marine-inlet-boundary", "native/tests/test_marine_inlet_boundary.cpp"),
)
WATER_ACTUATOR_CASES = (
    "external Water impulse bounds and quantity",
    "external Water impulse masks pause and sparse seams",
    "external Water driver propagation and worker parity",
    "external Water driver integer waveform",
)


def focused_native(compiler: str, build: Path, out: Path, records: list) -> list[dict]:
    """Use this run's current core; retain the original full marine negative."""
    objects = [build / "objectshard-objects" / (name + ".o") for name in OBJECT_NAMES]
    m5.require(all(path.is_file() for path in objects), "Current native core objects were not retained")
    # Match the audited fixture/link commands. The core objects are produced
    # by this same pinned Make invocation, with assertions enabled. Wave's
    # original full translation unit also needs the two C API bridge objects.
    flags = [compiler, "-std=c++20", "-pthread", "-O1", "-g0", "-I", "native/include"]

    def compile_case(label: str, path: str, linked: list[Path]) -> Path:
        binary = out / label
        records.append(m5.execute(label + "-compile", [*flags, path, *linked, "-o", binary], out, 600))
        return binary

    prepared = compile_case("prepared-support", "tools/objectshard_m5/native_debris/world_prepared_support_qualification.cpp", objects[:6])
    records.append(m5.execute_native("prepared-support", prepared, out, 600))
    prepared_rows = [json.loads(line) for line in (out / "prepared-support.log").read_text().splitlines()
                     if line.startswith("{")]
    m5.require(len(prepared_rows) == 1 and prepared_rows[0].get("case") == "010b-prepared-support-accounting"
               and prepared_rows[0].get("status") == "PASS" and prepared_rows[0].get("cases") == 18
               and prepared_rows[0].get("material_custody") == "PASS"
               and prepared_rows[0].get("pending_retry") == "REFUSED"
               and prepared_rows[0].get("withdrawn_support_retained") is True
               and prepared_rows[0].get("absent_support_not_counted") is True,
               "The complete 18-case prepared-support population did not pass")

    for label, path in BOAT_CASES:
        binary = compile_case(label, path, objects[:4])
        records.append(m5.execute_native(label, binary, out, 600))

    actuator = compile_case("water-actuator", "native/tests/test_wave_flow_cp13.cpp", objects[:4] + objects[6:])
    actuator_sha = m5.digest(actuator)
    process = m5.execute("water-actuator", [actuator, "--filter", "external Water"], out, 600)
    m5.require(m5.digest(actuator) == actuator_sha, "Water actuator executable changed during execution")
    process.update(binary_sha256=actuator_sha, binary_size=actuator.stat().st_size)
    records.append(process)
    actuator_lines = (out / "water-actuator.log").read_text().splitlines()
    m5.require([line for line in actuator_lines if line.startswith("PASS ")] ==
               ["PASS " + name for name in WATER_ACTUATOR_CASES] and
               "WAVE_FLOW: 4 tests; 0 failures (38 registered)" in actuator_lines,
               "Original Water actuator filter did not execute exactly its four registered controls")

    marine = compile_case("marine-original-known-negative", "native/tests/test_marine_water.cpp", objects[:4])
    marine_sha = m5.digest(marine)
    negative = m5.qualify.execute("marine-original-known-negative", [str(marine)], out, 600, cwd=ROOT)
    m5.require(m5.digest(marine) == marine_sha, "Original marine executable changed during execution")
    negative.update(binary_sha256=marine_sha, binary_size=marine.stat().st_size)
    expected = "MARINE_WATER FAILED after 3014: global PF repair budget changed"
    observed = negative.get("returncode") == 1 and negative.get("joined") is True and expected in (
        out / "marine-original-known-negative.log").read_text().splitlines()
    retained = [{"test": "native/tests/test_marine_water.cpp", "process": negative,
                 "qualified": False, "expected_failure_observed": observed, "failure": expected,
                 "scope": "Full original marine suite remains unqualified; predecessor already uses the cumulative PF repair budget",
                 "predecessor_evidence": "docs/audits/cumulative-development-baseline-010b/shared-boat-native-core.json"}]
    m5.write(out / "known-negative-controls.json", retained)
    m5.require(observed, "Original full marine negative changed; raw result retained, no full-suite PASS claimed")
    return retained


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
    objects = [build / "objectshard-objects" / (name + ".o") for name in OBJECT_NAMES]
    # Explicit goals keep Make's implicit-rule products for the additional
    # probes; do not borrow objects from a prior source or build mode.
    records.append(m5.execute("material-compatibility-compile", ["make", "-j2", "CXX=" + args.compiler,
                   "BUILD_DIR=" + str(build), str(build / "test_object_shard_material_compatibility"), *objects], out, 1800))
    records.append(m5.execute_native("material-compatibility", build / "test_object_shard_material_compatibility", out, 600))
    records.append(m5.execute("cumulative-mechanical-compile", ["make", "-j2", "CXX=" + args.compiler,
                   "BUILD_DIR=" + str(build), str(build / "test_cumulative_mechanical_native")], out, 1800))
    records.append(m5.execute_native("cumulative-mechanical", build / "test_cumulative_mechanical_native", out, 600))
    negatives = focused_native(args.compiler, build, out, records)
    m5.require(m5.source() == source and apparatus_identity() == apparatus,
               "Native source or qualification apparatus changed")
    result = {"schema": "cybersand.mechanical-foundation-010b.native.v1", "source": source["commit"],
              "tree": source["tree"], "ok": True, "compiler": compiler, "toolchain_drift": False,
              "commands": records, "known_negative_controls": negatives,
              "runtime_publication": False, "full_m5_qualification": False,
              "full_marine_qualification": False, "full_wave_flow_qualification": False,
              "scope": "Original shared-owner controls, 18-case prepared support and focused boat prerequisites only"}
    m5.write(out / "native-campaign.json", result)
    print(json.dumps({"ok": True, "source": source["commit"], "commands": len(records)}, sort_keys=True))


if __name__ == "__main__":
    main()
