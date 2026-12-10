#!/usr/bin/env python3
"""Meaningful rejection controls; synthetic records never count as runtime evidence."""
from __future__ import annotations

import hashlib
import json
from pathlib import Path
import struct
import tempfile
import unittest

import read_steady_palette as reader
import run_steady_palette as runner


class MemoryPath:
    def __init__(self, files, name=""):
        self.files, self.name = files, name
    def __truediv__(self, name): return MemoryPath(self.files, self.name + "/" + str(name))
    def is_symlink(self): return False
    def read_bytes(self): return self.files[self.name]


class SteadyControls(unittest.TestCase):
    def test_all_intervals_and_high_tail_are_retained(self):
        values = [10_000] * 253 + [20_000, 30_000, 1_000_000]
        result = reader.stats(values)
        self.assertEqual(result["count"], 256)
        self.assertEqual(result["p50"], 10_000)
        self.assertEqual(result["p99"], 20_000)
        self.assertEqual(result["max"], 1_000_000)
        self.assertEqual(result["sum"], sum(values))
        for malformed in ([], [-1], [float("nan")], [float("inf")], [True]):
            with self.assertRaises(ValueError): reader.stats(malformed)

    def test_nonfinite_and_duplicate_json(self):
        for malformed in ('{"a":1,"a":2}', '{"a":NaN}', '{"a":Infinity}', '{"a":1e999}'):
            for parser in (reader.parse, runner.strict_json):
                with self.assertRaises(ValueError): parser(malformed)
        self.assertEqual(reader.parse('{"a":1.25}'), {"a": 1.25})

    def test_raw_hdr_is_finite_exact_full_hd(self):
        raw = bytes(1920 * 1080 * 16)
        entry = {"path": "frame.raw", "sha256": reader.sha(raw), "bytes": len(raw), "format": 11, "size": [1920, 1080]}
        root = MemoryPath({"/frame.raw": raw})
        self.assertEqual(reader.read_frame(root, entry), raw)
        for key, value in (("format", 5), ("size", [960, 540]), ("sha256", "0" * 64), ("bytes", len(raw) - 1), ("path", "../frame.raw")):
            with self.assertRaises(ValueError): reader.read_frame(root, {**entry, key: value})
        for word in (0x7f800000, 0xff800000, 0x7fc00000):
            changed = struct.pack("<I", word) + raw[4:]
            altered = {**entry, "sha256": reader.sha(changed)}
            with self.assertRaises(ValueError): reader.read_frame(MemoryPath({"/frame.raw": changed}), altered)

    def test_first_difference_retains_channel_and_material(self):
        a = bytes(1920 * 1080 * 16)
        b = bytearray(a)
        x, y, channel = 159, 301, 2
        struct.pack_into("<f", b, ((y * 1920 + x) * 4 + channel) * 4, .125)
        current = bytes([37, 128]) * (176 * 96)
        result = reader.first_difference(a, bytes(b), current)
        self.assertEqual(result["pixel"], [x, y])
        self.assertEqual(result["channel"], "b")
        self.assertEqual(result["current_material_id"], 37)
        self.assertEqual(result["B"], 0)
        self.assertEqual(result["C"], .125)

    def test_external_source_required_before_artifact_read(self):
        for source in (None, "", "0" * 39, "z" * 40):
            with self.assertRaises(ValueError): reader.read(Path("absent"), repo=Path("absent"), expected_source=source)

    def test_original_fixture_hashes_are_complete(self):
        self.assertEqual(len(reader.ORIGINAL_FILES), 12)
        self.assertEqual(reader.ORIGINAL_FILES["shaders/material_palette.gdshader"], runner.BASELINE_SHADER)
        self.assertIn("tests/hdr_framebuffer_readback.gd", reader.ORIGINAL_FILES)

    def test_partial_first_interval_records_cannot_use_corrected_boundary(self):
        corrected = {"interval_boundary": "frame_post_draw_to_frame_post_draw_v2",
                     "blocks": [{"begin_boundary": "frame_post_draw"} for _ in range(4)]}
        reader.interval_boundary(corrected)
        with self.assertRaises(ValueError): reader.interval_boundary({"blocks": [{}, {}, {}, {}]})
        for index in range(4):
            changed = {"interval_boundary": corrected["interval_boundary"],
                       "blocks": [dict(block) for block in corrected["blocks"]]}
            changed["blocks"][index]["begin_boundary"] = "after_binding_inventory"
            with self.assertRaises(ValueError): reader.interval_boundary(changed)


if __name__ == "__main__": unittest.main()
