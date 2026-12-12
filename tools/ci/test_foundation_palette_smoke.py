"""Adverse controls for independently launched palette smoke arms."""
import hashlib
import json
from pathlib import Path
import tempfile
import unittest

import probe_foundation_display_split as probe


class PaletteSmokeControls(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.directory = Path(self.temp.name)
        pixels = bytes(960 * 540 * 16)
        self.digest = hashlib.sha256(pixels).hexdigest()
        evidence = self.directory / "probe_foundation_palette_hotpath-artifacts"
        evidence.mkdir()
        (evidence / "variant-0-F2.bin").write_bytes(pixels)
        self.row = {"arm": "F2", "variant": 0, "shader_sha256": "shader",
                    "frame_format": 11, "frame_size": "(960, 540)",
                    "frame_sha256": self.digest, "usec": [123]}
        self.footer = {"failures": 0, "rows": 1, "smoke_only": True, "smoke_arm": "F2",
                       "candidate_only": True, "historical_f4_included": False, "driver": "opengl3_angle"}

    def tearDown(self):
        self.temp.cleanup()

    def write(self, rows=None):
        records = ["FOUNDATION_PALETTE_HOTPATH_ROW " + json.dumps(row) for row in
                   ([self.row] if rows is None else rows)]
        records.append("FOUNDATION_PALETTE_HOTPATH " + json.dumps(self.footer))
        (self.directory / "probe_foundation_palette_hotpath.log").write_text("\n".join(records), encoding="utf-8")

    def validate(self):
        return probe.palette_smoke_arm(self.directory, "F2", True, "shader")

    def test_retained_frame_and_cross_process_equality(self):
        self.write()
        reference = self.validate()
        candidate = {**reference, "arm": "Candidate", "shader_sha256": "candidate-shader"}
        self.assertTrue(probe.palette_smoke_pair([reference, candidate])["exact"])

    def test_missing_or_failed_completion_cannot_qualify(self):
        for change in ({"failures": 1}, {"rows": 2}, {"smoke_only": False}, {"smoke_arm": "Candidate"},
                       {"candidate_only": False}, {"historical_f4_included": True}, {"driver": "opengl3"}):
            before = self.footer.copy()
            self.footer.update(change)
            self.write()
            with self.assertRaises(RuntimeError): self.validate()
            self.footer = before
        self.write([])
        with self.assertRaises(RuntimeError): self.validate()
        self.write([self.row, self.row])
        with self.assertRaises(RuntimeError): self.validate()

    def test_source_and_original_frame_shape_are_bound(self):
        for change in ({"arm": "Candidate"}, {"variant": 1}, {"shader_sha256": "drift"},
                       {"frame_format": 5}, {"frame_size": "(480, 270)"}, {"usec": []}):
            before = self.row.copy()
            self.row.update(change)
            self.write()
            with self.assertRaises(RuntimeError): self.validate()
            self.row = before

    def test_raw_frame_bytes_are_verified(self):
        self.write()
        frame = self.directory / "probe_foundation_palette_hotpath-artifacts/variant-0-F2.bin"
        with frame.open("r+b") as stream:
            stream.write(b"\x01")
        with self.assertRaises(RuntimeError): self.validate()
        frame.write_bytes(b"short")
        with self.assertRaises(RuntimeError): self.validate()

    def test_cross_process_mismatch_is_not_a_smoke_pass(self):
        for change in ({"frame_sha256": "f" * 64}, {"frame_format": 5}, {"frame_size": "(480, 270)"},
                       {"variant": 1}, {"arm": "F2"}):
            candidate = {**self.row, "arm": "Candidate", **change}
            with self.assertRaises(RuntimeError): probe.palette_smoke_pair([self.row, candidate])
        with self.assertRaises(RuntimeError): probe.palette_smoke_pair([self.row])

    def test_full_candidate_population_remains_fourteen(self):
        self.footer.update(rows=14, smoke_only=False, smoke_arm="")
        self.write()
        self.assertTrue(probe.palette_complete(self.directory, False, True))
        self.footer["rows"] = 13
        self.write()
        self.assertFalse(probe.palette_complete(self.directory, False, True))


if __name__ == "__main__":
    unittest.main()
