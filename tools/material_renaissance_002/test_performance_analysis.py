from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))
from performance_analysis import median_process, partition, reset_tick


def run(first=254, intervals=(1.0, 100.0, 2.0), repeat=0):
    total = sum(intervals)
    return {"semantic_ticks": len(intervals), "first_tick": first,
            "last_tick": first + len(intervals), "tick_ms": list(intervals),
            "elapsed_ms": total, "ticks_per_second": 1000 * len(intervals) / total,
            "role": "baseline", "repeat": repeat, "scene": "sparse_rest", "side": 2048,
            "workers": 4, "observed_workers": 0, "visited_cells": 0,
            "zero_work_ticks": len(intervals), "setup_tuple_digest": "control",
            "final_tuple_digest": "control"}


class EpochAttribution(unittest.TestCase):
    def test_first_tick_is_not_a_wrap(self):
        self.assertFalse(reset_tick(1))
        self.assertFalse(reset_tick(255))
        self.assertTrue(reset_tick(256))
        self.assertFalse(reset_tick(510))
        self.assertTrue(reset_tick(511))

    def test_attribution_uses_absolute_tick_not_largest_interval(self):
        actual = partition(run(intervals=(200.0, 100.0, 2.0)))
        self.assertEqual(actual["reset_ticks"], [256])
        self.assertEqual(actual["reset_intervals_ms"], 100.0)
        self.assertEqual(actual["ordinary_intervals_ms"], 202.0)
        self.assertEqual(actual["all_intervals_ms"], 302.0)

    def test_refuses_missing_intervals_and_false_semantic_coverage(self):
        for field, value in (("tick_ms", [1.0]), ("last_tick", 999)):
            bad = run()
            bad[field] = value
            with self.assertRaises(ValueError):
                partition(bad)

    def test_refuses_removed_spike_or_recomputed_throughput(self):
        for field, value in (("elapsed_ms", 3.0), ("ticks_per_second", 1000.0)):
            bad = run()
            bad[field] = value
            with self.assertRaises(ValueError):
                partition(bad)

    def test_middle_whole_process_remains_original_median(self):
        rows = [partition(run(intervals=(1.0, v, 2.0), repeat=i))
                for i, v in enumerate((100.0, 20.0, 50.0))]
        self.assertEqual(median_process(rows)["repeat"], 2)
        with self.assertRaises(ValueError):
            median_process(rows[:2])


if __name__ == "__main__":
    unittest.main()
