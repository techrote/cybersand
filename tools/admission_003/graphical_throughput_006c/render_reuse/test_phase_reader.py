#!/usr/bin/env python3
"""Small adversarial reader controls; synthetic records are never fixture evidence."""
from pathlib import Path
import tempfile
import unittest

from read_phase_evidence import frame_observations, jsonl, original_complete, phase_tree


def phase(sequence, name, parent, begin, end):
    return {'sequence': sequence, 'phase': name, 'parent': parent,
            'before': {'time_usec': begin}, 'after': {'time_usec': end},
            'elapsed_usec': end - begin, 'original_operation_ok': True}


def nested():
    # Durable completion order differs from begin/sequence order.
    return [phase(2, 'installation:performance-rested-cut', 'world_preparation_installation_and_seed_census', 130, 160),
            phase(4, 'native_region_capture', 'native_census', 180, 220),
            phase(3, 'native_census', 'world_preparation_installation_and_seed_census', 170, 240),
            phase(1, 'world_preparation_installation_and_seed_census', 'original_exercise', 120, 250),
            phase(0, 'original_exercise', 'startup', 100, 300)]


def frame(index):
    return {'index': index, 'phase': 'growth', 'time_usec': 100 + index * 100,
            'interval_usec': 100, 'process_frame': index + 1, 'rendered_frame': index,
            'foundation_timing_enabled': True, 'last_main_process_usec': 8,
            'last_material_consume_usec': 3, 'last_shader_update_usec': 2,
            'last_upload_ms': 50, 'generation': 1,
            'emission': {'active': True, 'reason': 'immutable_emission_reuse',
                         'guarded_reuses': 10 + index, 'exact_content_reuses': 10 + index, 'fills': 3},
            'viewport_queries': [{'path': '/target', 'rid': 12, 'last_available_cpu_ms': 7,
                                  'last_available_gpu_ms': 30, 'draw_calls': 1, 'requested_update_mode': 0,
                                  'query_scope': 'disabled targets retain stale statistics'}]}


class PhaseReaderControls(unittest.TestCase):
    def test_nested_partition_uses_integer_exclusive_intervals(self):
        result = phase_tree(nested(), True, None)
        self.assertAlmostEqual(sum(row['exclusive_observed_ms'] for row in result['exclusive_intervals']), .2)
        self.assertAlmostEqual(result['by_name']['original_exercise']['exclusive_observed_seconds'], .00007)
        self.assertEqual(result['unclosed_parent_references'], [])

    def test_missing_root_is_censored_only(self):
        partial = nested()[:-1]
        self.assertEqual(len(phase_tree(partial, False, None)['unclosed_parent_references']), 1)
        with self.assertRaises(ValueError):
            phase_tree(partial, True, None)

    def test_crossing_interval_is_rejected(self):
        data = nested()
        data[1]['after']['time_usec'] = 245
        data[1]['elapsed_usec'] = 65
        with self.assertRaises(ValueError):
            phase_tree(data, False, None)

    def test_duplicate_sequence_is_rejected(self):
        data = nested()
        data[1]['sequence'] = data[0]['sequence']
        with self.assertRaises(ValueError):
            phase_tree(data, False, None)

    def test_false_duration_is_rejected(self):
        data = nested()
        data[0]['elapsed_usec'] += 1
        with self.assertRaises(ValueError):
            phase_tree(data, False, None)

    def test_unknown_phase_is_rejected(self):
        data = nested()
        data[0]['phase'] = 'substitute-miniature-growth'
        with self.assertRaises(ValueError):
            phase_tree(data, False, None)

    def test_truncated_jsonl_only_permitted_for_partial(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / 'raw.jsonl'
            path.write_bytes(b'{"index":0}\n{"index":')
            rows, receipt = jsonl(path, True)
            self.assertEqual(rows, [{'index': 0}])
            self.assertEqual(receipt['incomplete_trailing_bytes'], 9)
            with self.assertRaises(ValueError):
                jsonl(path, False)

    def test_duplicate_and_nonfinite_json_are_rejected(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / 'raw.jsonl'
            for value in [b'{"x":1,"x":2}\n', b'{"x":NaN}\n']:
                path.write_bytes(value)
                with self.assertRaises(ValueError):
                    jsonl(path, True)

    def test_retained_upload_and_gpu_are_not_summed(self):
        result = frame_observations([frame(0), frame(1)], [], 0)
        group = result['by_observed_phase']['growth']
        self.assertEqual(group['retained_last_upload_ms_samples']['mean'], 50)
        self.assertNotIn('sum', group['retained_last_upload_ms_samples'])
        self.assertEqual(result['last_available_viewport_query_samples'][0]['last_available_gpu_ms']['mean'], 30)
        self.assertNotIn('sum', result['last_available_viewport_query_samples'][0]['last_available_gpu_ms'])
        self.assertEqual(group['observed_nonnegative_emission_counter_deltas']['guarded_reuses'], 1)

    def test_generation_change_excludes_counter_delta(self):
        data = [frame(0), frame(1)]
        data[1]['generation'] = 2
        data[1]['emission']['guarded_reuses'] = 100
        result = frame_observations(data, [], 0)
        self.assertNotIn('guarded_reuses', result['by_observed_phase']['growth']['observed_nonnegative_emission_counter_deltas'])

    def test_missing_frame_rejected(self):
        with self.assertRaises(ValueError):
            frame_observations([frame(0), frame(2)], [], 0)

    def test_success_boolean_without_full_population_rejected(self):
        original = {'schema': 'cybersand.megaflora-performance.app.v1', 'ok': True, 'failures': [],
                    'native_backend': True, 'checks': 1, 'source_identity': {},
                    'performance': {'natural_shutdown': True, 'recipe': {}, 'response_steps': 1}}
        final = {'completed': True, 'original_fixture_ok': True, 'original_failures': [],
                 'exercise_ran': True, 'exercise_succeeded': True, 'natural_shutdown': True,
                 'original_checks': 1, 'original_identity': {}}
        # Missing the original fixture population cannot be accepted from booleans.
        with self.assertRaises((ValueError, KeyError)):
            original_complete(Path('.'), original, final, [], {})


if __name__ == '__main__':
    unittest.main()
