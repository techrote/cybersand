import copy
import json
from pathlib import Path
import sys
import tempfile
import unittest

import admission_tail as tail


def row(role, side, workers, repeat, scale=1.0):
    return dict(role=role, side=side, workers=workers, observed_workers=workers, repeat=repeat,
                scene="active_liquids", warmup_ticks=32, first_tick=32, last_tick=160,
                semantic_ticks=128, seed=807, living_cells=0, nano_cells=0,
                tick_ms=[2.0 * scale] * 128, elapsed_ms=256.0 * scale,
                ticks_per_second=500.0 / scale, median_tick_ms=2.0 * scale,
                p95_tick_ms=2.0 * scale, p99_tick_ms=2.0 * scale,
                maximum_tick_ms=2.0 * scale, setup_tuple_digest="0" * 64,
                final_tuple_digest="1" * 64, visited_cells=100, moved_cells=50,
                scheduled_cores=32, water_quantity=256, mean_active_blocks=4,
                maximum_active_blocks=4, peak_process_rss_bytes=1024,
                resident_chunks=1, zero_work_ticks=0)


def population(candidate_scale=1.0):
    return [row(role, side, workers, repeat, candidate_scale if role == "candidate" else 1.0)
            for side, workers in tail.CASES for repeat in range(tail.REPEATS) for role in tail.order(repeat)]


class AdmissionTailTests(unittest.TestCase):
    def test_balanced_orders_and_complete_equal_population(self):
        for position in range(3):
            for role in tail.ROLES:
                self.assertEqual(sum(tail.order(r)[position] == role for r in range(tail.REPEATS)), 4)
        result = tail.reduce_population(population())
        self.assertTrue(result["original_numeric_criteria_met_in_subset"])
        self.assertEqual(result["processes"], 108)
        self.assertEqual(result["measured_intervals"], 13824)
        self.assertFalse(result["admission_requirement_closed"])
        self.assertFalse(result["full_registered_population_completed"])

    def test_unfavourable_original_thresholds_remain_hold(self):
        result = tail.reduce_population(population(1.12))
        self.assertFalse(result["original_numeric_criteria_met_in_subset"])
        self.assertEqual(result["disposition"], "HOLD_IN_EXPERIMENTAL_SUBSET")
        for group in result["groups"]:
            comparison = group["comparisons"]["candidate_over_legacy"]
            self.assertTrue(comparison["tail_review_required"])
            self.assertFalse(comparison["median_throughput_gate_pass"])

    def test_missing_or_duplicate_repeat_refused(self):
        rows = population()
        with self.assertRaisesRegex(ValueError, "Incomplete or duplicate"):
            tail.reduce_population(rows[:-1])
        rows[-1] = copy.deepcopy(rows[0])
        with self.assertRaisesRegex(ValueError, "Incomplete or duplicate"):
            tail.reduce_population(rows)

    def test_changed_semantic_work_or_tuple_refused(self):
        for key, value in (("visited_cells", 101), ("final_tuple_digest", "2" * 64)):
            rows = population()
            rows[2][key] = value
            with self.assertRaisesRegex(ValueError, "Physical state or counted work"):
                tail.reduce_population(rows)

    def test_incomplete_window_wrong_workers_and_bad_interval_refused(self):
        for key, value in (("last_tick", 159), ("observed_workers", 2),
                           ("tick_ms", [2.0] * 127), ("tick_ms", [float("nan")] * 128),
                           ("p99_tick_ms", 1.0), ("maximum_tick_ms", 1.0)):
            observation = row("candidate", 512, 4, 0)
            observation[key] = value
            with self.assertRaises(ValueError):
                tail.validate_observation(observation, 512, 4)

    def test_request_requires_one_pinned_identity(self):
        request = {"schema": "cybersand.material-admission-tail.request.v1",
                   "candidate_sha": tail.FROZEN, "purpose": "Observer control"}
        self.assertEqual(tail.validate_request(request), tail.FROZEN)
        for invalid in (dict(request, candidate_sha="main"), dict(request, source="main"),
                        dict(request, purpose=""), dict(request, schema="future")):
            with self.assertRaises(ValueError):
                tail.validate_request(invalid)

    def test_actual_process_outcomes_are_not_relabelled(self):
        cases = (("normal", 'print("retained", flush=True)', 10, "natural_exit", 0),
                 ("failure", 'import sys; print("retained", flush=True); sys.exit(7)', 10, "natural_exit", 7),
                 ("timeout", 'import time; print("retained", flush=True); time.sleep(30)', 1, "timed_out", None))
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary)
            for name, code, budget, status, returncode in cases:
                if name == "normal":
                    tail.execute([sys.executable, "-c", code], path, name, cwd=path, timeout=budget)
                else:
                    with self.assertRaises(RuntimeError):
                        tail.execute([sys.executable, "-c", code], path, name, cwd=path, timeout=budget)
                receipt = json.loads((path / (name + "-process.json")).read_text())
                self.assertEqual(receipt["status"], status)
                self.assertEqual(receipt["natural_exit"], status == "natural_exit")
                if returncode is not None:
                    self.assertEqual(receipt["returncode"], returncode)
                self.assertEqual((path / (name + ".stdout")).read_text().strip(), "retained")


if __name__ == "__main__":
    unittest.main()
