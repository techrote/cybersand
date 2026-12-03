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

CURRENT = 'a' * 40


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
    def fixture(self, directory, *, missing_clock=False, failed_slot=False, tampered_archive=False):
        source, run = subject.PRIOR_COHORT['source_commit'], subject.PRIOR_COHORT['run_id']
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


if __name__ == '__main__':
    unittest.main()
