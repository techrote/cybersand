#!/usr/bin/env python3
"""Reject missing observations and misleading CPU/handle summaries."""
import copy
import unittest

import validate_worker_poll_evidence as subject


def timing():
    return {"wall_nanoseconds": 5_000_000_000, "seconds": 5.0,
            "process_cpu_ticks_before": 100, "process_cpu_ticks_after": 100100,
            "cpu_ticks_per_second": 10_000_000, "process_cpu_seconds": 0.01,
            "cpu_percent_of_core": 0.2, "high_resolution_timer_available": True}


class Evidence(unittest.TestCase):
    def setUp(self):
        self.cpu = []
        for repeat in range(3):
            for usec in (100, 250):
                for work in (0, 1000):
                    for arm in (("precise", "sleep") if repeat % 2 else ("sleep", "precise")):
                        self.cpu.append(timing() | {"mode": arm, "poll_usec": usec, "synthetic_work_usec": work,
                                                   "wakeups": 1000, "wakeups_per_second": 200.0, "mean_iteration_usec": 5000.0})
        self.churn = [timing() | {"mode": "churn", "lifetimes": 2000, "handles_before": 32,
                                 "handles_after": 32, "handle_check_passed": True}]

    def test_complete_raw_observations_accepted(self):
        result = subject.validate_rows(self.cpu, self.churn)
        self.assertEqual(result["cpu_observations"], 24)
        self.assertEqual(len(result["groups"]), 8)
        self.assertTrue(result["high_resolution_path_qualified"])

    def test_absent_or_duplicated_observations_fail(self):
        for cpu in (self.cpu[:-1], self.cpu + self.cpu[:1], [self.cpu[1], *self.cpu[1:]]):
            with self.subTest(cpu=len(cpu)), self.assertRaises(ValueError):
                subject.validate_rows(cpu, self.churn)
        for churn in ([], self.churn * 2):
            with self.subTest(churn=len(churn)), self.assertRaises(ValueError):
                subject.validate_rows(self.cpu, churn)

    def test_bad_raw_and_derived_counters_fail(self):
        for delta in ({"seconds": 3}, {"wall_nanoseconds": 0}, {"cpu_ticks_per_second": 1_000_000},
                      {"process_cpu_ticks_after": 0}, {"process_cpu_seconds": 0.0},
                      {"cpu_percent_of_core": float("nan")}, {"wakeups": 0},
                      {"mean_iteration_usec": 1}, {"high_resolution_timer_available": None}):
            cpu = copy.deepcopy(self.cpu)
            cpu[0].update(delta)
            with self.subTest(delta=delta), self.assertRaises(ValueError):
                subject.validate_rows(cpu, self.churn)

    def test_unavailable_timer_is_explicitly_unqualified(self):
        self.cpu[7]["high_resolution_timer_available"] = False
        self.assertFalse(subject.validate_rows(self.cpu, self.churn)["high_resolution_path_qualified"])

    def test_failed_or_missing_handle_measurement_fails(self):
        for delta in ({"handles_after": 33}, {"handles_before": None}, {"handle_check_passed": False},
                      {"lifetimes": 1999}, {"lifetimes": True}):
            churn = [self.churn[0] | delta]
            with self.subTest(delta=delta), self.assertRaises(ValueError):
                subject.validate_rows(self.cpu, churn)


if __name__ == "__main__":
    unittest.main()
