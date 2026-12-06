"""Closed input population and actual evidence joins for final Draft CI."""
from copy import deepcopy
import hashlib
import json
from pathlib import Path
import tempfile
import unittest

import final_registration_008 as registration


class FinalRegistration(unittest.TestCase):
    def setUp(self):
        self.inputs = {'observations.json': '1' * 64, 'review.json': '2' * 64, 'guard.py': '3' * 64}
        self.request = {**registration.DECLARATIONS, 'evidence_inputs_sha256': self.inputs.copy()}
        self.head = 'a' * 40
        self.environment = {'GITHUB_REPOSITORY': registration.REPOSITORY,
            'GITHUB_REF': registration.BRANCH,
            'GITHUB_WORKFLOW_REF': registration.REPOSITORY + '/' + registration.WORKFLOW + '@' + registration.BRANCH,
            'GITHUB_EVENT_NAME': 'push', 'GITHUB_SHA': self.head}
        self.report = {'source_commit': registration.assembly.SOURCE, 'artifact_sha256': '4' * 64}
        self.raw = json.dumps(self.report).encode()
        self.row = {'id': 'native-materials', 'status': 'passed',
            'executed_source_commit': registration.assembly.SOURCE, 'independent_complete_input_review': True,
            'evidence': [{'path': 'review.json', 'sha256': hashlib.sha256(self.raw).hexdigest()},
                         {'artifact_id': 12, 'run_id': 34, 'sha256': '4' * 64,
                          'url': 'https://github.com/techrote/cybersand/actions/runs/34/artifacts/12'}]}

    def test_complete_input_population_and_route_pass_registration_only(self):
        registration.validate_request(self.request, self.inputs)
        registration.validate_environment(self.environment, self.head)
        registration.executed_evidence([self.row], {'native-materials'}, lambda name: self.raw)

    def test_empty_subset_extra_and_changed_input_refuse(self):
        variants = ({}, {'observations.json': '1' * 64},
                    {**self.inputs, 'unregistered.py': '4' * 64},
                    {**self.inputs, 'guard.py': '0' * 64})
        for inputs in variants:
            with self.subTest(inputs=inputs), self.assertRaises(ValueError):
                registration.validate_request({**self.request, 'evidence_inputs_sha256': inputs}, self.inputs)

    def test_no_count_or_publication_flag_can_demote_mandatory_scope(self):
        for key, value in (('original_requirement_count', 44), ('original_mandatory_requirement_count', 36),
                           ('additional_mandatory_requirement_count', 9),
                           ('nonpublication_mandatory_requirement_count', 45),
                           ('merge_authorized', True), ('runtime_publication_authorized', True),
                           ('runtime_publication_authorized', 0), ('disposition', 'Ready')):
            request = deepcopy(self.request); request[key] = value
            with self.subTest(key=key), self.assertRaisesRegex(ValueError, 'declaration changed'):
                registration.validate_request(request, self.inputs)

    def test_other_branch_workflow_repository_event_and_checkout_refuse(self):
        for key, value in (('GITHUB_REPOSITORY', 'another/repository'),
                           ('GITHUB_REF', 'refs/heads/main'), ('GITHUB_WORKFLOW_REF', 'another/workflow'),
                           ('GITHUB_EVENT_NAME', 'pull_request'), ('GITHUB_SHA', 'b' * 40)):
            environment = dict(self.environment); environment[key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                registration.validate_environment(environment, self.head)

    def test_status_only_or_unreviewed_execution_cannot_register(self):
        for mode in ('no-evidence', 'local-only', 'artifact-only', 'unreviewed', 'wrong-hash', 'wrong-locator'):
            row = deepcopy(self.row)
            if mode == 'no-evidence': row['evidence'] = []
            if mode == 'local-only': row['evidence'].pop()
            if mode == 'artifact-only': row['evidence'].pop(0)
            if mode == 'unreviewed': row['independent_complete_input_review'] = False
            if mode == 'wrong-hash': row['evidence'][1]['sha256'] = '5' * 64
            if mode == 'wrong-locator': row['evidence'][1]['url'] += '0'
            with self.subTest(mode=mode), self.assertRaises(ValueError):
                registration.executed_evidence([row], {'native-materials'}, lambda name: self.raw)

    def test_review_must_contain_actual_source_and_artifact_pair(self):
        for report in ({'source_commit': '0' * 40, 'artifact_sha256': '4' * 64},
                       {'source_commit': registration.assembly.SOURCE, 'artifact_sha256': '0' * 64}):
            raw = json.dumps(report).encode(); row = deepcopy(self.row)
            row['evidence'][0]['sha256'] = hashlib.sha256(raw).hexdigest()
            with self.assertRaisesRegex(ValueError, 'artifact/source pair'):
                registration.executed_evidence([row], {'native-materials'}, lambda name: raw)

    def test_failed_observation_is_retained_and_requires_the_same_raw_join(self):
        row = dict(self.row, status='failed')
        registration.executed_evidence([row], {'native-materials'}, lambda name: self.raw)
        self.assertEqual('failed', row['status'])
        with self.assertRaises(ValueError):
            registration.executed_evidence([dict(row, evidence=[])], {'native-materials'}, lambda name: self.raw)

    def test_local_inputs_refuse_aliases_and_escape(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory); (root / 'review.json').write_bytes(self.raw)
            (root / 'alias.json').symlink_to(root / 'review.json')
            self.assertEqual(self.raw, registration.local_bytes(root, 'review.json'))
            for path in ('../review.json', str(root / 'review.json'), 'alias.json', './review.json'):
                with self.subTest(path=path), self.assertRaises(ValueError): registration.local_bytes(root, path)


if __name__ == '__main__':
    unittest.main()
