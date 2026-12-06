"""Protect the separate delayed predecessor contract and exact time interval."""
import unittest

import predecessor_recovery_008 as protocol
import predecessor_recovery_008_review as review


class PredecessorRecovery008Tests(unittest.TestCase):
    def test_original_failure_and_distinct_contract_remain_explicit(self):
        reg = protocol.registration([1, 4])
        self.assertEqual(reg["historical_tick_8192_candidate_outcome"], "FAIL")
        self.assertFalse(reg["original_requirement_changed"])
        self.assertFalse(reg["protocol_b"])
        self.assertFalse(reg["cross_lineage_state_equality_claimed"])
        self.assertTrue(reg["separate_literal_witness"])
        self.assertFalse(reg["timing_loop_changed"])
        self.assertEqual((reg["ticks"], reg["cut_before_tick"], reg["native_budget_seconds"]), (49152, 32768, 600))
        self.assertEqual(reg["quiet_last_tick"] - reg["quiet_first_tick"] + 1, 256)
        self.assertEqual(reg["matched_post_damage_last_tick"] - reg["matched_post_damage_first_tick"] + 1, 8193)

    def test_unknown_population_or_mode_cannot_widen_registration(self):
        for workers in ([], [2], [6], [4, 1], [1, 1], [1, 2, 4]):
            with self.subTest(workers=workers), self.assertRaises(ValueError):
                protocol.registration(workers)
        for mode, worker in (("timing", 2), ("unknown", 1), ("protocol-b", 4)):
            with self.subTest(mode=mode, worker=worker), self.assertRaises(ValueError):
                protocol.native_registration(mode, worker)

    def test_matched_interval_is_inclusive_and_rejects_censoring_or_duplication(self):
        rows = [{"tick": str(tick), "native_ns": "100", "visited_cells": "0",
                 "scheduled_cores": "0", "observed_workers": "1"} for tick in range(32767, 40962)]
        result = review.interval(rows, 32768, 40960)
        self.assertEqual(result["ticks"], 8193)
        self.assertEqual(result["native_seconds"], 819300 / 1e9)
        for damaged in ([row for row in rows if row["tick"] != "40960"], rows[:2] + rows[1:]):
            with self.assertRaises(ValueError):
                review.interval(damaged, 32768, 40960)

    def test_work_ledger_includes_actual_simulation_but_excludes_timing_and_worker_observation(self):
        first = [{"tick": "1", "native_ns": "100", "observed_workers": "1", "visited_cells": "32"}]
        other = [{"tick": "1", "native_ns": "250", "observed_workers": "4", "visited_cells": "32"}]
        self.assertEqual(review.ledger_sha256(first), review.ledger_sha256(other))
        other[0]["visited_cells"] = "31"
        self.assertNotEqual(review.ledger_sha256(first), review.ledger_sha256(other))


if __name__ == "__main__":
    unittest.main()
