import importlib.util
import json
from pathlib import Path
import sys
import tempfile
import unittest

TOOLS = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(TOOLS))
spec = importlib.util.spec_from_file_location('browser_timeout_custody', TOOLS / 'web_browser_smoke.py')
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


class BrowserTimeoutCustodyTests(unittest.TestCase):
    def test_partial_checks_and_source_identity_survive_terminal_timeout(self):
        with tempfile.TemporaryDirectory() as temporary:
            output = Path(temporary)
            original = {'status': 'running', 'build_info': {'source_commit': 'a' * 40},
                        'checks': [{'name': 'first-real-check', 'ok': True}]}
            (output / 'report.json').write_text(json.dumps(original), encoding='utf-8')
            module.record_browser_timeout(output, 960)
            report = json.loads((output / 'report.json').read_text(encoding='utf-8'))
            self.assertEqual(report['status'], 'failed')
            self.assertEqual(report['checks'], original['checks'])
            self.assertEqual(report['build_info'], original['build_info'])
            self.assertEqual(report['supervisor_timeout']['timeout_seconds'], 960)
            self.assertIn('supervisor deadline', report['failure'])

    def test_original_failure_is_preserved_and_missing_report_is_not_a_pass(self):
        with tempfile.TemporaryDirectory() as temporary:
            output = Path(temporary)
            module.record_browser_timeout(output, 960)
            report = json.loads((output / 'report.json').read_text(encoding='utf-8'))
            self.assertEqual(report['status'], 'failed')
            self.assertNotIn('checks', report)
            report['failure'] = 'original input timeout'
            (output / 'report.json').write_text(json.dumps(report), encoding='utf-8')
            module.record_browser_timeout(output, 960)
            self.assertEqual(json.loads((output / 'report.json').read_text(encoding='utf-8'))['failure'],
                             'original input timeout')

    def test_unhandled_process_exit_retains_raw_partial_report_and_zero_exit_does_not_change_it(self):
        with tempfile.TemporaryDirectory() as temporary:
            output = Path(temporary)
            original = {'status': 'running', 'checks': [{'name': 'workload-check-31', 'ok': True}],
                        'build_info': {'source_commit': 'a' * 40}}
            raw = json.dumps(original).encode('utf-8')
            (output / 'report.json').write_bytes(raw)
            module.record_browser_exit(output, 0)
            self.assertEqual((output / 'report.json').read_bytes(), raw)
            module.record_browser_exit(output, 1)
            report = json.loads((output / 'report.json').read_text(encoding='utf-8'))
            self.assertEqual(report['status'], 'failed')
            self.assertEqual(report['process_failure']['exit_code'], 1)
            self.assertEqual(report['checks'], original['checks'])
            self.assertEqual(report['build_info'], original['build_info'])
            self.assertEqual((output / 'report-before-process-exit.json').read_bytes(), raw)

    def test_incomplete_json_is_retained_without_inventing_checks_or_identity(self):
        with tempfile.TemporaryDirectory() as temporary:
            output = Path(temporary)
            raw = b'{"status":"running","checks":['
            (output / 'report.json').write_bytes(raw)
            module.record_browser_exit(output, -9)
            report = json.loads((output / 'report.json').read_text(encoding='utf-8'))
            self.assertEqual(report['status'], 'failed')
            self.assertTrue(report['original_report_unreadable'])
            self.assertNotIn('checks', report)
            self.assertNotIn('build_info', report)
            self.assertEqual((output / 'report-before-process-exit.json').read_bytes(), raw)


if __name__ == '__main__':
    unittest.main()
