import json
import unittest
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
import mature_response as M  # noqa: E402


def row(phase, msec, tick, *, frames=0, serial=0, paused=False, visited=0, **extra):
    value = {"phase": phase, "elapsed_msec": msec, "tick": tick, "rendered_frames": frames,
             "publication_serial": serial, "paused": paused, "visited_cells": visited}
    value.update(extra)
    return M.PROGRESS + json.dumps(value)


class MatureResponseTests(unittest.TestCase):
    def test_duplicate_tails_and_out_of_order_rows(self):
        lines = [row("growth", 20000, 600, frames=100, serial=700),
                 row("growth", 10000, 0, frames=10, serial=100),
                 row("growth", 20000, 600, frames=100, serial=700)]
        parsed = M.parse_log("\n".join(lines))
        self.assertEqual(parsed["duplicate_rows"], 1)
        self.assertEqual([r["elapsed_msec"] for r in parsed["rows"]], [10000, 20000])

    def test_truncated_tail_line_is_not_an_observation(self):
        text = row("growth", 1000, 1) + "\n" + M.PROGRESS + '{"phase":"gro'
        self.assertEqual(len(M.parse_log(text)["rows"]), 1)

    def test_post_deadline_rows_are_separated_from_the_frontier(self):
        lines = [row("damage-response", 1190000, 33650, paused=True, visited=10),
                 row("damage-response", 1207530, 33700, paused=True),
                 row("mature-after-cut", 1210668, 33701, paused=True)]
        report = M.analyze("\n".join(lines), {"timed_out": True, "timeout_observed": 1200.1,
                                              "timeout_kind": "case_deadline"})
        self.assertEqual(report["frontier"]["phase"], "damage-response")
        self.assertEqual(report["frontier"]["tick"], 33650)
        self.assertTrue(report["frontier"]["at_deadline"])
        self.assertEqual([r["tick"] for r in report["post_deadline_rows"]], [33700, 33701])
        self.assertFalse(report["result_present"])

    def test_completed_run_has_no_deadline_split(self):
        text = row("growth", 1000, 0) + "\n" + M.RESULT + json.dumps({"ok": True})
        report = M.analyze(text, {"timed_out": False})
        self.assertIsNone(report["outer_deadline_seconds"])
        self.assertTrue(report["result_ok"])
        self.assertEqual(report["post_deadline_rows"], [])

    def test_worker_cadence_uses_resting_windows_only(self):
        lines = [row("growth", 0, 0, serial=0, visited=500),
                 row("growth", 10000, 450, serial=450, visited=50),
                 row("growth", 20000, 950, serial=950),
                 row("growth", 30000, 1450, serial=1450),
                 row("mature-before-cut", 40000, 1500, serial=2000, paused=True),
                 row("mature-before-cut", 50000, 1550, serial=2500, paused=True)]
        cadence = M.worker_cadence(M.parse_log("\n".join(lines))["rows"])
        self.assertAlmostEqual(cadence["growth_rest"]["ticks_per_second"], 50.0)
        self.assertEqual(cadence["growth_rest"]["samples"], 2)
        self.assertAlmostEqual(cadence["paused_rest"]["publications_per_second"], 50.0)

    def test_exact_phase_budget_records(self):
        phase = {"phase": "growth", "seconds": 10.0,
                 "start": {"usec": 0, "tick": 0, "rendered_frames": 0, "publication_serial": 0, "worker_overruns": 0},
                 "end": {"usec": 10000000, "tick": 600, "rendered_frames": 50, "publication_serial": 600,
                         "worker_overruns": 3}}
        text = M.PHASE + json.dumps(phase) + "\n" + M.PHASE + json.dumps(phase)
        report = M.analyze(text)
        self.assertEqual(len(report["exact_phases"]), 1)
        exact = report["exact_phases"][0]
        self.assertEqual(exact["tick"], 600)
        self.assertEqual(exact["worker_overruns"], 3)
        self.assertAlmostEqual(exact["rendered_fps"], 5.0)

    def test_sampled_overruns_reported_only_when_every_row_has_them(self):
        rows = M.parse_log("\n".join([row("growth", 0, 0, worker_overruns=1), row("growth", 1000, 60, worker_overruns=4)]))["rows"]
        self.assertEqual(M.sampled_phases(rows)[0]["worker_overruns"], 3)
        rows = M.parse_log("\n".join([row("growth", 0, 0), row("growth", 1000, 60, worker_overruns=4)]))["rows"]
        self.assertNotIn("worker_overruns", M.sampled_phases(rows)[0])


if __name__ == "__main__":
    unittest.main()
