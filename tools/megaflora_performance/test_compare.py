"""Adversarial evidence admission tests; these are not native execution results."""
import csv
import gzip
import json
from pathlib import Path
import shutil
import tempfile
import unittest

import compare


class ComparisonAdmission(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="megaflora-comparison-")
        self.root = Path(self.temporary.name)
        self.control = self.root / "control"
        self.candidate = self.root / "candidate"
        self.control.mkdir()
        fields = (*compare.SEMANTIC_COLUMNS, *compare.WORK_COLUMNS, "native_ns", "observed_workers")
        with (self.control / "trace.csv").open("w", newline="") as stream:
            writer = csv.DictWriter(stream, fieldnames=fields)
            writer.writeheader()
            for tick in (0, 1):
                writer.writerow(dict(tick=tick, event="none", physical_hash="123", content_hash="456",
                                     restored_physical_equal=1, visited_cells=5, moved_cells=3,
                                     active_blocks=1, scheduled_cores=1, native_ns=100, observed_workers=1))
        compare.write(self.control / "summary.json", dict(scenario="species", chunk_size=128,
                      ticks=1, trace_every=1, observations=2, workers=1, restored_continuation=False))
        for tick in (0, 1):
            for suffix in ("cells", "cyps"):
                (self.control / f"tick-{tick}.{suffix}").write_bytes(b"synthetic byte checkpoint")
        compare.seal(self.control)
        shutil.copytree(self.control, self.candidate)

    def tearDown(self):
        self.temporary.cleanup()

    def edit_trace(self, field, value):
        path = self.candidate / "trace.csv"
        with path.open(newline="") as stream:
            reader = csv.DictReader(stream)
            fields, rows = reader.fieldnames, list(reader)
        rows[-1][field] = str(value)
        with path.open("w", newline="") as stream:
            writer = csv.DictWriter(stream, fieldnames=fields)
            writer.writeheader(); writer.writerows(rows)

    def test_equal_bytes_and_physical_trajectory_pass(self):
        self.assertTrue(compare.compare_directories(self.control, self.candidate)["passed"])

    def test_equal_content_does_not_hide_epoch_or_activity_hash_difference(self):
        self.edit_trace("physical_hash", "different")
        result = compare.compare_directories(self.control, self.candidate)
        self.assertFalse(result["passed"])
        self.assertEqual(result["semantic_mismatches"][0]["fields"], ["physical_hash"])

    def test_observer_timing_and_actual_worker_participation_do_not_change_semantics(self):
        self.edit_trace("native_ns", 999999)
        self.edit_trace("observed_workers", 4)
        self.assertTrue(compare.compare_directories(self.control, self.candidate)["passed"])

    def test_different_work_is_disclosed_even_when_state_is_identical(self):
        self.edit_trace("visited_cells", 2)
        result = compare.compare_directories(self.control, self.candidate)
        self.assertTrue(result["passed"])
        self.assertFalse(result["equal_observed_work"])

    def test_changed_snapshot_with_resealed_manifest_is_still_detected(self):
        manifest = self.candidate / "snapshot-inventory.json"
        inventory = json.loads(manifest.read_text())
        row = inventory["tick-1.cyps"]
        original = b"different epochs despite forged matching trace hashes"
        packed = self.candidate / row["retained_as"]
        packed.write_bytes(gzip.compress(original, mtime=0))
        row.update(bytes=len(original), sha256=compare.hashlib.sha256(original).hexdigest(),
                   retained_sha256=compare.digest(packed))
        compare.write(manifest, inventory)
        self.assertFalse(compare.compare_directories(self.control, self.candidate)["passed"])

    def test_corrupt_retained_bytes_are_refused(self):
        (self.candidate / "tick-1.cells.gz").write_bytes(b"broken")
        with self.assertRaisesRegex(ValueError, "custody"):
            compare.compare_directories(self.control, self.candidate)

    def test_missing_final_snapshot_is_refused(self):
        path = self.candidate / "snapshot-inventory.json"
        value = json.loads(path.read_text()); del value["tick-1.cyps"]
        compare.write(path, value)
        with self.assertRaisesRegex(ValueError, "checkpoint missing"):
            compare.compare_directories(self.control, self.candidate)

    def test_duplicate_or_out_of_order_trace_is_refused(self):
        self.edit_trace("tick", 0)
        with self.assertRaisesRegex(ValueError, "Incomplete|unique"):
            compare.compare_directories(self.control, self.candidate)

    def test_failed_restore_is_refused(self):
        self.edit_trace("restored_physical_equal", 0)
        with self.assertRaisesRegex(ValueError, "Restored"):
            compare.compare_directories(self.control, self.candidate)

    def test_worker_count_change_requires_explicit_parity_mode(self):
        path = self.candidate / "summary.json"
        value = json.loads(path.read_text()); value["workers"] = 4; compare.write(path, value)
        self.assertFalse(compare.compare_directories(self.control, self.candidate)["passed"])
        self.assertTrue(compare.compare_directories(self.control, self.candidate,
                                                   allow_worker_difference=True)["passed"])


if __name__ == "__main__":
    unittest.main()
