"""Parent publication screens for separately authenticated prior forest cohorts.

These synthetic reductions test the publication join. The extended-admission
reader separately authenticates the required cohort population and raw bytes.
"""
from copy import deepcopy
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import publication as pub


Q = '4c0d9ef37e4f3581e23f52cfd9abf458a3ad31aa'
R = '3e9a3928802c29be9bbebff4b7866762908ffebb'
S = 'f' * 40
CASE = 'botanical-forest-8192x1024'


def group(case, workers, retention=1.0):
    return {'case': case, 'workers': workers, 'qualified_comparison': True,
            'speedups': {'rest_nonwrap': {'comparable': True,
                'control_ticks_per_second': [100.0, 100.0],
                'candidate_ticks_per_second': [100.0 * retention, 100.0 * retention],
                'candidate_over_control': retention}}}


def view(source, workers, digest, cpu='Intel Xeon'):
    return {'source_inputs': {'candidate': {'commit': source}},
            'hardware': {'cpu_model': cpu}, 'report_sha256': digest,
            'groups': [group(CASE, worker) for worker in workers]}


def prior(source):
    return {'status': 'passed', 'source_commit': source,
            'mature_reports': [view(source, workers, hashlib.sha256(
                (source + str(workers)).encode()).hexdigest())
                for workers in ([4, 6], [1], [2])]}


class RetainedForestPublication(unittest.TestCase):
    def population(self, root, source=S):
        paths, reports = [], {}
        for index, case in enumerate(pub.timing.FULL):
            path = root / (str(index) + '.json')
            original = {'cases': [case], 'workers': [1, 2, 4, 6],
                        'status': 'failed' if case == CASE else 'passed'}
            path.write_text(json.dumps(original) + '\n')
            paths.append(path)
            reports[path] = {'source_inputs': {'candidate': {'commit': source}},
                'hardware': {'cpu_model': 'AMD EPYC 7763'},
                'report_sha256': hashlib.sha256(path.read_bytes()).hexdigest(),
                'groups': [group(case, worker) for worker in (1, 2, 4, 6)]}
            if case == CASE:
                largest = reports[path]
                for row in largest['groups'][:2]:
                    row['qualified_comparison'] = False
        current = [dict(deepcopy(largest), groups=deepcopy(largest['groups'][2:])),
                   view(source, [1], '1' * 64, cpu='AMD EPYC 7763'),
                   view(source, [2], '2' * 64, cpu='AMD EPYC 7763')]
        forest = {'status': 'passed', 'source_commit': source,
                  'current': {'source_commit': source, 'mature_reports': current}}
        if source != Q:
            forest['prior'] = prior(Q)
        if source not in (Q, R):
            forest['additional_prior'] = prior(R)
        return paths, reports, forest

    def verify(self, paths, reports, forest, source=S):
        def reviewed(path, repository, selected):
            self.assertEqual(selected, source)
            return deepcopy(reports[path])
        with patch.object(pub, 'BRANCH', pub.CLOSURE_BRANCH), \
             patch.object(pub.review, 'review', side_effect=reviewed):
            return pub.verify_matched(paths, source, extended_forest=forest)

    def test_current_and_two_priors_keep_distinct_executed_sources(self):
        with tempfile.TemporaryDirectory() as temporary:
            paths, reports, forest = self.population(Path(temporary))
            result = self.verify(paths, reports, forest)
            screen = result[0]['mature_rest_screen']
            self.assertEqual(screen['source_commit'], S)
            for key, source in (('prior', Q), ('additional_prior', R)):
                retained = screen['retained_' + key + '_forest_screen']
                self.assertEqual(retained, pub.mature_rest_screen(
                    forest[key]['mature_reports'], source))
                self.assertEqual(retained['source_commit'], source)
                self.assertEqual(retained['blocking_profiles'], 0)
                # Prior Intel views preserve their actual hardware. The current
                # source supplies AMD coverage; no prior is relabelled as AMD.
                self.assertEqual(retained['eligible_amd_one_worker_mature_profiles'], 0)
            self.assertTrue(all(row['mature_rest_screen'] == screen for row in result))
            largest = next(row for row in result if row['groups'][0]['case'] == CASE)
            self.assertFalse(largest['groups'][0]['qualified_comparison'])
            self.assertTrue(largest['authorized_extended_observation']['original_report_preserved'])

    def test_original_q_and_r_screen_output_remains_unchanged(self):
        for source in (Q, R):
            with self.subTest(source=source), tempfile.TemporaryDirectory() as temporary:
                paths, reports, forest = self.population(Path(temporary), source)
                inputs = []
                for path in paths:
                    row = reports[path]
                    inputs.extend(forest['current']['mature_reports'] if
                                  row['groups'][0]['case'] == CASE else [row])
                expected = pub.mature_rest_screen(inputs, source)
                if source == R:
                    expected['retained_prior_forest_screen'] = pub.mature_rest_screen(
                        forest['prior']['mature_reports'], Q)
                actual = self.verify(paths, reports, forest, source)
                self.assertEqual(actual[0]['mature_rest_screen'], expected)
                self.assertNotIn('retained_additional_prior_forest_screen', actual[0]['mature_rest_screen'])

    def test_adverse_q_or_r_cannot_be_erased_by_current_pass(self):
        for key in ('prior', 'additional_prior'):
            with self.subTest(key=key), tempfile.TemporaryDirectory() as temporary:
                paths, reports, forest = self.population(Path(temporary))
                forest[key]['mature_reports'][1]['groups'][0] = group(CASE, 1, 0.949999)
                with self.assertRaisesRegex(ValueError, 'retained .* adverse or incomplete'):
                    self.verify(paths, reports, forest)

    def test_incomplete_q_or_r_cannot_be_erased_by_current_pass(self):
        for key in ('prior', 'additional_prior'):
            with self.subTest(key=key), tempfile.TemporaryDirectory() as temporary:
                paths, reports, forest = self.population(Path(temporary))
                forest[key]['mature_reports'][0]['groups'][0]['qualified_comparison'] = False
                with self.assertRaisesRegex(ValueError, 'retained .* adverse or incomplete'):
                    self.verify(paths, reports, forest)

    def test_prior_views_cannot_borrow_the_current_source(self):
        for key in ('prior', 'additional_prior'):
            with self.subTest(key=key), tempfile.TemporaryDirectory() as temporary:
                paths, reports, forest = self.population(Path(temporary))
                forest[key]['mature_reports'][1]['source_inputs']['candidate']['commit'] = S
                with self.assertRaisesRegex(ValueError, 'another source'):
                    self.verify(paths, reports, forest)

    def test_prior_source_labels_cannot_be_swapped(self):
        with tempfile.TemporaryDirectory() as temporary:
            paths, reports, forest = self.population(Path(temporary))
            forest['additional_prior']['source_commit'] = Q
            with self.assertRaisesRegex(ValueError, 'another source'):
                self.verify(paths, reports, forest)


if __name__ == '__main__':
    unittest.main()
