"""The bounded apparatus repair retains every original fixed-cohort outcome.

Temporary repositories and ZIPs below are custody fixtures, never performance
observations. Actual native results are replayed by the unchanged cohort reader.
"""
from copy import deepcopy
import hashlib
import json
from pathlib import Path
import subprocess
import tempfile
from types import SimpleNamespace
import unittest
from unittest import mock
import zipfile

import publication
import renewal as subject

# The original two-cohort route belongs to the exact frozen R source.
CURRENT = subject.ADDITIONAL_PRIOR_COHORT['source_commit']


class PriorInputIdentity(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix='material-prior-custody-')
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.git('init', '-q')
        self.git('config', 'user.name', 'Isolated custody fixture')
        self.git('config', 'user.email', 'custody@example.invalid')
        for name in ('native/include/fixture.hpp', 'native/src/world.cpp',
                     'native/src/world_base_kernels.inc', 'native/bench/helper.hpp', *subject.MEASUREMENT_INPUTS):
            self.write(name, '// original isolated input\n')
        self.workflow = ('name: isolated fixture\nenv:\n  NATIVE_SCALE: 1\njobs:\n'
                         '  amd-renewal:\n    runs-on: ubuntu-24.04\n    strategy:\n'
                         '      matrix:\n        allocation: [1, 2, 3, 4]\n'
                         '  other:\n    name: unrelated qualification\n')
        self.write(subject.COHORT_WORKFLOW, self.workflow)
        self.write(subject.COHORT_REGISTRATION, '{}\n')
        prior = self.commit()
        self.registration = dict(subject.PRIOR_COHORT, source_commit=prior)
        patched = mock.patch.object(subject, 'PRIOR_COHORT', self.registration)
        patched.start(); self.addCleanup(patched.stop)
        self.write(subject.COHORT_REGISTRATION, json.dumps({'prior_amd_cohort': self.registration}))
        self.write('tools/material_catalogue/lab.py', '# unrelated copied-input custody repair\n')
        self.current = self.commit()
        self.publication = SimpleNamespace(ROOT=self.root,
            custody=SimpleNamespace(git=lambda root, *args: subprocess.check_output(['git', *args], cwd=root)))

    def git(self, *args):
        return subprocess.check_output(['git', *args], cwd=self.root).decode().strip()

    def write(self, name, text):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text)

    def commit(self):
        self.git('add', '.'); self.git('commit', '-qm', 'isolated fixture')
        return self.git('rev-parse', 'HEAD')

    def verify(self):
        return subject.prior_input_equivalence(self.current, self.publication)

    def test_exact_complete_native_tree_and_unchanged_measurement_drivers(self):
        receipt = self.verify()
        self.assertEqual(receipt['status'], 'passed')
        self.assertEqual(receipt['source_commit'], self.current)
        self.assertEqual(receipt['prior_source_commit'], self.registration['source_commit'])
        self.assertEqual(receipt['native_file_count'], 4)
        self.assertIn('native/src/world_base_kernels.inc', receipt['native_inputs'])
        self.assertIn('native/bench/helper.hpp', receipt['native_inputs'])
        self.assertEqual(set(receipt['measurement_inputs_sha256']), set(subject.MEASUREMENT_INPUTS))

    def test_changed_native_include_or_added_dependency_refuses(self):
        self.write('native/bench/helper.hpp', '// changed measured fixture dependency\n')
        self.current = self.commit()
        with self.assertRaisesRegex(ValueError, 'complete native tree changed'):
            self.verify()
        self.write('native/bench/helper.hpp', '// original isolated input\n')
        self.write('native/src/unregistered.inc', '// extra native input\n')
        self.current = self.commit()
        with self.assertRaisesRegex(ValueError, 'complete native tree changed'):
            self.verify()

    def test_changed_measurement_driver_refuses(self):
        self.write(subject.MEASUREMENT_INPUTS[0], '# changed allocation/measurement execution\n')
        self.current = self.commit()
        with self.assertRaisesRegex(ValueError, 'measurement or execution driver changed'):
            self.verify()

    def test_changed_host_draw_count_refuses(self):
        self.write(subject.COHORT_WORKFLOW, self.workflow.replace('[1, 2, 3, 4]', '[1, 2, 3, 4, 5]'))
        self.current = self.commit()
        with self.assertRaisesRegex(ValueError, 'allocation or execution job changed'):
            self.verify()

    def test_changed_shared_execution_environment_refuses(self):
        self.write(subject.COHORT_WORKFLOW, self.workflow.replace('NATIVE_SCALE: 1', 'NATIVE_SCALE: 2'))
        self.current = self.commit()
        with self.assertRaisesRegex(ValueError, 'measurement environment changed'):
            self.verify()

    def test_absent_or_different_prior_registration_refuses(self):
        for registration in ({}, {'prior_amd_cohort': self.registration | {'run_id': 999}},
                             {'prior_amd_cohort': self.registration | {'allocations': [True, 2, 3, 4]}}):
            with self.subTest(registration=registration):
                self.write(subject.COHORT_REGISTRATION, json.dumps(registration))
                self.current = self.commit()
                with self.assertRaisesRegex(ValueError, 'did not preregister'):
                    self.verify()


