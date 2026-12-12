#!/usr/bin/env python3
"""Adversarial source/compiler custody fixtures; never timing evidence."""
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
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

    def test_cpu_model_is_observed_from_named_field(self):
        cpuinfo = self.root / 'cpuinfo'
        cpuinfo.write_text('processor : 0\nmodel : 23\nmodel name : AMD measured model\n')
        result = p.hardware(cpuinfo)
        self.assertEqual('AMD measured model', result['cpu_model'])
        self.assertEqual('/proc/cpuinfo:model name', result['cpu_model_source'])
        self.assertFalse(result['frequency_or_contention_controlled'])

    def test_no_model_field_does_not_infer_vendor_from_processor_number(self):
        cpuinfo = self.root / 'cpuinfo'
        cpuinfo.write_text('processor : 0\nmodel : 23\nvendor_id : Unknown\n')
        with patch.object(p.platform, 'processor', return_value=''):
            result = p.hardware(cpuinfo)
        self.assertIsNone(result['cpu_model'])
        self.assertIsNone(result['cpu_model_source'])

    def test_missing_proc_uses_explicit_platform_observation(self):
        with patch.object(p.platform, 'processor', return_value='Observed Windows processor'):
            result = p.hardware(self.root / 'absent')
        self.assertEqual('Observed Windows processor', result['cpu_model'])
        self.assertEqual('platform.processor', result['cpu_model_source'])

    def test_unavailable_model_is_explicitly_unknown(self):
        with patch.object(p.platform, 'processor', return_value=''):
            result = p.hardware(self.root / 'absent')
        self.assertIsNone(result['cpu_model'])
        self.assertIsNone(result['cpu_model_source'])


if __name__ == "__main__":
    unittest.main()
