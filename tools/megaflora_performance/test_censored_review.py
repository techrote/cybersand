import unittest

import censored_review as c


class CensoredScientificBoundTests(unittest.TestCase):
    def observation(self, role):
        count = 2 if role == "control" else 4
        total = 600.0 if role == "control" else 400.0
        summary = dict(case=c.CASE, width=8192, height=1024, planned_ticks=4,
                       completed_ticks=count, completed_window=role == "candidate",
                       native_budget_seconds=600, configured_workers=4, native_seconds=total)
        text = "tick,native_ns,observed_workers,visited_cells,active_blocks_after,scheduled_cores\n"
        text += "".join(f"{i},{int(total * 1e9 / count)},{1 if role == 'control' else 3},12,1,2\n"
                        for i in range(1, count + 1))
        return dict(summary=summary, rows=c.rows_from_text(text, summary), role=role,
                    returncode=2 if role == "control" else 0,
                    sequence=0 if role == "control" else 1, recipe_sha256="same",
                    semantic_census=[{"tick": 0, "flora_cells": 2}, {"tick": 1, "flora_cells": 3}])

    def test_equal_prefix_and_conditional_bound_are_different_quantities(self):
        result = c.compare_prefix(self.observation("control"), self.observation("candidate"))
        self.assertEqual(result["common_completed_ticks"], 2)
        self.assertEqual(result["same_prefix_throughput_ratio"], 3.0)
        self.assertEqual(result["conditional_full_window_ratio_lower_bound"], 1.5)
        self.assertEqual(result["bound_relation"], ">=")
        self.assertIsNone(result["qualified_full_window_speedup"])

    def test_actual_worker_participation_is_not_semantic_work(self):
        control, candidate = self.observation("control"), self.observation("candidate")
        self.assertNotEqual(control["rows"][0]["observed_workers"], candidate["rows"][0]["observed_workers"])
        self.assertTrue(c.compare_prefix(control, candidate)["all_prefix_work_columns_equal"])

    def test_changed_work_is_refused(self):
        candidate = self.observation("candidate")
        candidate["rows"][1]["visited_cells"] = "13"
        with self.assertRaisesRegex(ValueError, "prefix work differs"):
            c.compare_prefix(self.observation("control"), candidate)

    def test_wall_timeout_cannot_supply_native_censoring(self):
        control = self.observation("control")
        control["returncode"] = 124
        with self.assertRaisesRegex(ValueError, "native-budget stop"):
            c.compare_prefix(control, self.observation("candidate"))

    def test_candidate_budget_failure_cannot_supply_bound(self):
        candidate = self.observation("candidate")
        candidate["summary"]["native_seconds"] = 601
        with self.assertRaisesRegex(ValueError, "candidate did not complete"):
            c.compare_prefix(self.observation("control"), candidate)

    def test_changed_recipe_and_census_are_refused(self):
        for field in ("recipe_sha256", "semantic_census"):
            candidate = self.observation("candidate")
            candidate[field] = "changed" if field == "recipe_sha256" else [{"tick": 0, "flora_cells": 7}]
            with self.subTest(field=field), self.assertRaises(ValueError):
                c.compare_prefix(self.observation("control"), candidate)

    def test_changed_budget_is_refused(self):
        candidate = self.observation("candidate")
        candidate["summary"]["native_budget_seconds"] = 3600
        with self.assertRaisesRegex(ValueError, "different conditions"):
            c.compare_prefix(self.observation("control"), candidate)

    def test_tick_gap_duplicate_and_reordering_are_refused(self):
        summary = self.observation("control")["summary"]
        for ticks in ((1, 3), (1, 1), (2, 1)):
            text = "tick,native_ns,observed_workers,visited_cells,active_blocks_after,scheduled_cores\n"
            text += "".join(f"{tick},300000000000,1,12,1,2\n" for tick in ticks)
            with self.subTest(ticks=ticks), self.assertRaisesRegex(ValueError, "tick gap"):
                c.rows_from_text(text, summary)

    def test_unobserved_tail_is_not_extrapolated(self):
        control, candidate = self.observation("control"), self.observation("candidate")
        control["summary"]["planned_ticks"] = candidate["summary"]["planned_ticks"] = 32768
        candidate["summary"]["completed_ticks"] = 32768
        # The unit input has no matching complete candidate ledger; the utility
        # cannot be used as an unchecked substitute for its authenticated reader.
        bad = dict(candidate["summary"])
        text = "tick,native_ns,observed_workers,visited_cells,active_blocks_after,scheduled_cores\n1,100000000000,1,12,1,2\n"
        with self.assertRaisesRegex(ValueError, "completed tick count differs"):
            c.rows_from_text(text, bad)

    def test_duration_and_unsigned_value_refusals(self):
        summary = self.observation("control")["summary"]
        for duration in ("-1", "nan", "inf", "1.5", "0"):
            text = "tick,native_ns,observed_workers,visited_cells,active_blocks_after,scheduled_cores\n"
            text += f"1,{duration},1,12,1,2\n2,{duration},1,12,1,2\n"
            with self.subTest(duration=duration), self.assertRaises(ValueError):
                c.rows_from_text(text, summary)


if __name__ == "__main__":
    unittest.main()
