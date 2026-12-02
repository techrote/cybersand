#!/usr/bin/env python3
"""Negative controls for comparative claims, not physics oracle substitutes."""
import copy
import unittest

import run_coupled_matrix as matrix


class ComparativeAdmission(unittest.TestCase):
    def setUp(self):
        self.configurations = matrix.CONFIGURATIONS[2:]
        self.profiles = [{"id":"witness", "workers":1}]
        self.rows = []
        for name in self.configurations:
            for attempt in range(8):
                self.rows.append({"configuration":name, "profile_key":"w1-witness", "attempt":attempt,
                                  "status":"pass", "trace_sha256":"same-physical-trace", "transaction_steps_per_second":100.0,
                                  "setup_us":10, "teardown_us":10,
                                  "timing_us":{"transaction_us":{"median":10, "p95":11, "p99":12, "max":13}}})

    def summary(self, rows):
        return matrix.summarize(rows, self.profiles, self.configurations, 8)["w1-witness"]

    def test_all_repeats_and_physical_traces_are_required(self):
        result = self.summary(self.rows)
        self.assertTrue(result["all_pass"] and result["all_traces_exact"])
        self.assertEqual(result["comparisons"]["backend_on_owned"]["paired_semantic_ratios"], [1.0] * 8)
        missing = self.summary(self.rows[:-1])
        self.assertFalse(missing["all_pass"])
        self.assertFalse(missing["comparisons"]["backend_on_owned"]["timing_comparable"])

    def test_same_count_duplicate_attempt_does_not_manufacture_coverage(self):
        rows = copy.deepcopy(self.rows)
        rows[-1]["attempt"] = 0
        result = self.summary(rows)
        self.assertFalse(result["all_pass"])
        self.assertNotIn("semantic_throughput_ratio", result["comparisons"]["backend_on_owned"])

    def test_changed_trajectory_refuses_a_fast_candidate(self):
        rows = copy.deepcopy(self.rows)
        rows[-1].update(trace_sha256="skipped-physical-step", transaction_steps_per_second=1000000.0)
        result = self.summary(rows)
        self.assertTrue(result["all_pass"])
        self.assertFalse(result["all_traces_exact"])
        self.assertNotIn("semantic_throughput_ratio", result["comparisons"]["backend_on_owned"])

    def test_failed_process_is_never_a_timing_sample(self):
        rows = copy.deepcopy(self.rows)
        rows[0]["status"] = "fail"
        result = self.summary(rows)
        self.assertFalse(result["all_pass"])
        self.assertNotIn("semantic_throughput_ratio", result["comparisons"]["backend_on_owned"])

    def test_interleaving_balances_first_and_second_execution(self):
        profiles = self.profiles + [{"id":"other", "workers":4}]
        schedule = list(matrix.schedule(profiles, self.configurations, 8, "interleaved"))
        self.assertEqual(len(schedule), 32)
        for profile in profiles:
            selected = [row for row in schedule if row[2] == profile]
            pairs = [selected[index:index + 2] for index in range(0, len(selected), 2)]
            self.assertEqual([pair[0][1] for pair in pairs].count(self.configurations[0]), 4)
            self.assertTrue(all(pair[0][3] == pair[1][3] for pair in pairs))
            self.assertTrue(all({row[1] for row in pair} == set(self.configurations) for pair in pairs))

    def test_native_change_cannot_invalidate_or_manufacture_unrelated_backend_pair(self):
        rows = copy.deepcopy(self.rows)
        cumulative = [dict(row, configuration=matrix.CUMULATIVE_CONFIGURATION,
                           trace_sha256="corrected native torque", transaction_steps_per_second=999999.0)
                      for row in self.rows if row["configuration"] == self.configurations[-1]]
        configurations = self.configurations + (matrix.CUMULATIVE_CONFIGURATION,)
        result = matrix.summarize(rows + cumulative, self.profiles, configurations, 8)["w1-witness"]
        self.assertTrue(result["all_pass"])
        self.assertFalse(result["all_traces_exact"])
        self.assertEqual(result["comparisons"]["backend_on_owned"]["paired_semantic_ratios"], [1.0] * 8)
        self.assertFalse(result["comparisons"]["native_on_owned_repaired"]["timing_comparable"])
        self.assertNotIn("semantic_throughput_ratio", result["comparisons"]["native_on_owned_repaired"])
        cumulative[-1]["status"] = "fail"
        result = matrix.summarize(rows + cumulative, self.profiles, configurations, 8)["w1-witness"]
        self.assertFalse(result["all_pass"])
        self.assertTrue(result["comparisons"]["backend_on_owned"]["timing_comparable"])
        self.assertFalse(result["comparisons"]["native_on_owned_repaired"]["physical_results_pass"])


if __name__ == "__main__":
    unittest.main()
