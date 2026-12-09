"""Adversarial receipt tests; synthetic rows confer no rendering evidence."""
import copy
import json
import unittest
from unittest.mock import patch

import probe_foundation_full_history_cold as cold
import probe_foundation_full_history_natural as natural
import probe_foundation_full_history_visual as visual


class ExplicitVariantReaders(unittest.TestCase):
    def setUp(self):
        self.inputs = {"shaders/material_palette.gdshader": "a" * 64,
                       "scripts/palette_presentation_cache.gd": "b" * 64,
                       "scripts/palette_shader_selector.gd": "c" * 64}
        self.variant = "f" * 64
        self.control = patch.object(visual.staging, "hdr_readback_control_complete", return_value=True)
        self.control.start()
        self.addCleanup(self.control.stop)

    @staticmethod
    def raw(marker, footer, row_marker, rows):
        return "\n".join([marker + json.dumps(footer)] + [row_marker + json.dumps(row) for row in rows])

    def visual_receipt(self):
        diff = dict(valid=True, max_rgba8_code_delta=0, max_relative_rgb=0.0, max_alpha=0.0)
        rows = []
        for index in range(4):
            raster = bool(index % 2)
            rows.append(dict(name=str(index) + ("_raster" if raster else "_grid"),
                snapshot_blend=0.375, requested_raster=raster, first_draw=dict(diff), steady=dict(diff),
                first_matches_steady=True, adverse_control_differs=True, candidate_natural_draw_delta=1,
                cache=dict(shader_shared=True, side_shader_shared=True, side_active=True, side_raster=raster)))
        footer = dict(failures=0, rows=4, adverse_rows=4, smoke_only=True,
            transparent_background=False, wide_row_wrap_supplement=False,
            reference_source_sha256=visual.REFERENCE_SHA256,
            candidate_source_sha256=self.inputs["shaders/material_palette.gdshader"],
            helper_sha256=self.inputs["scripts/palette_presentation_cache.gd"],
            selector_sha256=self.inputs["scripts/palette_shader_selector.gd"],
            candidate_variant_sha256=self.variant, candidate_variant_kind="angle_full_history_transport",
            full_history_transport=True, driver="opengl3_angle", forced_angle_path=True)
        return footer, rows

    def visual_check(self, footer, rows):
        return visual.validate(self.raw("FOUNDATION_FULL_HISTORY ", footer,
            "FOUNDATION_FULL_HISTORY_ROW ", rows), self.inputs, True, False, False, self.variant)

    def cold_receipt(self):
        names = ["ordinary_architecture", "grid_history", "raster_history", "raster_live_program"]
        rows = [dict(name=name, natural_delta=1, finite=True, frame_sha256=str(index) * 64,
                     cache=dict(shader_shared=True, side_shader_shared=True, side_active=index != 0, active=True))
                for index, name in enumerate(names)]
        footer = dict(failures=0, rows=4, first_return_usec=1000,
            source_sha256=self.inputs["shaders/material_palette.gdshader"],
            helper_sha256=self.inputs["scripts/palette_presentation_cache.gd"],
            selected_variant_sha256=self.variant, selected_variant_kind="angle_full_history_transport",
            full_history_transport=True, driver="opengl3_angle")
        return footer, rows

    def cold_check(self, footer, rows):
        return cold.validate(self.raw("FOUNDATION_FULL_HISTORY_COLD ", footer,
            "FOUNDATION_FULL_HISTORY_COLD_ROW ", rows), self.inputs, self.variant)

    def test_visual_requires_exact_explicit_variant(self):
        footer, rows = self.visual_receipt()
        self.visual_check(footer, rows)
        for key, value in (("candidate_variant_sha256", "e" * 64),
                           ("candidate_variant_kind", "angle_bounded_crossfade"),
                           ("full_history_transport", False)):
            with self.subTest(key=key), self.assertRaisesRegex(RuntimeError, "variant mismatch"):
                self.visual_check({**footer, key: value}, rows)

    def test_visual_refuses_unshared_side_shader(self):
        footer, rows = self.visual_receipt()
        rows[1]["cache"]["side_shader_shared"] = False
        with self.assertRaisesRegex(RuntimeError, "full history path missing"):
            self.visual_check(footer, rows)

    def test_visual_retains_population_and_numeric_rejection(self):
        footer, rows = self.visual_receipt()
        with self.assertRaisesRegex(RuntimeError, "population incomplete"):
            self.visual_check(footer, rows[:-1])
        rows[0]["first_draw"]["max_relative_rgb"] = 1.0 / 256.0
        with self.assertRaisesRegex(RuntimeError, "Strict visual"):
            self.visual_check(footer, rows)

    def test_cold_requires_exact_explicit_variant(self):
        footer, rows = self.cold_receipt()
        self.cold_check(footer, rows)
        for key, value in (("selected_variant_sha256", "e" * 64),
                           ("selected_variant_kind", "angle_bounded_crossfade"),
                           ("full_history_transport", False)):
            with self.subTest(key=key), self.assertRaisesRegex(RuntimeError, "variant mismatch"):
                self.cold_check({**footer, key: value}, rows)

    def test_cold_retains_shared_side_and_original_deadline(self):
        footer, rows = self.cold_receipt()
        invalid = copy.deepcopy(rows)
        invalid[2]["cache"]["side_shader_shared"] = False
        with self.assertRaisesRegex(RuntimeError, "full side history missing"):
            self.cold_check(footer, invalid)
        with self.assertRaisesRegex(RuntimeError, "missed 90 seconds"):
            self.cold_check({**footer, "first_return_usec": 90_000_001}, rows)

    def natural_receipt(self):
        variants = {"Q": "d" * 64, "Candidate": self.variant, "Q_helper_binding": "e" * 64}
        footer = dict(failures=0, rows=6, smoke_only=False, samples_per_arm_per_case=128,
            measured_natural_frames=1536, Q_source_sha256=natural.Q_SHADER_SHA,
            Q_helper_sha256=natural.Q_HELPER_SHA, Q_helper_binding_sha256=variants["Q_helper_binding"],
            candidate_source_sha256=self.inputs["shaders/material_palette.gdshader"],
            candidate_helper_sha256=self.inputs["scripts/palette_presentation_cache.gd"],
            Q_variant_sha256=variants["Q"], candidate_variant_sha256=self.variant,
            candidate_variant_kind="angle_full_history_transport", full_history_transport=True,
            driver="opengl3_angle", output_size=[1600, 900], readback="lossless_rgba16f_via_packed_rgba8")
        rows = []
        for kind in ("architecture", "water", "botany"):
            for blend in (1.0, 0.375):
                endpoint, raster = blend == 1.0, kind == "botany"
                blocks = [dict(arm=arm, interval_usec=[100] * 64, natural_draw_delta=64,
                    cache=dict(active=not raster, side_active=not endpoint,
                        shader_shared=True, side_shader_shared=True, side_raster=raster))
                    for arm in ("Q", "Candidate", "Candidate", "Q")]
                stats = dict(count=128, median_usec=100, p95_usec=100, p99_usec=100,
                             min_usec=100, max_usec=100)
                rows.append(dict(name=f"{kind}_{blend}", snapshot_blend=blend,
                    endpoint_equivalence_required=endpoint, blocks=blocks, Q=dict(stats), Candidate=dict(stats),
                    pixels=dict(valid=True, max_rgba8_code_delta=0, max_relative_rgb=0.0, max_alpha=0.0)))
        return footer, rows, variants

    def natural_check(self, footer, rows, variants):
        return natural.validate(self.raw("FOUNDATION_FULL_HISTORY_NATURAL ", footer,
            "FOUNDATION_FULL_HISTORY_NATURAL_ROW ", rows), self.inputs, False, variants)

    def test_natural_preserves_q_and_requires_explicit_candidate(self):
        footer, rows, variants = self.natural_receipt()
        self.natural_check(footer, rows, variants)
        for key, value in (("candidate_variant_sha256", "0" * 64),
                           ("candidate_variant_kind", "angle_bounded_crossfade"),
                           ("full_history_transport", False), ("Q_variant_sha256", "0" * 64),
                           ("Q_helper_binding_sha256", "0" * 64)):
            with self.subTest(key=key), self.assertRaises(RuntimeError):
                self.natural_check({**footer, key: value}, rows, variants)

    def test_natural_retains_side_identity_order_and_frame_population(self):
        footer, rows, variants = self.natural_receipt()
        invalid = copy.deepcopy(rows)
        invalid[1]["blocks"][1]["cache"]["side_shader_shared"] = False
        with self.assertRaisesRegex(RuntimeError, "side path not admitted"):
            self.natural_check(footer, invalid, variants)
        invalid = copy.deepcopy(rows)
        invalid[0]["blocks"][0]["natural_draw_delta"] = 63
        with self.assertRaisesRegex(RuntimeError, "draw progression incomplete"):
            self.natural_check(footer, invalid, variants)
        invalid = copy.deepcopy(rows)
        invalid[0]["blocks"][0]["arm"] = "Candidate"
        with self.assertRaisesRegex(RuntimeError, "ABBA order changed"):
            self.natural_check(footer, invalid, variants)


if __name__ == "__main__":
    unittest.main()
