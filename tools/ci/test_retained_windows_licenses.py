#!/usr/bin/env python3
"""Read-only custody controls for the recovered original notice bytes."""
import base64
import hashlib
import json
from pathlib import Path
import unittest

CAPTURE = Path(__file__).resolve().parents[1] / "pubpres_final" / "dependency-capture"
PINS = {
    "Microsoft-Visual-C-Runtime-LICENSE.docx": (
        39644, "f1e3d56ceb2ad68aae0711b910375009e651ac5530fa0760f0dea6e81e54fae1",
        "45748d5ee597a37e89f41cf5b23228cece9762196a7dd34facaeebced40cb482"),
    "Microsoft-Visual-Studio-2022-LICENSE.docx": (
        63513, "9c0cd52b20db9d081854c75bd1b50c75514b8f8cb09c8cad15e89d90b97b5bf3",
        "369d69304d9d7fa457d39604a9978b436c58db69fcfe4a2c81d94082dbe35b4a"),
}


def verify(name, raw):
    size, digest, capture_digest = PINS[name]
    if hashlib.sha256(raw).hexdigest() != capture_digest:
        raise ValueError("capture hash mismatch")
    data = base64.b64decode(raw.strip(), validate=True)
    if len(data) != size or hashlib.sha256(data).hexdigest() != digest:
        raise ValueError("decoded licence mismatch")
    return data


class RetainedLicenseTests(unittest.TestCase):
    def test_exact_original_metadata_and_capture(self):
        record = json.loads((CAPTURE / "LICENSE-RECOVERY.json").read_text(encoding="utf-8"))
        self.assertEqual(set(record["files"]), set(PINS))
        for name, (size, digest, capture_digest) in PINS.items():
            with self.subTest(name=name):
                self.assertEqual(record["files"][name], {
                    "size": size, "sha256": digest, "capture_sha256": capture_digest})
                self.assertEqual(len(verify(name, (CAPTURE / (name + ".base64")).read_bytes())), size)

    def test_corruption_truncation_and_wrong_capture_refused(self):
        raw = {name: (CAPTURE / (name + ".base64")).read_bytes() for name in PINS}
        for name, data in raw.items():
            other = next(key for key in raw if key != name)
            for mutated in (b"!" + data[1:], data[:-1], raw[other]):
                with self.subTest(name=name, size=len(mutated)):
                    with self.assertRaises(ValueError):
                        verify(name, mutated)


if __name__ == "__main__":
    unittest.main()
