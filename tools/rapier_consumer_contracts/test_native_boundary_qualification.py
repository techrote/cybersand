"""Refuse narrowed or relabelled populations in the auxiliary full-registry runner."""
import copy
import importlib.util
from pathlib import Path
import unittest

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("native_boundary_admission_controls", HERE / "native_boundary_qualify.py")
subject = importlib.util.module_from_spec(spec)
spec.loader.exec_module(subject)


class NativeBoundaryRegistryControls(unittest.TestCase):
    def setUp(self):
        self.frozen = (HERE / "registry.json").read_bytes()
        self.registry = subject.expected_registry(subject.qualification.strict_loads(self.frozen.decode("utf-8")))

    def test_exact_complete_population(self):
        subject.verify_registry(self.registry, self.frozen)
        self.assertEqual(len(self.registry["cases"]), 12)

    def test_missing_original_case(self):
        self.registry["cases"].pop(0)
        with self.assertRaises(ValueError): subject.verify_registry(self.registry, self.frozen)

    def test_changed_original_assertion(self):
        self.registry["cases"][0]["expected"]["checks"] -= 1
        with self.assertRaises(ValueError): subject.verify_registry(self.registry, self.frozen)

    def test_refusal_relabelled_as_capability(self):
        self.registry["cases"][-1] = copy.deepcopy(self.registry["cases"][-1])
        self.registry["cases"][-1]["expected"]["native_segment_admission"] = "PASS"
        with self.assertRaises(ValueError): subject.verify_registry(self.registry, self.frozen)

    def test_wrong_frozen_parent(self):
        self.registry["production_base"] = "0" * 40
        with self.assertRaises(ValueError): subject.verify_registry(self.registry, self.frozen)

    def test_unregistered_extra_case(self):
        extra = copy.deepcopy(self.registry["cases"][-1])
        extra["id"] = "unregistered"
        extra["marker"] = "UNREGISTERED_REFUSAL"
        self.registry["cases"].append(extra)
        with self.assertRaises(ValueError): subject.verify_registry(self.registry, self.frozen)


if __name__ == "__main__":
    unittest.main()
