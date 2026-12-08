#!/usr/bin/env python3
"""Adverse custody tests for the additive raw float32 reader."""
import hashlib
import json
from pathlib import Path
import struct
import tempfile
import unittest

import run_megaflora_alpha_inputs as proof


class RawReaderTests(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.root = Path(self.directory.name)
        self.raw = self.root / "raw"
        self.raw.mkdir()
        self.log = self.root / "original.log"
        self.source = "d" * 64
        pattern = (0, 0x80000000, 0x3f800000, 0x7fc12345, 0x7f800000, 0xff800000, 1, 0x3e800001)
        self.reference = b"".join(struct.pack("<I", pattern[i % len(pattern)]) for i in range(proof.COMPONENTS))
        self.adverse = b"".join(struct.pack("<I", value[0] ^ 1) for value in struct.iter_unpack("<I", self.reference))
        self.rows = []
        for name in proof.ROWS:
            row = {"name": name}
            for phase in ("first", "steady"):
                files = {}
                for arm, data in (("Reference", self.reference), ("Candidate", self.reference), ("Adverse", self.adverse)):
                    path = f"{name}-{phase}-{arm}.rgba32-bits"
                    (self.raw / path).write_bytes(data)
                    files[arm] = {"path": path, "bytes": len(data), "sha256": hashlib.sha256(data).hexdigest()}
                row[phase] = {"complete": True, "mismatches": 0, "adverse_bits": proof.COMPONENTS,
                              "float32_components": proof.COMPONENTS, "raw": files,
                              "reference_sha256": files["Reference"]["sha256"], "candidate_sha256": files["Candidate"]["sha256"]}
            self.rows.append(row)
        self.footer = {"rows": 7, "logical_samples_per_row": 31 * 256,
                       "float32_components_per_row": proof.COMPONENTS, "failures": 0,
                       "reference_source": proof.REFERENCE, "reference_sha256": proof.REFERENCE_SHA,
                       "candidate_sha256": self.source, "driver": "opengl3_angle", "renderer": "fixture",
                       "physical_acceptance": False, "performance_qualified": False}

    def write_log(self):
        self.log.write_text("".join("MEGA_ALPHA_INPUTS_ROW " + json.dumps(row) + "\n" for row in self.rows)
                            + "MEGA_ALPHA_INPUTS_RESULT " + json.dumps(self.footer) + "\n")

    def run_reader(self):
        self.write_log()
        return proof.readback(self.log, self.raw, self.source)

    def replace_raw(self, row, phase, arm, data):
        value = self.rows[row][phase]
        record = value["raw"][arm]
        (self.raw / record["path"]).write_bytes(data)
        record.update(bytes=len(data), sha256=hashlib.sha256(data).hexdigest())
        if arm in ("Reference", "Candidate"):
            value[arm.lower() + "_sha256"] = record["sha256"]

    def test_all_actual_words_and_negative_controls(self):
        value = self.run_reader()
        self.assertEqual(value["float32_components_compared"], 444416)
        self.assertEqual(value["adverse_bits"], 444416)
        self.assertEqual(len(value["files"]), 42)

    def test_candidate_change_even_with_resealed_metadata(self):
        self.replace_raw(0, "first", "Candidate", b"\x01" + self.reference[1:])
        with self.assertRaisesRegex(ValueError, "exact RGBA32"):
            self.run_reader()

    def test_wrong_adverse_bit_even_with_resealed_metadata(self):
        self.replace_raw(0, "first", "Adverse", b"\x02" + self.adverse[1:])
        with self.assertRaisesRegex(ValueError, "one-bit adverse"):
            self.run_reader()

    def test_truncated_return(self):
        self.replace_raw(0, "first", "Candidate", self.reference[:-1])
        with self.assertRaisesRegex(ValueError, "Raw frame bytes"):
            self.run_reader()

    def test_missing_population(self):
        self.rows.pop()
        with self.assertRaisesRegex(ValueError, "Exact additive population"):
            self.run_reader()

    def test_wrong_runtime_driver(self):
        self.footer["driver"] = "opengl3"
        with self.assertRaisesRegex(ValueError, "renderer"):
            self.run_reader()

    def test_changed_first_steady_pair_even_when_each_pair_matches(self):
        changed = b"\x04" + self.reference[1:]
        changed_adverse = b"\x05" + self.adverse[1:]
        for arm in ("Reference", "Candidate"):
            self.replace_raw(0, "steady", arm, changed)
        self.replace_raw(0, "steady", "Adverse", changed_adverse)
        with self.assertRaisesRegex(ValueError, "First/steady"):
            self.run_reader()

    def test_added_unaccounted_frame(self):
        (self.raw / "extra.rgba32-bits").write_bytes(self.reference)
        with self.assertRaisesRegex(ValueError, "inventory"):
            self.run_reader()


if __name__ == "__main__":
    unittest.main()
