"""Original failures cannot disappear behind supplementary success."""
from copy import deepcopy
import json
import unittest

import admission
import performance_closure_register as subject

SOURCE = 'a' * 40


class CompleteAdmissionAccounting(unittest.TestCase):
    def current(self):
        return admission.build_register(SOURCE, [])

    def build(self, current=None, findings=None, runtimes=None, previous=None):
        return subject.build(subject.closure_register.HISTORICAL_PATH.read_bytes(),
                             previous if previous is not None else subject.PREVIOUS.read_bytes(),
                             current or self.current(), findings, runtimes)

    def test_every_original_and_previous_verdict_is_retained(self):
        result = self.build()
        previous = json.loads(subject.PREVIOUS.read_bytes())
        rows = {row['id']: row for row in result['requirements']}
        self.assertEqual(45, len(rows))
        self.assertTrue(subject.BLOCKERS.issubset(result['blocking_requirements']))
        for old in previous['requirements']:
            row = rows[old['id']]
            self.assertEqual(old, row['previous_closure_requirement'])
            self.assertEqual(old['historical_requirement'], row['historical_requirement'])
            self.assertEqual(SOURCE, row['current_implementation_source'])
        self.assertFalse(result['mandatory_requirements_passed'])
        self.assertFalse(result['acceptance_contract_replacement_authorized'])

    def test_extended_control_authority_does_not_waive_candidate_or_missing_evidence(self):
        result = self.build()
        rows = {row['id']: row for row in result['requirements']}
        forest = rows['matched-botanical-forest-8192x1024']
        self.assertFalse(forest['owner_scientific_adjudication_required'])
        self.assertIn(forest['id'], result['blocking_requirements'])
        self.assertEqual('incomplete', forest['final_admission_outcome'])
        authority = result['authorized_extended_predecessor_observation']
        self.assertEqual(forest['id'], authority['requirement'])
        self.assertFalse(authority['original_outcomes_rewritten'])
        self.assertIn('600-native-second', authority['scope'])

    def test_successor_protocol_pass_never_replaces_an_original_failure(self):
        result = self.build(findings=[{'id': 'matched-postdamage-supplement', 'source_commit': SOURCE,
            'executed_source_commit': SOURCE, 'status': 'passed', 'required_for_hosted_admission': False,
            'reason': 'Supplementary full-horizon literal observer completed.', 'evidence': ['immutable-receipt.json']}])
        rows = {row['id']: row for row in result['requirements']}
        self.assertEqual('passed', rows['matched-postdamage-supplement']['final_admission_outcome'])
        self.assertEqual('incomplete', rows['original-early-cut-rest-precondition']['final_admission_outcome'])
        self.assertTrue(rows['original-early-cut-rest-precondition']['owner_scientific_adjudication_required'])
        self.assertFalse(result['mandatory_requirements_passed'])

    def test_mutated_history_demoted_requirement_and_stale_execution_refuse(self):
        with self.assertRaises(ValueError): self.build(previous=subject.PREVIOUS.read_bytes() + b' ')
        for key in ('source_commit', 'executed_source_commit'):
            finding = {'id': 'ordinary-material-tail', 'source_commit': SOURCE, 'executed_source_commit': SOURCE,
                'status': 'passed', 'required_for_hosted_admission': True,
                'reason': 'Declared current-source execution.', 'evidence': ['receipt.json']}
            finding[key] = 'b' * 40
            with self.subTest(key=key), self.assertRaises(ValueError): self.build(findings=[finding])
        finding = {'id': 'ordinary-material-tail', 'source_commit': SOURCE, 'status': 'passed',
            'required_for_hosted_admission': False, 'reason': 'Cannot demote.', 'evidence': ['receipt.json']}
        with self.assertRaises(ValueError): self.build(findings=[finding])

    def test_runtime_identity_requires_actual_source_bound_binary_evidence(self):
        row = {'platform': 'windows', 'source_commit': SOURCE, 'sha256': 'c' * 64,
               'manifest_sha256': 'd' * 64, 'bytes': 7030272, 'status': 'built-candidate',
               'evidence': ['authenticated-candidate-manifest.json']}
        self.assertEqual({'windows': row}, self.build(runtimes={'windows': row})['runtime_identities'])
        for key, value in (('source_commit', 'e' * 40), ('sha256', 'c' * 40), ('bytes', True),
                           ('status', 'inherited'), ('evidence', [])):
            changed = deepcopy(row); changed[key] = value
            with self.subTest(key=key), self.assertRaises(ValueError): self.build(runtimes={'windows': changed})


if __name__ == '__main__': unittest.main()
