#!/usr/bin/env python3
"""Actual built-candidate admission plus altered-identity refusal controls."""
import argparse
import copy
import json
from pathlib import Path

from admission import production, require, verify


def main():
    p = argparse.ArgumentParser(description=__doc__)
    for name in ("manifest", "baseline-manifest", "baseline-workspace", "workspace", "godot", "output"):
        p.add_argument("--" + name, type=Path, required=True)
    a = p.parse_args()
    values = [x.resolve() for x in (a.manifest, a.baseline_manifest, a.baseline_workspace, a.workspace, a.godot)]
    verify(*values)
    original = production.strict_json(a.manifest)
    mutations = {
        "production-relabel": lambda x: x.update(variant="production-repair"),
        "wrong-source": lambda x: x.update(source_sha="0" * 40),
        "wrong-tree": lambda x: x.update(source_tree="0" * 40),
        "wrong-engine": lambda x: x.update(godot_sha256="0" * 64),
        "wrong-compiler": lambda x: x.update(rustc="release: 0.0.0"),
        "wrong-baseline": lambda x: x["ball_fixed_experiment"].update(baseline_manifest_sha256="0" * 64),
        "wrong-inputs": lambda x: x["ball_fixed_experiment"].update(source_inputs={}),
        "wrong-result": lambda x: x["ball_fixed_experiment"].update(core_result_sha256="0" * 64),
        "boolean-core-exit": lambda x: x["ball_fixed_experiment"].update(core_probe_exit=False),
        "omitted-artifact": lambda x: x["artifacts"].pop("core-boundary.json"),
        "wrong-artifact": lambda x: x["artifacts"].update({"Cargo.lock": "0" * 64}),
        "undeclared-patch": lambda x: x.update(production_patch_sha256={}),
    }
    rows = []
    temporary = a.manifest.with_name("admission-negative-temporary.json")
    require(not temporary.exists(), "Preserve earlier control evidence")
    try:
        for name, mutation in mutations.items():
            value = copy.deepcopy(original)
            mutation(value)
            temporary.write_text(json.dumps(value) + "\n")
            error = None
            try:
                verify(temporary, *values[1:])
            except ValueError as exception:
                error = str(exception)
            require(error is not None, "Negative admission control accepted: " + name)
            rows.append({"id": name, "refused": True, "reason": error})
    finally:
        temporary.unlink(missing_ok=True)
    verify(*values)
    a.output.write_text(json.dumps({"schema": "cybersand.ball-ccd.admission-controls.v1",
                                    "actual_candidate_admitted": True, "controls": rows}, indent=2) + "\n")
    print("Ball CCD admission: actual candidate plus", len(rows), "refusal controls passed")


if __name__ == "__main__":
    main()
