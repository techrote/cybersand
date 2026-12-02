#!/usr/bin/env python3
"""Negative evidence admission checks for the neutral runtime observer."""
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

SPEC = importlib.util.spec_from_file_location('compare_runtime', Path(__file__).with_name('compare_runtime.py'))
module = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(module)


class EvidenceAdmission(unittest.TestCase):
    def fixture(self, root):
        spec = {'case_id': 'observed', 'steps': 2, 'output': str(root / 'case.json')}
        counts = {'native': 2, 'rapier': 2, 'semantic': 2}
        value = {'schema': 'cybersand-pixeltanks-comparison-case-v1', 'completed': True, 'status': 'passed',
                 'spec': spec, 'measured_counts': counts, 'failures': [], 'samples': {'full_call_ms': [1., 2.]},
                 'measurement_wall_ms': 10}
        marker = {'completed': True, 'case_id': 'observed', 'counts': counts}
        module.write(root / 'case.json', value)
        (root / 'process.log').write_text(module.MARKER + json.dumps(marker) + '\n')
        row = {'log': str(root / 'process.log'), 'natural_completion': True, 'diagnostics': []}
        return spec, value, marker, row

    def test_independent_clock_mismatch_refuses_successful_process(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            spec, value, marker, row = self.fixture(root)
            value['measured_counts']['rapier'] = 1
            module.write(root / 'case.json', value)
            module.summarize_case(row, spec)
            self.assertEqual(row['status'], 'failed')
            self.assertTrue(any('progress counts' in x for x in row['errors']))

    def test_zero_exit_without_completion_cannot_pass(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            spec, value, marker, row = self.fixture(root)
            (root / 'process.log').write_text('SCRIPT ERROR: Failed function returned to idle\n')
            row['diagnostics'] = module.DIAGNOSTIC.findall((root / 'process.log').read_text())
            module.summarize_case(row, spec)
            self.assertEqual(row['status'], 'failed')
            self.assertGreaterEqual(len(row['errors']), 2)

    def test_incomplete_timing_series_cannot_pass(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            spec, value, marker, row = self.fixture(root)
            value['samples']['full_call_ms'] = [1.]
            module.write(root / 'case.json', value)
            module.summarize_case(row, spec)
            self.assertEqual(row['status'], 'failed')

    def test_unreceipted_binary_requires_explicit_development_mode(self):
        with self.assertRaises(ValueError): module.verify_native(Path('.'), {}, None, 'linux', False)
        self.assertFalse(module.verify_native(Path('.'), {}, None, 'linux', True)['verified'])

    def test_receipt_cannot_authorize_omitted_soil_source_or_different_binary(self):
        with tempfile.TemporaryDirectory() as temporary:

            root = Path(temporary)
            binary = root / module.NATIVE['linux']
            binary.parent.mkdir(parents=True)
            binary.write_bytes(b'original-candidate')
            inputs = {'native/src/world.cpp': 'world', 'native/experiments/terramechanics/lab.cpp': 'soil'}
            identity = {'native_inputs': inputs, 'native_sha256': module.sha(binary), 'commit': 'project'}
            receipt = root / 'actor-candidate.json'
            value = {'kind': 'workbench-actor-native-candidate', 'platform': 'linux', 'artifact': module.NATIVE['linux'],
                     'source_inputs': inputs, 'sha256': identity['native_sha256'], 'size': binary.stat().st_size}
            module.write(receipt, value)
            self.assertTrue(module.verify_native(root, identity, receipt, 'linux', False)['verified'])
            value['source_inputs'] = {'native/src/world.cpp': 'world'}
            module.write(receipt, value)
            with self.assertRaises(ValueError): module.verify_native(root, identity, receipt, 'linux', False)
            value['source_inputs'], value['sha256'] = inputs, 'another-binary'
            module.write(receipt, value)
            with self.assertRaises(ValueError): module.verify_native(root, identity, receipt, 'linux', False)

    def test_fixture_difference_and_failed_variant_refuse_pair(self):
        first = {'pair_id': 'pair', 'variant': 'genesis', 'status': 'passed', 'initial_material_sha256': 'first'}
        second = {'pair_id': 'pair', 'variant': 'mechanogenesis', 'status': 'failed', 'initial_material_sha256': 'second'}
        pair = module.pair_results([first, second])[0]
        self.assertFalse(pair['comparable'])
        self.assertEqual(len(pair['reasons']), 2)
        self.assertEqual(pair['stage_changes'], {})

    def test_percentiles_retain_slow_tail(self):
        value = module.distribution([1.] * 98 + [20., 300.])
        self.assertEqual(value['median'], 1.)
        self.assertEqual(value['p95'], 1.)
        self.assertEqual(value['p99'], 20.)
        self.assertEqual(value['max'], 300.)

    def test_deleted_tracked_source_cannot_disappear_from_dirty_inventory(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            for relative in (module.NATIVE['linux'], module.RAPIER['linux']):
                path = root / relative
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(b'candidate')
            removed = 'godot/scripts/deleted.gd'
            generated = root / 'godot/scripts/generated.gd.uid'
            generated.parent.mkdir(parents=True)
            generated.write_text('uid://generated-during-import')
            def fake_git(_root, *args):
                if args[0] in {'ls-files', 'diff'}: return removed
                return 'committed-identity'
            with patch.object(module, 'git', side_effect=fake_git):
                value = module.snapshot(root, 'linux')
            self.assertEqual(value['uncommitted_inputs'], [removed])
            self.assertEqual(value['untracked_inputs'], [])


if __name__ == '__main__':
    unittest.main()
