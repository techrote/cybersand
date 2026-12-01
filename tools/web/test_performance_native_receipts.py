"""A malformed benchmark receipt must not become a performance claim."""
import copy
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

from run_performance_native import (validate_row, parse_json, run_child_to_files,
                                    WORLD_PHASES, WAVE_PHASES, POOL_FIELDS)
from compare_performance_native import compare


def native_row():
    samples = []
    for i, phase in enumerate(("cold", "warmup", "measured"), 1):
        sample = {key: 0 for key in
                  ("native_ns", "command_admission_ns", "observation_ns",
                   "visited_cells", "moved_cells", "active_chunks_before",
                   "active_chunks_after", "active_blocks_after", "scheduled_cores",
                   "chunk_allocations", "temperature_allocations", "task_claimants",
                   "wave_solved_chunks", "wave_tasks_per_pass")}
        sample.update(tick=i, phase=phase, native_ns=10000, phase_jobs=[0, 0, 0, 0],
                      world_phase_ns={key: 0 for key in WORLD_PHASES},
                      wave_phase_ns={key: 0 for key in WAVE_PHASES},
                      pool={key: 0 for key in POOL_FIELDS})
        sample["world_phase_ns"].update(total=9000, begin_metadata=4000, post_tick=4000)
        samples.append(sample)
    return {"schema": "cybersand-web-performance-native-v1", "ok": True,
            "fixture": "empty512", "side": 512, "total_cells": 512 * 512,
            "workers": 1, "warmup_ticks": 1, "measured_ticks": 1, "cold_ticks": 1,
            "completed_ticks": 3, "sample_stride": 1, "recipe_version": 1,
            "runtime": "native", "instrumentation": "compile-time-phase-and-pool",
            "physical_state_hash_version": 6,
            "physical_state_hash": "1234567890abcdef", "content_hash": "1234567890abcdef",
            "state_hash": "1234567890abcdef",
            "native_ns": {"count": 1, "p50": 10000, "p95": 10000, "p99": 10000,
                          "max": 10000, "mean": 10000},
            "setup_ns": 1000, "terminal_hash_ns": 1000, "measured_wall_ns": 25000000,
            "semantic_native_ticks_per_second": 40,
            "nominal_game_seconds_per_wall_second": 40 / 60, "samples": samples}


def campaign():
    return {"schema": "cybersand-web-performance-campaign-v1", "status": "complete",
            "source_unchanged": True, "source": {"inputs_sha256": "source"},
            "binaries": {"program": "sha"}, "corpus_sha256": "corpus", "runtime": "native",
            "build_receipt": {"status": "complete", "source_unchanged": True,
                "source": {"inputs_sha256": "source"}, "binaries": {"program": "sha"},
                "profile": "native", "instrumented": True},
            "parity_failures": [], "rows": [{"fixture": "empty512", "requested_workers": 1,
                "warmup": 1, "ticks": 1, "ok": True, "errors": [], "native": native_row()}]}


