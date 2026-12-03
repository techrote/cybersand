#!/usr/bin/env python3
"""Deliberate forged-claim controls; synthetic timings never qualify a runtime."""
import copy
import json
import unittest

import inspect_hosted_campaigns as reader


class WorkloadEvidence(unittest.TestCase):
    def setUp(self):
        self.case = {'id': 'witness', 'steps': 3, 'warmup': 0, 'workers': 1, 'bodies': 1}
        sample = [1, 2, 3, 4, 5, 15, 1, 1, 0, 0]
        self.result = {'config': self.case, 'native_workers': 1, 'ok': True, 'checks': 11,
                       'failures': [], 'timing_columns': reader.TIMING_COLUMNS,
                       'timings': [sample[:] for _ in range(3)],
                       'observations': [{'tick': 1, 'bodies': [[0, 0, 1, 0, 1, 0, 0, False]]}],
                       'final_bodies': [[1, 0, 1, 0, 1, 0, 0, False]],
                       'trace_sha256': '1' * 64, 'setup_us': 10, 'teardown_us': 10,
                       'maximum_anchor_error_pixels': 0}
        self.row = {'config': self.case, 'status': 'pass',
                    'transaction_steps_per_second': 3e6 / 45,
                    'timing_us': {name: {'count': 3, 'median': sample[index], 'p95': sample[index],
                                        'p99': sample[index], 'max': sample[index]}
                                  for index, name in enumerate(reader.TIMING_COLUMNS) if name.endswith('_us')}}
        for key in ('trace_sha256', 'setup_us', 'teardown_us', 'maximum_anchor_error_pixels'):
            self.row[key] = self.result[key]

    def stdout(self):
        return 'RAPIER_SYNTHESIS_WORKLOAD ' + json.dumps({'id': self.case['id'], 'ok': self.result['ok'],
            'checks': self.result['checks'], 'failures': self.result['failures']}) + '\n'

    def test_original_samples_independently_admit(self):
        reader.inspect_workload_result(self.result, self.row, self.stdout(), '')

    def test_forged_faster_summary_is_refused_despite_consistent_receipt(self):
        self.row['transaction_steps_per_second'] *= 2
        with self.assertRaisesRegex(ValueError, 'original samples'):
            reader.inspect_workload_result(self.result, self.row, self.stdout(), '')

    def test_hidden_runtime_error_is_refused(self):
        with self.assertRaisesRegex(ValueError, 'runtime diagnostics'):
            reader.inspect_workload_result(self.result, self.row, self.stdout(), 'ERROR: Body leaked\n')

    def test_negative_or_short_timing_is_refused(self):
        for mutation in ([-1] + self.result['timings'][0][1:], self.result['timings'][0][:-1]):
            result = copy.deepcopy(self.result)
            result['timings'][0] = mutation
            with self.assertRaisesRegex(ValueError, 'timing samples'):
                reader.inspect_workload_result(result, self.row, self.stdout(), '')

    def test_lost_phase_or_observation_is_refused(self):
        self.result['timings'][0][0] = 0
        with self.assertRaisesRegex(ValueError, 'contiguous phases'):
            reader.inspect_workload_result(self.result, self.row, self.stdout(), '')
        self.result['timings'][0][0] = 1
        self.result['observations'] = []
        with self.assertRaisesRegex(ValueError, 'observation coverage'):
            reader.inspect_workload_result(self.result, self.row, self.stdout(), '')

    def test_physical_failure_remains_complete_execution_without_a_timing_claim(self):
        self.result.update(ok=False, failures=['known_free_motion_with_native_coupling'])
        self.row['status'] = 'fail'
        reader.inspect_workload_result(self.result, self.row, self.stdout(), '')

    def test_duplicate_or_disagreeing_terminal_is_refused(self):
        with self.assertRaisesRegex(ValueError, 'duplicate workload terminal'):
            reader.inspect_workload_result(self.result, self.row, self.stdout() * 2, '')
        with self.assertRaisesRegex(ValueError, 'terminal disagrees'):
            reader.inspect_workload_result(self.result, self.row, self.stdout().replace('true', 'false'), '')


if __name__ == '__main__':
    unittest.main()
