"""Missing populations and historical refusals cannot disappear in 008."""
from copy import deepcopy
import unittest

import admission_008 as subject

SOURCE = 'cb5faaec72ac93fe2afe8d0c8cda84f3988b829f'
FROZEN = '023fd847a904a1e05d549acd3de6c7178445145a'
DIFFERENT = '382be4d1f4459edb1d66ae48d7010be0e64c6ec6'


def passed(identity, source=SOURCE):
    return {'id': identity, 'status': 'passed', 'reason': 'Independently reviewed complete population.',
            'executed_source_commit': source, 'independent_complete_input_review': True,
            'evidence': [{'url': 'https://github.com/techrote/cybersand/actions/runs/47589316245',
                          'sha256': 'a' * 64}]}


class Complete008Accounting(unittest.TestCase):
    def build(self, observations=(), **kwargs):
        return subject.build(subject.ROOT, SOURCE, observations, **kwargs)

    def test_retains_every_original_identity_and_mandatory_flag(self):
        result = self.build()
        self.assertEqual(45, len(result['requirements']))
        self.assertEqual(37, sum(r['required_for_hosted_admission'] for r in result['requirements']))
        self.assertEqual(9, len(result['additional_requirements']))
        self.assertEqual(46, len(result['blocking_requirements']))
        for row in result['requirements']:
            self.assertEqual(row['historical_requirement'],
                             row['previous_closure_requirement']['historical_requirement'])
            self.assertEqual('incomplete', row['status'])
        self.assertFalse(result['mandatory_requirements_satisfied'])
        self.assertEqual(subject.ADOPTION_007_SHA256,
                         result['retained_megaflora_007_register']['sha256'])

    def test_actual_successors_close_only_prospective_scientific_disposition(self):
        result = self.build([passed(identity, FROZEN) for identity in subject.SUCCESSORS])
        rows = {r['id']: r for r in result['requirements']}
        old = rows['original-early-cut-rest-precondition']
        self.assertEqual('failed', old['status'])
        self.assertEqual('failed', old['historical_requirement']['status'])
        self.assertFalse(old['historical_failure_relabelled'])
        self.assertNotIn(old['id'], result['blocking_requirements'])
        for identity in ('botanical-original-costs', 'matched-botanical-forest-8192x1024',
                         'ordinary-material-tail', 'final-runtime-lfs-publication'):
            self.assertIn(identity, result['blocking_requirements'])
        self.assertFalse(result['mandatory_requirements_satisfied'])

    def test_missing_cross_platform_parity_does_not_close_science(self):
        result = self.build([passed('scientific-successor-a'), passed('scientific-successor-b')])
        self.assertIn('original-early-cut-rest-precondition', result['blocking_requirements'])
        self.assertIn('linux-windows-scientific-parity', result['blocking_requirements'])

    def test_changed_native_inputs_prevent_reuse_of_old_science(self):
        with self.assertRaisesRegex(ValueError, 'affected input changed'):
            self.build([passed('scientific-successor-a', DIFFERENT)])

    def test_reused_execution_is_explicit_and_input_bound(self):
        result = self.build([passed('scientific-successor-a', FROZEN)])
        row = next(r for r in result['additional_requirements'] if r['id'] == 'scientific-successor-a')
        self.assertEqual(FROZEN, row['executed_source_commit'])
        self.assertEqual(SOURCE, row['evaluated_source_commit'])
        self.assertEqual(set(subject.SCIENCE_PATHS), set(row['source_binding']['git_input_identities']))
        self.assertFalse(row['source_binding']['execution_relabelled'])

    def test_arbitrary_old_application_pass_cannot_transfer(self):
        with self.assertRaisesRegex(ValueError, 'cannot inherit'):
            self.build([passed('portable-windows-producer', FROZEN)])

    def test_missing_evidence_unknown_identity_duplicate_and_demotion_refuse(self):
        row = passed('ordinary-material-tail')
        cases = [[dict(row, evidence=[])], [dict(row, id='invented-gate')],
                 [row, deepcopy(row)], [dict(row, required_for_hosted_admission=False)],
                 [dict(row, status='green')], [dict(row, executed_source_commit=None)]]
        for value in cases:
            with self.subTest(value=value), self.assertRaises(ValueError):
                self.build(value)

    def test_modified_original_snapshot_refuses(self):
        original = subject.read_tracked(subject.ROOT,
            'docs/audits/material-renaissance-admission-closure-003/historical-admission-register.json')
        with self.assertRaisesRegex(ValueError, 'historical register bytes changed'):
            self.build(historical_bytes=original + b' ')

    def test_original_fixed_time_failure_cannot_be_reported_as_pass(self):
        with self.assertRaisesRegex(ValueError, 'cannot be relabelled'):
            self.build([passed('original-early-cut-rest-precondition')])

    def test_modified_007_register_refuses(self):
        with self.assertRaisesRegex(ValueError, '007 admission register bytes changed'):
            self.build(adoption_bytes=b'{}')

    def test_reciprocal_runtime_consumers_are_explicit_and_mandatory(self):
        result = self.build()
        row = next(r for r in result['additional_requirements']
                   if r['id'] == 'source-dependent-reciprocal-consumers')
        self.assertTrue(row['required_for_hosted_admission'])
        self.assertIn(row['id'], result['blocking_requirements'])


if __name__ == '__main__':
    unittest.main()
