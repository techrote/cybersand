"""A malformed benchmark receipt must not become a performance claim."""
import copy
import unittest

from run_performance_native import validate_row
from compare_performance_native import compare


def native_row():
    return {"schema": "cybersand-web-performance-native-v1", "ok": True,
            "fixture": "empty512", "side": 512, "total_cells": 512 * 512,
            "workers": 1, "warmup_ticks": 1, "measured_ticks": 1, "cold_ticks": 1,
            "completed_ticks": 3, "sample_stride": 1, "recipe_version": 1,
            "physical_state_hash_version": 6,
            "physical_state_hash": "1234567890abcdef", "content_hash": "1234567890abcdef",
            "state_hash": "1234567890abcdef", "native_ns": {"count": 1, "p50": 20},
            "semantic_native_ticks_per_second": 40,
            "samples": [{"tick": i, "phase": phase, "native_ns": 10000,
                         "world_phase_ns": {"total": 9000, "begin": 4000, "finish": 4000}}
                        for i, phase in enumerate(["cold", "warmup", "measured"], 1)]}


def campaign():
    return {"schema": "cybersand-web-performance-campaign-v1", "status": "complete",
            "source_unchanged": True, "source": {"inputs_sha256": "source"},
            "binaries": {"program": "sha"}, "corpus_sha256": "corpus", "runtime": "native",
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
        row["samples"][0]["world_phase_ns"]["finish"] = 20000
        self.assertTrue(validate_row(row, {"id": "empty512", "side": 512}, 1, 1, 1))

    def test_refuses_hash_drift_even_if_faster(self):
        b = campaign()
        b["rows"][0]["native"]["physical_state_hash"] = "f" * 16
        b["rows"][0]["native"]["semantic_native_ticks_per_second"] *= 2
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


if __name__ == "__main__":
    unittest.main()
