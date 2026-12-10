#!/usr/bin/env python3
"""Refuse coherent-but-malformed copies of an actual original emission artifact."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import shutil
import tempfile

from read_numerical_route import relative, replay, sha


def check(directory, root, source):
    positive = replay(directory, root, source)
    assert positive["route"] == "display-emission"
    outcomes = []
    for name in ("missing_full_population", "changed_staged_shader", "missing_lossless_control",
                 "reversed_reference_candidate_order", "different_first_draw", "downgraded_smoke",
                 "headless_graphical_command", "changed_generated_viewport", "omitted_staged_fixture",
                 "unauthenticated_second_log"):
        with tempfile.TemporaryDirectory(prefix="006c-numerical-reader-adversary-") as temp:
            copy = Path(temp) / "artifact"
            shutil.copytree(directory, copy)
            receipt_path = copy / "numerical-observer.json"
            receipt = json.loads(receipt_path.read_text())
            original_path = relative(copy, receipt["original_receipt"]["path"])
            original = json.loads(original_path.read_text())
            full = original["cases"][2]
            log_path = relative(original_path.parent / full["directory"], full["receipt"]["log"])
            lines = log_path.read_text(encoding="utf-8-sig").splitlines()
            if name == "missing_full_population":
                original["cases"].pop()
            elif name == "changed_staged_shader":
                path = original_path.parent / "standalone-project/godot/shaders/material_emission.gdshader"
                path.write_bytes(path.read_bytes() + b"\n// foreign source\n")
            elif name == "missing_lossless_control":
                lines = [line for line in lines if not line.startswith("FOUNDATION_HDR_READBACK_CONTROL ")]
            elif name in ("reversed_reference_candidate_order", "different_first_draw"):
                marker = "FOUNDATION_EMISSION_HOTPATH_ROW "
                index = next(index for index, line in enumerate(lines) if line.startswith(marker))
                row = json.loads(lines[index][len(marker):])
                if name == "reversed_reference_candidate_order":
                    row["arm"] = "Candidate"
                else:
                    row["first_draw_sha256"] = "0" * 64
                lines[index] = marker + json.dumps(row)
            elif name == "downgraded_smoke":
                original["smoke_only"] = True
            elif name == "headless_graphical_command":
                full["receipt"]["command"].insert(1, "--headless")
            elif name == "changed_generated_viewport":
                path = original_path.parent / "standalone-project/godot/project.godot"
                path.write_text(path.read_text().replace("viewport_width=960", "viewport_width=480"))
            elif name == "omitted_staged_fixture":
                original["standalone_inputs"].pop("tests/probe_foundation_emission_hotpath.gd")
            elif name == "unauthenticated_second_log":
                shadow = log_path.with_name("different-declared-process.log")
                shadow.write_bytes(log_path.read_bytes())
                full["receipt"]["log"] = shadow.name
            # Reseal copied metadata so the numerical/command/source predicates,
            # not merely a stale outer checksum, must reject the malformed tape.
            log_path.write_text("\n".join(lines) + "\n", encoding="utf-8")
            full["receipt"]["log_sha256"] = sha(log_path)
            if name == "unauthenticated_second_log":
                full["receipt"]["log_sha256"] = sha(shadow)
            original_path.write_text(json.dumps(original, indent=2) + "\n")
            receipt["original_receipt"]["sha256"] = sha(original_path)
            receipt_path.write_text(json.dumps(receipt, indent=2) + "\n")
            try:
                replay(copy, root, source)
            except (ValueError, RuntimeError, KeyError, AssertionError) as error:
                outcomes.append({"case": name, "status": "REFUSED", "reason": str(error)})
            else:
                raise AssertionError("Malformed original numerical artifact was accepted: " + name)
    return {"schema": "cybersand.006c.numerical-reader-adversaries.v1", "status": "PASS",
            "independent_reader_sha256": positive["independent_reader_sha256"],
            "adversary_source_sha256": hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
            "actual_positive_observer_receipt_sha256": positive["observer_receipt_sha256"],
            "positive_populations": len(positive["cases"]), "positive_rows": sum(len(row.get("rows", [])) for row in positive["cases"]),
            "adversaries": outcomes, "scope": "Reader controls over copied authentic data; no new graphical or application execution"}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--source-root", type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    value = check(args.directory.resolve(), args.source_root.resolve(), args.expected_source)
    args.output.write_text(json.dumps(value, indent=2) + "\n")
    print(json.dumps({"status": value["status"], "adversaries_refused": len(value["adversaries"]),
                      "positive_rows": value["positive_rows"]}))
