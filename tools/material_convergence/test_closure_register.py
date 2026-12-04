"""Original admission failures cannot disappear or acquire another source's pass."""
from copy import deepcopy
import json
import unittest
import admission
import closure_register as subject


class Closure(unittest.TestCase):
    def setUp(self):
        self.raw = subject.HISTORICAL_PATH.read_bytes()
        self.history = json.loads(self.raw)
        self.source = 'b' * 40
        self.current = admission.build_register(self.source, [])

    def finding(self, **changes):
        result = {'id': 'ordinary-material-tail', 'status': 'failed', 'source_commit': self.source,
                  'required_for_hosted_admission': True, 'reason': 'Actual original limit remains held',
                  'evidence': ['immutable/source-bound/receipt.json']}
        result.update(changes)
        return result

    def test_preserves_every_original_record_without_transferring_passes(self):
        result = subject.build(self.raw, self.current)
        self.assertEqual(45, result['requirement_count'])
        self.assertEqual(self.history['requirements'], [r['historical_requirement'] for r in result['requirements']])
        self.assertEqual({'incomplete': 45}, result['status_counts'])
        self.assertFalse(result['automatic_promotion_authorized'])
        self.assertFalse(result['mandatory_requirements_passed'])
        self.assertTrue(set(self.history['blocking_requirements']).issubset(result['blocking_requirements']))

    def test_history_bytes_and_omitted_execution_gates_are_refused(self):
        with self.assertRaises(ValueError): subject.build(self.raw + b' ', self.current)
        changed = deepcopy(self.current)
        changed['requirements'].pop()
        with self.assertRaises(ValueError): subject.build(self.raw, changed)

    def test_stale_optional_waived_and_evidenceless_findings_are_refused(self):
        for change in ({'source_commit': subject.HISTORICAL_SOURCE}, {'required_for_hosted_admission': False},
                       {'status': 'waived'}, {'evidence': []}):
            with self.subTest(change=change), self.assertRaises(ValueError):
                subject.build(self.raw, self.current, [self.finding(**change)])

    def test_duplicate_current_identity_is_refused(self):
        finding = self.finding(id='registration')
        with self.assertRaises(ValueError): subject.build(self.raw, self.current, [finding])
        with self.assertRaises(ValueError): subject.build(self.raw, self.current, [self.finding()] * 2)

    def test_current_pass_retains_original_failure(self):
        result = subject.build(self.raw, self.current, [self.finding(status='passed', reason='Actual successor receipt')])
        row = next(r for r in result['requirements'] if r['id'] == 'ordinary-material-tail')
        self.assertEqual('passed', row['status'])
        self.assertEqual('failed', row['historical_requirement']['status'])
        self.assertEqual(subject.HISTORICAL_SOURCE, row['historical_source_commit'])
        self.assertNotIn(row['id'], result['blocking_requirements'])

    def test_stale_or_conflicting_selected_observation_is_refused(self):
        for observation in ({'source_commit': subject.HISTORICAL_SOURCE, 'status': 'passed'},
                            {'source_commit': self.source, 'status': 'failed'}):
            changed = deepcopy(self.current)
            changed['requirements'][0].update(status='passed', selected_observation=observation)
            with self.assertRaises(ValueError): subject.build(self.raw, changed)


if __name__ == '__main__': unittest.main()
