#!/usr/bin/env python3
"""Fixed source registry for the actual indexed-result single-program screen.

The original B project sources remain untouched. The historical private-case
implementation is only an authenticated construction intermediate; its earlier
performance or application results are not candidate qualification. Replaying
the pure indexed-result transform avoids an unrelated Windows cpp dependency.
Both input identities and the entire already token-proven output are fixed.
"""
from __future__ import annotations

import hashlib
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "parent"))
import result_array
import predicate_guards
import water_byte_shift
sys.path.insert(0, str(HERE.parent / "compiler"))
import particle_density_guard
import neighbor_predicate
import water_neighbour_reuse
sys.path.insert(0, str(HERE.parent))
import build_cell_owner_specimen
import build_corrosion_gate_specimen
import build_water_rank_specimen

PROGRAM = "indexed_result"
PROGRAMS = (PROGRAM, "neighbor_consumers", "overlay_override", "particle_density_guard", "cell_owner_final", "corrosion_contribution_guard", "neighbor_complement", "water_byte_shift", "water_oriented_rank", "water_neighbour_reuse")
PRIVATE_COMMIT = "70fd72f1fa17ac20f60028e6fbbbb760a17d7dc0"
BASELINE_SHA256 = "884200e385a08a6d89e54e55fe48f970ff5cfa7d30e3df7e317d080c77abc673"
PRIVATE_SHA256 = "7e758d9759d8cbc5b452edef32ee803c8e1387101ca44758c1dc84bc4315e3bc"
PROVEN_SHA256 = "46882497323f125fcc5f5ff3b9b896c41d8a2575ce8d53fd7aeeeb1124fd82a2"


def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def generate_runtime_shader(baseline: bytes, private: bytes, program: str) -> tuple[bytes, dict]:
    if program in PROGRAMS and program != PROGRAM:
        if sha(baseline) != BASELINE_SHA256 or private != b"":
            raise ValueError("Execution candidates use only exact B, no private intermediate")
        constructor = {"particle_density_guard": particle_density_guard,
                       "neighbor_complement": neighbor_predicate,
                       "water_byte_shift": water_byte_shift,
                       "water_oriented_rank": build_water_rank_specimen,
                       "water_neighbour_reuse": water_neighbour_reuse,
                       "cell_owner_final": build_cell_owner_specimen,
                       "corrosion_contribution_guard": build_corrosion_gate_specimen}.get(program, predicate_guards)
        output, proof = constructor.generate_runtime_shader(baseline, program)
        return output, {"program": program, "baseline_sha256": BASELINE_SHA256,
                        "portable_source_identity_exact": True, "execution_proof": proof,
                        "scope": "Actual-source pixel screen, no sustained performance credit",
                        "application_admission": False, "rendering_qualification": False}
    if program != PROGRAM or sha(baseline) != BASELINE_SHA256 or sha(private) != PRIVATE_SHA256:
        raise ValueError("Single-program screen requires its exact registered source inputs")
    text, proofs = private.decode("utf-8"), []
    for family in ("building", "flair"):
        text, proof = result_array.indexed_result(text, family, False)
        proofs.append(proof)
    output = text.encode("utf-8")
    if sha(output) != PROVEN_SHA256:
        raise ValueError("Single program differs from the native-token-proven indexed result")
    return output, {
        "program": PROGRAM, "baseline_sha256": BASELINE_SHA256,
        "private_source_commit": PRIVATE_COMMIT, "private_source_sha256": PRIVATE_SHA256,
        "private_source_role": "Authenticated construction intermediate, not a selected application shader",
        "known_native_token_proven_source_sha256": PROVEN_SHA256,
        "portable_source_identity_exact": True, "native_projection_checked_this_execution": False,
        "indexed_result_proofs": proofs,
        "scope": "Actual-source standalone diagnostic; no original startup or numerical gate credit",
        "application_admission": False, "rendering_qualification": False,
    }
