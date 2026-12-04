"""Campaign identity adversaries: skipped repetition cannot hide new work."""
from pathlib import Path
from types import SimpleNamespace
import unittest
from unittest.mock import patch

import campaign


class Campaign(unittest.TestCase):
    def request(self, mode="full"):
        request = {"mission": "MEGAFLORA-PERFORMANCE-001", "mode": mode,
                   "disposition": "Draft/HOLD", "registered_thresholds_changed": False,
                   "owner_physical_acceptance": "PENDING"}
        if mode == "qualification-repair":
            request["native_timing_campaign"] = {"source_commit": "b" * 40, "run_id": 46837479025}
        return request

    def validate(self, request, inventories=None, ancestry=0):
        same = {path: "c" * 40 for path in campaign.INPUTS}
        with patch.object(campaign, "inventory", side_effect=inventories, return_value=same), \
                patch.object(campaign.subprocess, "run", return_value=SimpleNamespace(returncode=ancestry)):
            return campaign.validate(Path("."), request, "a" * 40)

    def test_full_runs_all_native_windows(self):
        self.assertTrue(self.validate(self.request())["run_native_timing"])

    def test_repair_preserves_earlier_scope_without_transferring_results(self):
        result = self.validate(self.request("qualification-repair"))
        self.assertFalse(result["run_native_timing"])
        self.assertFalse(result["transferred_performance_result"])
        self.assertEqual(result["execution_source"], "b" * 40)

    def test_changed_native_or_apparatus_requires_full_campaign(self):
        paths = (*campaign.INPUTS, "workflow-job:botanical-costs", "workflow-job:matched-timing")
        for path in paths:
            before = {name: "c" * 40 for name in paths}
            after = dict(before); after[path] = "d" * 40
            with self.subTest(path=path), self.assertRaisesRegex(ValueError, "full campaign"):
                self.validate(self.request("qualification-repair"), [after, before])

    def test_unrelated_source_is_refused(self):
        with self.assertRaisesRegex(ValueError, "ancestry"):
            self.validate(self.request("qualification-repair"), ancestry=1)

    def test_missing_or_ambiguous_previous_campaign_is_refused(self):
        for previous in (None, {}, {"source_commit": "b" * 7, "run_id": 4},
                         {"source_commit": "b" * 40, "run_id": True},
                         {"source_commit": "b" * 40, "run_id": 4, "result": "passed"}):
            request = self.request("qualification-repair"); request["native_timing_campaign"] = previous
            with self.subTest(previous=previous), self.assertRaises(ValueError):
                self.validate(request)

    def test_unknown_mode_changed_threshold_or_physical_acceptance_is_refused(self):
        for key, value in (("mode", "skip"), ("registered_thresholds_changed", True),
                           ("owner_physical_acceptance", "passed")):
            request = self.request(); request[key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                self.validate(request)

    def test_job_contract_binds_arguments_and_all_observation_windows(self):
        original = "  botanical-costs:\n    if: true\n    timeout-minutes: 150\n    run: original\n  matched-timing:\n    if: true\n    run: ticks --workers 1 2 4 6\n"
        routed = original.replace("    if: true", "    needs: registration\n    if: needs.registration")
        self.assertEqual(campaign.job_contracts(original), campaign.job_contracts(routed))
        self.assertNotEqual(campaign.job_contracts(original), campaign.job_contracts(original.replace("1 2 4 6", "4")))
        self.assertNotEqual(campaign.job_contracts(original), campaign.job_contracts(original.replace("150", "250")))


if __name__ == "__main__":
    unittest.main()
