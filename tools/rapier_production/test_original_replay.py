#!/usr/bin/env python3
"""Claim-boundary controls for additive original-request replay evidence."""
import copy
import unittest

import audit_original_replay as replay
import build_disposition_ledger as ledger


class OriginalReplayControls(unittest.TestCase):
    def setUp(self):
        self.cfg = {"case": "cold", "adapter": "owned", "bodies": 2, "seed": 1701,
                    "steps": 8, "repetition": 1, "module": "res://qualification/cold.gd",
                    "oracle_contract": {"angular_error": .002}}
        self.identity = {"lab_files": {"godot/qualification/cold.gd": "a" * 64},
                         "godot_sha256": "b" * 64, "godot_version": "exact",
                         "platform": "Windows-exact", "lab_source": "c" * 40,
                         "target_source": "d" * 40}
        self.original = {"request": copy.deepcopy(self.cfg), "identity": self.identity,
                         "artifact_id": 7, "evaluation_member": "smoke/case/evaluation.json",
                         "result": {"disposition": "FAIL", "failed_check_codes": ["angular"]},
                         "request_sha256": "e" * 64, "receipt_sha256": "f" * 64,
                         "identity_sha256": "0" * 64}
        key = {k: self.cfg[k] for k in ("case", "adapter", "seed", "steps", "repetition")}
        key.update(artifact_id=7, case_member=self.original["evaluation_member"], population=2,
                   platform="windows", source="c" * 40, target_source="d" * 40)
        configuration = ledger.configuration_projection(self.cfg)
        configuration["oracle_contract"] = {"sha256": ledger.canonical_sha(configuration["oracle_contract"])}
        self.old = {"key": key, "key_sha256": ledger.canonical_sha(key),
                    "original_verdict": "FAIL", "original_failed_codes": ["angular"],
                    "original_verdict_preserved": True, "original_configuration": configuration,
                    **{"original_" + k: self.original[k] for k in ("request_sha256", "receipt_sha256", "identity_sha256")}}

    def test_recovered_original_and_same_repetition_are_admitted(self):
        before = copy.deepcopy(self.old)
        replay.checked_original(self.old, self.original)
        self.assertTrue(replay.replay_relation(self.original, {"configuration": self.cfg}, self.identity)["matched_original_execution_scope"])
        self.assertEqual(before, self.old)

    def test_one_repeat_cannot_close_another_original_repeat(self):
        for repetition in (0, True):
            with self.subTest(repetition=repetition):
                relation = replay.replay_relation(self.original, {"configuration": self.cfg | {"repetition": repetition}}, self.identity)
                self.assertFalse(relation["same_repetition"])
                self.assertFalse(relation["matched_original_execution_scope"])

    def test_forged_original_pass_and_altered_receipt_are_refused(self):
        for change in ({"original_verdict": "PASS"}, {"original_receipt_sha256": "1" * 64},
                       {"original_configuration": self.old["original_configuration"] | {"bodies": 32}}):
            with self.subTest(change=change), self.assertRaises(ValueError):
                replay.checked_original(self.old | change, self.original)

    def test_larger_request_and_different_engine_do_not_close_exact_scope(self):
        self.assertFalse(replay.replay_relation(self.original, {"configuration": self.cfg | {"bodies": 32}}, self.identity)["matched_original_execution_scope"])
        self.assertFalse(replay.replay_relation(self.original, {"configuration": self.cfg}, self.identity | {"godot_sha256": "2" * 64})["matched_original_execution_scope"])


if __name__ == "__main__":
    unittest.main()
