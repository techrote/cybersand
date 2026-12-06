"""Synthetic custody-negative fixtures; they grant no real execution credit."""
from copy import deepcopy
import json
import unittest
from unittest.mock import patch

import assemble_admission_008 as assembly


class SelectedPortableCustody(unittest.TestCase):
    def setUp(self):
        source = assembly.SOURCE
        self.identity = {
            'source_sha': source, 'native_sha256': 'a' * 64,
            'expected_native_sha256': 'a' * 64,
            'living_landscapes_008_app_sha256': 'b' * 64,
            'living_landscapes_008_witnesses_sha256': 'c' * 64,
        }
        policy = {'id': 'existing-absence-bounds-v1', 'observed_environment_selectors':
                  ['CYBERSAND_WORKBENCH_EMPTY_EFFECTS']}
        environment = {'CYBERSAND_WORKBENCH_EMPTY_EFFECTS': '1'}
        archive = {'archive_sha256': 'd' * 64, 'manifest_sha256': 'e' * 64,
                   'archive_bytes': 100, 'source_commit': source,
                   'presentation_policy': policy['id'], 'selection_status': 'UNSELECTED-PENDING-QUALIFICATION'}
        byte_review = {
            'status': 'PASS-BYTE-CUSTODY-ONLY', 'source_commit': source,
            'artifact_id': '101', 'workflow_run': '1001', 'artifact_sha256': '1' * 64,
            'archive': archive, 'manifest_sha256': archive['manifest_sha256'],
            'native_sha256': self.identity['native_sha256'], 'packaging_apparatus': 'f' * 40,
            'presentation_policy': policy,
            'engine_sha256': {'Godot_v4.7-stable_win64_console.exe': '2' * 64},
            'apparatus_inputs': {
                'godot/tests/test_living_landscapes_008_app.gd': {'payload_sha256': 'b' * 64},
                'godot/tests/megaflora_008_witnesses.gd': {'payload_sha256': 'c' * 64},
            },
        }
        consumer = {
            'status': 'PASS-EXTRACTED-GRAPHICAL-SCOPE', 'source_commit': source,
            'consumer_artifact_id': '102', 'workflow_run': '1001', 'consumer_artifact_sha256': '3' * 64,
            'package_identity': deepcopy(archive), 'native_sha256': self.identity['native_sha256'],
            'packaging_apparatus': byte_review['packaging_apparatus'],
            'source_identity': deepcopy(self.identity),
            'execution': {'presentation_policy': policy['id'], 'effective_environment': environment},
            'effective_presentation_environment': {
                'policy': deepcopy(policy), 'mode': 'Qualification', 'source_commit': source,
                'native_sha256': self.identity['native_sha256'], 'effective_environment': environment,
            },
        }
        proof = {
            'status': 'passed-focused-presentation-proof', 'source_commit': source,
            'native_sha256': self.identity['native_sha256'],
            'engine_sha256': byte_review['engine_sha256']['Godot_v4.7-stable_win64_console.exe'],
            'pixels_archive_sha256': '4' * 64, 'abba_archive_sha256': '5' * 64,
            'pixels': {'status': 'passed'},
            'abba': {'status': 'passed', 'candidate_deadline_outcomes': [True, True],
                     'runs': [{'role': role, 'order': index,
                               'details': {'source_identity': deepcopy(self.identity)}}
                              for index, role in enumerate(('control', 'candidate', 'candidate', 'control'))]},
        }
        self.reviews = {'byte.json': byte_review, 'consumer.json': consumer, 'proof.json': proof}
        self.producer = self.row('portable-windows-producer')
        self.consumer = self.row('portable-windows-independent-consumer')
        self.selected = {
            'status': 'qualified-selected', 'archive_sha256': archive['archive_sha256'],
            'manifest_sha256': archive['manifest_sha256'], 'native_sha256': self.identity['native_sha256'],
            'presentation_policy': policy['id'],
            'producer_artifact': self.artifact(101, 1001, '1' * 64),
            'consumer_artifact': self.artifact(102, 1001, '3' * 64),
            'presentation_artifacts': {'pixels': self.artifact(103, 1002, '4' * 64),
                                       'abba': self.artifact(104, 1002, '5' * 64)},
        }
        self.selected['owner_download_url'] = self.selected['producer_artifact']['url']
        self.producer['evidence'].append(deepcopy(self.selected['producer_artifact']))
        self.consumer['evidence'].append(deepcopy(self.selected['consumer_artifact']))
        self.consumer['evidence'].extend(deepcopy(list(self.selected['presentation_artifacts'].values())))
        for field, path, row in (
            ('independent_byte_review', 'byte.json', self.producer),
            ('independent_consumer_review', 'consumer.json', self.consumer),
            ('independent_presentation_review', 'proof.json', self.consumer)):
            self.selected[field] = path
            row['evidence'].append({'path': path, 'sha256': ''})
        self.seal()

    def row(self, identity):
        return {'id': identity, 'status': 'passed', 'executed_source_commit': assembly.SOURCE,
                'independent_complete_input_review': True, 'evidence': []}

    def artifact(self, artifact, run, digest):
        return {'artifact_id': artifact, 'run_id': run, 'run_attempt': 1, 'sha256': digest,
                'url': f'https://github.com/techrote/cybersand/actions/runs/{run}/artifacts/{artifact}'}

    def seal(self):
        """Rehash mutated reports so failures test joins, not an incidental stale hash."""
        self.raw = {path: json.dumps(value, sort_keys=True).encode() for path, value in self.reviews.items()}
        for field, row in (('independent_byte_review', self.producer),
                           ('independent_consumer_review', self.consumer),
                           ('independent_presentation_review', self.consumer)):
            path = self.selected[field]
            digest = assembly.digest(self.raw[path])
            self.selected[field + '_sha256'] = digest
            for item in row['evidence']:
                if item.get('path') == path:
                    item['sha256'] = digest

    def review(self):
        with patch.object(assembly, 'load_local', side_effect=lambda path: self.raw[path]):
            inputs = {}
            result = assembly.review_portable_selection(self.selected, self.producer, self.consumer, inputs)
            return result, inputs

    def test_complete_policy_one_joins_three_review_hashes(self):
        result, inputs = self.review()
        self.assertTrue(result)
        self.assertEqual(set(inputs), set(self.raw))

    def test_current_pending_state_grants_no_selection(self):
        self.selected = {'status': 'pending final producer and independent consumer'}
        self.consumer['status'] = 'incomplete'
        with patch.object(assembly, 'load_local') as read:
            self.assertFalse(assembly.review_portable_selection(self.selected, self.producer, self.consumer, {}))
            read.assert_not_called()
        self.selected['status'] = 'qualified-selected'
        with self.assertRaisesRegex(ValueError, 'become qualified together'):
            self.review()

    def test_no_selection_without_producer_or_exact_source(self):
        for row, key, value in ((self.producer, 'status', 'incomplete'),
                                (self.consumer, 'executed_source_commit', '0' * 40),
                                (self.consumer, 'independent_complete_input_review', False)):
            with self.subTest(key=key, value=value):
                old = row[key]
                row[key] = value
                with self.assertRaisesRegex(ValueError, 'exact-source passes'):
                    self.review()
                row[key] = old

    def test_wrong_advertised_download_is_rejected(self):
        self.selected['owner_download_url'] = self.selected['consumer_artifact']['url']
        with self.assertRaisesRegex(ValueError, 'actual selected producer artifact'):
            self.review()

    def test_artifact_outer_hash_run_and_id_must_match_actual_review(self):
        for path, key, value in (
            ('byte.json', 'artifact_id', '201'), ('byte.json', 'workflow_run', '2001'),
            ('byte.json', 'artifact_sha256', '0' * 64),
            ('consumer.json', 'consumer_artifact_id', '202'),
            ('consumer.json', 'workflow_run', '2002'),
            ('consumer.json', 'consumer_artifact_sha256', '0' * 64)):
            with self.subTest(path=path, key=key):
                original = self.reviews[path][key]
                self.reviews[path][key] = value
                self.seal()
                with self.assertRaisesRegex(ValueError, 'another artifact|outer bytes differ'):
                    self.review()
                self.reviews[path][key] = original
                self.seal()

    def test_unlisted_review_hash_and_artifact_are_rejected(self):
        original = deepcopy(self.consumer['evidence'])
        self.consumer['evidence'] = [item for item in original if item.get('path') != 'consumer.json']
        with self.assertRaisesRegex(ValueError, 'corresponding passed observation'):
            self.review()
        self.consumer['evidence'] = [item for item in original if item.get('artifact_id') != 104]
        with self.assertRaisesRegex(ValueError, 'passed observation evidence'):
            self.review()
        self.consumer['evidence'] = original
        self.raw['consumer.json'] += b'\n'
        with self.assertRaisesRegex(ValueError, 'review bytes changed'):
            self.review()

    def test_inner_manifest_and_apparatus_must_match_the_consumer(self):
        for key in ('manifest_sha256', 'archive_sha256', 'source_commit', 'archive_bytes'):
            with self.subTest(key=key):
                original = self.reviews['consumer.json']['package_identity'][key]
                self.reviews['consumer.json']['package_identity'][key] = 101 if key == 'archive_bytes' else '0' * 64
                self.seal()
                with self.assertRaisesRegex(ValueError, 'sealed archive|inner archive identity'):
                    self.review()
                self.reviews['consumer.json']['package_identity'][key] = original
                self.seal()
        self.reviews['consumer.json']['packaging_apparatus'] = '0' * 40
        self.seal()
        with self.assertRaisesRegex(ValueError, 'another packaging apparatus'):
            self.review()

    def test_actual_policy_and_effective_environment_must_match(self):
        self.reviews['consumer.json']['execution']['presentation_policy'] = 'default'
        self.seal()
        with self.assertRaisesRegex(ValueError, 'actual consumer presentation policies differ'):
            self.review()
        self.reviews['consumer.json']['execution']['presentation_policy'] = 'existing-absence-bounds-v1'
        self.reviews['consumer.json']['effective_presentation_environment']['effective_environment'] = {
            'CYBERSAND_WORKBENCH_EMPTY_EFFECTS': '0'}
        self.seal()
        with self.assertRaisesRegex(ValueError, 'execute the sealed presentation policy'):
            self.review()

    def test_empty_truncated_reordered_or_boolean_abba_is_rejected(self):
        original = deepcopy(self.reviews['proof.json']['abba']['runs'])
        boolean = deepcopy(original)
        boolean[1]['order'] = True
        for bad in ([], original[:3], list(reversed(original)), boolean):
            with self.subTest(population=bad):
                self.reviews['proof.json']['abba']['runs'] = bad
                self.seal()
                with self.assertRaisesRegex(ValueError, 'complete ordered four-process'):
                    self.review()

    def test_focused_raw_artifact_hashes_are_not_interchangeable(self):
        self.reviews['proof.json']['pixels_archive_sha256'] = '5' * 64
        self.seal()
        with self.assertRaisesRegex(ValueError, 'pixels proof came from another raw artifact'):
            self.review()

    def test_observed_source_and_observer_bytes_must_match(self):
        for path in ('consumer.json', 'proof.json'):
            identity = self.reviews[path]['source_identity'] if path == 'consumer.json' else \
                self.reviews[path]['abba']['runs'][0]['details']['source_identity']
            for key in ('source_sha', 'native_sha256', 'living_landscapes_008_app_sha256',
                        'living_landscapes_008_witnesses_sha256'):
                with self.subTest(path=path, key=key):
                    original = identity[key]
                    identity[key] = '0' * len(original)
                    self.seal()
                    with self.assertRaisesRegex(ValueError, 'source or native|source or native runtime|graphical observers'):
                        self.review()
                    identity[key] = original
                    self.seal()

    def test_typed_artifact_ids_and_canonical_locator_are_required(self):
        self.selected['producer_artifact']['artifact_id'] = True
        with self.assertRaisesRegex(ValueError, 'typed artifact_id'):
            self.review()
        self.selected['producer_artifact']['artifact_id'] = 101
        self.selected['producer_artifact']['url'] = self.selected['consumer_artifact']['url']
        with self.assertRaisesRegex(ValueError, 'download locator differs'):
            self.review()

    def test_default_policy_needs_no_focused_policy_one_proof(self):
        byte, consumer = self.reviews['byte.json'], self.reviews['consumer.json']
        byte.pop('presentation_policy')
        consumer['execution'].pop('presentation_policy')
        consumer.pop('effective_presentation_environment')
        byte['archive'].pop('presentation_policy')
        consumer['package_identity'].pop('presentation_policy')
        self.selected['presentation_policy'] = 'default'
        self.seal()
        self.raw.pop('proof.json')
        result, inputs = self.review()
        self.assertTrue(result)
        self.assertEqual(set(inputs), {'byte.json', 'consumer.json'})


