#!/usr/bin/env python3
"""Authenticate original B particle evidence and test original reader refusals."""
from __future__ import annotations

import argparse
from copy import deepcopy
import json
from pathlib import Path
import tempfile

from check_original_adversaries import original_zip
import run_original_controls as controls
import run_original_particles as particles

ARCHIVE_SHA256 = "13dd1b2170a5f6366e1db18562b9563a61cc736755865b8ef8b16105e9931513"


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--original-artifact", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    report = {"schema": "cybersand.006a.original-particle-adversaries.v1", "status": "running",
              "artifact_id": 16350248932, "archive_sha256": ARCHIVE_SHA256,
              "scope": "Original B numerical reader replay; not a fresh retained-runtime or candidate rendering execution",
              "accepted_originals": [], "rejected_adversaries": []}
    with tempfile.TemporaryDirectory(prefix="006a-original-particles-") as temporary:
        root = Path(temporary)
        with original_zip(args.original_artifact, ARCHIVE_SHA256) as bundle:
            for name in bundle.namelist():
                controls.require((root / name).resolve().is_relative_to(root.resolve()), "Unsafe original archive member")
            bundle.extractall(root)
        directory = root / "completion-002-particles"
        document = controls.strict_json((directory / "diagnostics.json").read_text())
        controls.require(document.get("source_commit") == controls.BASELINE and document.get("source_tree") == controls.BASELINE_TREE
                         and document.get("status") == "completed" and document.get("source_drift") == [], "Original B source/terminal identity differs")
        _, runner, _ = controls.modules()
        expected = particles.original_cases(runner)
        controls.require([row["directory"] for row in document["cases"]] == [row[0] for row in expected], "Original case population differs")
        palette_sha = controls.sha(controls.git("show", controls.BASELINE + ":godot/shaders/material_palette.gdshader"))
        for entry, (label, case, role, smoke) in zip(document["cases"], expected):
            process = entry["receipt"]
            controls.require(process["name"] == case.name and process["timeout_seconds"] == case.timeout
                             and process["requires_display"] is case.requires_display and process["role"] == role,
                             "Original process descriptor differs")
            child = directory / label
            if smoke is None:
                controls.require(process["command"][1:3] == ["--headless", "--path"] and process["command"][4:] == list(case.flags),
                                 "Original import flags differ")
                controls.validate_process(process, (child / process["log"]).read_bytes(), case.timeout)
            else:
                report["accepted_originals"].append({"population": label, **particles.validate_particle(child, process, smoke, palette_sha)})
        full = document["cases"][-1]
        child = directory / full["directory"]
        log = child / full["receipt"]["log"]
        original = log.read_bytes()
        marker = particles.MARKER
        def reject(name, mutate):
            process = deepcopy(full["receipt"])
            lines = original.decode().splitlines()
            mutate(process, lines)
            raw = ("\n".join(lines) + "\n").encode()
            process["log_sha256"] = controls.sha(raw)
            log.write_bytes(raw)
            try:
                particles.validate_particle(child, process, False, palette_sha)
            except (ValueError, RuntimeError, KeyError, TypeError, AttributeError, FileNotFoundError) as error:
                report["rejected_adversaries"].append({"name": name, "reason": type(error).__name__ + ": " + str(error)})
            else:
                raise AssertionError("Incorrect particle evidence accepted: " + name)
            finally:
                log.write_bytes(original)
        def alter(lines, suffix, update):
            prefix = marker + suffix + " "
            index = next(i for i, line in enumerate(lines) if line.startswith(prefix))
            row = controls.strict_json(lines[index][len(prefix):])
            update(row)
            lines[index] = prefix + json.dumps(row)
        reject("missing_terminal", lambda p, lines: lines.__setitem__(slice(None), [line for line in lines if not line.startswith(marker + " ")]))
        reject("duplicate_terminal", lambda p, lines: lines.append(next(line for line in lines if line.startswith(marker + " "))))
        reject("missing_original_row", lambda p, lines: lines.pop(next(i for i, line in enumerate(lines) if line.startswith(marker + "_ROW "))))
        reject("duplicate_original_row", lambda p, lines: lines.append(next(line for line in lines if line.startswith(marker + "_ROW "))))
        reject("wrong_shader_source", lambda p, lines: alter(lines, "", lambda r: r.update(shader_sha256="0" * 64)))
        reject("wrong_actual_backend", lambda p, lines: alter(lines, "", lambda r: r.update(driver="opengl3")))
        reject("wrong_fixture", lambda p, lines: p["command"].append("--other-fixture"))
        reject("changed_deadline", lambda p, lines: p.update(timeout_seconds=1201))
        reject("forced_completion", lambda p, lines: p.update(natural_completion=False))
        reject("skipped_population", lambda p, lines: p.update(skip_messages=["skipped"]))
        reject("missing_first_frame", lambda p, lines: alter(lines, "_ROW", lambda r: r.pop("first_draw_after_change")))
        reject("first_frame_not_exact", lambda p, lines: alter(lines, "_ROW", lambda r: r["first_draw_after_change"].update(exact=False)))
        reject("first_frame_rgb_bit_changed", lambda p, lines: alter(lines, "_ROW", lambda r: r["first_draw_after_change"].update(max_linear_rgb=0.0000001)))
        reject("steady_alpha_changed", lambda p, lines: alter(lines, "_ROW", lambda r: r.update(max_alpha=0.0000001)))
        reject("steady_hash_changed", lambda p, lines: alter(lines, "_ROW", lambda r: r.update(cached_sha256="0" * 64)))
        reject("wrong_native_fallback", lambda p, lines: alter(lines, "_ROW", lambda r: r.update(native_valid=False)))
        reject("wrong_cache_order", lambda p, lines: alter(lines, "_ROW", lambda r: r.update(cached=True)))
        reject("nonfinite_json", lambda p, lines: lines.append(marker + '_ROW {"v": NaN}'))
        reject("duplicated_json_key", lambda p, lines: lines.append(marker + '_ROW {"v": 0, "v": 1}'))
        reject("missing_hdr_control", lambda p, lines: lines.__setitem__(slice(None), [line for line in lines if not line.startswith("FOUNDATION_HDR_READBACK_CONTROL ")]))
    report["status"] = "passed"
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2, sort_keys=True, allow_nan=False) + "\n")
    print(json.dumps({"status": report["status"], "positive_populations": len(report["accepted_originals"]),
                      "adverse_controls": len(report["rejected_adversaries"])}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
