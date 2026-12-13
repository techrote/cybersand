"""Adversarial checks for the frozen performance comparison gates."""
import unittest

from benchmark import reduce_group


def run(role, throughput=100.0, final="same", p95=10.0, p99=12.0):
    return dict(role=role, ticks_per_second=throughput, median_tick_ms=8.0,
                p95_tick_ms=p95, p99_tick_ms=p99, peak_process_rss_bytes=1024,
                mean_active_blocks=4, maximum_active_blocks=8, resident_chunks=16,
                zero_work_ticks=0, living_cells=0, nano_cells=0, observed_workers=1,
                setup_tuple_digest="setup", final_tuple_digest=final)


class RegisteredGateTests(unittest.TestCase):
    def test_five_percent_boundary_is_inclusive_and_not_relaxed(self):
        at_limit = reduce_group("active_liquids", 512, 1, [run("baseline"), run("candidate", 95)])
        below = reduce_group("active_liquids", 512, 1, [run("baseline"), run("candidate", 94.999)])
        self.assertTrue(at_limit["median_throughput_gate_pass"])
        self.assertFalse(below["median_throughput_gate_pass"])

    def test_speed_cannot_excuse_changed_physical_tuples(self):
        changed = reduce_group("sparse_rest", 1024, 4, [run("baseline"), run("candidate", 200, final="different")])
        self.assertTrue(changed["median_throughput_gate_pass"])
        self.assertFalse(changed["tuple_identity_pass"])

    def test_median_does_not_hide_nondeterministic_repeat(self):
        values = [run("baseline"), run("baseline"), run("candidate"), run("candidate", final="different")]
        result = reduce_group("active_liquids", 2048, 4, values)
        self.assertFalse(result["candidate"]["deterministic_repeat_digests"])
        self.assertFalse(result["tuple_identity_pass"])

    def test_tail_review_is_separate_and_visible(self):
        values = [run("baseline"), run("candidate", p95=12)]
        result = reduce_group("active_liquids", 512, 1, values)
        self.assertTrue(result["median_throughput_gate_pass"])
        self.assertTrue(result["tuple_identity_pass"])
        self.assertTrue(result["tail_review_required"])

    def test_new_workloads_have_no_fabricated_baseline_gate(self):
        result = reduce_group("heavy_growth", 512, 1, [run("candidate", 23)])
        self.assertFalse(result["unchanged_default_workload"])
        self.assertNotIn("baseline", result)
        self.assertNotIn("median_throughput_gate_pass", result)


if __name__ == "__main__":
    unittest.main()
