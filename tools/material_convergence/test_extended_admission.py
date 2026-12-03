"""Focused rejection controls for the extended-predecessor admission join."""
import copy
import json
from pathlib import Path
import subprocess
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import patch

import extended_admission as forest


SOURCE = forest.PRIOR_COHORT['source_commit']


def execution(role='control', workers=1, complete=False, native_ns=600_100_000_000,
              extended=False, returncode=None):
    count = 32768 if complete else 2
    ledger = [{'tick': str(i + 1), 'native_ns': str(native_ns - count + 1 if i == count - 1 else 1),
               'observed_workers': '1'} for i in range(count)]
    run = {'role': role, 'process': {'returncode': (0 if complete else 2) if returncode is None else returncode,
           'timeout_seconds': 4200 if extended else 1800},
           'result': {'complete': complete, 'summary': {
               'case': forest.CASE, 'source_label': SOURCE, 'width': 8192, 'height': 1024,
               'planned_ticks': 32768, 'completed_ticks': count, 'completed_window': complete,
               'configured_workers': workers, 'native_budget_seconds': 3600 if extended else 600}}}
    return run, ledger


def snapshot(attempt=1, clocks='original', conclusion='failure'):
    jobs, artifacts = [], []
    for index, (key, (name, execute, upload, prefix)) in enumerate(forest.JOBS.items(), 1):
        result = conclusion if key == 'original' else 'success'
        jobs.append({'id': attempt * 100 + index, 'name': name, 'run_id': 10, 'run_attempt': attempt,
                     'head_sha': SOURCE, 'status': 'completed', 'conclusion': result,
                     'started_at': '2026-12-03T20:00:00Z' if clocks == 'original' else '2026-12-03T21:00:00Z',
                     'completed_at': '2026-12-03T20:30:00Z' if clocks == 'original' else '2026-12-03T21:30:00Z',
                     'runner_name': 'registered-runner-' + key, 'labels': ['ubuntu-24.04'],
                     'steps': [{'name': execute, 'status': 'completed', 'conclusion': result},
                               {'name': upload, 'status': 'completed', 'conclusion': 'success'}]})
        artifacts.append({'id': 1000 + index, 'name': f'{prefix}-{SOURCE}-10-1',
                          'digest': 'sha256:' + 'a' * 64, 'size_in_bytes': 100, 'expired': False,
                          'workflow_run': {'id': 10, 'head_sha': SOURCE}})
    return {'observed_at': '2026-12-03T21:40:00Z',
            'run': {'id': 10, 'run_attempt': attempt, 'head_sha': SOURCE, 'path': forest.WORKFLOW},
            'jobs_endpoint': f'/repos/techrote/cybersand/actions/runs/10/attempts/{attempt}/jobs',
            'jobs': {'total_count': len(jobs), 'jobs': jobs},
            'artifacts': {'total_count': len(artifacts), 'artifacts': artifacts}}


class NativeBoundaryTests(unittest.TestCase):
    def test_natural_native_censor_has_no_completed_runtime(self):
        run, ledger = execution()
        result = forest.native_outcome(run, ledger, 1, SOURCE)
        self.assertEqual(result['status'], 'censored')
        self.assertIsNone(result['completed_runtime_seconds'])

    def test_wall_timeout_is_not_native_censoring(self):
        run, ledger = execution()
        run['process']['timed_out'] = True
        with self.assertRaisesRegex(ValueError, 'orchestration timeout'):
            forest.native_outcome(run, ledger, 1, SOURCE)

    def test_early_or_late_budget_exit_is_refused(self):
        for duration in (599_000_000_000, 600_100_000_000):
            run, ledger = execution(native_ns=duration)
            if duration > 600_000_000_000:
                ledger[0]['native_ns'] = '600000000001'
            with self.assertRaisesRegex(ValueError, 'not solely'):
                forest.native_outcome(run, ledger, 1, SOURCE)

    def test_all_candidate_observations_retain_600_seconds(self):
        for extended in (False, True):
            run, ledger = execution(role='candidate', complete=True,
                                    native_ns=610_449_583_661, extended=extended)
            with self.assertRaises(forest.FeasibilityError):
                forest.native_outcome(run, ledger, 1, SOURCE, original=not extended)

    def test_complete_extended_control_can_exceed_600(self):
        run, ledger = execution(complete=True, native_ns=2_355_481_221_218, extended=True)
        self.assertEqual(forest.native_outcome(run, ledger, 1, SOURCE, original=False)['status'], 'passed')

    def test_candidate_native_censor_is_failed_feasibility(self):
        run, ledger = execution(role='candidate', workers=1)
        with self.assertRaises(forest.FeasibilityError):
            forest.native_outcome(run, ledger, 1, SOURCE)

    def test_four_or_six_worker_censor_is_not_replaced(self):
        for role, workers in (('control', 4), ('control', 6)):
            run, ledger = execution(role=role, workers=workers)
            with self.assertRaisesRegex(ValueError, 'not solely'):
                forest.native_outcome(run, ledger, workers, SOURCE)

    def test_wrong_source_and_premature_complete_claim_are_refused(self):
        run, ledger = execution(complete=True, native_ns=500_000_000_000)
        with self.assertRaisesRegex(ValueError, 'workload/source'):
            forest.native_outcome(run, ledger, 1, 'b' * 40)
        run['result']['summary']['completed_ticks'] = 32767
        with self.assertRaisesRegex(ValueError, 'workload/source'):
            forest.native_outcome(run, ledger, 1, SOURCE)


