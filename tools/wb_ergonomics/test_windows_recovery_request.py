import copy
import unittest
from unittest import mock

import windows_recovery_request as request


class WindowsRecoveryRequestTests(unittest.TestCase):
    def setUp(self):
        self.value = {
            "schema": "workbench-production-002-netgraph-windows-recovery-v1",
            "run_epoch": 1, "modes": ["micro", "laboratory"],
            "source_baseline": request.BASELINE, "disposition": "Draft/HOLD",
            "scope": "original-windows-micro-and-laboratory-populations",
            "native_changes": False, "physical_owner_acceptance": False,
        }

    def test_only_the_two_complete_modes_are_admitted(self):
        self.assertEqual(request.validate_request(self.value), self.value)
        for modes in (["micro"], ["laboratory", "micro"], ["compact", "micro", "laboratory"]):
            with self.assertRaises(ValueError):
                request.validate_request({**self.value, "modes": modes})

    def test_epoch_is_bounded_and_boolean_is_not_integer_authorization(self):
        for epoch in (True, False, 0, 5, 1.0, "1"):
            with self.assertRaises(ValueError):
                request.validate_request({**self.value, "run_epoch": epoch})

    def test_no_native_or_physical_admission(self):
        for name in ("native_changes", "physical_owner_acceptance"):
            for value in (True, 0):
                with self.assertRaises(ValueError):
                    request.validate_request({**self.value, name: value})

    def test_foreign_source_or_partial_workload_selectors_are_refused(self):
        for changed in ({**self.value, "source_baseline": "a" * 40},
                        {**self.value, "disposition": "Ready"},
                        {**self.value, "pairs": 1},
                        {**self.value, "workloads": ["ordinary"]}, []):
            with self.assertRaises(ValueError):
                request.validate_request(changed)

    def test_changed_original_contract_is_refused_before_execution(self):
        with mock.patch.object(request.c, "git", return_value=b"altered original contract"):
            with self.assertRaisesRegex(ValueError, "contract changed"):
                request.pinned_inputs()

    def test_request_is_not_mutated(self):
        original = copy.deepcopy(self.value)
        request.validate_request(self.value)
        self.assertEqual(self.value, original)


if __name__ == "__main__":
    unittest.main()
