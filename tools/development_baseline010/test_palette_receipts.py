"""Adverse controls for new bounded rendering evidence admission."""
from __future__ import annotations

import copy
import importlib
import json
import sys
import unittest

import common as c
import authenticate_published as final
import qualify_palette as palette

sys.path.insert(0, str(c.ROOT / "tools/admission_003/completion_002/qualification"))
original = importlib.import_module("run_candidate_controls")


def raw_render(platform="windows", batch=False):
    count = 5 if batch else 59
    rows = []
    for index in range(count):
        absent = index + 6 if batch else 31
        rows.append({"name": "mask_" + str(absent) if batch else "fixture_" + str(index),
                     "exact": True, "adverse_control_differs": True,
                     "domain": {"active": True, "absent_families": absent},
                     "variant": {"variant": "angle_bounded_crossfade", "program_specialization": "material_domain"}})
    result = {"rows": count, "exact_rows": count, "adverse_rows": count, "failures": 0,
              "smoke_only": False, "additional_mask_coverage": batch,
              "additional_mask_batch": 2 if batch else 0, "additional_mask_population": 26 if batch else 0,
              "mask_population_indices": [6, 7, 8, 9, 10] if batch else [], "forced_angle_source": True,
              "driver": "opengl3_angle" if platform == "windows" else "opengl3"}
    lines = [("FOUNDATION_HDR_READBACK_CONTROL ",
              {"ok": True, "pixels": 10, "differences": [], "format": 11, "error": ""})]
    lines += [("PALETTE_MATERIAL_DOMAIN_RENDER_ROW ", row) for row in rows]
    lines += [("PALETTE_MATERIAL_DOMAIN_RENDER_RESULT ", result)]
    if not batch:
        lines += [("PALETTE_MATERIAL_DOMAIN_RETAINED_RENDER_RESULT ",
                   {"rows": 2, "exact_rows": 2, "adverse_rows": 2, "retained_rows": 2, "failures": 0})]
    return lines


def encode(lines):
    return "\n".join(marker + json.dumps(row) for marker, row in lines)


class PaletteEvidenceControls(unittest.TestCase):
    def test_original_reader_and_linux_rows_reject_incomplete_or_inexact_evidence(self):
        for platform in ("linux", "windows"):
            for batch in (False, True):
                lines = raw_render(platform, batch)
                palette.validate_render(encode(lines), platform, batch, original)
                mutations = []
                missing = copy.deepcopy(lines)
                del missing[1]
                mutations.append(missing)
                for field, value in (("exact", False), ("adverse_control_differs", False)):
                    changed = copy.deepcopy(lines)
                    changed[1][1][field] = value
                    mutations.append(changed)
                wrong_driver = copy.deepcopy(lines)
                next(row for marker, row in wrong_driver if marker == "PALETTE_MATERIAL_DOMAIN_RENDER_RESULT ")["driver"] = "headless"
                mutations.append(wrong_driver)
                wrong_readback = copy.deepcopy(lines)
                wrong_readback[0][1]["pixels"] = 9
                mutations.append(wrong_readback)
                if batch:
                    wrong_population = copy.deepcopy(lines)
                    next(row for marker, row in wrong_population if marker == "PALETTE_MATERIAL_DOMAIN_RENDER_RESULT ")["mask_population_indices"] = [0, 1, 2, 3, 4]
                    mutations.append(wrong_population)
                else:
                    wrong_retained = copy.deepcopy(lines)
                    wrong_retained[-1][1]["retained_rows"] = 1
                    mutations.append(wrong_retained)
                for index, changed in enumerate(mutations):
                    with self.subTest(platform=platform, batch=batch, mutation=index), self.assertRaises(ValueError):
                        palette.validate_render(encode(changed), platform, batch, original)

    def test_final_publication_cannot_relabel_palette_scope_or_omit_a_case(self):
        source, native, manifest = "a" * 40, {"sha256": "b" * 64}, "c" * 64
        rows = [{"name": name, "status": "PASS", "process": {"returncode": 0, "natural_completion": True}}
                for name in ("project-import", *palette.NAMES)]
        rows[1]["receipt"] = {"checks": 100, "failures": 0, "native_domain": True}
        for row, count in zip(rows[2:], (59, 5)):
            row["numerical"] = {"summary": {"rows": count, "exact_rows": count, "adverse_rows": count,
                                            "failures": 0, "smoke_only": False}}
        report = {"schema": "cybersand-development-baseline010-palette-controls-v1", "status": "PASS", "errors": [],
                  "source_commit": source, "platform": "windows", "native_sha256": native["sha256"],
                  "runtime_manifest_sha256": manifest, "immutable_inputs_unchanged": True,
                  "bounded_subset": True, "all_rendered_masks_qualified": False, "cases": rows}
        final.validate_palette(report, source, "windows", native, manifest)
        for field, value in (("source_commit", "d" * 40), ("native_sha256", "e" * 64),
                             ("runtime_manifest_sha256", "f" * 64), ("bounded_subset", False),
                             ("all_rendered_masks_qualified", True), ("cases", rows[:-1])):
            changed = copy.deepcopy(report)
            changed[field] = value
            with self.subTest(field=field), self.assertRaises(ValueError):
                final.validate_palette(changed, source, "windows", native, manifest)
        for index in range(4):
            changed = copy.deepcopy(report)
            changed["cases"][index]["process"]["natural_completion"] = False
            with self.subTest(process=index), self.assertRaises(ValueError):
                final.validate_palette(changed, source, "windows", native, manifest)


if __name__ == "__main__":
    unittest.main()