class ProducerBoundaryTests(unittest.TestCase):
    def test_failed_original_keeps_its_outcome_and_authenticated_artifact(self):
        value = forest.producer([snapshot()], SOURCE, 'original')
        self.assertEqual(value['observation']['status'], 'failed')
        self.assertEqual(value['observation']['artifacts'], [])
        self.assertEqual(value['artifact']['id'], 1001)

    def test_retained_execution_is_not_a_new_draw(self):
        value = forest.producer([snapshot(), snapshot(attempt=2)], SOURCE, 'original')
        self.assertEqual(value['job']['run_attempt'], 1)

    def test_new_host_draw_cannot_replace_prior_failure(self):
        with self.assertRaisesRegex(ValueError, 'additional host execution'):
            forest.producer([snapshot(), snapshot(attempt=2, clocks='new', conclusion='success')], SOURCE, 'original')

    def test_wrong_artifact_source_and_missing_digest_are_refused(self):
        for mutation in ('source', 'digest'):
            value = snapshot()
            if mutation == 'source':
                value['artifacts']['artifacts'][0]['workflow_run']['head_sha'] = 'b' * 40
            else:
                value['artifacts']['artifacts'][0]['digest'] = None
            with self.assertRaises((ValueError, TypeError)):
                forest.producer([value], SOURCE, 'original')

    def test_skipped_execution_cannot_be_completed_evidence(self):
        value = snapshot()
        value['jobs']['jobs'][1]['steps'][0]['conclusion'] = 'skipped'
        with self.assertRaisesRegex(ValueError, 'execution/upload'):
            forest.producer([value], SOURCE, 'extended-1')

    def test_unrelated_job_failure_is_not_native_budget_censoring(self):
        value = snapshot()
        value['jobs']['jobs'][0]['steps'].append({'name': 'Post checkout', 'status': 'completed', 'conclusion': 'failure'})
        with self.assertRaisesRegex(ValueError, 'non-native producer step'):
            forest.producer([value], SOURCE, 'original')


