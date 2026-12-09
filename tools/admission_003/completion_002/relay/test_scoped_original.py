"""Adversaries for the bounded original34-job scoped dispatch route."""
import unittest
from unittest.mock import patch

import exact_source_relay as relay
import test_scientific_successor as shared


class ScopedOriginal(unittest.TestCase):
    def exercise(self, **options):
        helper = shared.FixedScientificControls()
        self.addCleanup(helper.doCleanups)
        return helper.exercise('scoped', **options)

    def test_exact_original_no_input_dispatch(self):
        receipt, writes, _, error = self.exercise()
        self.assertIsNone(error)
        self.assertEqual(writes, [['gh', 'workflow', 'run', 'admission-003-completion-002.yml',
            '--repo', relay.REPOSITORY, '--ref', relay.BRANCH]])
        self.assertEqual(receipt['inputs'], {})
        self.assertEqual(receipt['new_run_ids'], [10001])
        self.assertFalse(receipt['qualification_claimed'])
        self.assertFalse(receipt['runtime_publication_performed'])

    def test_prior_exact_source_on_second_page_refuses_every_outcome(self):
        for outcome in ('success', 'failure', 'cancelled', None):
            rows = [shared.prior_row(i + 1, 'scoped') for i in range(100)]
            row = shared.prior_row(101, 'scoped', shared.SOURCE); row['conclusion'] = outcome
            _, writes, _, error = self.exercise(first=rows + [row])
            self.assertIsInstance(error, ValueError)
            self.assertEqual(writes, [])

    def test_second_inventory_new_source_race_refuses(self):
        _, writes, _, error = self.exercise(second=[shared.prior_row(1, 'scoped', shared.SOURCE)])
        self.assertIsInstance(error, ValueError); self.assertEqual(writes, [])

    def test_source_tree_dirty_and_original_workflow_drift_refuse(self):
        for condition in ('dirty', 'foreign', 'wrong_tree', 'drift'):
            _, writes, _, error = self.exercise(**{condition: True})
            self.assertIsInstance(error, ValueError); self.assertEqual(writes, [])

    def test_stale_first_or_write_lease_refuses(self):
        for condition in ('stale', 'late_stale'):
            _, writes, _, error = self.exercise(**{condition: True})
            self.assertIsInstance(error, ValueError); self.assertEqual(writes, [])

    def test_request_cannot_supply_workflow_inputs_or_publication(self):
        relay.validate_request(shared.request('scoped'))
        for field in ('workflow', 'inputs', 'command', 'fresh_run', 'qualification_run'):
            with self.assertRaises(ValueError):
                relay.validate_request({**shared.request('scoped'), field: 'foreign'})

    def test_original_hash_and_manual_defaults_are_immutable(self):
        self.assertEqual(relay.FIXED_SCIENTIFIC['scoped'], (
            'admission-003-completion-002.yml',
            '04b4a556fb45232c09a2014e55ae47877e946f38a8a3ead4a348a0d9b154c6f3'))
        with self.assertRaisesRegex(ValueError, 'hash differs'):
            relay.fixed_scientific_inputs('scoped', shared.DERIVED_RAW, shared.SOURCE)
        for raw in (shared.COLUMN_RAW, shared.DERIVED_RAW.replace(b'workflow_dispatch:', b'push:')):
            with patch.dict(relay.FIXED_SCIENTIFIC, shared.pins('scoped', raw)), self.assertRaises(ValueError):
                relay.fixed_scientific_inputs('scoped', raw, shared.SOURCE)

    def test_uncertain_write_occurs_once_and_stays_unqualified(self):
        receipt, writes, _, error = self.exercise(uncertain=True)
        self.assertIsInstance(error, RuntimeError); self.assertEqual(len(writes), 1)
        self.assertIn('outcome not yet known', receipt['status'])
        self.assertNotIn('complete_dispatch', receipt)

    def test_incomplete_duplicate_and_foreign_inventory_refuse(self):
        foreign = shared.prior_row(1, 'scoped'); foreign['workflow_id'] = 43
        for options in ({'incomplete': True}, {'first': [foreign]},
                {'first': [shared.prior_row(1, 'scoped')] * 2}):
            _, writes, _, error = self.exercise(**options)
            self.assertIsInstance(error, ValueError); self.assertEqual(writes, [])

    def test_no_run_readback_never_redispatches(self):
        receipt, writes, _, error = self.exercise(after=[])
        self.assertIsNone(error); self.assertEqual(len(writes), 1)
        self.assertEqual(receipt['new_run_ids'], [])


if __name__ == '__main__':
    unittest.main()
