#!/usr/bin/env python3
"""Negative controls for the experiment's complete same-source ABBA reducer."""
from copy import deepcopy
from pathlib import Path
import tempfile
import unittest
from unittest import mock

import native_compile_pair as pair


class PairedBuildTests(unittest.TestCase):
    def setUp(self):
        self.identity = {"source": {"commit": "a" * 40, "tree": "b" * 40, "tracked_status": ""},
                         "execution_source": {"commit": "a" * 40, "tree": "b" * 40,
                                              "run_id": "1", "run_attempt": "2", "tracked_delta_sha256": None},
                         "dependency_archive": {"sha256": "c" * 64},
                         "compiler": {"version": "exact pinned compiler"}, "environment": {"LC_ALL": "C"}}
        self.arms = []
        for index, jobs in enumerate(pair.ORDER, 1):
            row = {"index": index, "jobs": jobs, "before": deepcopy(self.identity), "after": deepcopy(self.identity),
                   "receipt": {"status": "passed", "returncode": 0, "natural_completion": True, "complete": True,
                               "timed_out": False, "elapsed_seconds": 1.5, "source": deepcopy(self.identity["execution_source"])},
                   "execution_log_verified": True,
                   "runtime_sha256": "d" * 64, "runtime_size": 42, "memory": {"samples": 3, "error": None}}
            if jobs == 2:
                row["compilation"] = {"status": "passed", "complete": True, "returncode": 0,
                                      "source_commit": "a" * 40, "run_id": "1", "run_attempt": "2",
                                      "peak_compiler_processes": 2, "output_sha256": "d" * 64,
                                      "records": [{"phase": "compile", "index": i, "returncode": 0, "cancelled": False}
                                                  for i in range(16)]
                                                 + [{"phase": "link", "index": -1, "returncode": 0, "cancelled": False}]}
                row["compilation_logs_verified"] = True
            self.arms.append(row)

    def reject(self, rows):
        result = pair.adjudicate(rows, self.identity)
        self.assertEqual(result["status"], "failed")
        self.assertFalse(result["complete"])
        self.assertTrue(result["failures"])

    def test_complete_registered_population_passes(self):
        self.assertEqual(pair.adjudicate(self.arms, self.identity), {"status": "passed", "complete": True, "failures": []})

    def test_missing_duplicate_or_reordered_arm_refuses(self):
        self.reject(self.arms[:-1])
        self.reject(self.arms + [deepcopy(self.arms[0])])
        self.reject([self.arms[i] for i in (1, 0, 2, 3)])
        self.reject([self.arms[i] for i in (0, 1, 1, 3)])
        self.reject([])

    def test_failed_or_unnatural_original_process_cannot_pass(self):
        for field, value in (("status", "teardown_failed"), ("returncode", 19),
                             ("natural_completion", False), ("complete", False)):
            with self.subTest(field=field):
                rows = deepcopy(self.arms)
                rows[0]["receipt"][field] = value
                self.reject(rows)

    def test_source_compiler_dependency_and_environment_changes_refuse(self):
        for key in self.identity:
            with self.subTest(identity=key):
                rows = deepcopy(self.arms)
                rows[2]["after"][key] = {"changed": True}
                self.reject(rows)

    def test_contradictory_original_process_and_invalid_elapsed_time_refuse(self):
        for field, value in (("timed_out", True), ("cleanup_error", "retirement failed"),
                             ("surviving_descendants", {"42": {"start": 123}}),
                             ("terminated_descendants", {"42": {"start": 123}}),
                             ("error", "launch failure"), ("elapsed_seconds", float("nan")),
                             ("elapsed_seconds", float("inf")), ("elapsed_seconds", 0),
                             ("elapsed_seconds", -1), ("elapsed_seconds", True), ("returncode", False)):
            with self.subTest(field=field, value=value):
                rows = deepcopy(self.arms)
                rows[0]["receipt"][field] = value
                self.reject(rows)

    def test_wrong_process_source_run_attempt_or_raw_log_refuses(self):
        for key in ("commit", "tree", "run_id", "run_attempt"):
            rows = deepcopy(self.arms)
            rows[1]["receipt"]["source"][key] = "different"
            self.reject(rows)
        rows = deepcopy(self.arms)
        rows[0]["execution_log_verified"] = False
        self.reject(rows)
        for field, value in (("commit", "e" * 40), ("run_id", None), ("run_attempt", "0"),
                             ("tracked_delta_sha256", "dirty")):
            identity = deepcopy(self.identity)
            identity["execution_source"][field] = value
            self.assertFalse(pair.adjudicate(self.arms, identity)["complete"])

    def test_missing_malformed_or_dirty_registered_source_refuses(self):
        for field, value in (("commit", None), ("commit", "short"), ("tree", "z" * 40),
                             ("tracked_status", "M source.cpp")):
            identity = deepcopy(self.identity)
            identity["source"][field] = value
            identity["execution_source"][field] = value
            rows = deepcopy(self.arms)
            for row in rows:
                row["before"] = deepcopy(identity)
                row["after"] = deepcopy(identity)
                row["receipt"]["source"] = deepcopy(identity["execution_source"])
            self.assertFalse(pair.adjudicate(rows, identity)["complete"])

    def test_missing_or_changed_runtime_bytes_refuse(self):
        for field, value in (("runtime_sha256", None), ("runtime_sha256", "e" * 64), ("runtime_size", 0)):
            rows = deepcopy(self.arms)
            rows[3][field] = value
            self.reject(rows)

    def test_incomplete_compile_coverage_or_contradictory_exit_refuses(self):
        mutations = [lambda row: row.pop("compilation"),
                     lambda row: row["compilation"]["records"].pop(),
                     lambda row: row["compilation"]["records"][0].update(index=1),
                     lambda row: row["compilation"]["records"][0].update(returncode=19),
                     lambda row: row["compilation"]["records"][0].update(cancelled=True),
                     lambda row: row["compilation"].update(peak_compiler_processes=3),
                     lambda row: row["compilation"].update(output_sha256="e" * 64),
                     lambda row: row["compilation"].update(cleanup_error="retirement failed"),
                     lambda row: row["compilation"].update(surviving_descendants={"42": {"start": 123}}),
                     lambda row: row["compilation"].update(signal=15),
                     lambda row: row["compilation"].update(source_commit="e" * 40),
                     lambda row: row["compilation"].update(run_attempt="3"),
                     lambda row: row.update(compilation_logs_verified=False)]
        for mutation in mutations:
            rows = deepcopy(self.arms)
            mutation(rows[1])
            self.reject(rows)

    def test_missing_or_invalid_memory_apparatus_refuses(self):
        for value in ({"samples": 0}, {"samples": 2, "error": "namespace mismatch"}):
            rows = deepcopy(self.arms)
            rows[1]["memory"] = value
            self.reject(rows)

    def test_memory_sampler_preserves_observed_zero_available_memory(self):
        class ThreeSamples:
            count = 0
            def is_set(self):
                return self.count == 3
            def wait(self, _seconds):
                self.count += 1
        with tempfile.TemporaryDirectory() as temporary:
            sampler = pair.MemorySamples(Path(temporary) / "samples.jsonl")
            sampler.stop = ThreeSamples()
            readings = [f"MemAvailable: {value} kB\nSwapFree: 0 kB\nSwapTotal: 0 kB\n" for value in (128, 0, 64)]
            with mock.patch.object(pair.run_timed_command, "process_table", return_value={}), \
                    mock.patch.object(Path, "read_text", side_effect=readings):
                sampler.collect()
            self.assertEqual(sampler.samples, 3)
            self.assertEqual(sampler.minimum_available, 0)
            self.assertIsNone(sampler.error)


if __name__ == "__main__":
    unittest.main()
