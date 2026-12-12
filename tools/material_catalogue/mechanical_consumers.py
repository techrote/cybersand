"""Exact source registration for the two recovered M5 capability readers.

The original capability consumer and all descriptor/generated pins remain
owned by compatibility.py and the frozen schema-5 route. This registration
adds no wildcard, generated input, material identity or execution claim.
"""
from __future__ import annotations

from pathlib import Path
import re

MISSION = "CUMULATIVE-FEATURE-RECONCILIATION-009-OBJECTSHARD-M5"
PATHS = frozenset(("native/include/cybersand/material_mechanical_compat.hpp",
                   "native/tests/test_material_mechanical_descriptor.cpp"))
REGISTRATION = {
    "source_commit": "743d80e1392d35f6c55c4155daf37fc72afe3ce5",
    "mission": MISSION,
    "disposition": "Draft/HOLD",
    "record": "docs/audits/cumulative-feature-reconciliation-009/objectshard-capability-readers.md",
    "inputs_lf_sha256": {
        "native/include/cybersand/material_mechanical_compat.hpp":
            "e5a7bb9a1ca273e44c5b0afa5f2584438f0c3245131f36c9bd9e0e8e3296f0ff",
        "native/tests/test_material_mechanical_descriptor.cpp":
            "e699cff5c72b83fb71560b441a029093365d6836af759c9ec787754947c1269d",
    },
}


def admitted(root: Path, repository: Path, optimization: dict, guard) -> dict:
    def require(ok, why):
        if not ok:
            raise guard.CompatibilityError("M5 capability readers: " + why)

    route = REGISTRATION
    fields = {"source_commit", "mission", "disposition", "record", "inputs_lf_sha256"}
    require(isinstance(route, dict) and set(route) == fields, "complete exact registration required")
    require(route["mission"] == MISSION and route["disposition"] == "Draft/HOLD",
            "only the separately reviewed M5 mission is admitted")
    require(optimization["mission"] == MISSION, "matching World source admission required")
    source, pins = route["source_commit"], route["inputs_lf_sha256"]
    require(isinstance(source, str) and re.fullmatch(r"[0-9a-f]{40}", source),
            "full source identity required")
    require(isinstance(pins, dict) and set(pins) == PATHS, "exact two-reader inventory required")
    require(guard._is_ancestor(repository, optimization["base_source_commit"], source)
            and guard._is_ancestor(repository, source, optimization["source_commit"])
            and guard._is_ancestor(repository, source, "HEAD"),
            "source is outside ordered retained ancestry")
    expected = sorted([guard.NATIVE_CAPABILITY_CONSUMER, *PATHS])
    require(guard.native_capability_consumers(root) == expected,
            "missing or unadmitted capability consumer")
    facts = [MISSION, "Draft/HOLD", source]
    for name, digest in sorted(pins.items()):
        require(isinstance(digest, str) and re.fullmatch(r"[0-9a-f]{64}", digest),
                "full LF SHA-256 required: " + name)
        require(guard.sha(guard._retained_file(repository, source, name)) == digest,
                "retained reader source pin mismatch: " + name)
        path = root / name
        require(path.is_file() and not path.is_symlink(), "regular reader source required: " + name)
        require(guard.sha(path.read_bytes()) == digest, "unreviewed reader source-byte drift: " + name)
        facts.extend([name, digest])
    guard._successor_record(repository, route["record"], facts)
    return {**route, "consumers": expected, "fields": ["hard_surface", "granular_support"],
            "identity_transition": False, "runtime_execution": False}