def decision(source, statuses=None, status='passed', adverse=1):
    statuses = statuses or ['passed'] * 4
    return {'schema': 'cybersand.material-closure-004.amd-cohort.v1', 'source_commit': source,
            'status': status, 'original_adverse_configurations_passed': adverse,
            'allocations': [{'allocation': i, 'status': value} for i, value in enumerate(statuses, 1)],
            'blocking_allocations': [i for i, value in enumerate(statuses, 1) if value not in ('passed', 'unsupported')],
            'original_contracts_changed': False}


class JointDecision(unittest.TestCase):
    def join(self, current, prior, *, after_attempt=1):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            prior_root = root / 'prior-cohort'; prior_root.mkdir()
            live = {'id': subject.PRIOR_COHORT['run_id'], 'head_sha': subject.PRIOR_COHORT['source_commit'], 'run_attempt': 1}
            (prior_root / 'live-run-after.json').write_text(json.dumps(live | {'run_attempt': after_attempt}))
            with mock.patch.object(subject, 'cohort', side_effect=[(current, ['current-only']), (prior, ['prior-only'])]) as replay, \
                 mock.patch.object(subject, 'prior_input_equivalence', return_value={'status': 'passed'}), \
                 mock.patch.object(subject, '_prior_metadata', return_value=live):
                result, reports = subject.joint_cohort(root, CURRENT, publication)
            self.assertEqual(replay.call_args_list[0].args[1], CURRENT)
            self.assertEqual(replay.call_args_list[1].args[1], subject.PRIOR_COHORT['source_commit'])
            self.assertEqual(reports, ['current-only'])
            return result

    def test_full_prior_receipt_preserves_actual_source_and_unsupported_host(self):
        prior = decision(subject.PRIOR_COHORT['source_commit'], ['passed', 'passed', 'unsupported', 'passed'])
        result = self.join(decision(CURRENT), prior)
        self.assertEqual(result['status'], 'passed')
        self.assertEqual(result['prior_cohort'], prior)
        self.assertEqual(result['original_adverse_configurations_passed'], 1)

    def test_prior_all_unsupported_never_claims_amd_and_current_still_required(self):
        prior = decision(subject.PRIOR_COHORT['source_commit'], ['unsupported'] * 4, status='incomplete', adverse=0)
        result = self.join(decision(CURRENT), prior)
        self.assertEqual(result['status'], 'passed')
        self.assertEqual(result['prior_cohort']['status'], 'incomplete')
        current = decision(CURRENT, ['unsupported'] * 4, status='incomplete', adverse=0)
        result = self.join(current, decision(subject.PRIOR_COHORT['source_commit']))
        self.assertEqual(result['status'], 'incomplete')
        self.assertEqual(result['original_adverse_configurations_passed'], 0)

    def test_every_prior_failure_invalidity_and_missing_allocation_blocks(self):
        for value in ('failed', 'invalid', 'incomplete'):
            prior = decision(subject.PRIOR_COHORT['source_commit'], ['passed', value, 'unsupported', 'passed'], status='failed')
            with self.subTest(value=value):
                result = self.join(decision(CURRENT), prior)
                self.assertEqual(result['status'], 'failed')
                self.assertFalse(result['prior_all_supported_outcomes_passed'])
                self.assertEqual(result['prior_cohort']['allocations'][1]['status'], value)
        prior = decision(subject.PRIOR_COHORT['source_commit'])
        prior['allocations'].pop()
        self.assertEqual(self.join(decision(CURRENT), prior)['status'], 'failed')

    def test_new_prior_attempt_during_download_refuses(self):
        result = self.join(decision(CURRENT), decision(subject.PRIOR_COHORT['source_commit']), after_attempt=2)
        self.assertEqual(result['status'], 'failed')
        self.assertIn('attempt changed', result['prior_cohort']['joint_refusal'])


