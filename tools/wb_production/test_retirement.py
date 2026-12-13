"""Negative evidence-reader cases; these do not execute the native fixture."""
import copy
import json
import unittest

import retirement


class RetirementEvidence(unittest.TestCase):
    def setUp(self):
        self.process = {"exit_code": 0, "timed_out": False, "cleanup_confirmed": True}
        self.receipt = {
            "schema": "workbench-response-retirement-v1", "checks": 117,
            "failures": [], "normal_cleanup": True, "headless": True,
            "observations": {
                "constructed_ordering": True, "threaded_reproduction": False,
                "same_native_sample_refused": True,
                **{name: {"recorded": True} for name in
                   ("retired", "receipt", "fresh_observation", "actions", "resumed",
                    "cancellation_consumption", "single_step")},
            },
        }

    def log(self, receipt=None):
        return retirement.MARKER + json.dumps(receipt or self.receipt) + "\n"

    def test_complete_footer_and_natural_process_are_required_together(self):
        self.assertEqual(retirement.read_original(self.log(), self.process), self.receipt)
        for replacement in ({"exit_code": 1}, {"timed_out": True}, {"cleanup_confirmed": False}):
            with self.subTest(replacement=replacement), self.assertRaises(ValueError):
                retirement.read_original(self.log(), dict(self.process, **replacement))
        for text in ("", self.log() + self.log()):
            with self.subTest(text=text), self.assertRaises(ValueError):
                retirement.read_original(text, self.process)

    def test_success_footer_cannot_hide_engine_or_cleanup_errors(self):
        for diagnostic in ("ERROR: Native failure", "SCRIPT ERROR: parse failed",
                           "Failed to load script", "ObjectDB instances leaked at exit",
                           "ObjectDB instances were leaked at exit",
                           'WARNING: 1 RIDs of type "Canvas" were leaked.',
                           "2 resources still in use at exit", "RID allocations of type body",
                           "WB_RESPONSE_RETIREMENT_CHECK refused"):
            with self.subTest(diagnostic=diagnostic), self.assertRaises(ValueError):
                retirement.read_original(diagnostic + "\n" + self.log(), self.process)

    def test_complete_actual_observation_population_remains_required(self):
        for field, value in (("checks", 115), ("checks", 116), ("checks", True), ("failures", ["failed"]),
                             ("normal_cleanup", False), ("headless", False)):
            receipt = copy.deepcopy(self.receipt)
            receipt[field] = value
            with self.subTest(field=field, value=value), self.assertRaises(ValueError):
                retirement.read_original(self.log(receipt), self.process)
        for name in tuple(self.receipt["observations"]):
            receipt = copy.deepcopy(self.receipt)
            del receipt["observations"][name]
            with self.subTest(missing=name), self.assertRaises(ValueError):
                retirement.read_original(self.log(receipt), self.process)


if __name__ == "__main__":
    unittest.main()
