import unittest
from population_observation import validate_callback_coverage


class PopulationObservation(unittest.TestCase):
    def check(self, advances, singles, batches, *, ticks=None, callbacks=None):
        callbacks = [10, 20, 30, 40] if callbacks is None else callbacks
        raw = {'callback_usec': callbacks, 'observed_semantic_interval_usec': singles}
        cohorts = {'3/3': {'wall_usec': 100, 'callbacks': 4}}
        validate_callback_coverage(raw, advances, {'batched_tick_observations': batches},
                                   sum(advances) if ticks is None else ticks, cohorts, 101)

    def test_all_batched_no_invented_single_tick_tail(self):
        self.check([0, 3, 0, 2], [], 2)

    def test_mixed_single_tick_and_batch_replay(self):
        self.check([0, 1, 3, 1], [30, 40], 1)

    def test_rejects_omitted_or_fabricated_samples(self):
        for singles in ([], [20, 40], [30, 40, 50]):
            with self.subTest(singles=singles), self.assertRaisesRegex(ValueError, 'observation gaps'):
                self.check([0, 1, 3, 1], singles, 1)

    def test_rejects_missing_batches_and_wrong_clock(self):
        with self.assertRaisesRegex(ValueError, 'observation gaps'):
            self.check([0, 3, 0, 2], [], 0)
        with self.assertRaisesRegex(ValueError, 'measured clocks'):
            self.check([0, 3, 0, 2], [], 2, ticks=6)

    def test_rejects_missing_and_negative_advance(self):
        for advances in ([0, 3, 2], [0, -1, 0, 2]):
            with self.subTest(advances=advances), self.assertRaisesRegex(ValueError, 'per-callback'):
                self.check(advances, [], 2)
        with self.assertRaisesRegex(ValueError, 'measured clocks'):
            self.check([0, 3, 0, 2], [], 2, callbacks=[10, 20, 30, 39])

    def test_rejects_no_progress(self):
        with self.assertRaisesRegex(ValueError, 'No observed semantic progress'):
            self.check([0, 0, 0, 0], [], 0)
