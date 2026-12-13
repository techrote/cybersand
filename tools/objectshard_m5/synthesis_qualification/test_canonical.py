"""Adversarial checks for the independent evidence oracles."""
import copy
import unittest
from canonical import component_digest, verify_capture, verify_exact_rectangles


class CanonicalTests(unittest.TestCase):
    def setUp(self):
        self.capture = {
            "source_bounds": [20, 30, 8, 3],
            "bounds": [25, 30, 3, 3],
            "component_root": 7,
            "atoms": [
                {"source_index": 6, "local_index": 1, "material": 7, "state_a": 6,
                 "state_b": 0, "temperature": 200, "role": 1,
                 "incarnation": 2, "birth_tick": 1, "next_due_tick": 2},
                {"source_index": 7, "local_index": 2, "material": 7, "state_a": 7,
                 "state_b": 0, "temperature": -200, "role": 1,
                 "incarnation": 2, "birth_tick": 1, "next_due_tick": 2},
                {"source_index": 14, "local_index": 4, "material": 2, "state_a": 0,
                 "state_b": 0, "temperature": 205, "role": 3,
                 "incarnation": 2, "birth_tick": 2, "next_due_tick": 3},
                {"source_index": 15, "local_index": 5, "material": 6, "state_a": 0,
                 "state_b": 3, "temperature": 500, "role": 2,
                 "incarnation": 2, "birth_tick": 2, "next_due_tick": 3},
            ],
            "mass": [3, 11 / 6, 5 / 6, 11 / 6],
        }
        self.capture["component_digest"] = component_digest(
            self.capture["component_root"], self.capture["atoms"])

    def test_exact_capture_and_geometry(self):
        result = verify_capture(self.capture)
        # Independently emitted by the actual Registry capture_witness.cpp.
        self.assertEqual(result["canonical_component_digest"], "2085545720341644266")
        self.assertEqual(result["captured_atoms"], 4)
        self.assertEqual(result["mass"], 3)
        self.assertEqual(verify_exact_rectangles(self.capture["atoms"], 3, [[1, 0, 2, 1]])[
            "occupied_collision_cells"], 2)

    def test_tuple_and_identity_mutations_are_rejected(self):
        for field, value in (
            ("material", 43), ("state_a", 8), ("state_b", 9),
            ("temperature", 201), ("role", 3), ("incarnation", 3),
            ("birth_tick", 4), ("next_due_tick", 5),
        ):
            with self.subTest(field=field):
                record = copy.deepcopy(self.capture)
                record["atoms"][0][field] = value
                with self.assertRaises(ValueError):
                    verify_capture(record)

    def test_coordinate_and_population_mutations_are_rejected(self):
        mutations = (
            lambda r: r["atoms"][0].update(local_index=0),
            lambda r: r["atoms"].append(copy.deepcopy(r["atoms"][0])),
            lambda r: r["atoms"].reverse(),
            lambda r: r["atoms"].pop(),
            lambda r: r.update(component_root=8),
            lambda r: r.update(component_digest="1"),
            lambda r: r.update(bounds=[24, 30, 3, 3]),
            lambda r: r["mass"].__setitem__(0, 24),
        )
        for mutate in mutations:
            record = copy.deepcopy(self.capture)
            mutate(record)
            with self.assertRaises(ValueError):
                verify_capture(record)

    def test_phantom_missing_and_overlapping_geometry_are_rejected(self):
        for rectangles in ([[0, 0, 3, 1]], [[1, 0, 1, 1]],
                           [[1, 0, 2, 1], [2, 0, 1, 1]]):
            with self.assertRaises(ValueError):
                verify_exact_rectangles(self.capture["atoms"], 3, rectangles)

    def test_bad_numeric_tuple_does_not_get_rounded(self):
        for value in (1.0, True, "1"):
            record = copy.deepcopy(self.capture)
            record["atoms"][0]["incarnation"] = value
            with self.assertRaises(ValueError):
                verify_capture(record)


if __name__ == "__main__":
    unittest.main()
