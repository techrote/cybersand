"""Reject misleading terminal and producer identities in corrective delivery."""
import json
import os
import unittest
from unittest.mock import patch

import qualify


class QualificationBoundaries(unittest.TestCase):
    def test_m5_observation_is_not_qualified_correction(self):
        marker = 'OWNER_PLAYTHROUGH_M5_RESULT'
        valid = {'completed_without_hold': True, 'qualification': {'status': 'PASS', 'passed': True, 'failures': []}}
        self.assertTrue(qualify.terminal(marker + ' ' + json.dumps(valid), marker, 0)['qualification']['passed'])
        for value in [{'completed_without_hold': True, 'qualification': {'status': 'OBSERVATION_ONLY', 'passed': False}},
                      {'completed_without_hold': False, 'qualification': valid['qualification']},
                      {'completed_without_hold': True, 'qualification': {'status': 'FAIL', 'passed': False, 'failures': ['load did not fall']}}]:
            with self.subTest(value=value), self.assertRaises(ValueError):
                qualify.terminal(marker + ' ' + json.dumps(value), marker, 0)

    def test_terminal_requires_complete_single_success(self):
        valid = 'CASE ' + json.dumps({'checks': 208, 'failures': [], 'ok': True})
        self.assertEqual(qualify.terminal(valid, 'CASE', 208)['checks'], 208)
        for text in ['', valid + '\n' + valid,
                     'CASE ' + json.dumps({'checks': 207, 'failures': [], 'ok': True}),
                     'CASE ' + json.dumps({'checks': 208, 'failures': [], 'ok': False}),
                     'CASE ' + json.dumps({'checks': 208, 'failures': [], 'passed': False}),
                     'CASE ' + json.dumps({'checks': 208, 'failures': ['actual failed claim'], 'ok': True})]:
            with self.subTest(text=text), self.assertRaises(ValueError):
                qualify.terminal(text, 'CASE', 208)

    def test_producer_preserves_corrective_identity(self):
        c = qualify.c
        branch = 'refs/heads/' + c.OWNER_BRANCH
        values = {'GITHUB_REPOSITORY': 'techrote/cybersand', 'GITHUB_REF': branch,
                  'GITHUB_WORKFLOW_REF': 'techrote/cybersand/' + c.OWNER_WORKFLOW + '@' + branch,
                  'GITHUB_EVENT_NAME': 'push', 'GITHUB_RUN_ID': '123', 'GITHUB_RUN_ATTEMPT': '1'}
        with patch.dict(os.environ, values, clear=True):
            result = c.context()
            self.assertEqual(result['branch'], c.OWNER_BRANCH)
            self.assertEqual(result['workflow'], c.OWNER_WORKFLOW)
        for key, wrong in [('GITHUB_REF', 'refs/heads/main'),
                           ('GITHUB_WORKFLOW_REF', 'techrote/cybersand/' + c.WORKFLOW + '@' + branch),
                           ('GITHUB_REPOSITORY', 'another/repository'), ('GITHUB_EVENT_NAME', 'pull_request')]:
            with self.subTest(key=key), patch.dict(os.environ, {**values, key: wrong}, clear=True), self.assertRaises(ValueError):
                c.context()


if __name__ == '__main__':
    unittest.main()