class AdoptionState(unittest.TestCase):
    def setUp(self):
        self.manifest = {'technical_readiness': {'current_requested_draft_stage_requirements_satisfied': False},
            'publication_and_acceptance': {key: False for key in
                ('ready_promotion_authorized', 'merge_authorized', 'production_runtime_pointer_update_authorized',
                 'production_runtime_pointer_update_performed', 'physical_owner_acceptance',
                 'hosted_results_are_physical_owner_acceptance')}}
        self.rows = [{'id': 'final-runtime-lfs-publication', 'status': 'incomplete'},
                     {'id': 'cumulative-adoption-manifest', 'status': 'incomplete'}]
        self.result = {'current_requested_draft_stage_requirements_satisfied': False}

    def test_current_pending_state_and_complete_draft_preserve_publication_hold(self):
        assembly.verify_adoption_state(self.manifest, self.rows, self.result)
        self.rows[1].update(status='passed', executed_source_commit=assembly.SOURCE,
                            independent_complete_input_review=True)
        self.manifest['technical_readiness']['current_requested_draft_stage_requirements_satisfied'] = True
        self.result['current_requested_draft_stage_requirements_satisfied'] = True
        assembly.verify_adoption_state(self.manifest, self.rows, self.result)
        self.assertEqual('incomplete', self.rows[0]['status'])

    def test_status_only_adoption_or_manifest_completion_cannot_bypass_remaining_gates(self):
        self.rows[1]['status'] = 'passed'
        with self.assertRaisesRegex(ValueError, 'cannot precede actual'):
            assembly.verify_adoption_state(self.manifest, self.rows, self.result)
        self.manifest['technical_readiness']['current_requested_draft_stage_requirements_satisfied'] = True
        with self.assertRaisesRegex(ValueError, 'readiness differs'):
            assembly.verify_adoption_state(self.manifest, self.rows, self.result)

    def test_no_publication_or_owner_acceptance_claim_from_draft_evidence(self):
        self.rows[0]['status'] = 'passed'
        with self.assertRaisesRegex(ValueError, 'cannot claim production publication'):
            assembly.verify_adoption_state(self.manifest, self.rows, self.result)
        self.rows[0]['status'] = 'incomplete'
        for key in self.manifest['publication_and_acceptance']:
            self.manifest['publication_and_acceptance'][key] = True
            with self.subTest(key=key), self.assertRaisesRegex(ValueError, 'explicit publication'):
                assembly.verify_adoption_state(self.manifest, self.rows, self.result)
            self.manifest['publication_and_acceptance'][key] = False


if __name__ == '__main__':
    unittest.main()
