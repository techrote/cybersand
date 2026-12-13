"""An authorized complete observation cannot erase its original failed job."""
from copy import deepcopy
import unittest

import admission
from test_publication import snapshot, SOURCE


IDENTITY = 'matched-botanical-forest-8192x1024'


class ExtendedObservationAccounting(unittest.TestCase):
    def fixture(self, original_status='failure'):
        value = snapshot(admission)
        job = next(j for j in value['jobs']['jobs'] if j['name'] == 'Matched ABBA botanical-forest-8192x1024')
        job['conclusion'] = original_status
        job['steps'][0]['conclusion'] = original_status
        before = admission.build_register(SOURCE, [value])
        row = next(r for r in before['requirements'] if r['id'] == IDENTITY)
        artifact = next(a for a in value['artifacts']['artifacts']
                        if a['name'].startswith(admission.PREFIX + IDENTITY + '-'))
        receipt = {'status': 'passed', 'source_commit': SOURCE, 'current': {
            'original_observation': deepcopy(row['selected_observation']),
            'original_artifact': deepcopy(artifact)}}
        return value, before, receipt

    def test_original_failed_requirement_is_retained_verbatim(self):
        value, before, receipt = self.fixture()
        after = admission.build_register(SOURCE, [value], extended_forest=receipt)
        original = {row['id']: row for row in before['requirements']}
        current = {row['id']: row for row in after['requirements']}
        self.assertEqual('failed', original[IDENTITY]['status'])
        self.assertEqual('passed', current[IDENTITY]['status'])
        self.assertEqual(original[IDENTITY], current[IDENTITY]['original_execution_requirement'])
        observed = current[IDENTITY]['selected_observation']
        self.assertEqual(original[IDENTITY]['selected_observation'], observed['original_job_observation'])
        self.assertEqual('authorized-extended-predecessor-composite', observed['observation_kind'])
        self.assertTrue(current[IDENTITY]['required_for_hosted_admission'])
        for identity in original.keys() - {IDENTITY}:
            self.assertEqual(original[identity], current[identity])

    def test_failed_joint_population_blocks_even_when_current_original_job_passes(self):
        value, before, receipt = self.fixture('success')
        receipt['status'] = 'failed'
        receipt['reason'] = 'Retained candidate exceeded its original budget.'
        after = admission.build_register(SOURCE, [value], extended_forest=receipt)
        row = next(r for r in after['requirements'] if r['id'] == IDENTITY)
        self.assertEqual('passed', row['original_execution_requirement']['status'])
        self.assertEqual('failed', row['status'])
        self.assertIn(IDENTITY, after['blocking_requirements'])

    def test_wrong_source_attempt_job_or_artifact_refuses(self):
        value, _, receipt = self.fixture()
        for field, replacement in (('source_commit', 'b' * 40), ('run_id', 999),
                                    ('run_attempt', 99), ('job_id', 99), ('status', 'passed')):
            changed = deepcopy(receipt)
            changed['current']['original_observation'][field] = replacement
            with self.subTest(field=field), self.assertRaises(ValueError):
                admission.build_register(SOURCE, [value], extended_forest=changed)
        for field, replacement in (('expired', True), ('size_in_bytes', True), ('digest', 'missing'),
                                    ('name', 'another-source'), ('workflow_run', {'id': 999, 'head_sha': SOURCE})):
            changed = deepcopy(receipt)
            changed['current']['original_artifact'][field] = replacement
            with self.subTest(field=field), self.assertRaises(ValueError):
                admission.build_register(SOURCE, [value], extended_forest=changed)

    def test_missing_or_invalid_evidence_never_supplies_a_pass(self):
        result = admission.build_register(SOURCE, [], extended_forest={
            'source_commit': SOURCE, 'status': 'invalid', 'reason': 'Original archive unavailable.'})
        row = next(r for r in result['requirements'] if r['id'] == IDENTITY)
        self.assertEqual('incomplete', row['original_execution_requirement']['status'])
        self.assertEqual('invalid', row['status'])
        self.assertIn(IDENTITY, result['blocking_requirements'])
        with self.assertRaises(ValueError):
            admission.build_register(SOURCE, [], extended_forest={'source_commit': SOURCE, 'status': 'passed'})


if __name__ == '__main__':
    unittest.main()
