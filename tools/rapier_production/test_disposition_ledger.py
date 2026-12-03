#!/usr/bin/env python3
"""Synthetic claim-boundary controls, not engine execution."""
import copy
import unittest
import build_disposition_ledger as ledger


class DispositionControls(unittest.TestCase):
    def setUp(self):
        self.cfg = {"case": "specimen", "id": "specimen", "adapter": "owned", "bodies": 32,
                    "seed": 1701, "steps": 240, "warmup": 0, "capacity": 4096,
                    "module": "res://qualification/specimen.gd", "oracle_contract": {"bound": 0.25}}
        self.identity = {"lab_files": {"godot/qualification/specimen.gd": "a" * 64},
                         "godot_sha256": "b" * 64, "godot_version": "exact"}
        self.original = {"request": copy.deepcopy(self.cfg), "identity": copy.deepcopy(self.identity)}

    def verdict(self, cfg=None, identity=None, outcome="PASS", old="FAIL"):
        counterpart = {"disposition": outcome, "scope_comparison": ledger.relation(
            self.original, {"configuration": cfg or self.cfg}, identity or self.identity)}
        return ledger.disposition(old, [counterpart])

    def test_matching_pass_does_not_mutate_original(self):
        before = copy.deepcopy(self.original)
        self.assertEqual(self.verdict()["status"], "CORRECTED_AND_FRESHLY_QUALIFIED")
        self.assertEqual(before, self.original)

    def test_population_duration_seed_and_oracle_changes_cannot_close(self):
        for changed in ({"bodies": 1}, {"steps": 30}, {"seed": 1702}, {"oracle_contract": {"bound": 10.0}}):
            with self.subTest(changed=changed):
                self.assertFalse(self.verdict(self.cfg | changed)["original_scope_closed"])

    def test_changed_fixture_and_engine_cannot_close(self):
        for changed in ({"lab_files": {"godot/qualification/specimen.gd": "c" * 64}}, {"godot_sha256": "d" * 64}):
            with self.subTest(changed=changed):
                self.assertFalse(self.verdict(identity=self.identity | changed)["original_scope_closed"])

    def test_missing_counterpart_and_matching_failure_remain_open(self):
        self.assertFalse(ledger.disposition("FAIL", [])["original_scope_closed"])
        self.assertEqual(self.verdict(outcome="FAIL")["status"], "REPRODUCED_ON_PRODUCTION_CANDIDATE")

    def test_missed_negative_control_never_becomes_pass(self):
        self.assertFalse(self.verdict(outcome="CONTROL_MISSED", old="CONTROL_INVALID")["original_scope_closed"])

    def test_boolean_cannot_substitute_for_numeric_oracle(self):
        self.original["request"]["oracle_contract"] = {"bound": 1}
        self.assertFalse(self.verdict(self.cfg | {"oracle_contract": {"bound": True}})["original_scope_closed"])

    def test_output_labels_do_not_change_physical_scope(self):
        self.assertTrue(self.verdict(self.cfg | {"label": "fresh", "receipt": "different/path"})["original_scope_closed"])


if __name__ == "__main__":
    unittest.main()
