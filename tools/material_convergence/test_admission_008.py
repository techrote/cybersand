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


def performance_observation():
    """Synthetic complete contract for admission-join negative controls only."""
    row = passed(subject.PERFORMANCE_SUCCESSOR)
    row['contract_review'] = {
        'protocol': subject.PERFORMANCE_PROTOCOL,
        'original_requirement_outcome': 'FAIL', 'original_process_receipts': 47,
        'original_native_processes': 42, 'original_scale_windows_complete': 25,
        'original_wake_observer_windows_complete': 1, 'original_complete_predecessor_pairs': 6,
        'original_predecessor_rested_windows_complete': 2,
        'original_candidate_executable_evidence_scope': 'producer build and execution receipts; executable bytes not retained',
        'original_candidate_native_budget_seconds': 600, 'original_predecessor_native_budget_seconds': 600,
        'cost_control_source': '19f98ffbfe9d7c3d4678943a64269ac4a0f7d31d',
        'cost_workers': [1, 4], 'cost_full_updates': 49152, 'cost_fixed_cut_before_tick': 32768,
        'cost_matched_recovery_updates': 8193, 'cost_timing_processes': 8, 'cost_witness_processes': 4,
        'literal_quiet_updates_per_witness': 256, 'cost_candidate_native_budget_seconds': 600,
        'cost_predecessor_native_budget_seconds': 600, 'cost_cut_selection': 'registered-fixed-delay',
        'cost_is_observation_derived_protocol_b': False, 'cost_primary_timing_contains_literal_witness': False,
        'cost_all_growth_quiet_and_recovery_intervals_retained': True,
        'same_authored_recipe_and_requested_windows_verified': True,
        'cost_actual_source_binary_and_raw_input_custody_verified': True,
        'same_source_timing_witness_and_worker_semantics_exact': True,
        'all_unfavorable_cost_ratios_retained': True, 'new_predecessor_numeric_threshold': None,
        'other_original_failures_waived': False, 'biology_changed_for_qualification': False,
        'original_fixed_time_refusals': [dict(workers=w, completed_updates=8191, cut_events=0,
            active_blocks_after=16, message='MEGAFLORA_SCALE_FAIL rested cut fixture has not reached sleep') for w in (1, 4)],
        'reported_costs': [dict(workers=w, phases={name: {
            'candidate_over_predecessor_elapsed': 1.4, 'candidate_over_predecessor_p99': 1.2}
            for name in subject.PERFORMANCE_COST_PHASES}) for w in (1, 4)],
    }
    return row


class Complete008Accounting(unittest.TestCase):
    def build(self, observations=(), **kwargs):
        return subject.build(subject.ROOT, SOURCE, observations, **kwargs)

    def test_retains_every_original_identity_and_mandatory_flag(self):
        result = self.build()
        self.assertEqual(45, len(result['requirements']))
        self.assertEqual(37, sum(r['required_for_hosted_admission'] for r in result['requirements']))
        self.assertEqual(10, len(result['additional_requirements']))
        self.assertEqual(47, len(result['blocking_requirements']))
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

    def test_explicit_performance_disposition_preserves_original_failed_job(self):
        old = dict(passed('botanical-original-costs'), status='failed')
        observations = [old, performance_observation(), *[passed(i) for i in subject.SUCCESSORS]]
        result = self.build(observations)
        row = next(r for r in result['requirements'] if r['id'] == old['id'])
        self.assertEqual('failed', row['status'])
        self.assertEqual('satisfied-by-authorized-prospective-performance-contract', row['admission_disposition'])
        self.assertFalse(row['original_workflow_relabelled_as_success'])
        self.assertNotIn(old['id'], result['blocking_requirements'])
        self.assertIn('ordinary-material-tail', result['blocking_requirements'])
        self.assertIn('matched-botanical-forest-8192x1024', result['blocking_requirements'])
        self.assertIsNone(result['prospective_performance_authority']['original_predecessor_ratio_threshold'])

    def test_performance_supplement_does_not_replace_scientific_maturity(self):
        old = dict(passed('botanical-original-costs'), status='failed')
        result = self.build([old, performance_observation()])
        self.assertIn(old['id'], result['blocking_requirements'])
        self.assertIn('original-early-cut-rest-precondition', result['blocking_requirements'])

    def test_missing_or_relabelled_original_cost_execution_refuses(self):
        common = [performance_observation(), *[passed(i) for i in subject.SUCCESSORS]]
        for old in (None, passed('botanical-original-costs'),
                    dict(passed('botanical-original-costs'), status='failed', evidence=[])):
            with self.subTest(old=old), self.assertRaises(ValueError):
                self.build(common + ([] if old is None else [old]))

    def test_unverified_failed_row_cannot_enable_prospective_performance_admission(self):
        common = [performance_observation(), *[passed(i) for i in subject.SUCCESSORS]]
        original = dict(passed('botanical-original-costs'), status='failed')
        for evidence in ([{}], [{'sha256': 'not-a-digest', 'path': 'review.json'}],
                         [{'sha256': 'a' * 64, 'url': 12}],
                         [{'sha256': 'a' * 64, 'path': 'review.json', 'artifact_id': True}],
                         [{'sha256': 'a' * 64, 'path': 'review.json', 'run_id': 0}]):
            with self.subTest(evidence=evidence), self.assertRaises(ValueError):
                self.build(common + [dict(original, evidence=evidence)])
        with self.assertRaisesRegex(ValueError, 'actual final-source original cost failure'):
            self.build(common + [dict(original, independent_complete_input_review=False)])

    def test_cost_population_deadline_witness_or_numeric_waiver_refuses(self):
        mutations = {'original_scale_windows_complete': 24, 'original_complete_predecessor_pairs': 5,
                     'original_predecessor_rested_windows_complete': 1,
                     'cost_candidate_native_budget_seconds': 601, 'cost_full_updates': 49151,
                     'cost_witness_processes': 2, 'literal_quiet_updates_per_witness': 255,
                     'cost_is_observation_derived_protocol_b': True, 'new_predecessor_numeric_threshold': .95,
                     'other_original_failures_waived': True, 'all_unfavorable_cost_ratios_retained': False}
        for key, value in mutations.items():
            row = performance_observation(); row['contract_review'][key] = value
            with self.subTest(key=key), self.assertRaisesRegex(ValueError, 'predicate differs'):
                self.build([row])
        for key in ('original_fixed_time_refusals', 'reported_costs'):
            row = performance_observation(); row['contract_review'][key].pop()
            with self.subTest(key=key), self.assertRaises(ValueError):
                self.build([row])

    def test_publication_hold_remains_mandatory_without_regression_claim(self):
        result = self.build()
        identity = 'final-runtime-lfs-publication'
        row = next(r for r in result['requirements'] if r['id'] == identity)
        self.assertTrue(row['required_for_hosted_admission'])
        self.assertTrue(row['original_mandatory_requirement_remains_unfinished'])
        self.assertFalse(row['implementation_regression_claimed'])
        self.assertIn(identity, result['blocking_requirements'])
        self.assertNotIn(identity, result['current_requested_draft_stage_blocking_requirements'])
        self.assertFalse(result['deferred_runtime_publication']['actual_publication_claimed'])
        self.assertFalse(result['deferred_runtime_publication']['candidate_runtime_evidence_prerequisites_satisfied'])
        self.assertFalse(result['current_requested_draft_stage_requirements_satisfied'])


if __name__ == '__main__':
    unittest.main()