class JointBoundaryTests(unittest.TestCase):
    def test_explicit_nonpositive_or_boolean_run_identity_refuses(self):
        for value in (0, -1, True):
            with self.subTest(value=value), self.assertRaisesRegex(ValueError, 'positive current run'):
                forest.join(Path('unused-fixture'), SOURCE, None, client=object(), run_id=value, run_attempt=1)

    def test_source_bridge_protects_full_native_tree_measurement_and_jobs(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            def git(*args):
                return subprocess.check_output(['git', *args], cwd=root, stderr=subprocess.DEVNULL)
            git('init', '-q')
            git('config', 'user.name', 'Forest qualification test')
            git('config', 'user.email', 'test@example.invalid')
            originals = {p: ('frozen ' + p + '\n').encode() for p in forest.MEASUREMENT_INPUTS}
            originals['native/src/unlisted.inc'] = b'protected fragment\n'
            originals[forest.WORKFLOW] = b'env:\n  FIXED: one\njobs:\n  matched-timing:\n    workers: [1, 2, 4, 6]\n  extended-controls:\n    workers: [1, 2]\n'
            originals[forest.REGISTRATION] = b'{}\n'
            for name, raw in originals.items():
                path = root / name; path.parent.mkdir(parents=True, exist_ok=True); path.write_bytes(raw)
            def commit():
                git('add', '.'); git('commit', '-qm', 'frozen test evidence')
                return git('rev-parse', 'HEAD').decode().strip()
            prior = {**forest.PRIOR_COHORT, 'source_commit': commit()}
            registration = json.dumps({'prior_forest_cohort': prior}).encode()
            (root / forest.REGISTRATION).write_bytes(registration)
            current = commit()
            publication = SimpleNamespace(ROOT=root, custody=SimpleNamespace(git=lambda repository, *args: git(*args)))
            with patch.object(forest, 'PRIOR_COHORT', prior):
                self.assertEqual(forest.source_equivalence(current, publication)['status'], 'passed')
                for name, message in [('native/src/unlisted.inc', 'native/benchmark tree'),
                                      (forest.MEASUREMENT_INPUTS[0], 'measurement or raw-reader'),
                                      (forest.WORKFLOW, 'execution job')]:
                    (root / name).write_bytes(originals[name] + b'  changed: true\n')
                    changed = commit()
                    with self.subTest(name=name), self.assertRaisesRegex(ValueError, message):
                        forest.source_equivalence(changed, publication)
                    (root / name).write_bytes(originals[name])
                (root / forest.REGISTRATION).write_bytes(b'{}\n')
                changed = commit()
                with self.assertRaisesRegex(ValueError, 'cohort was not registered'):
                    forest.source_equivalence(changed, publication)

    def test_archive_bytes_are_checked_before_raw_replay(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp); (root / 'metadata').mkdir()
            forest.write(root / 'metadata/attempt-1.json', snapshot())
            (root / 'original.zip').write_bytes(b'not the authenticated producer bytes')
            with patch.object(forest, 'validate') as replay:
                result = forest.cohort(root, SOURCE, None)
            self.assertEqual(result['status'], 'invalid')
            self.assertEqual(result['original_observation']['status'], 'failed')
            replay.assert_not_called()

    def test_good_current_cannot_hide_adverse_prior(self):
        current = 'b' * 40
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp)
            forest.write(path / 'request.json', {'schema': 'cybersand.material-closure-004.forest-join-request.v1',
                                                'source_commit': current, 'run_id': 11, 'run_attempt': 1})
            def stable(directory, source):
                return [{'run': {'id': 11 if directory.name == 'current' else forest.PRIOR_COHORT['run_id']}}]
            def review(directory, source, publication):
                return {'status': 'passed' if directory.name == 'current' else 'failed', 'source_commit': source}
            with patch.object(forest, 'source_equivalence', return_value={'status': 'passed'}), \
                 patch.object(forest, 'stable_run', side_effect=stable), \
                 patch.object(forest, 'cohort', side_effect=review):
                result = forest.replay(path, current, None)
            self.assertEqual(result['status'], 'failed')
            self.assertEqual(result['prior']['source_commit'], SOURCE)

    def test_q_execution_cannot_substitute_for_current(self):
        current = 'b' * 40
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp)
            forest.write(path / 'request.json', {'schema': 'cybersand.material-closure-004.forest-join-request.v1',
                                                'source_commit': current, 'run_id': 11, 'run_attempt': 1})
            with patch.object(forest, 'source_equivalence', return_value={'status': 'passed'}), \
                 patch.object(forest, 'stable_run', return_value=[{'run': {'id': forest.PRIOR_COHORT['run_id']}}]), \
                 patch.object(forest, 'cohort', return_value={'status': 'passed'}):
                result = forest.replay(path, current, None)
            self.assertEqual(result['status'], 'invalid')
            self.assertIn('run substituted', result['current']['reason'])

    def test_complete_view_preserves_full_original_failed_population(self):
        reduced = {'input': '/tmp/a/report.json', 'groups': [{'workers': 1, 'qualified_comparison': False,
                    'runs': [{'sequence': 0, 'role': 'control', 'result': {'directory': '/tmp/a/run'}}]}]}
        untouched = copy.deepcopy(reduced)
        view = forest.portable_original_review(reduced)
        self.assertEqual(reduced, untouched)
        self.assertFalse(view['groups'][0]['qualified_comparison'])
        self.assertEqual(len(view['groups'][0]['runs']), 1)


if __name__ == '__main__':
    unittest.main()
