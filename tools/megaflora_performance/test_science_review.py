from __future__ import annotations
import gzip
import hashlib
import json
from pathlib import Path
import tempfile
import unittest

import science_review as science


class SealedScienceReviewTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.directory = Path(self.temporary.name)

    def tearDown(self):
        self.temporary.cleanup()

    def pack(self, name, raw):
        packed = gzip.compress(raw, mtime=0)
        (self.directory / (name + ".gz")).write_bytes(packed)
        return {"path": name, "retained_as": name + ".gz", "retained_sha256": hashlib.sha256(packed).hexdigest(),
                "bytes": len(raw), "sha256": hashlib.sha256(raw).hexdigest()}

    def ledger(self, csv=None):
        csv = csv or b"tick,native_ns,observed_workers,active_blocks_after,visited_cells,moved_cells\n1,20,1,1,16,2\n2,30,1,0,16,1\n3,2,0,0,0,0\n"
        entries = [self.pack("ticks.csv", csv), self.pack("snapshots.jsonl", b'{"tick":0}\n'), self.pack("events.jsonl", b"")]
        (self.directory / "raw-inventory.json").write_text(json.dumps(entries))
        return entries

    def test_sealed_ledger_has_actual_decompressed_rows(self):
        self.ledger()
        rows, census, events = science.ledger(self.directory, 3, 1)
        self.assertEqual([row["tick"] for row in rows], ["1", "2", "3"])
        self.assertEqual(census, [{"tick": 0}])
        self.assertEqual(events, [])

    def test_changed_compressed_member_is_refused(self):
        entry = self.pack("ticks.csv", b"a")
        (self.directory / "ticks.csv.gz").write_bytes(gzip.compress(b"b", mtime=0))
        with self.assertRaisesRegex(ValueError, "compressed bytes"):
            science.sealed_bytes(self.directory, "ticks.csv", entry)

    def test_changed_original_identity_is_refused(self):
        entry = self.pack("ticks.csv", b"a")
        entry["sha256"] = "0" * 64
        with self.assertRaisesRegex(ValueError, "original bytes"):
            science.sealed_bytes(self.directory, "ticks.csv", entry)

    def test_retained_path_cannot_escape_inventory(self):
        entry = self.pack("ticks.csv", b"a")
        entry["retained_as"] = "../ticks.csv.gz"
        with self.assertRaisesRegex(ValueError, "retained name"):
            science.sealed_bytes(self.directory, "ticks.csv", entry)

    def test_duplicated_or_missing_ledger_member_is_refused(self):
        entries = self.ledger()
        entries[-1] = entries[0]
        (self.directory / "raw-inventory.json").write_text(json.dumps(entries))
        with self.assertRaisesRegex(ValueError, "raw inventory"):
            science.ledger(self.directory, 3, 1)

    def test_gap_duplicate_or_reordered_ticks_are_refused(self):
        for ticks in ((1, 1, 3), (1, 3, 4), (3, 2, 1)):
            with self.subTest(ticks=ticks):
                raw = "tick,native_ns,observed_workers,active_blocks_after,visited_cells,moved_cells\n"
                raw += "".join(f"{tick},1,1,1,1,1\n" for tick in ticks)
                self.ledger(raw.encode())
                with self.assertRaisesRegex(ValueError, "tick order"):
                    science.ledger(self.directory, 3, 1)

    def test_missing_literal_checkpoint_is_refused(self):
        (self.directory / "snapshot-inventory.json").write_text("{}")
        with self.assertRaisesRegex(ValueError, "literal checkpoint"):
            science.literal_inventory(self.directory)


class ScientificBoundaryReviewTests(unittest.TestCase):
    def inputs(self):
        rows = [{"tick": str(tick), "active_blocks_after": "16" if tick < 8293 else "0",
                 "visited_cells": "100" if tick < 8294 else "0", "moved_cells": "61"}
                for tick in range(1, 16385)]
        census = [{"tick": tick, "water_quantity": 0, "flora_cells": 130711, "stored_resource": 1351259,
                   "funded_candidate_frontier_cells": 0, "content_hash": "52f6e6b27da9272a"}
                  for tick in [0, 64, 256, 1024, 4096, *science.witness.POINTS]]
        events = [{"before_tick": 8192, "kind": "original-precondition-observation", "active_blocks": 16,
                   "previous_moved_cells": 61, "original_guard_passes": False, "original_cut_executed": False},
                  {"before_tick": 8550, "kind": "supplementary-rested-cut", "changed_flora_cells": 2670,
                   "consecutive_zero_work_rest": 256, "rect": [256, 789, 1536, 3], "owner_adjudication_required": True}]
        return rows, census, events

    def test_quiet_interval_computes_the_successor_time(self):
        rows, census, events = self.inputs()
        result = science.reduced_result(rows, census, events, "rested-successor")
        self.assertEqual(result["first_inactive_boundary"], 8293)
        self.assertEqual(result["first_zero_work_rest_tick"], 8294)
        self.assertEqual(result["supplementary_cut_before_tick"], 8550)

    def test_moving_the_cut_or_weakening_rest_is_refused(self):
        for field, value in (("before_tick", 8549), ("consecutive_zero_work_rest", 255), ("changed_flora_cells", 0)):
            rows, census, events = self.inputs()
            events[1][field] = value
            with self.subTest(field=field), self.assertRaises(ValueError):
                science.reduced_result(rows, census, events, "rested-successor")

    def test_original_failure_cannot_be_relabelled(self):
        rows, census, events = self.inputs()
        events[0]["original_guard_passes"] = True
        with self.assertRaisesRegex(ValueError, "original precondition"):
            science.reduced_result(rows, census, events, "rested-successor")

    def test_uncut_arm_rejects_a_cut(self):
        with self.assertRaisesRegex(ValueError, "uncut arm"):
            science.reduced_result(*self.inputs(), "observe")


if __name__ == "__main__":
    unittest.main()
