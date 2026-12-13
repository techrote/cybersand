#!/usr/bin/env python3
"""Admission controls for the optional consumer campaign, including real process custody."""
import copy
import importlib.util
import json
from pathlib import Path
import sys
import tempfile
import unittest

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location('consumer_qualification', HERE / 'qualify.py')
qualification = importlib.util.module_from_spec(spec)
spec.loader.exec_module(qualification)


class ConsumerQualificationTests(unittest.TestCase):
    def setUp(self):
        self.registry = json.loads((HERE / 'registry.json').read_text())
        self.case = copy.deepcopy(self.registry['cases'][1])
        self.report = {'ok': True, 'failures': [], **self.case['expected']}

    def terminal(self, report=None):
        return self.case['marker'] + ' ' + json.dumps(self.report if report is None else report) + '\n'

    def test_complete_committed_registry_is_bounded_and_unique(self):
        result = qualification.validate_registry(self.registry)
        self.assertEqual(len(result['cases']), 11)
        self.assertEqual(result['disposition'], 'Draft/HOLD')

    def test_empty_or_repeated_registry_cannot_qualify(self):
        for cases in ([], self.registry['cases'] + [self.registry['cases'][0]]):
            changed = copy.deepcopy(self.registry)
            changed['cases'] = cases
            with self.subTest(cases=len(cases)), self.assertRaises(ValueError):
                qualification.validate_registry(changed)

    def test_registry_cannot_redirect_scripts_or_force_a_quit(self):
        for path in ('../outside.gd', 'tests/../../outside.gd', '/tmp/fixture.gd',
                     'tests\\fixture.gd', 'res://tests/fixture.gd', 'tests/./fixture.gd'):
            changed = copy.deepcopy(self.registry)
            changed['cases'][0]['script'] = path
            with self.subTest(path=path), self.assertRaises(ValueError):
                qualification.validate_registry(changed)
        changed = copy.deepcopy(self.registry)
        changed['cases'][0]['arguments'] = ['--quit-after', '1']
        with self.assertRaises(ValueError): qualification.validate_registry(changed)

    def test_expected_gap_is_retained_as_a_gap(self):
        self.assertEqual(qualification.terminal_report(self.terminal(), self.case)['classification'],
                         'EXPECTED_GAP_REPRODUCED')
        changed = dict(self.report, classification='SUPPORTED')
        with self.assertRaises(ValueError): qualification.terminal_report(self.terminal(changed), self.case)

    def test_missing_false_duplicate_and_adverse_terminals_refuse(self):
        values = ['', self.terminal() * 2, self.terminal(dict(self.report, ok=False)),
                  self.terminal(dict(self.report, failures=['actual failure'])),
                  self.case['marker'] + ' {"ok":true,"ok":false,"failures":[]}\n',
                  self.case['marker'] + ' {"ok":true,"failures":[],"value":NaN}\n']
        for text in values:
            with self.subTest(text=text), self.assertRaises(ValueError):
                qualification.terminal_report(text, self.case)

    def test_changed_assertion_population_and_numeric_type_refuse(self):
        for count in (9, 11, 10.0, True):
            with self.subTest(count=count), self.assertRaises(ValueError):
                qualification.terminal_report(self.terminal(dict(self.report, assertions=count)), self.case)

    def test_measured_population_cannot_be_truncated(self):
        case = copy.deepcopy(self.registry['cases'][-1])
        report = {'ok': True, 'failures': [], **case['expected'], 'rows': [{}] * 40}
        marker = case['marker'] + ' '
        qualification.terminal_report(marker + json.dumps(report), case)
        report['rows'].pop()
        with self.assertRaises(ValueError): qualification.terminal_report(marker + json.dumps(report), case)

    def test_ansi_engine_diagnostics_are_retained(self):
        self.assertEqual(qualification.diagnostics('\x1b[31mSCRIPT ERROR: failure\x1b[0m\nWARNING: leaked resource\n'),
                         ['SCRIPT ERROR: failure', 'WARNING: leaked resource'])

    def run_process(self, program, timeout=10):
        directory = tempfile.TemporaryDirectory(prefix='consumer admission controls ')
        self.addCleanup(directory.cleanup)
        output = Path(directory.name)
        unrelated = output / 'unrelated working directory'
        unrelated.mkdir()
        result = qualification.execute_case(self.case, [sys.executable, '-u', '-c', program], output, timeout, unrelated)
        self.assertTrue((output / (self.case['id'] + '.process.json')).is_file())
        self.assertTrue((output / (self.case['id'] + '.log')).is_file())
        return result

    def test_natural_process_and_exact_receipt_pass(self):
        row = self.run_process('print(' + repr(self.terminal()) + ', end="")')
        self.assertEqual(row['status'], 'pass')
        self.assertTrue(row['natural_completion'])

    def test_exit_zero_does_not_hide_adverse_terminal_or_warning(self):
        for text in (self.terminal(dict(self.report, ok=False)), '\x1b[33mWARNING: retained warning\x1b[0m\n' + self.terminal()):
            with self.subTest(text=text):
                row = self.run_process('print(' + repr(text) + ', end="")')
                self.assertEqual(row['returncode'], 0)
                self.assertEqual(row['status'], 'fail')

    def test_affirmative_terminal_cannot_hide_nonzero_exit(self):
        row = self.run_process('import sys; print(' + repr(self.terminal()) + ', end=""); sys.exit(7)')
        self.assertEqual(row['status'], 'fail')
        self.assertFalse(row['natural_completion'])

    def test_affirmative_terminal_cannot_hide_forced_timeout(self):
        row = self.run_process('import time; print(' + repr(self.terminal()) + ', end=""); time.sleep(20)', timeout=0.2)
        self.assertEqual(row['status'], 'fail')
        self.assertTrue(row['timed_out'])
        self.assertTrue(row['joined'])
        self.assertFalse(row['natural_completion'])


if __name__ == '__main__':
    unittest.main()