class ActualPriorArchiveReplay(unittest.TestCase):
    def fixture(self, directory, *, missing_clock=False, failed_slot=False, tampered_archive=False, registration=None):
        registration = subject.PRIOR_COHORT if registration is None else registration
        source, run = registration['source_commit'], registration['run_id']
        live = {'id': run, 'run_attempt': 1, 'head_sha': source}
        directory.mkdir(parents=True)
        for name in ('live-run-before.json', 'live-run-after.json'):
            (directory / name).write_text(json.dumps(live))
        jobs, artifacts = [], []
        for allocation in range(1, 5):
            job = {'id': 100 + allocation, 'run_id': run, 'run_attempt': 1, 'head_sha': source,
                'name': f'Source-bound AMD ordinary and mature-rest renewal {allocation}',
                'status': 'completed', 'conclusion': 'failure' if failed_slot and allocation == 1 else 'success',
                'runner_name': f'isolated-{allocation}', 'started_at': '2026-12-03T12:01:00Z',
                'completed_at': '2026-12-03T12:02:00Z',
                'steps': [{'name': 'Record actual host before native execution', 'status': 'completed', 'conclusion': 'success'},
                          {'name': 'Execute both unchanged AMD populations', 'status': 'completed', 'conclusion': 'skipped'}]}
            if missing_clock and allocation == 1:
                job.pop('completed_at')
            jobs.append(job)
            screen = {'source_commit': source, 'run_id': run, 'run_attempt': 1, 'allocation': allocation,
                      'supported_host': False, 'hardware': {'cpu_model': 'Intel isolated fixture'}}
            archive = directory / f'allocation-{allocation}' / 'producer.zip'
            archive.parent.mkdir()
            with zipfile.ZipFile(archive, 'w') as zipped:
                zipped.writestr('host-screen.json', json.dumps(screen))
            artifacts.append({'id': 200 + allocation, 'name': f'{subject.admission.PREFIX}amd-renewal-{allocation}-{source}-{run}-1',
                              'size_in_bytes': archive.stat().st_size, 'digest': 'sha256:' + hashlib.sha256(archive.read_bytes()).hexdigest(),
                              'expired': False, 'workflow_run': {'id': run, 'head_sha': source}})
            if tampered_archive and allocation == 1:
                archive.write_bytes(archive.read_bytes() + b'changed')
        snapshot = {'run': live, 'jobs_endpoint': f'/repos/techrote/cybersand/actions/runs/{run}/attempts/1/jobs',
                    'jobs': {'total_count': 4, 'jobs': jobs}, 'artifacts': {'total_count': 4, 'artifacts': artifacts}}
        (directory / 'metadata').mkdir()
        (directory / 'metadata/attempt-1.json').write_text(json.dumps(snapshot))
        return live

    def test_real_archive_replay_keeps_unsupported_and_refuses_missing_terminal_or_changed_bytes(self):
        for mutation in (None, 'missing_clock', 'failed_slot', 'tampered_archive'):
            with self.subTest(mutation=mutation), tempfile.TemporaryDirectory() as temporary:
                root = Path(temporary)
                self.fixture(root / 'prior-cohort', **({mutation: True} if mutation else {}))
                original = subject.cohort
                def replay(directory, source, module, client=None):
                    return (decision(CURRENT), ['current-only']) if source == CURRENT else original(directory, source, module, client)
                with mock.patch.object(subject, 'cohort', side_effect=replay), \
                     mock.patch.object(subject, 'prior_input_equivalence', return_value={'status': 'passed'}):
                    result, reports = subject.joint_cohort(root, CURRENT, publication)
                self.assertEqual(reports, ['current-only'])
                self.assertEqual(result['status'], 'passed' if mutation is None else 'failed')
                if mutation is None:
                    self.assertEqual([row['status'] for row in result['prior_cohort']['allocations']], ['unsupported'] * 4)
                    self.assertEqual(result['prior_cohort']['original_adverse_configurations_passed'], 0)

    def test_missing_latest_attempt_and_wrong_fixed_run_refuse(self):
        for mutation in ('latest', 'run'):
            with self.subTest(mutation=mutation), tempfile.TemporaryDirectory() as temporary:
                root = Path(temporary) / 'prior'
                live = self.fixture(root)
                live['run_attempt' if mutation == 'latest' else 'id'] = 2
                (root / 'live-run-before.json').write_text(json.dumps(live))
                with self.assertRaises(ValueError):
                    subject._prior_metadata(root)

    def test_actual_additional_R_archives_keep_fixed_identity_and_fail_closed(self):
        for mutation in (None, 'missing_clock', 'failed_slot', 'tampered_archive'):
            with self.subTest(mutation=mutation), tempfile.TemporaryDirectory() as temporary:
                root = Path(temporary) / 'additional-prior-cohort'
                self.fixture(root, registration=subject.ADDITIONAL_PRIOR_COHORT,
                             **({mutation: True} if mutation else {}))
                live = subject._prior_metadata(root, prior=subject.ADDITIONAL_PRIOR_COHORT)
                self.assertEqual(live['id'], 47217431855)
                result, reports = subject.cohort(root, subject.ADDITIONAL_PRIOR_COHORT['source_commit'], publication)
                self.assertEqual(reports, [])
                self.assertEqual(result['status'], 'incomplete' if mutation is None else 'failed')
                self.assertEqual(result['source_commit'], subject.ADDITIONAL_PRIOR_COHORT['source_commit'])
                self.assertEqual(result['original_adverse_configurations_passed'], 0)
                if mutation is None:
                    self.assertEqual([row['status'] for row in result['allocations']], ['unsupported'] * 4)


