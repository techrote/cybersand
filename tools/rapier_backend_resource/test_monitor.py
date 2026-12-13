"""Monitor smoke and refusal tests; independent of Godot."""
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

import monitor


class MonitorTests(unittest.TestCase):
    def test_real_child(self):
        with tempfile.TemporaryDirectory() as td:
            d = Path(td)
            with (d/"out").open("wb") as stdout, (d/"err").open("wb") as stderr:
                result = monitor.run([sys.executable,"-c","import time; x=bytearray(8*1024*1024); time.sleep(.35)"],
                    cwd=d,stdout=stdout,stderr=stderr,timeout=5,receipt=d/"samples.json")
            record = json.loads((d/"samples.json").read_text())
            self.assertEqual(result.returncode,0)
            self.assertTrue(record["ok"])
            self.assertGreater(record["summary"]["peak_sampled_tree_rss_bytes"],8*1024*1024)
            self.assertGreaterEqual(record["summary"]["valid_samples"],2)

    def test_timeout_is_failure(self):
        with tempfile.TemporaryDirectory() as td:
            d=Path(td)
            with (d/"out").open("wb") as stdout, (d/"err").open("wb") as stderr:
                with self.assertRaises(subprocess.TimeoutExpired):
                    monitor.run([sys.executable,"-c","import time; time.sleep(5)"],cwd=d,
                        stdout=stdout,stderr=stderr,timeout=.15,receipt=d/"samples.json")
            record=json.loads((d/"samples.json").read_text())
            self.assertTrue(record["timed_out"])
            self.assertFalse(record["ok"])

    def test_missing_phase_refused(self):
        with self.assertRaises(ValueError):
            monitor.phase_summary({"samples":[]},24)


if __name__=="__main__":
    unittest.main()
