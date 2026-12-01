"""Reducers must keep cold cost, failed receipts and overlapping clocks honest."""
import copy
import unittest

from summarize_performance_lab import distribution, reduce_campaign
from test_performance_native_receipts import campaign


def complete_campaign():
    value = campaign()
    row = value["rows"][0]["native"]
    value["rows"][0]["id"] = "witness"
    row.update(setup_ns=42, terminal_hash_ns=99,
               nominal_game_seconds_per_wall_second=2 / 3)
    for sample, duration in zip(row["samples"], (1000000, 20000, 10000)):
        sample["native_ns"] = duration
        sample["world_phase_ns"] = {"total": duration - 100, "wave": duration - 200}
        sample.update({key: 0 for key in
            ("visited_cells", "moved_cells", "active_chunks_before", "active_chunks_after",
             "active_blocks_after", "scheduled_cores", "wave_solved_chunks", "wave_tasks_per_pass")})
    return value


class SummaryContracts(unittest.TestCase):
    def test_nearest_rank_tails_and_unavailable_fields(self):
        summary = distribution(range(1, 101))
        self.assertEqual([summary[key] for key in ("p50", "p95", "p99", "max")], [50, 95, 99, 100])
        self.assertIsNone(distribution([])["max"])

    def test_cold_cost_never_becomes_measured_tail(self):
        result = reduce_campaign(complete_campaign())
        self.assertTrue(result["ok"], result["errors"])
        row = result["groups"][0]
        self.assertEqual(row["phases"]["cold"]["native_ns"]["max"], 1000000)
        self.assertEqual(row["phases"]["measured"]["native_ns"]["max"], 10000)
        self.assertIsNone(row["memory"]["wasm_linear_capacity_bytes"]["max"])

    def test_failed_rows_are_retained_and_do_not_pass(self):
        value = complete_campaign()
        bad = copy.deepcopy(value["rows"][0])
        bad.update(id="truncated", ok=False, errors=["invalid JSON"], native=None)
        value["rows"].append(bad)
        result = reduce_campaign(value)
        self.assertFalse(result["ok"])
        self.assertEqual(result["rejected_rows"][0]["id"], "truncated")
        self.assertEqual(result["groups"][0]["repeats"], 1)

    def test_terminal_drift_and_source_join_fail(self):
        value = complete_campaign()
        other = copy.deepcopy(value["rows"][0])
        other["native"]["physical_state_hash"] = "f" * 16
        value["rows"].append(other)
        self.assertFalse(reduce_campaign(value)["ok"])
        value = complete_campaign()
        value["build_receipt"]["binaries"] = {"program": "different"}
        self.assertFalse(reduce_campaign(value)["ok"])

    def test_nonfinite_and_overlapping_world_clocks_fail(self):
        for invalid in (float("nan"), float("inf"), -1):
            with self.assertRaises(ValueError):
                distribution([invalid])
        value = complete_campaign()
        value["rows"][0]["native"]["samples"][2]["world_phase_ns"]["wave"] = 9000000
        self.assertFalse(reduce_campaign(value)["ok"])


if __name__ == "__main__":
    unittest.main()