class AdditionalPriorInputIdentity(PriorInputIdentity):
    """The same real-Git mutation controls also apply independently to R→S."""
    def setUp(self):
        super().setUp()
        self.original_q_registration = self.registration
        self.registration = dict(subject.ADDITIONAL_PRIOR_COHORT, source_commit=self.current)
        patched = mock.patch.object(subject, 'ADDITIONAL_PRIOR_COHORT', self.registration)
        patched.start(); self.addCleanup(patched.stop)
        self.write(subject.COHORT_REGISTRATION, json.dumps({
            'prior_amd_cohort': self.original_q_registration,
            'additional_prior_amd_cohort': self.registration}))
        self.write('tools/material_convergence/test_only_fixture.py', '# isolated test-custody repair\n')
        self.current = self.commit()

    def verify(self):
        return subject.additional_prior_input_equivalence(self.current, self.publication)

    def test_additional_registration_cannot_replace_original_Q(self):
        self.write(subject.COHORT_REGISTRATION, json.dumps({'additional_prior_amd_cohort': self.registration}))
        self.current = self.commit()
        self.assertEqual(self.verify()['status'], 'passed')
        with self.assertRaisesRegex(ValueError, 'did not preregister'):
            subject.prior_input_equivalence(self.current, self.publication)

    def test_R_must_be_an_ancestor_and_cannot_be_its_own_prior(self):
        with self.assertRaisesRegex(ValueError, 'distinct and complete'):
            subject.additional_prior_input_equivalence(self.registration['source_commit'], self.publication)
        self.git('checkout', '--detach', '-q', self.original_q_registration['source_commit'])
        self.write(subject.COHORT_REGISTRATION, json.dumps({
            'prior_amd_cohort': self.original_q_registration,
            'additional_prior_amd_cohort': self.registration}))
        self.current = self.commit()
        with self.assertRaises(subprocess.CalledProcessError):
            self.verify()

    def test_missing_or_changed_R_registration_refuses(self):
        for additional in (None, self.registration | {'run_id': 999},
                           self.registration | {'allocations': [True, 2, 3, 4]},
                           self.registration | {'source_commit': 'b' * 40}):
            value = {'prior_amd_cohort': self.original_q_registration}
            if additional is not None:
                value['additional_prior_amd_cohort'] = additional
            self.write(subject.COHORT_REGISTRATION, json.dumps(value))
            self.current = self.commit()
            with self.subTest(additional=additional), self.assertRaisesRegex(ValueError, 'did not preregister'):
                self.verify()


