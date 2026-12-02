#!/usr/bin/env python3
"""Adversarial source/compiler custody fixtures; never timing evidence."""
import json
from pathlib import Path
import tempfile
import unittest
import performance as p


class ApparatusCustody(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="botanical-apparatus-guards-")
        self.root = Path(self.temporary.name)
        self.benchmark = self.root / p.BENCHMARK
        self.benchmark.parent.mkdir(parents=True)
        self.benchmark.write_text("recorded benchmark source\n")
        self.native = self.root / "native/include/example.hpp"
        self.native.parent.mkdir(parents=True)
        self.native.write_text("recorded native header\n")
        self.binary = self.root / "scale"
        self.binary.write_bytes(b"synthetic executable identity; not executable")
        self.receipt = self.binary.with_suffix(".inputs.json")
        self.source = "a" * 40
        self.compiler = "test compiler version 1\n"
        self.inputs = {"source": self.source, "binary_sha256": p.sha(self.binary),
            "target": p.BENCHMARK, "target_sha256": p.sha(self.benchmark),
            "compiler": self.compiler, "flags": list(p.COMPILE_FLAGS),
            "inputs": {"native/include/example.hpp": p.sha(self.native)}}

    def tearDown(self):
        self.temporary.cleanup()

    def validate(self, compiler=None, source=None):
        self.receipt.write_text(json.dumps(self.inputs))
        return p.validate_candidate(self.binary, source or self.source,
                                    compiler or self.compiler, self.root)

    def test_matching_apparatus_is_admitted(self):
        self.assertEqual(self.validate(), self.inputs)

    def test_changed_benchmark_is_refused_even_if_core_is_unchanged(self):
        self.benchmark.write_text("changed after binary link\n")
        with self.assertRaisesRegex(ValueError, "compiled apparatus"):
            self.validate()

    def test_other_target_cannot_borrow_the_scale_receipt(self):
        self.inputs["target"] = "native/tests/test_megaflora_woody.cpp"
        with self.assertRaisesRegex(ValueError, "compiled apparatus"):
            self.validate()

    def test_predecessor_compiler_must_match(self):
        with self.assertRaisesRegex(ValueError, "compiler and flags"):
            self.validate(compiler="different compiler version 2\n")

    def test_predecessor_flags_must_match(self):
        self.inputs["flags"][1] = "-O3"
        with self.assertRaisesRegex(ValueError, "compiler and flags"):
            self.validate()

    def test_native_header_change_remains_refused(self):
        self.native.write_text("changed native implementation\n")
        with self.assertRaisesRegex(ValueError, "Native source changed"):
            self.validate()

    def test_changed_binary_remains_refused(self):
        self.binary.write_bytes(b"another binary")
        with self.assertRaisesRegex(ValueError, "Binary/source"):
            self.validate()

    def test_other_commit_remains_refused(self):
        with self.assertRaisesRegex(ValueError, "Binary/source"):
            self.validate(source="b" * 40)


if __name__ == "__main__":
    unittest.main()
