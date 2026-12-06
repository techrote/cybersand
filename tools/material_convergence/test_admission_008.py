"""Missing populations and historical refusals cannot disappear in 008."""
from copy import deepcopy
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import admission_008 as subject
import test_assemble_admission_008 as portable_fixture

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


def forest_observation():
    """Synthetic control-censoring fixture for negative admission controls."""
    row = dict(passed(subject.FOREST_REQUIREMENT), status='failed')
    row['evidence'] = [dict(url='https://github.com/techrote/cybersand/actions/artifacts/' + str(i),
                            artifact_id=i, sha256='a' * 64) for i in range(1, 6)]
    order = ['control', 'candidate', 'candidate', 'control']
    original = [dict(workers=w, sequence=i, role=role, native_seconds=600.01 if role == 'control' else 120,
                     completed_updates=20000 if role == 'control' else 32768,
                     process_returncode=2 if role == 'control' else 0, timed_out=False,
                     censored=role == 'control', censoring_reason='native-budget-exhausted' if role == 'control' else None)
                for w in (1, 2, 4, 6) for i, role in enumerate(order)]
    extended = [dict(workers=w, artifact_id=artifact, hardware={'cpu_model': 'synthetic host'},
                     windows=[dict(sequence=i, role=role, native_seconds=900 if role == 'control' else 120,
                                   completed_updates=32768, censored=False, process_returncode=0, timed_out=False)
                              for i, role in enumerate(order)],
                     reported_costs={phase: dict(candidate_over_control_elapsed=120 / 900 if phase == 'full' else 1.2,
                                                candidate_over_control_p99=1.3)
                                     for phase in ('full', 'active', 'rest')})
                for w, artifact in zip((1, 2, 4, 6), range(2, 6))]
    row['extended_control_contract_review'] = {
        'protocol': subject.FOREST_PROTOCOL, 'candidate_source': SOURCE,
        'control_source': '867b31fcb3bee9a7b092e74641e30053fe1bb27a',
        'original_requirement_outcome': 'FAIL', 'case': 'botanical-forest-8192x1024',
        'width': 8192, 'height': 1024, 'planned_updates': 32768, 'workers': [1, 2, 4, 6],
        'original_native_budget_seconds': 600, 'extended_control_native_budget_seconds': 3600,
        'candidate_native_deadline_seconds': 600, 'original_native_processes': 16,
        'extended_native_processes': 16, 'same_host_within_each_extended_abba': True,
        'all_actual_source_controller_and_raw_inputs_authenticated': True,
        'original_binary_evidence_scope': 'producer build and execution receipts; executable bytes not retained',
        'extended_actual_binary_bytes_authenticated': True,
        'complete_semantics_recipe_census_events_and_state_equal': True,
        'original_candidate_and_control_prefixes_linked_to_extended_signatures': True,
        'original_censored_durations_used_as_completed_runtimes': False,
        'original_600_second_control_results_replaced': False,
        'frozen_extended_reader_owner_adjudication_required': True,
        'all_host_provenance_and_unfavorable_ratios_retained': True,
        'native_timer_or_biology_changed': False, 'new_relative_speedup_threshold': None,
        'other_original_failures_waived': False, 'original_artifact_id': 1,
        'original_windows': original, 'extended_groups': extended,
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


    def test_extended_all_worker_control_composite_keeps_original_failed(self):
        result = self.build([forest_observation()])
        row = next(r for r in result['requirements'] if r['id'] == subject.FOREST_REQUIREMENT)
        self.assertEqual('failed', row['status'])
        self.assertEqual('satisfied-by-authorized-extended-control-composite', row['admission_disposition'])
        self.assertFalse(row['original_workflow_relabelled_as_success'])
        self.assertNotIn(row['id'], result['blocking_requirements'])
        self.assertIn('ordinary-material-tail', result['blocking_requirements'])
        self.assertEqual(45, result['original_requirement_count'])
        self.assertEqual(37, result['original_mandatory_requirement_count'])
        self.assertEqual(10, result['additional_mandatory_requirement_count'])

    def test_extended_control_omission_relabel_or_unauthenticated_artifact_refuses(self):
        for mutation in ('missing-six', 'original-short', 'missing-artifact', 'relabelled', 'unreviewed', 'wrong-source',
                         'invented-original-binary-custody', 'missing-extended-binary-custody',
                         'boolean-worker', 'boolean-group-worker', 'boolean-original-worker', 'boolean-sequence'):
            row = forest_observation(); contract = row['extended_control_contract_review']
            if mutation == 'missing-six': contract['extended_groups'].pop()
            if mutation == 'original-short': contract['original_windows'].pop()
            if mutation == 'missing-artifact': row['evidence'].pop()
            if mutation == 'relabelled': row['status'] = 'passed'
            if mutation == 'unreviewed': row['independent_complete_input_review'] = False
            if mutation == 'wrong-source': contract['candidate_source'] = FROZEN
            if mutation == 'invented-original-binary-custody': contract['original_binary_evidence_scope'] = 'actual executable bytes rehashed'
            if mutation == 'missing-extended-binary-custody': contract['extended_actual_binary_bytes_authenticated'] = False
            if mutation == 'boolean-worker': contract['workers'][0] = True
            if mutation == 'boolean-group-worker': contract['extended_groups'][0]['workers'] = True
            if mutation == 'boolean-original-worker': contract['original_windows'][0]['workers'] = True
            if mutation == 'boolean-sequence': contract['extended_groups'][0]['windows'][0]['sequence'] = False
            with self.subTest(mutation=mutation), self.assertRaises(ValueError): self.build([row])


    def test_extended_control_cannot_rescue_candidate_deadline_or_failed_native_process(self):
        for mutation in ('original-candidate-late', 'extended-candidate-late', 'extended-control-late',
                         'native-failure', 'wall-timeout', 'incomplete-extended', 'ratio-changed',
                         'control-censoring-as-complete', 'invented-relative-gate'):
            row = forest_observation(); contract = row['extended_control_contract_review']
            if mutation == 'original-candidate-late': contract['original_windows'][1]['native_seconds'] = 601
            if mutation == 'extended-candidate-late': contract['extended_groups'][0]['windows'][1]['native_seconds'] = 601
            if mutation == 'extended-control-late': contract['extended_groups'][0]['windows'][0]['native_seconds'] = 3601
            if mutation == 'native-failure': contract['original_windows'][0]['process_returncode'] = 1
            if mutation == 'wall-timeout': contract['original_windows'][0]['timed_out'] = True
            if mutation == 'incomplete-extended': contract['extended_groups'][0]['windows'][0]['completed_updates'] = 32767
            if mutation == 'ratio-changed': contract['extended_groups'][0]['reported_costs']['full']['candidate_over_control_elapsed'] = 1
            if mutation == 'control-censoring-as-complete': contract['original_censored_durations_used_as_completed_runtimes'] = True
            if mutation == 'invented-relative-gate': contract['new_relative_speedup_threshold'] = .95
            with self.subTest(mutation=mutation), self.assertRaises(ValueError): self.build([row])


class PresentationSupersetAccounting(unittest.TestCase):
    """Synthetic complete/negative custody contexts; no real graphical credit."""
    def setUp(self):
        self.transport = portable_fixture.SelectedPortableCustody()
        self.transport.setUp()
        t = self.transport
        for row in (t.producer, t.consumer):
            row['reason'] = 'Synthetic complete portable custody for admission-negative controls only.'
        t.selected['native_sha256'] = subject.GRAPHICAL_NATIVE
        for report in t.reviews.values():
            report['native_sha256'] = subject.GRAPHICAL_NATIVE
        consumer, proof = t.reviews['consumer.json'], t.reviews['proof.json']
        identities = [consumer['source_identity']] + [r['details']['source_identity'] for r in proof['abba']['runs']]
        for identity in identities:
            identity['native_sha256'] = identity['expected_native_sha256'] = subject.GRAPHICAL_NATIVE
        consumer['effective_presentation_environment']['native_sha256'] = subject.GRAPHICAL_NATIVE
        consumer.update(native_backend=True, display='Windows', original_deadline_failures=[], failures=[],
                        verified_frames=[{'synthetic': i} for i in range(16)], scenes=[])
        for scene, (width, height) in subject.GRAPHICAL_SCENES.items():
            target = 4096 if scene.endswith(('redwood-valley', 'redwood-ravine')) else 2048
            deadline = 1200 if target == 4096 else 600
            before = [0] * 198; before[0] = width * height - 1; before[167] = 1
            after = [0] * 198; after[0] = width * height - 2; after[167] = 2
            consumer['scenes'].append({
                'scene': scene, 'original_deadline_seconds': deadline, 'original_deadline_passed': True,
                'timing': {'completed_window': True, 'target_semantic_ticks': target, 'semantic_ticks': target,
                           'elapsed_seconds': 100, 'historical_deadline_seconds': deadline,
                           'historical_deadline_passed': True},
                'cut': {'before_material': 167, 'after_material': 0, 'undo_restored_material': True},
                'authored_reopen': {'request_applied': True, 'request_serial': 1, 'applied_request_serial': 1,
                                   'world_generation': 2, 'native_tick': 0},
                'post_reopen_evolution': {'native_backend': 'CyberNativeCellWorld', 'world_generation': 2,
                    'requested_ticks': 128, 'first_tick': 0, 'last_tick': 128, 'elapsed_seconds': 2,
                    'watchdog_seconds': 120, 'biological_population_changed': True,
                    'exact_live_state_continuation_claimed': False,
                    'counts_before': {'counts': before, 'megaflora_cells': 1},
                    'counts_after': {'counts': after, 'megaflora_cells': 2}}})
        proof['pixels'].update(original_exact_raw_pairs=[{'synthetic': i} for i in range(19)],
                              original_exact_hdr_pairs=[{'synthetic': i} for i in range(7)],
                              lossless_observer_self_test={'ok': True, 'pixels': 10, 'differences': [], 'error': ''})
        proof['abba'].update(original_deadline_seconds=1200, candidate_over_control_elapsed=.9)
        t.seal()
        self.context, _ = t.review()
        self.original = {
            'schema': 'cybersand.megaflora008.source-graphical-review.v1', 'status': 'FAIL-SOURCE-LIVING-GRAPHICAL',
            'source_commit': subject.GRAPHICAL_SOURCE, 'platform': 'windows', 'workflow_run': '47628568126',
            'native_sha256': subject.GRAPHICAL_NATIVE, 'artifact_id': '999', 'artifact_sha256': '6' * 64,
            'archive_member_sha256': {'evidence/app.log': '7' * 64,
                                     'evidence/frames/megaflora-app-readback.json': '8' * 64},
            'lanes': {'frames': {'status': 'FAIL-SOURCE-GRAPHICAL-LANE',
                'original_deadline_failures': ['megaflora006-redwood-valley'],
                'source_identity': deepcopy(consumer['source_identity']), 'log_sha256': '7' * 64,
                'source_assertion_failures': ['ordinary Play evolves 4096 native ticks: megaflora006-redwood-valley'],
                'failed_log_assertions': ['ART_UNDO_CHECK ordinary Play evolves 4096 native ticks: megaflora006-redwood-valley false'],
                'failures': ['Source assertions report failure',
                             'Original graphical deadline failed: megaflora006-redwood-valley']}}}
        self.step = {'source_commit': subject.GRAPHICAL_SOURCE, 'workflow_run': 47628568126,
                     'job_id': 146018856932, 'steps': [{'name': 'Actual native recipe and graphical application qualification',
                                                       'status': 'completed', 'conclusion': 'failure'}]}
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.review_root = Path(self.temporary.name)
        self.failed = dict(passed(subject.GRAPHICAL_REQUIREMENT, subject.GRAPHICAL_SOURCE), status='failed')
        self.failed['evidence'] = [dict(run_id=47628568126, job_id=146018856932, artifact_id=999, run_attempt=1,
            sha256='6' * 64, url='https://github.com/techrote/cybersand/actions/runs/47628568126/artifacts/999')]
        self.failed['presentation_superset_contract_review'] = {'protocol': subject.GRAPHICAL_PROTOCOL}
        for key, path, value in (('original_graphical_review', 'original.json', self.original),
                                 ('original_step_review', 'step.json', self.step)):
            raw = json.dumps(value, sort_keys=True).encode()
            (self.review_root / path).write_bytes(raw)
            reference = {'path': path, 'sha256': hashlib.sha256(raw).hexdigest()}
            self.failed['evidence'].append(reference)
            self.failed['presentation_superset_contract_review'][key] = reference

    def build(self, context, failed=None, producer=None, consumer=None):
        original_reader = subject.pinned_graphical_json
        with patch.object(subject, 'pinned_graphical_json', side_effect=lambda repository, reference, row:
                          original_reader(self.review_root, reference, row)):
            return subject.build(subject.ROOT, subject.GRAPHICAL_SOURCE,
                [failed or self.failed, producer or self.transport.producer, consumer or self.transport.consumer],
                qualified_portable_context=context)

    def test_complete_superset_preserves_the_actual_failed_row_and_all_counts(self):
        result = self.build(self.context)
        row = next(r for r in result['additional_requirements'] if r['id'] == subject.GRAPHICAL_REQUIREMENT)
        self.assertEqual('failed', row['status'])
        self.assertEqual('satisfied-by-qualified-source-matched-presentation-superset', row['admission_disposition'])
        self.assertFalse(row['original_workflow_relabelled_as_success'])
        self.assertFalse(row['default_presentation_policy_pass_claimed'])
        self.assertEqual(self.failed['evidence'], row['evidence'])
        self.assertNotIn(row['id'], result['blocking_requirements'])
        self.assertEqual((45, 37, 10), tuple(result[key] for key in
                         ('original_requirement_count', 'original_mandatory_requirement_count', 'additional_mandatory_requirement_count')))
        self.assertIn('final-runtime-lfs-publication', result['blocking_requirements'])
        self.assertIn('ordinary-material-tail', result['blocking_requirements'])
        self.assertEqual('failed', result['deferred_runtime_publication']['candidate_runtime_evidence_prerequisites'][row['id']])
        self.assertFalse(result['deferred_runtime_publication']['actual_publication_claimed'])

    def test_pending_consumer_or_proof_context_cannot_close_the_failure(self):
        self.assertIn(subject.GRAPHICAL_REQUIREMENT, self.build(None)['blocking_requirements'])
        for key in ('presentation_review', 'consumer_review', 'byte_review'):
            context = deepcopy(self.context)
            context[key]['status'] = 'INCOMPLETE'
            with self.subTest(key=key), self.assertRaisesRegex(ValueError, 'complete portable custody'):
                self.build(context)
        with self.assertRaisesRegex(ValueError, 'both complete source-matched'):
            self.build(self.context, consumer=dict(self.transport.consumer, status='incomplete'))

    def test_original_raw_failure_and_its_exact_artifact_are_mandatory(self):
        failed = deepcopy(self.failed)
        failed['evidence'] = [item for item in failed['evidence'] if item.get('artifact_id') != 999]
        with self.assertRaisesRegex(ValueError, 'actual raw artifact'):
            self.build(self.context, failed=failed)
        failed = deepcopy(self.failed)
        failed['evidence'][0]['job_id'] += 1
        with self.assertRaisesRegex(ValueError, 'actual raw artifact'):
            self.build(self.context, failed=failed)
        (self.review_root / 'original.json').unlink()
        with self.assertRaisesRegex(ValueError, 'raw review is missing'):
            self.build(self.context)

    def test_original_failure_cannot_be_relabelled_as_a_pass(self):
        with self.assertRaisesRegex(ValueError, 'must remain failed'):
            self.build(self.context, failed=dict(self.failed, status='passed'))

    def test_api_only_or_unrelated_original_failure_cannot_be_superseded(self):
        original = deepcopy(self.original)
        for mutation in ('api-only', 'unrelated-assertion', 'script-error', 'missing-raw-hash'):
            value = deepcopy(original)
            if mutation == 'api-only': value['status'] = 'OBSERVED-STEP-FAILURE-RAW-REDUCTION-PENDING'
            if mutation == 'unrelated-assertion': value['lanes']['frames']['source_assertion_failures'].append('wrong native cell law')
            if mutation == 'script-error': value['lanes']['frames']['failures'].append('Actual graphical log contains script or resource errors')
            if mutation == 'missing-raw-hash': value['archive_member_sha256']['evidence/app.log'] = ''
            raw = json.dumps(value, sort_keys=True).encode()
            (self.review_root / 'original.json').write_bytes(raw)
            failed = deepcopy(self.failed)
            for ref in failed['evidence']:
                if ref.get('path') == 'original.json': ref['sha256'] = hashlib.sha256(raw).hexdigest()
            failed['presentation_superset_contract_review']['original_graphical_review']['sha256'] = hashlib.sha256(raw).hexdigest()
            with self.subTest(mutation=mutation), self.assertRaises(ValueError):
                self.build(self.context, failed=failed)

    def test_wrong_source_runtime_archive_policy_and_review_pin_refuse(self):
        for mutation in ('source', 'runtime', 'archive', 'manifest', 'policy', 'review-pin'):
            context = deepcopy(self.context)
            if mutation == 'source': context['consumer_review']['source_commit'] = FROZEN
            if mutation == 'runtime': context['consumer_review']['native_sha256'] = '0' * 64
            if mutation == 'archive': context['consumer_review']['package_identity']['archive_sha256'] = '0' * 64
            if mutation == 'manifest': context['selected']['manifest_sha256'] = '0' * 64
            if mutation == 'policy': context['selected']['presentation_policy'] = 'default'
            if mutation == 'review-pin': context['verified_review_sha256']['consumer.json'] = '0' * 64
            with self.subTest(mutation=mutation), self.assertRaises(ValueError): self.build(context)

    def test_all_eight_original_windows_and_original_deadlines_are_required(self):
        for mutation in ('missing', 'duplicate', 'late', 'short', 'weakened', 'false-deadline'):
            context = deepcopy(self.context)
            scenes = context['consumer_review']['scenes']
            if mutation == 'missing': scenes.pop()
            if mutation == 'duplicate': scenes[-1] = deepcopy(scenes[0])
            if mutation == 'late': scenes[0]['timing']['elapsed_seconds'] = 601
            if mutation == 'short': scenes[0]['timing']['semantic_ticks'] = 2047
            if mutation == 'weakened': scenes[0]['timing']['historical_deadline_seconds'] = 900
            if mutation == 'false-deadline': scenes[0]['timing']['historical_deadline_passed'] = False
            with self.subTest(mutation=mutation), self.assertRaises(ValueError): self.build(context)

    def test_cut_undo_authored_reopen_and_actual_128_update_evolution_are_required(self):
        for mutation in ('cut', 'undo', 'reopen', 'generation', '127', 'no-change', 'bad-census', 'late'):
            context = deepcopy(self.context); scene = context['consumer_review']['scenes'][0]
            if mutation == 'cut': scene['cut']['before_material'] = 0
            if mutation == 'undo': scene['cut']['undo_restored_material'] = False
            if mutation == 'reopen': scene['authored_reopen']['request_applied'] = False
            if mutation == 'generation': scene['post_reopen_evolution']['world_generation'] = 1
            if mutation == '127': scene['post_reopen_evolution']['last_tick'] = 127
            if mutation == 'no-change': scene['post_reopen_evolution']['counts_after'] = deepcopy(scene['post_reopen_evolution']['counts_before'])
            if mutation == 'bad-census': scene['post_reopen_evolution']['counts_after']['counts'][0] -= 1
            if mutation == 'late': scene['post_reopen_evolution']['elapsed_seconds'] = 121
            with self.subTest(mutation=mutation), self.assertRaises(ValueError): self.build(context)

    def test_missing_pixels_hdr_or_complete_abba_refuses(self):
        for mutation in ('pixels', 'hdr', 'self-test', 'abba', 'order', 'deadline', 'no-improvement'):
            context = deepcopy(self.context); proof = context['presentation_review']
            if mutation == 'pixels': proof['pixels']['original_exact_raw_pairs'].pop()
            if mutation == 'hdr': proof['pixels']['original_exact_hdr_pairs'].pop()
            if mutation == 'self-test': proof['pixels']['lossless_observer_self_test']['ok'] = False
            if mutation == 'abba': proof['abba']['runs'].pop()
            if mutation == 'order': proof['abba']['runs'][1]['order'] = True
            if mutation == 'deadline': proof['abba']['candidate_deadline_outcomes'] = [True, False]
            if mutation == 'no-improvement': proof['abba']['candidate_over_control_elapsed'] = 1
            with self.subTest(mutation=mutation), self.assertRaises(ValueError): self.build(context)


if __name__ == '__main__':
    unittest.main()
