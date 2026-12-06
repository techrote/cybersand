"""Reject fabricated retirement, stale clocks and weakened original fixtures."""
from copy import deepcopy
import unittest
import residency_observation_008 as subject
import test_scientific_replay_008 as original_tests


def observed(counts=(2, 1, 1, 1)):
    return {'budget_ns': subject.BUDGET_NS, 'sample_spacing_ns': subject.SPACING_NS,
            'stable_samples_required': subject.STABLE_SAMPLES, 'stable_single_thread': True,
            'samples': [{'elapsed_ns': 1000 + index * subject.SPACING_NS, 'threads': count}
                        for index, count in enumerate(counts)]}


class RetirementObservation(unittest.TestCase):
    def rows(self):
        rows = original_tests.ScientificReplay().rows()
        rows[-1].update(process_threads=2, storage_estimate_bytes=0, reservation_estimate_bytes=0,
                        retirement_observation=observed())
        return rows

    def test_real_stable_counts_preserve_original_adverse_sample(self):
        rows = self.rows()
        subject.validate_rows(rows, 1, 512, 4)
        self.assertEqual(2, rows[-1]['process_threads'])
        with self.assertRaises(ValueError):
            subject.original.validate_residency_rows(rows, 1, 512, 4)

    def test_surviving_thread_or_incomplete_stability_fails(self):
        for counts in ((2, 2, 2), (2, 1, 2, 1), (2, 1, 1)):
            with self.subTest(counts=counts), self.assertRaises(ValueError):
                subject.validate_observation(observed(counts), 2)

    def test_deadline_reordering_and_modified_initial_count_fail(self):
        for change in ('deadline', 'reorder', 'initial'):
            value = observed()
            if change == 'deadline':
                value['samples'][-1]['elapsed_ns'] = subject.BUDGET_NS + 1
            elif change == 'reorder':
                value['samples'][1]['elapsed_ns'] = 0
            else:
                value['samples'][0]['threads'] = 1
            with self.subTest(change=change), self.assertRaises(ValueError):
                subject.validate_observation(value, 2)

    def test_live_negative_requires_actual_persistent_thread(self):
        value = observed((2, 2))
        value['samples'][-1]['elapsed_ns'] = subject.BUDGET_NS
        value['stable_single_thread'] = False
        subject.validate_observation(value, 2, expect_stable=False)
        value['samples'][-1]['threads'] = 1
        with self.assertRaises(ValueError):
            subject.validate_observation(value, 2, expect_stable=False)

    def test_original_memory_extent_workers_and_phases_remain_required(self):
        for key, value in (('malloc_mapped_bytes', 1), ('storage_estimate_bytes', 1),
                           ('reservation_estimate_bytes', 1), ('resident_chunks', 1)):
            rows = self.rows()
            rows[-1][key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                subject.validate_rows(rows, 1, 512, 4)
        for key, value in (('resident_chunks', 511), ('observed_workers', 2)):
            rows = self.rows()
            rows[1][key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                subject.validate_rows(rows, 1, 512, 4)
        with self.assertRaises(ValueError):
            subject.validate_rows(self.rows()[:-1], 1, 512, 4)

    def test_observer_budget_and_stability_cannot_expand(self):
        for key in ('budget_ns', 'sample_spacing_ns', 'stable_samples_required'):
            value = deepcopy(observed())
            value[key] += 1
            with self.subTest(key=key), self.assertRaises(ValueError):
                subject.validate_observation(value, 2)


if __name__ == '__main__':
    unittest.main()
