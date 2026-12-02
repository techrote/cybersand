"""Negative controls for the permanent eight-channel oracle."""
import tempfile
from pathlib import Path
import unittest
from differential import read_trace, first_divergence

ROW = "1 " + " ".join(["0" * 16] * 4 + ["17"] + ["0" * 16] * 2 + ["1/2/3/4/5"]) + "\n"

class OracleTests(unittest.TestCase):
    def parse(self, text, count=1):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "trace"
            path.write_text(text, encoding="utf-8")
            return read_trace(path, count)

    def test_complete_observation(self):
        self.assertEqual(len(self.parse(ROW)[0].split()), 8)

    def test_rejects_missing_and_reordered_data(self):
        for text in ("", ROW.replace("1 ", "2 ", 1), " ".join(ROW.split()[:-1]),
                     ROW.replace("1/2/3/4/5", "1/2"), ROW.replace("17", "-1"), ROW + "\n"):
            with self.subTest(text=text), self.assertRaises(ValueError):
                self.parse(text)
        with self.assertRaises(ValueError):
            self.parse(ROW, 2)

    def test_every_channel_detects_mutation(self):
        original = self.parse(ROW)
        for channel in range(8):
            changed = original[0].split()
            changed[channel] += "1"
            self.assertEqual(first_divergence(original, [" ".join(changed)]), 1)
        self.assertIsNone(first_divergence(original, original))

if __name__ == "__main__":
    unittest.main()
