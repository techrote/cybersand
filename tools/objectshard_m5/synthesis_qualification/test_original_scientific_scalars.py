"""Adversarial tests for the independently defined installed-mass contract."""
import copy
from fractions import Fraction
import math
import struct
import unittest

from original_initial_precommit import (f32, scientific_mass_properties,
                                        scientific_mass_property_negative_controls,
                                        scientific_motion, ulp32)


class ScientificScalars(unittest.TestCase):
    def rectangle(self, width=2, height=1, offset=(0, 0)):
        x, y = offset
        mass = width * height
        # Closed-form uniform rectangle moment, independent of cell summation.
        inertia = f32(Fraction(mass * (width * width + height * height), 12))
        com = [f32(x + width / 2), f32(y + height / 2)]
        return {"mass": mass, "inertia": inertia,
                "effective_inverse_mass": f32(Fraction(1, mass)),
                "effective_inverse_inertia": f32(1 / Fraction(inertia)),
                "com": com, "effective_local_com": com[:], "world_com": com[:],
                "shapes": [{"type": 4, "half_extents": [width / 2, height / 2],
                            "transform": [1, 0, 0, 1, *com]}]}

    def test_closed_form_rectangles(self):
        for width, height in ((1, 1), (2, 1), (4, 4), (64, 1), (8, 8)):
            points = [(x, y) for y in range(height) for x in range(width)]
            for offset in ((0, 0), (1, 1), (-3, 2)):
                state = self.rectangle(width, height, offset)
                result = scientific_mass_properties(state, points, state["world_com"])
                self.assertTrue(result["pass"], result)

    def test_exact_rational_halfway_rounding(self):
        # Both values round to the same binary64 half-way point, but lie on
        # opposite sides of the binary32 boundary. A cast through double alone
        # therefore cannot implement the rational rounding contract.
        midpoint = Fraction(1) + Fraction(1, 1 << 24)
        delta = Fraction(1, 1 << 80)
        self.assertEqual(float(midpoint - delta), float(midpoint + delta))
        self.assertEqual(f32(midpoint - delta), 1.0)
        self.assertEqual(f32(midpoint + delta), 1.0 + 2.0 ** -23)
        self.assertEqual(f32(midpoint), 1.0)
        self.assertEqual(f32(-midpoint), -1.0)

    def test_one_ulp_inverse_error_is_not_qualified(self):
        for key in ("effective_inverse_mass", "effective_inverse_inertia"):
            state = self.rectangle()
            state[key] += ulp32(state[key])
            result = scientific_mass_properties(state, [(0, 0), (1, 0)], [1, .5])
            self.assertFalse(result["pass"])
            self.assertTrue(result["inverse_mass_within_2ulp"])
            self.assertTrue(result["inverse_inertia_within_2ulp"])

    def test_invalid_solver_scalars_rejected(self):
        for key in ("mass", "inertia", "effective_inverse_mass", "effective_inverse_inertia"):
            for invalid in (True, None, "1", math.nan, math.inf, -math.inf, -1.0):
                state = self.rectangle()
                state[key] = invalid
                self.assertFalse(scientific_mass_properties(state, [(0, 0), (1, 0)], [1, .5])["pass"])

    def test_each_com_coordinate_is_finite_and_present(self):
        for key in ("com", "effective_local_com", "world_com"):
            for values in ([math.nan, .5], [1, math.nan], [1, math.inf], [1], [1, .5, 0], [True, .5]):
                state = self.rectangle()
                state[key] = values
                self.assertFalse(scientific_mass_properties(state, [(0, 0), (1, 0)], [1, .5])["pass"])

    def test_wrong_cover_and_overlapping_cover_rejected(self):
        state = self.rectangle()
        state["shapes"] = [{"type": 4, "half_extents": [.5, 1],
                            "transform": [1, 0, 0, 1, .5, 1]}]
        self.assertFalse(scientific_mass_properties(state, [(0, 0), (1, 0)], [1, .5])["pass"])
        state = self.rectangle()
        state["shapes"] = [copy.deepcopy(state["shapes"][0])] * 2
        self.assertFalse(scientific_mass_properties(state, [(0, 0), (1, 0)], [1, .5])["pass"])

    def test_exact_cover_is_independent_of_decomposition(self):
        state = self.rectangle()
        state["shapes"] = [{"type": 4, "half_extents": [.5, .5],
                            "transform": [1, 0, 0, 1, x + .5, .5]} for x in range(2)]
        self.assertTrue(scientific_mass_properties(state, [(0, 0), (1, 0)], [1, .5])["pass"])

    def test_immutable_geometry_must_be_unique(self):
        with self.assertRaises(ValueError):
            scientific_mass_properties(self.rectangle(), [(0, 0), (0, 0)], [1, .5])

    def test_motion_vector_shape_and_invalid_values(self):
        good = {"velocity": [0, 1, 0], "pose": [0, 0, 0]}
        self.assertTrue(scientific_motion(good, [0, 1, 0], 0)["pass"])
        for value in ([0, 1], [0, 1, 0, 0], [0, True, 0], [0, math.nan, 0]):
            self.assertFalse(scientific_motion({**good, "velocity": value}, [0, 1, 0], 0)["pass"])

    def test_embedded_negative_controls(self):
        self.assertEqual(len(scientific_mass_property_negative_controls()), 7)


if __name__ == "__main__":
    unittest.main()