class ThreeCohortDecision(unittest.TestCase):
    FUTURE = 'b' * 40

    def join(self, current, q, r, *, changed_R_attempt=False, R_identity_error=False):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            for name, registration in (('prior-cohort', subject.PRIOR_COHORT),
                                       ('additional-prior-cohort', subject.ADDITIONAL_PRIOR_COHORT)):
                directory = root / name
                directory.mkdir()
                live = {'id': registration['run_id'], 'head_sha': registration['source_commit'], 'run_attempt': 1}
                after = live | {'run_attempt': 2} if changed_R_attempt and name == 'additional-prior-cohort' else live
                (directory / 'live-run-after.json').write_text(json.dumps(after))
            def metadata(directory, client=None, *, prior=None):
                return {'id': prior['run_id'], 'head_sha': prior['source_commit'], 'run_attempt': 1}
            with mock.patch.object(subject, 'cohort', side_effect=[(current, ['current-only']), (q, ['Q-only']), (r, ['R-only'])]) as replay, \
                 mock.patch.object(subject, 'prior_input_equivalence', return_value={'status': 'passed'}), \
                 mock.patch.object(subject, 'additional_prior_input_equivalence', return_value={'status': 'passed'},
                    side_effect=ValueError('measured R input changed') if R_identity_error else None), \
                 mock.patch.object(subject, '_prior_metadata', side_effect=metadata):
                result, reports = subject.joint_cohort(root, self.FUTURE, publication)
            self.assertEqual(reports, ['current-only'])
            expected = [self.FUTURE, subject.PRIOR_COHORT['source_commit']]
            if not R_identity_error:
                expected.append(subject.ADDITIONAL_PRIOR_COHORT['source_commit'])
            self.assertEqual([call.args[1] for call in replay.call_args_list], expected)
            return result

    def test_current_success_cannot_replace_either_original_failure(self):
        q = decision(subject.PRIOR_COHORT['source_commit'], ['passed', 'passed', 'unsupported', 'failed'], status='failed')
        r = decision(subject.ADDITIONAL_PRIOR_COHORT['source_commit'], ['passed', 'passed', 'failed', 'unsupported'],
                     status='failed', adverse=0)
        result = self.join(decision(self.FUTURE), q, r)
        self.assertEqual(result['status'], 'failed')
        self.assertEqual(result['blocking_allocations'], {'current': [], 'prior': [4], 'additional_prior': [3]})
        self.assertFalse(result['all_retained_prior_supported_outcomes_passed'])
        self.assertFalse(result['prior_all_supported_outcomes_passed'])
        self.assertFalse(result['additional_prior_all_supported_outcomes_passed'])
        self.assertEqual(result['prior_cohort']['source_commit'], subject.PRIOR_COHORT['source_commit'])
        self.assertEqual(result['additional_prior_cohort']['source_commit'], subject.ADDITIONAL_PRIOR_COHORT['source_commit'])

    def test_every_original_R_supported_failure_or_missing_slot_refuses(self):
        q = decision(subject.PRIOR_COHORT['source_commit'])
        for state in ('failed', 'invalid', 'incomplete'):
            r = decision(subject.ADDITIONAL_PRIOR_COHORT['source_commit'], ['passed', state, 'passed', 'unsupported'], status='failed')
            with self.subTest(state=state):
                result = self.join(decision(self.FUTURE), q, r)
                self.assertEqual(result['status'], 'failed')
                self.assertEqual(result['additional_prior_cohort']['allocations'][1]['status'], state)
        r = decision(subject.ADDITIONAL_PRIOR_COHORT['source_commit'])
        r['allocations'].pop()
        self.assertEqual(self.join(decision(self.FUTURE), q, r)['status'], 'failed')

    def test_unsupported_prior_hosts_never_supply_current_AMD_coverage(self):
        q = decision(subject.PRIOR_COHORT['source_commit'], ['unsupported'] * 4, status='incomplete', adverse=0)
        r = decision(subject.ADDITIONAL_PRIOR_COHORT['source_commit'], ['unsupported'] * 4, status='incomplete', adverse=0)
        result = self.join(decision(self.FUTURE), q, r)
        self.assertEqual(result['status'], 'passed')
        self.assertEqual(result['additional_prior_cohort']['original_adverse_configurations_passed'], 0)
        current = decision(self.FUTURE, ['unsupported'] * 4, status='incomplete', adverse=0)
        result = self.join(current, q, r)
        self.assertEqual(result['status'], 'incomplete')
        self.assertEqual(result['original_adverse_configurations_passed'], 0)

    def test_changed_R_attempt_or_measured_input_refuses(self):
        q = decision(subject.PRIOR_COHORT['source_commit'])
        r = decision(subject.ADDITIONAL_PRIOR_COHORT['source_commit'])
        result = self.join(decision(self.FUTURE), q, r, changed_R_attempt=True)
        self.assertEqual(result['status'], 'failed')
        self.assertIn('attempt changed', result['additional_prior_cohort']['joint_refusal'])
        result = self.join(decision(self.FUTURE), q, r, R_identity_error=True)
        self.assertEqual(result['status'], 'failed')
        self.assertEqual(result['additional_input_equivalence']['status'], 'invalid')
        self.assertIn('measured R input changed', result['additional_prior_cohort']['joint_refusal'])

    def test_full_success_preserves_all_actual_sources_and_current_reports_only(self):
        result = self.join(decision(self.FUTURE), decision(subject.PRIOR_COHORT['source_commit']),
                           decision(subject.ADDITIONAL_PRIOR_COHORT['source_commit']))
        self.assertEqual(result['status'], 'passed')
        self.assertTrue(result['all_retained_prior_supported_outcomes_passed'])
        self.assertEqual(result['additional_prior_registration'], subject.ADDITIONAL_PRIOR_COHORT)


if __name__ == '__main__':
    unittest.main()
