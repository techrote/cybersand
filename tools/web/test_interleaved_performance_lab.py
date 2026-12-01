"""Order balancing must never hide failed, missing or semantically different work."""
import copy
import unittest

from compare_performance_native import compare
from run_interleaved_performance_lab import schedule, validate_case, aggregate_arm
from test_performance_native_receipts import campaign


def witness(worker=1, arm_name="A"):
    original = campaign()
    original["build_receipt_sha256"] = "build"
    row = original["rows"][0]
    row.update(id="r1-empty512-w" + str(worker), repeat=1, exit_code=0,
               requested_workers=worker)
    row["native"]["workers"] = worker
    arm = {key: copy.deepcopy(original[key]) for key in
           ("build_receipt", "build_receipt_sha256", "binaries")}
    case = {"id": "case-w" + str(worker), "sequence": worker, "arm": arm_name,
            "fixture": "empty512", "workers": worker, "warmup": 1, "ticks": 1,
            "block": 1, "position": 1, "errors": [], "campaign": original,
            "campaign_path": "original/campaign.json", "campaign_sha256": "original"}
    return case, arm


class InterleavedContracts(unittest.TestCase):
    def test_every_fixture_worker_gets_balanced_fresh_abba_then_baab(self):
        fixtures = [{"id": value, "warmup": 1, "ticks": 2} for value in ("empty512", "wave512")]
        cases = schedule(fixtures, [1, 4], 2)
        self.assertEqual(len(cases), 32)
        self.assertEqual(len({case["id"] for case in cases}), 32)
        for fixture in fixtures:
            for worker in (1, 4):
                rows = [case for case in cases if case["fixture"] == fixture["id"] and case["workers"] == worker]
                self.assertEqual("".join(case["arm"] for case in rows), "ABBABAAB")

    def test_original_case_is_revalidated_against_the_selected_build_and_plan(self):
        case, arm = witness()
        fixtures = {"empty512": {"id": "empty512", "side": 512}}
        self.assertEqual(validate_case(case["campaign"], case, arm, {"inputs_sha256": "source"},
                                       "corpus", "native", fixtures), [])
        for key, bad in (("source", {"inputs_sha256": "changed"}),
                         ("build_receipt_sha256", "other-build"),
                         ("binaries", {"program": "other-binary"}), ("runtime", "node-wasm")):
            altered = copy.deepcopy(case["campaign"])
            altered[key] = bad
            self.assertTrue(validate_case(altered, case, arm, {"inputs_sha256": "source"},
                                          "corpus", "native", fixtures), key)

    def test_missing_failed_case_remains_an_explicit_failed_aggregate_row(self):
        case, arm = witness()
        case.update(campaign=None, errors=["child timed out after partial output"])
        result = aggregate_arm("A", arm, [case], {"inputs_sha256": "source"}, "corpus", "native", True)
        self.assertEqual(result["status"], "failed")
        self.assertEqual(len(result["rows"]), 1)
        self.assertFalse(result["rows"][0]["ok"])
        self.assertEqual(result["case_failures"], [case["id"]])
        self.assertFalse(compare(result, result)["ok"])

    def test_extra_original_rows_are_preserved_but_reject_the_scheduled_case(self):
        case, arm = witness()
        case["campaign"]["rows"] *= 2
        case["errors"] = validate_case(case["campaign"], case, arm, {"inputs_sha256": "source"},
                                       "corpus", "native", {"empty512": {"id": "empty512", "side": 512}})
        self.assertTrue(case["errors"])
        result = aggregate_arm("A", arm, [case], {"inputs_sha256": "source"}, "corpus", "native", True)
        self.assertEqual(len(result["rows"]), 2)
        self.assertEqual(result["status"], "failed")

    def test_cross_worker_hash_drift_cannot_hide_in_separate_comparison_groups(self):
        first, arm = witness(1)
        second, _ = witness(4)
        second["campaign"]["rows"][0]["native"]["physical_state_hash"] = "f" * 16
        result = aggregate_arm("A", arm, [first, second], {"inputs_sha256": "source"}, "corpus", "native", True)
        self.assertEqual(len(result["rows"]), 2)
        self.assertEqual(len(result["parity_failures"]), 1)
        self.assertEqual(result["status"], "failed")

    def test_originals_remain_unchanged_and_source_drift_fails(self):
        case, arm = witness()
        original = copy.deepcopy(case["campaign"])
        good = aggregate_arm("A", arm, [case], {"inputs_sha256": "source"}, "corpus", "native", True)
        self.assertEqual(case["campaign"], original)
        self.assertEqual(good["status"], "complete")
        self.assertEqual(good["rows"][0]["origin"]["campaign_sha256"], "original")
        self.assertTrue(compare(good, good)["ok"])
        drift = aggregate_arm("A", arm, [case], {"inputs_sha256": "source"}, "corpus", "native", False)
        self.assertFalse(compare(good, drift)["ok"])

    def test_wrong_requested_worker_fails_even_when_native_payload_claims_success(self):
        case, arm = witness()
        case["campaign"]["rows"][0]["requested_workers"] = 4
        errors = validate_case(case["campaign"], case, arm, {"inputs_sha256": "source"},
                               "corpus", "native", {"empty512": {"id": "empty512", "side": 512}})
        self.assertTrue(errors)


if __name__ == "__main__":
    unittest.main()
