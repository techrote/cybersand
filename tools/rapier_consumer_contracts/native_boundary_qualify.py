#!/usr/bin/env python3
"""Replay frozen #885 plus the native-segment refusal on a separate auxiliary branch."""
import importlib.util
from pathlib import Path

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("native_segment_boundary_qualification", HERE / "qualify.py")
qualification = importlib.util.module_from_spec(spec)
spec.loader.exec_module(qualification)
qualification.REGISTRY = HERE / "native-boundary-registry.json"
qualification.WORKFLOW = ".github/workflows/rapier-native-segment-boundary.yml"

FROZEN = "1ac591e5ec40742d4d6806df577b0ce13d3726f9"
ORIGINAL = "tools/rapier_consumer_contracts/registry.json"
ADDED_CASE = {
    "id": "native-segment-boundary",
    "script": "qualification/consumer_contracts/test_native_segment_boundary.gd",
    "marker": "RAPIER_NATIVE_SEGMENT_BOUNDARY",
    "arguments": [],
    "timeout_seconds": 120,
    "expected": {"checks": 74, "classification": "EXPECTED_GAP_REPRODUCED",
                 "native_segment_admission": "HOLD", "actual_native_segment_acknowledgements": 0,
                 "synthetic_acknowledgements": 0},
    "array_lengths": {"records": 4},
    "classification": "EXPECTED_GAP_REPRODUCED; REAL_NATIVE_SEGMENT_ACK_UNAVAILABLE; ORDINARY_NATIVE_MECHANICAL_CONTROLS_ONLY",
}


def expected_registry(original):
    return {**original, "name": "Complete frozen consumer registry plus actual native segment refusal",
            "production_base": FROZEN, "production_core_base": original["production_base"],
            "published_consumer_donor": FROZEN, "separate_from": ORIGINAL,
            "cases": original["cases"] + [ADDED_CASE]}


def verify_registry(value, frozen_bytes):
    qualification.validate_registry(value)
    original = qualification.strict_loads(frozen_bytes.decode("utf-8"))
    qualification.admission.require(value == expected_registry(original),
                                    "Auxiliary registry must retain every exact frozen case and the one scoped refusal")


def main():
    frozen_bytes = qualification.admission.blob(qualification.ROOT, FROZEN, ORIGINAL)
    qualification.admission.require((qualification.ROOT / ORIGINAL).read_bytes() == frozen_bytes,
                                    "Frozen #885 registry changed")
    verify_registry(qualification.admission.strict_json(qualification.REGISTRY), frozen_bytes)
    return qualification.main()

if __name__ == "__main__":
    raise SystemExit(main())
