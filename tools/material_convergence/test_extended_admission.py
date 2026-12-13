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
        current = forest.ADDITIONAL_PRIOR_COHORT['source_commit']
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
        current = forest.ADDITIONAL_PRIOR_COHORT['source_commit']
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


class AdditionalPriorBoundaryTests(unittest.TestCase):
    def replay_successor(self, statuses=None, missing=False, substituted=False, bridge=True):
        current = 'c' * 40
        statuses = statuses or {}
        reviewed = []
        with tempfile.TemporaryDirectory() as temp:
            directory = Path(temp)
            forest.write(directory / 'request.json', {
                'schema': 'cybersand.material-closure-004.forest-join-request.v1',
                'source_commit': current, 'run_id': 12, 'run_attempt': 1})
            runs = {'current': 12, 'prior': forest.PRIOR_COHORT['run_id'],
                    'additional_prior': forest.ADDITIONAL_PRIOR_COHORT['run_id']}
            def stable(path, source):
                if path.name == 'additional_prior' and missing:
                    raise FileNotFoundError('missing retained R population')
                number = runs['prior'] if path.name == 'additional_prior' and substituted else runs[path.name]
                return [{'run': {'id': number}}]
            def review(path, source, publication):
                reviewed.append((path.name, source))
                return {'status': statuses.get(path.name, 'passed'), 'source_commit': source,
                        'original_censored_controls': [{'source': source, 'completed_runtime_seconds': None}],
                        'original_review': {'groups': [{'runs': [{'observed_worker_distribution': {
                            'active_ticks': {1: 32}, 'all_ticks': {0: 12, 1: 32}}}]}]},
                        'mature_reports': [{'source_inputs': {'candidate': {'commit': source}},
                                            'hardware': {'host': path.name}}]}
            with patch.object(forest, 'source_equivalence', return_value={'status': 'passed'}), \
                 patch.object(forest, 'additional_source_equivalence',
                              side_effect=None if bridge else ValueError('R bridge inputs differ'),
                              return_value={'status': 'passed'}), \
                 patch.object(forest, 'stable_run', side_effect=stable), \
                 patch.object(forest, 'cohort', side_effect=review):
                result = forest.replay(directory, current, None)
            return result, reviewed

    def test_q_and_r_replay_populations_remain_unchanged(self):
        self.assertEqual(forest.prior_populations(forest.PRIOR_COHORT['source_commit']), [])
        self.assertEqual(forest.prior_populations(forest.ADDITIONAL_PRIOR_COHORT['source_commit']),
                         [('prior', forest.PRIOR_COHORT)])
        self.assertEqual([key for key, _ in forest.prior_populations('c' * 40)],
                         ['prior', 'additional_prior'])

    def test_all_three_sources_and_per_host_mature_views_survive(self):
        result, reviewed = self.replay_successor()
        self.assertEqual(result['status'], 'passed')
        self.assertEqual(reviewed, [('current', 'c' * 40), ('prior', forest.PRIOR_COHORT['source_commit']),
                                    ('additional_prior', forest.ADDITIONAL_PRIOR_COHORT['source_commit'])])
        for name, source in reviewed:
            self.assertEqual(result[name]['mature_reports'][0]['source_inputs']['candidate']['commit'], source)
            self.assertEqual(result[name]['mature_reports'][0]['hardware']['host'], name)
            self.assertIsNone(result[name]['original_censored_controls'][0]['completed_runtime_seconds'])

    def test_favourable_current_and_q_cannot_hide_r_candidate_failure(self):
        result, _ = self.replay_successor({'additional_prior': 'failed'})
        self.assertEqual(result['status'], 'failed')
        self.assertEqual(result['current']['status'], 'passed')
        self.assertEqual(result['prior']['status'], 'passed')
        self.assertEqual(result['additional_prior']['status'], 'failed')

    def test_replay_receipt_reproduces_through_persisted_json(self):
        result, _ = self.replay_successor()
        self.assertEqual(result, json.loads(json.dumps(result)))
        for key in ('current', 'prior', 'additional_prior'):
            distribution = result[key]['original_review']['groups'][0]['runs'][0]['observed_worker_distribution']
            self.assertEqual(distribution, {'active_ticks': {'1': 32}, 'all_ticks': {'0': 12, '1': 32}})

    def test_persisted_register_refuses_tampered_worker_counts_and_original_outcomes(self):
        import admission
        import publication
        value = snapshot()
        selected = forest.producer([value], SOURCE, 'original')
        replayed, _ = self.replay_successor()
        receipt = {'source_commit': SOURCE, 'status': 'passed', 'current': {
            'original_observation': selected['observation'], 'original_artifact': selected['artifact'],
            'original_review': replayed['current']['original_review']}}
        register = admission.build_register(SOURCE, [value], [], extended_forest=receipt)
        stored = json.loads(json.dumps(register))
        # The receipt reproduces exactly. This partial fixture still correctly
        # refuses unrelated missing requirements, before any publication.
        with self.assertRaisesRegex(Exception, 'Mandatory cumulative qualification'):
            publication.verify_admission(stored, SOURCE, [value], [], extended_forest=receipt)
        for mutation in ('worker-count', 'original-outcome'):
            changed = copy.deepcopy(stored)
            requirement = next(row for row in changed['requirements'] if row['id'] == forest.IDENTITY)
            if mutation == 'worker-count':
                review = requirement['extended_predecessor_observation']['current']['original_review']
                review['groups'][0]['runs'][0]['observed_worker_distribution']['all_ticks']['1'] = 31
            else:
                requirement['selected_observation']['original_job_observation']['status'] = 'passed'
            with self.subTest(mutation=mutation), self.assertRaisesRegex(Exception, 'does not reproduce'):
                publication.verify_admission(changed, SOURCE, [value], [], extended_forest=receipt)

    def test_incomplete_or_invalid_r_cannot_pass(self):
        for state in ('incomplete', 'invalid', 'skipped', 'unsupported'):
            with self.subTest(state=state):
                result, _ = self.replay_successor({'additional_prior': state})
                self.assertEqual(result['status'], 'invalid')
                self.assertEqual(result['additional_prior']['status'], state)

    def test_missing_r_archive_or_substituted_q_run_is_refused(self):
        for options in ({'missing': True}, {'substituted': True}):
            with self.subTest(options=options):
                result, reviewed = self.replay_successor(**options)
                self.assertEqual(result['status'], 'invalid')
                self.assertEqual(result['additional_prior']['status'], 'invalid')
                self.assertNotIn(('additional_prior', forest.ADDITIONAL_PRIOR_COHORT['source_commit']), reviewed)

    def test_r_input_equivalence_refusal_prevents_admission(self):
        result, reviewed = self.replay_successor(bridge=False)
        self.assertEqual(result['status'], 'invalid')
        self.assertEqual(result['additional_input_equivalence']['status'], 'invalid')
        self.assertEqual(len(reviewed), 3)  # Raw outcomes remain retained even with a refused bridge.

    def test_fixed_r_registration_native_and_measurement_inputs_are_required(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            def git(*args):
                return subprocess.check_output(['git', *args], cwd=root, stderr=subprocess.DEVNULL)
            git('init', '-q'); git('config', 'user.name', 'Forest retained R test')
            git('config', 'user.email', 'test@example.invalid')
            originals = {path: ('frozen ' + path + '\n').encode() for path in forest.MEASUREMENT_INPUTS}
            originals['native/src/retained.inc'] = b'fixed native\n'
            originals[forest.WORKFLOW] = b'env:\n  FIXED: one\njobs:\n  matched-timing:\n    workers: [1, 2, 4, 6]\n  extended-controls:\n    workers: [1, 2]\n'
            originals[forest.REGISTRATION] = b'{}\n'
            for name, raw in originals.items():
                path = root / name; path.parent.mkdir(parents=True, exist_ok=True); path.write_bytes(raw)
            def commit():
                git('add', '.'); git('commit', '-qm', 'retained cohort test')
                return git('rev-parse', 'HEAD').decode().strip()
            q = {**forest.PRIOR_COHORT, 'source_commit': commit()}
            (root / forest.REGISTRATION).write_text(json.dumps({'prior_forest_cohort': q}))
            r = {**forest.ADDITIONAL_PRIOR_COHORT, 'source_commit': commit()}
            registration = {'prior_forest_cohort': q, 'additional_prior_forest_cohort': r}
            (root / forest.REGISTRATION).write_text(json.dumps(registration))
            successor = commit()
            publication = SimpleNamespace(ROOT=root, custody=SimpleNamespace(git=lambda repository, *args: git(*args)))
            with patch.object(forest, 'PRIOR_COHORT', q), patch.object(forest, 'ADDITIONAL_PRIOR_COHORT', r):
                self.assertEqual(forest.additional_source_equivalence(successor, publication)['status'], 'passed')
                for mutation in ('missing', 'source', 'run', 'boolean-worker'):
                    changed = copy.deepcopy(registration)
                    if mutation == 'missing':
                        changed.pop('additional_prior_forest_cohort')
                    elif mutation == 'source':
                        changed['additional_prior_forest_cohort']['source_commit'] = q['source_commit']
                    elif mutation == 'run':
                        changed['additional_prior_forest_cohort']['run_id'] = q['run_id']
                    else:
                        changed['additional_prior_forest_cohort']['workers'][0] = True
                    (root / forest.REGISTRATION).write_text(json.dumps(changed))
                    bad = commit()
                    with self.subTest(mutation=mutation), self.assertRaisesRegex(ValueError, 'additional_prior_forest_cohort'):
                        forest.additional_source_equivalence(bad, publication)
                (root / forest.REGISTRATION).write_text(json.dumps(registration))
                for path, message in [('native/src/retained.inc', 'native/benchmark tree'),
                                      (forest.MEASUREMENT_INPUTS[-1], 'measurement or raw-reader'),
                                      (forest.WORKFLOW, 'execution job')]:
                    (root / path).write_bytes(originals[path] + b'  changed: true\n')
                    bad = commit()
                    with self.subTest(path=path), self.assertRaisesRegex(ValueError, message):
                        forest.additional_source_equivalence(bad, publication)
                    (root / path).write_bytes(originals[path])


if __name__ == '__main__':
    unittest.main()
