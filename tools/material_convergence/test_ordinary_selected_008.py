"""A causal source comparison cannot become the original legacy admission."""
import unittest

import ordinary_selected_008 as subject


class SelectedOrdinaryContract(unittest.TestCase):
    def report(self):
        return {'baseline_source': subject.CONTROL, 'candidate_source': subject.replay.FINAL,
                'completed': True,
                'configuration': {'sizes': [512, 1024, 2048], 'workers': [1, 4],
                    'repeats': 3, 'ticks': 128, 'sparse_ticks': 4096, 'warmup': 32,
                    'mature_warmup': 1024, 'seed': 807}}

    def test_original_legacy_control_is_distinct(self):
        self.assertNotEqual(subject.CONTROL, subject.benchmark.BASELINE_SOURCE)
        self.assertEqual(.95, subject.benchmark.MINIMUM_RETENTION)
        self.assertEqual(1.10, subject.benchmark.TAIL_REVIEW_RATIO)
        report = self.report()
        report['baseline_source'] = subject.benchmark.BASELINE_SOURCE
        with self.assertRaisesRegex(ValueError, 'causal source'):
            subject.reduce([], report)

    def test_missing_native_population_and_changed_horizon_refuse(self):
        with self.assertRaisesRegex(ValueError, 'alternating native process population'):
            subject.reduce([], self.report())
        report = self.report()
        report['configuration']['mature_warmup'] = 256
        with self.assertRaisesRegex(ValueError, 'original ordinary population changed'):
            subject.reduce([], report)


if __name__ == '__main__':
    unittest.main()
