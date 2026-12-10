from pathlib import Path
import struct
import tempfile
import unittest

import read_pair
import run_pair


class RawEvidenceAdversaries(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary.name)

    def tearDown(self):
        self.temporary.cleanup()

    def record(self, name, values):
        raw = b"".join(struct.pack("<I", value) for value in values)
        (self.root / name).write_bytes(raw)
        return {"valid": True, "format": 11, "size": [1, 1], "bytes": 16,
                "path": name, "sha256": run_pair.sha(raw)}

    def test_signed_hdr_and_subnormal_are_exact(self):
        record = self.record("finite", [0xC0000000, 0x40000000, 0x33800000, 0x80000000])
        result = read_pair.compare_frame(self.root, record, self.root, record)
        self.assertTrue(result["exact"])
        self.assertTrue(result["finite"])

    def test_nonfinite_reference_and_candidate_are_refused(self):
        good = self.record("good", [0, 0, 0, 0x3F800000])
        for word in (0x7F800000, 0xFF800000, 0x7FC00001, 0xFFC00001):
            bad = self.record("nonfinite", [0, word, 0, 0x3F800000])
            with self.assertRaisesRegex(ValueError, "Nonfinite"):
                read_pair.compare_frame(self.root, bad, self.root, good)
            with self.assertRaisesRegex(ValueError, "Nonfinite"):
                read_pair.compare_frame(self.root, good, self.root, bad)

    def test_signed_zero_change_is_not_numerically_hidden(self):
        a = self.record("positive", [0, 0, 0, 0x3F800000])
        b = self.record("negative", [0, 0x80000000, 0, 0x3F800000])
        result = read_pair.compare_frame(self.root, a, self.root, b)
        self.assertFalse(result["exact"])
        self.assertEqual(result["changed_components"], 1)
        self.assertEqual(result["first_difference"]["channel"], "G")

    def test_truncation_hash_and_representation_are_refused(self):
        original = self.record("raw", [0, 0, 0, 0x3F800000])
        bad = dict(original, sha256="0" * 64)
        with self.assertRaises(ValueError): read_pair.frame(self.root, bad)
        with self.assertRaises(ValueError): read_pair.frame(self.root, dict(original, format=5))
        (self.root / "raw").write_bytes((self.root / "raw").read_bytes()[:-1])
        with self.assertRaises(ValueError): read_pair.frame(self.root, original)

    def test_duplicate_json_and_nonfinite_json_are_refused(self):
        path = self.root / "receipt.json"
        for text in ('{"rows":1,"rows":2}', '{"value":NaN}', '{"value":Infinity}', '{"value":1e999}'):
            path.write_text(text)
            with self.assertRaises(ValueError): read_pair.strict_json(path)

    def test_external_raw_path_is_refused(self):
        path = self.root / "outside"
        path.write_bytes(b"external")
        child = self.root / "owned"
        child.mkdir()
        with self.assertRaises(ValueError): read_pair.owned_file(child, "../outside")


if __name__ == "__main__":
    unittest.main()
