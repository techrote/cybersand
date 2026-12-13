import copy
import unittest

import summarize_performance as summary


class SummaryInterpretationTests(unittest.TestCase):
    def test_run_quantiles_and_adverse_tail_are_preserved(self):
        baseline = [{"repeat": i, "tick_p95_ms": x} for i, x in enumerate((1.0, 2.0, 90.0))]
        candidate = [{"repeat": i, "tick_p95_ms": x} for i, x in enumerate((1.0, 3.0, 500.0))]
        result = summary.compare(baseline, candidate, ("tick_p95_ms",))["tick_p95_ms"]
        self.assertEqual(result["baseline"]["median"], 2)
        self.assertEqual(result["candidate"]["median"], 3)
        self.assertEqual(result["candidate"]["maximum"], 500)
        self.assertEqual(result["candidate"]["values_in_repeat_order"], [1, 3, 500])
        self.assertEqual(result["candidate_change_percent_of_medians"], 50)
        self.assertNotIn("pooled_p95", result)

    def test_missing_duplicate_and_unmatched_repeats_refused(self):
        rows = [{"repeat": i, "metric": i + 1} for i in range(3)]
        for other in (rows[:2], [rows[0], rows[0], rows[2]], [*rows, rows[0]]):
            with self.subTest(other=other), self.assertRaises(ValueError):
                summary.compare(rows, other, ("metric",))

    def test_zero_or_negative_memory_delta_has_no_ratio_claim(self):
        before = [{"repeat": i, "metric": x} for i, x in enumerate((-10, 0, 0))]
        after = [{"repeat": i, "metric": 5} for i in range(3)]
        result = summary.compare(before, after, ("metric",))["metric"]
        self.assertIsNone(result["candidate_change_percent_of_medians"])
        self.assertEqual(result["paired_change_percent"], [None, None, None])

    def test_native_mask_labels_do_not_become_physical_actors(self):
        rows = []
        for repeat in range(3):
            for variant in ("baseline", "candidate"):
                row = {field: 1.0 for field in summary.TIMING}
                row.update(plan="actors", repeat=repeat, variant=variant,
                           command=["fixture", "game_mixed", "2048", "6", "0", "120", "--bodies", "10", "--diag"],
                           environment={"ENGINE_BENCH_PJT": "2"})
                rows.append(row)
        result = summary.native_groups(rows)
        self.assertEqual(len(result), 1)
        self.assertEqual(result[0]["native_transient_masks"], 10)
        self.assertEqual(result[0]["physical_actors"], 0)
        self.assertEqual(result[0]["warmup_ticks"], 0)
        warm = copy.deepcopy(rows)
        for row in warm:
            row["command"][4] = "250"
        self.assertEqual(len(summary.native_groups(rows + warm)), 2)

    def test_memory_ownership_and_retirement_are_distinct_fields(self):
        rows = []
        for repeat in range(3):
            for variant in ("baseline", "candidate"):
                row = {field: 1 for field in summary.LIFECYCLE}
                row.update(repeat=repeat, variant=variant, side=8192, temperature=False, active_island=False,
                           owned_estimate_bytes=100, rss_before_bytes=1000, rss_live_bytes=4000,
                           rss_retired_bytes=1500)
                rows.append(row)
        result = summary.lifecycle_groups(rows)[0]["metrics"]
        self.assertEqual(result["owned_estimate_bytes"]["candidate"]["median"], 100)
        self.assertEqual(result["rss_live_minus_before_bytes"]["candidate"]["median"], 3000)
        self.assertEqual(result["rss_retired_minus_before_bytes"]["candidate"]["median"], 500)


if __name__ == "__main__":
    unittest.main()
