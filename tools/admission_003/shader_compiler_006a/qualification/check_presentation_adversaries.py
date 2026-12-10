#!/usr/bin/env python3
"""Replay authenticated original B presentation evidence and reject corruption.

These are original-artifact reader controls, not new rendering measurements.
Only the exact provider archives are accepted; none are regenerated here.
"""
from __future__ import annotations

import argparse
from copy import deepcopy
import json
from pathlib import Path
import tempfile

from check_original_adversaries import original_zip
import run_original_controls as controls
import run_original_presentation as presentation

ARCHIVES = {
    "sampling": (16348126975, "85477d6fbecb57f4872ea5e9353355d09ef8718ffc31a91b4ee16248d04d55b3"),
    "prepass": (16348305752, "67ed1ceb776728f07ee6d173b32327f12e0a419231055b60f3eaafbd91e94b6e"),
    "history": (16348766659, "9a06fd887a867e5af4e54a0bb340a67dd233b1f159d66e5a2b1e3a53a74ee538"),
    "emission": (16348586686, "3540cc29c2637abd92e7187a70096b6aff42b69a614c7f5116e03c5b38177a4a"),
    "palette": (16346904337, "932083cc98319d857efd56c622e340ebe3a9c48ba845240247fd73d4daf8865d"),
}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--artifact-directory", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    report = {"schema": "cybersand.006a.original-presentation-adversaries.v1", "status": "running",
              "scope": "Authenticated original B artifact replay; no fresh candidate GPU or application credit",
              "accepted_originals": [], "rejected_adversaries": []}
    for family, (artifact, digest) in ARCHIVES.items():
        with tempfile.TemporaryDirectory(prefix="006a-presentation-") as temporary:
            root = Path(temporary)
            with original_zip(args.artifact_directory / (str(artifact) + ".zip"), digest) as bundle:
                for name in bundle.namelist():
                    controls.require((root / name).resolve().is_relative_to(root.resolve()), "Unsafe original artifact member")
                bundle.extractall(root)
            positive = presentation.validate_original(root, family, controls.BASELINE)
            report["accepted_originals"].append({"family": family, "artifact_id": artifact, "sha256": digest, **positive})
            path = root / "diagnostics.json"
            original_report = path.read_bytes()
            baseline = controls.strict_json(original_report.decode())
            full = baseline["cases"][-1]
            log = root / full["directory"] / full["receipt"]["log"]
            original_raw = log.read_bytes()
            marker = presentation.MARKERS[family]
            def reject(name, mutate):
                current = deepcopy(baseline)
                lines = original_raw.decode().splitlines()
                mutate(current, lines)
                raw = ("\n".join(lines) + "\n").encode()
                current["cases"][-1]["receipt"]["log_sha256"] = controls.sha(raw)
                path.write_text(json.dumps(current, allow_nan=False))
                log.write_bytes(raw)
                try:
                    presentation.validate_original(root, family, controls.BASELINE)
                except (ValueError, RuntimeError, KeyError, TypeError, AttributeError, FileNotFoundError) as error:
                    report["rejected_adversaries"].append({"family": family, "name": name,
                                                         "reason": type(error).__name__ + ": " + str(error)})
                else:
                    raise AssertionError("False presentation evidence accepted: " + family + "/" + name)
                finally:
                    path.write_bytes(original_report)
                    log.write_bytes(original_raw)
            def change_row(lines, update):
                index = next(i for i, line in enumerate(lines) if line.startswith(marker + "_ROW "))
                row = controls.strict_json(lines[index][len(marker + "_ROW "):])
                update(row)
                lines[index] = marker + "_ROW " + json.dumps(row)
            def change_footer(lines, update):
                index = next(i for i, line in enumerate(lines) if line.startswith(marker + " "))
                row = controls.strict_json(lines[index][len(marker + " "):])
                update(row)
                lines[index] = marker + " " + json.dumps(row)
            reject("missing_terminal", lambda d, lines: lines.__setitem__(slice(None), [line for line in lines if not line.startswith(marker + " ")]))
            reject("duplicated_terminal", lambda d, lines: lines.append(next(line for line in lines if line.startswith(marker + " "))))
            reject("missing_original_row", lambda d, lines: lines.pop(next(i for i, line in enumerate(lines) if line.startswith(marker + "_ROW "))))
            reject("duplicate_original_row", lambda d, lines: lines.append(next(line for line in lines if line.startswith(marker + "_ROW "))))
            reject("wrong_actual_backend", lambda d, lines: change_footer(lines, lambda row: row.update(driver="opengl3")))
            reject("forced_process_completion", lambda d, lines: d["cases"][-1]["receipt"].update(natural_completion=False))
            reject("changed_watchdog", lambda d, lines: d["cases"][-1]["receipt"].update(timeout_seconds=1201))
            reject("wrong_fixture", lambda d, lines: d["cases"][-1]["receipt"]["command"].append("--different-fixture"))
            reject("wrong_source", lambda d, lines: d.update(source_commit="0" * 40))
            reject("missing_staged_source", lambda d, lines: d["standalone_inputs"].pop(next(iter(d["standalone_inputs"]))))
            reject("nonfinite_raw_value", lambda d, lines: lines.append(marker + '_ROW {"untrusted": NaN}'))
            reject("duplicate_raw_key", lambda d, lines: lines.append(marker + '_ROW {"untrusted": 0, "untrusted": 1}'))
            if family == "sampling":
                reject("first_draw_not_exact", lambda d, lines: change_row(lines, lambda row: row["first_draw"].update(exact=False)))
                reject("adverse_control_missing", lambda d, lines: change_footer(lines, lambda row: row.update(adverse_control_rows=0)))
            elif family == "prepass":
                reject("original_rgb_tolerance_exceeded", lambda d, lines: change_row(lines, lambda row: row.update(max_relative_rgb=1 / 512 + 0.000001)))
                reject("first_draw_alpha_tolerance_exceeded", lambda d, lines: change_row(lines, lambda row: row["first_draw_after_change"].update(max_alpha=1 / 1024 + 0.000001)))
            elif family == "history":
                reject("first_frame_phase_reordered", lambda d, lines: change_row(lines, lambda row: row.update(phase=1)))
                reject("original_history_alpha_tolerance_exceeded", lambda d, lines: change_row(lines, lambda row: row["comparison"].update(max_alpha=1 / 1024 + 0.000001)))
            elif family == "emission":
                reject("first_draw_framebuffer_changed", lambda d, lines: change_row(lines, lambda row: row.update(first_draw_sha256="0" * 64)))
                reject("missing_natural_frames", lambda d, lines: change_row(lines, lambda row: row.update(natural_drawn_frame_delta=0)))
            else:
                reject("full_palette_wrong_arm_order", lambda d, lines: change_row(lines, lambda row: row.update(arm="Candidate")))
                reject("full_palette_wrong_program", lambda d, lines: change_row(lines, lambda row: row.update(shader_sha256="0" * 64)))
                frame = root / "palette/probe_foundation_palette_hotpath-artifacts/variant-0-Foundation.bin"
                raw_frame = frame.read_bytes()
                frame.write_bytes(bytes([raw_frame[0] ^ 1]) + raw_frame[1:])
                try:
                    reject("full_palette_corrupt_framebuffer", lambda d, lines: None)
                finally:
                    frame.write_bytes(raw_frame)
    report["status"] = "passed"
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2, sort_keys=True, allow_nan=False) + "\n")
    print(json.dumps({"status": report["status"], "original_populations": len(report["accepted_originals"]),
                      "adverse_controls": len(report["rejected_adversaries"])}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
