import copy
import unittest

import native_worker_scaling as scaling
from test_windows_benchmark import NATIVE_METRICS


class WorkerScalingTests(unittest.TestCase):
    def setUp(self):
        self.source = "c" * 40
        self.identity = dict(source_sha=self.source, status="verified", platform="linux", controls={
            role: dict(source_commit=commit, mode="release", executables={"engine_bench": digest})
            for role, commit, digest in (("accepted_main", scaling.ACCEPTED_MAIN, "a"*64),
                                         ("cumulative", self.source, "c"*64))})
        self.rows = []
        for workload, side, workers, warmup, ticks, repeat, role in scaling.inventory():
            control = self.identity["controls"][role]
            self.rows.append(dict(role=role, repeat=repeat, harness_sha=self.source,
                source_sha=control["source_commit"], passed=True, exit=0,
                executable_sha256=control["executables"]["engine_bench"],
                environment={"ENGINE_BENCH_PJT": "2"},
                command=["fixture", workload, str(side), str(workers), str(warmup), str(ticks), "--diag"],
                measurement=dict(workload=workload, side=side, workers=workers, warmup=warmup,
                                 ticks=ticks, completed_ticks=warmup+ticks, **NATIVE_METRICS)))

    def test_exact_alternating_inventory(self):
        self.assertEqual(scaling.check_rows(self.rows, self.identity, self.source), 96)
        self.assertEqual([x["role"] for x in self.rows[:6]],
                         ["accepted_main", "cumulative", "cumulative", "accepted_main", "accepted_main", "cumulative"])

    def test_incomplete_duplicate_reordered_observations_fail(self):
        for rows in (self.rows[:-1], self.rows+[self.rows[0]], [self.rows[1], self.rows[0], *self.rows[2:]]):
            with self.assertRaises(ValueError):
                scaling.check_rows(rows, self.identity, self.source)

    def test_wrong_source_binary_window_or_missing_metrics_fail(self):
        for scope, field, value in (("row", "harness_sha", "f"*40), ("row", "source_sha", "f"*40),
            ("row", "executable_sha256", "f"*64), ("row", "passed", False),
            ("measurement", "workers", 12), ("measurement", "completed_ticks", 1),
            ("measurement", "side", 128), ("measurement", "process_cpu_seconds", None),
            ("measurement", "tick_p99_ms", float("nan")), ("measurement", "rss_mb", None)):
            rows = copy.deepcopy(self.rows)
            (rows[0] if scope == "row" else rows[0]["measurement"])[field] = value
            with self.subTest(field=field), self.assertRaises(ValueError):
                scaling.check_rows(rows, self.identity, self.source)

    def test_foreign_or_diagnostic_control_fails(self):
        for field, value in (("source_commit", "f"*40), ("mode", "verify")):
            identity = copy.deepcopy(self.identity)
            identity["controls"]["accepted_main"][field] = value
            with self.assertRaises(ValueError):
                scaling.check_rows(self.rows, identity, self.source)


if __name__ == "__main__":
    unittest.main()
