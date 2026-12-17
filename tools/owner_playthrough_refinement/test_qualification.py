"""Reject misleading terminal and producer identities in corrective delivery."""
import json
import os
import re
from pathlib import Path
import tempfile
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
        for name, event in ((name, event) for name in c.OWNER_BRANCHES
                            for event in ('push', 'workflow_dispatch')):
            branch = 'refs/heads/' + name
            values = {'GITHUB_REPOSITORY': 'techrote/cybersand', 'GITHUB_REF': branch,
                      'GITHUB_WORKFLOW_REF': 'techrote/cybersand/' + c.OWNER_WORKFLOW + '@' + branch,
                      'GITHUB_EVENT_NAME': event, 'GITHUB_RUN_ID': '123', 'GITHUB_RUN_ATTEMPT': '1'}
            if name in c.OWNER_MANUAL_BRANCHES and event != 'workflow_dispatch':
                with self.subTest(branch=name, event=event), patch.dict(os.environ, values, clear=True), self.assertRaisesRegex(ValueError, 'manual dispatch'):
                    c.context()
                continue
            with self.subTest(branch=name), patch.dict(os.environ, values, clear=True):
                result = c.context()
                self.assertEqual(result['branch'], name)
                self.assertEqual(result['workflow'], c.OWNER_WORKFLOW)
            for key, wrong in [('GITHUB_REF', 'refs/heads/main'),
                               ('GITHUB_REF', 'refs/heads/codex/admit-refinement-other'),
                               ('GITHUB_WORKFLOW_REF', 'techrote/cybersand/' + c.WORKFLOW + '@' + branch),
                               ('GITHUB_WORKFLOW_REF', 'techrote/cybersand/' + c.OWNER_WORKFLOW + '@refs/heads/main'),
                               ('GITHUB_REPOSITORY', 'another/repository'), ('GITHUB_EVENT_NAME', 'pull_request'),
                               ('GITHUB_RUN_ID', ''), ('GITHUB_RUN_ATTEMPT', '0')]:
                with self.subTest(branch=name, key=key, wrong=wrong), patch.dict(os.environ, {**values, key: wrong}, clear=True), self.assertRaises(ValueError):
                    c.context()

    def test_integrated_corrective_request_requires_fresh_build(self):
        c = qualify.c
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            path = root / c.OWNER_REQUEST
            path.parent.mkdir()
            record = {'schema': 1, 'mission': 'OWNER-PLAYTHROUGH-REFINEMENT-001', 'mode': 'build'}
            for branch in c.OWNER_BRANCHES:
                values = {'GITHUB_REF': 'refs/heads/' + branch}
                path.write_text(json.dumps(record), encoding='utf-8')
                with self.subTest(branch=branch), patch.dict(os.environ, values, clear=True):
                    self.assertEqual(c.request(root), record)
                    for mode in ('reuse', 'disabled'):
                        path.write_text(json.dumps({**record, 'mode': mode}), encoding='utf-8')
                        with self.subTest(mode=mode), self.assertRaisesRegex(ValueError, 'fresh pinned producer'):
                            c.request(root)
                    path.write_text(json.dumps({**record, 'mission': 'CUMULATIVE-DEVELOPMENT-BASELINE-010A'}), encoding='utf-8')
                    with self.assertRaisesRegex(ValueError, 'Invalid development-baseline request'):
                        c.request(root)

    def test_actual_workflow_guards_preserve_original_and_manual_only_routes(self):
        c = qualify.c
        text = (c.ROOT / c.OWNER_WORKFLOW).read_text(encoding='utf-8')
        guards = re.findall(r'^    if: >-\n((?:      .*\n)+)', text, re.M)
        self.assertEqual(len(guards), 5)
        self.assertIn('branches: [renaissance/owner-playthrough-refinement-001]', text)
        for expression in guards:
            expression = ' '.join(expression.split()).replace('&&', ' and ').replace('||', ' or ')
            for key, value in [('github.repository', 'repository'), ('github.ref', 'ref'), ('github.event_name', 'event')]:
                expression = expression.replace(key, value)
            code = compile(expression, '<owner-refinement guard>', 'eval')
            for repository in ('techrote/cybersand', 'other/fork'):
                for branch in (*c.OWNER_BRANCHES, 'main', 'codex/admit-web-other', 'codex/admit-wave-other', 'codex/admit-assists-other', 'codex/admit-drain-other', 'codex/admit-tracks-other', 'codex/admit-split-other', 'codex/admit-tower-other', 'codex/recover-air-other', 'codex/m5-loaded-support-other', 'codex/m5-tower-tie-other', 'codex/workbench-sky-hud-other', 'codex/boat-driver-phase-other', 'codex/grey-area-recovery-other', 'codex/m5-debris-sleep-other', 'codex/m5-exact-settle-other', 'codex/track-coupling-004-other', 'codex/harbour-controls-004-other', 'codex/m5-awake-dependencies-other', 'codex/m5-sleep-load-001-other', 'codex/m5-lever-holds-001-other'):
                    for event in ('push', 'workflow_dispatch', 'pull_request'):
                        values = dict(repository=repository, ref='refs/heads/' + branch, event=event)
                        expected = repository == 'techrote/cybersand' and (
                            (branch in (c.OWNER_BRANCH, 'codex/admit-refinement') and event in ('push', 'workflow_dispatch'))
                            or (branch in c.OWNER_MANUAL_BRANCHES and event == 'workflow_dispatch'))
                        with self.subTest(**values):
                            self.assertEqual(bool(eval(code, {'__builtins__': {}}, values)), expected)


if __name__ == '__main__':
    unittest.main()