class ReceiptContracts(unittest.TestCase):
    def test_accepts_complete_witness(self):
        self.assertEqual(validate_row(native_row(), {"id": "empty512", "side": 512}, 1, 1, 1), [])
        self.assertTrue(compare(campaign(), campaign())["ok"])

    def test_refuses_false_worker_side_and_tick_claims(self):
        for key in ("workers", "side", "completed_ticks", "measured_ticks", "sample_stride"):
            row = native_row()
            row[key] += 1
            self.assertTrue(validate_row(row, {"id": "empty512", "side": 512}, 1, 1, 1), key)

    def test_refuses_dropped_or_duplicated_samples(self):
        for samples in ([native_row()["samples"][0]], native_row()["samples"] * 2):
            row = native_row()
            row["samples"] = samples
            self.assertTrue(validate_row(row, {"id": "empty512", "side": 512}, 1, 1, 1))

    def test_refuses_overlapping_phase_accounting(self):
        row = native_row()
        row["samples"][0]["world_phase_ns"]["post_tick"] = 20000
        self.assertTrue(validate_row(row, {"id": "empty512", "side": 512}, 1, 1, 1))

    def test_nonfinite_clocks_cannot_pass_comparisons(self):
        for value in (float("nan"), float("inf"), -1):
            row = native_row()
            row["samples"][0]["world_phase_ns"]["total"] = value
            row["samples"][0]["world_phase_ns"]["begin_metadata"] = value
            self.assertTrue(validate_row(row, {"id": "empty512", "side": 512}, 1, 1, 1))

    def test_runtime_and_instrumentation_attestation_are_required(self):
        row = native_row()
        row.update(runtime="native", instrumentation="existing-counters-only")
        for sample in row["samples"]:
            del sample["world_phase_ns"]
            del sample["pool"]
        self.assertEqual(validate_row(row, {"id": "empty512", "side": 512}, 1, 1, 1,
                                      {"profile": "native", "instrumented": False}), [])
        self.assertTrue(validate_row(row, {"id": "empty512", "side": 512}, 1, 1, 1,
                                     {"profile": "threaded", "instrumented": True}))

    def test_refuses_hash_drift_even_if_faster(self):
        b = campaign()
        b["rows"][0]["native"]["physical_state_hash"] = "f" * 16
        b["rows"][0]["native"]["semantic_native_ticks_per_second"] *= 2
        self.assertFalse(compare(campaign(), b)["ok"])

    def test_comparison_revalidates_row_instead_of_trusting_ok(self):
        b = campaign()
        b["rows"][0]["native"]["native_ns"]["p50"] = float("nan")
        self.assertFalse(compare(campaign(), b)["ok"])
        b = campaign()
        b["binaries"]["program"] = "changed-bytes"
        self.assertFalse(compare(campaign(), b)["ok"])

    def test_refuses_omitted_failed_rows_changed_corpus_or_source(self):
        variants = []
        for field, value in (("status", "running"), ("source_unchanged", False),
                             ("corpus_sha256", "different"), ("rows", [])):
            b = campaign()
            b[field] = value
            variants.append(b)
        b = campaign()
        b["rows"].append(copy.deepcopy(b["rows"][0]))
        b["rows"][-1]["ok"] = False
        variants.append(b)
        for b in variants:
            self.assertFalse(compare(campaign(), b)["ok"])

    def test_rejects_nonfinite_json_and_in_memory_clocks(self):
        for value in ("NaN", "Infinity", "-Infinity"):
            with self.assertRaises(ValueError):
                parse_json('{"clock":' + value + '}')
        for bad in (float("nan"), float("inf"), -1, True, "12"):
            for key in ("total", "begin_metadata"):
                row = native_row()
                row["samples"][0]["world_phase_ns"][key] = bad
                self.assertTrue(validate_row(row, {"id": "empty512", "side": 512}, 1, 1, 1))
        row = native_row()
        row["unexpected_extra"] = {"nested": [float("nan")]}
        self.assertTrue(validate_row(row, {"id": "empty512", "side": 512}, 1, 1, 1))

    def test_build_profile_and_instrumentation_must_match(self):
        fixture = {"id": "empty512", "side": 512}
        self.assertEqual(validate_row(native_row(), fixture, 1, 1, 1,
                                      profile="native", instrumented=True), [])
        self.assertTrue(validate_row(native_row(), fixture, 1, 1, 1,
                                     profile="threaded", instrumented=True))
        self.assertTrue(validate_row(native_row(), fixture, 1, 1, 1,
                                     profile="native", instrumented=False))
        row = native_row()
        row["runtime"] = "wasm-compat"
        self.assertEqual(validate_row(row, fixture, 1, 1, 1,
                                      profile="compat", instrumented=True), [])

    def test_instrumented_fields_cannot_be_omitted(self):
        for key in ("world_phase_ns", "pool"):
            row = native_row()
            del row["samples"][0][key]
            self.assertTrue(validate_row(row, {"id": "empty512", "side": 512}, 1, 1, 1))
        row = native_row()
        del row["samples"][0]["world_phase_ns"]["wave"]
        self.assertTrue(validate_row(row, {"id": "empty512", "side": 512}, 1, 1, 1))

    def test_default_off_has_no_laboratory_clocks(self):
        row = native_row()
        row["instrumentation"] = "existing-counters-only"
        for sample in row["samples"]:
            del sample["world_phase_ns"]
            del sample["pool"]
        self.assertEqual(validate_row(row, {"id": "empty512", "side": 512}, 1, 1, 1,
                                      profile="native", instrumented=False), [])
        row["samples"][0]["pool"] = {key: 0 for key in POOL_FIELDS}
        self.assertTrue(validate_row(row, {"id": "empty512", "side": 512}, 1, 1, 1))

    def test_rates_quantiles_and_phases_must_match_original_samples(self):
        variants = []
        row = native_row()
        row["semantic_native_ticks_per_second"] *= 2
        variants.append(row)
        row = native_row()
        row["native_ns"]["p50"] = 1
        variants.append(row)
        row = native_row()
        row["samples"][0]["phase"], row["samples"][2]["phase"] = "measured", "cold"
        variants.append(row)
        for row in variants:
            self.assertTrue(validate_row(row, {"id": "empty512", "side": 512}, 1, 1, 1))

    def test_refuses_wrong_shapes_and_boolean_metadata(self):
        for row in ([], {"samples": "invalid"}, native_row()):
            if isinstance(row, dict) and row.get("fixture"):
                row["workers"] = True
            self.assertTrue(validate_row(row, {"id": "empty512", "side": 512}, 1, 1, 1))

    def test_pool_span_bounds_cannot_claim_more_than_worker_envelope(self):
        for key, value in (("owner_wait_ns", 1001), ("task_wall_ns", 1001),
                           ("maximum_open_task_spans_cumulative", 2)):
            row = native_row()
            row["samples"][0]["pool"][key] = value
            self.assertTrue(validate_row(row, {"id": "empty512", "side": 512}, 1, 1, 1))

    @unittest.skipUnless(shutil.which("node"), "Node required for forced-exit output regression")
    def test_forced_node_exit_retains_large_original_output(self):
        script = (
            "process.stdout.write(JSON.stringify({payload:'x'.repeat(1024*1024)}));"
            "process.stderr.write('e'.repeat(256*1024));process.exit(0)"
        )
        with tempfile.TemporaryDirectory() as temp:
            stdout, stderr = Path(temp) / "stdout", Path(temp) / "stderr"
            child = run_child_to_files([shutil.which("node"), "-e", script],
                                       stdout, stderr, 15)
            self.assertEqual(child.returncode, 0)
            self.assertEqual(parse_json(stdout.read_bytes())["payload"], "x" * (1024 * 1024))
            self.assertEqual(stderr.read_bytes(), b"e" * (256 * 1024))

    def test_timeout_preserves_original_partial_output(self):
        script = "import os,time;os.write(1,b'original-out');os.write(2,b'original-err');time.sleep(30)"
        with tempfile.TemporaryDirectory() as temp:
            stdout, stderr = Path(temp) / "stdout", Path(temp) / "stderr"
            with self.assertRaises(subprocess.TimeoutExpired):
                run_child_to_files([sys.executable, "-c", script], stdout, stderr, 2)
            self.assertEqual(stdout.read_bytes(), b"original-out")
            self.assertEqual(stderr.read_bytes(), b"original-err")



if __name__ == "__main__":
    unittest.main()
