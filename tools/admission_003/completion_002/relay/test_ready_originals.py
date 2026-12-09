"""Identity and single-write adversaries for three frozen original manual routes."""
import unittest
from unittest.mock import patch

import exact_source_relay as relay
import test_scientific_successor as shared

EXPECTED = {
    'palette-backend': ('palette-shader-qualification.yml',
        '20391f7b49095f62afd9b4f8495b5f366510af1d99bd2217260385b057e4949f'),
    'gentek2048': ('gentek2048-qualification.yml',
        '48d044b3b5ce575897ee577bae77647f2858bfd02cb7837814eccba6132d1c91'),
    'desktop-packet': ('play-desktop-packet.yml',
        '2a89936d2f960a7cd4a2e2549853a4ac70e85fa7fadd5722b33a51e8a9f40fba'),
}


class ReadyOriginals(unittest.TestCase):
    def exercise(self, phase, **options):
        helper = shared.FixedScientificControls()
        self.addCleanup(helper.doCleanups)
        return helper.exercise(phase, **options)

    def test_exact_original_no_input_single_dispatch(self):
        for phase, (workflow, _) in EXPECTED.items():
            with self.subTest(phase=phase):
                receipt, writes, _, error = self.exercise(phase)
                self.assertIsNone(error)
                self.assertEqual(writes, [['gh', 'workflow', 'run', workflow,
                    '--repo', relay.REPOSITORY, '--ref', relay.BRANCH]])
                self.assertEqual(receipt['inputs'], {})
                self.assertEqual(receipt['new_run_ids'], [10001])
                self.assertFalse(receipt['qualification_claimed'])
                self.assertFalse(receipt['runtime_publication_performed'])

    def test_immutable_workflow_hash_and_no_input_defaults(self):
        for phase, identity in EXPECTED.items():
            with self.subTest(phase=phase):
                self.assertEqual(relay.FIXED_SCIENTIFIC[phase], identity)
                with self.assertRaisesRegex(ValueError, 'hash differs'):
                    relay.fixed_scientific_inputs(phase, shared.DERIVED_RAW, shared.SOURCE)
                for raw in (shared.COLUMN_RAW,
                        shared.DERIVED_RAW.replace(b'workflow_dispatch:', b'push:')):
                    with patch.dict(relay.FIXED_SCIENTIFIC, shared.pins(phase, raw)):
                        with self.assertRaises(ValueError):
                            relay.fixed_scientific_inputs(phase, raw, shared.SOURCE)

    def test_prior_exact_source_second_page_refuses_every_outcome(self):
        for phase in EXPECTED:
            for outcome in ('success', 'failure', 'cancelled', None):
                with self.subTest(phase=phase, outcome=outcome):
                    rows = [shared.prior_row(i + 1, phase) for i in range(100)]
                    row = shared.prior_row(101, phase, shared.SOURCE)
                    row['conclusion'] = outcome
                    _, writes, _, error = self.exercise(phase, first=rows + [row])
                    self.assertIsInstance(error, ValueError)
                    self.assertEqual(writes, [])

    def test_second_inventory_race_refuses(self):
        for phase in EXPECTED:
            _, writes, _, error = self.exercise(phase,
                second=[shared.prior_row(1, phase, shared.SOURCE)])
            self.assertIsInstance(error, ValueError)
            self.assertEqual(writes, [])

    def test_source_tree_pristine_workflow_and_lease_mismatches_refuse(self):
        for phase in EXPECTED:
            for condition in ('dirty', 'foreign', 'wrong_tree', 'drift', 'stale', 'late_stale'):
                with self.subTest(phase=phase, condition=condition):
                    _, writes, _, error = self.exercise(phase, **{condition: True})
                    self.assertIsInstance(error, ValueError)
                    self.assertEqual(writes, [])

    def test_request_cannot_supply_workflow_input_command_or_publication(self):
        for phase in EXPECTED:
            relay.validate_request(shared.request(phase))
            for field in ('workflow', 'inputs', 'command', 'fresh_run', 'qualification_run'):
                with self.assertRaises(ValueError):
                    relay.validate_request({**shared.request(phase), field: 'foreign'})

    def test_uncertain_write_is_never_retried(self):
        for phase in EXPECTED:
            receipt, writes, _, error = self.exercise(phase, uncertain=True)
            self.assertIsInstance(error, RuntimeError)
            self.assertEqual(len(writes), 1)
            self.assertIn('outcome not yet known', receipt['status'])
            self.assertNotIn('complete_dispatch', receipt)

    def test_incomplete_duplicate_and_foreign_inventories_refuse(self):
        for phase in EXPECTED:
            foreign = shared.prior_row(1, phase)
            foreign['workflow_id'] = 43
            for options in ({'incomplete': True}, {'first': [foreign]},
                    {'first': [shared.prior_row(1, phase)] * 2}):
                _, writes, _, error = self.exercise(phase, **options)
                self.assertIsInstance(error, ValueError)
                self.assertEqual(writes, [])

    def test_accepted_write_without_immediate_run_never_redispatches(self):
        for phase in EXPECTED:
            receipt, writes, _, error = self.exercise(phase, after=[])
            self.assertIsNone(error)
            self.assertEqual(len(writes), 1)
            self.assertEqual(receipt['new_run_ids'], [])


if __name__ == '__main__':
    unittest.main()
