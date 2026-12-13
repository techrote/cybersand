import copy
import tempfile
import unittest
from collections import Counter
from pathlib import Path

from compare_rapier_adversarial_closure import (
    LEDGER, NONPASS, SOURCE, TARGET, build_report, compare_groups,
    historical_rows, load)


class ClosureComparisonTests(unittest.TestCase):
    def setUp(self):
        self.ledger = load(LEDGER)

    def test_all_historical_nonpasses_preserved(self):
        rows = historical_rows(self.ledger)
        self.assertEqual(len(rows), 75)
        self.assertEqual(Counter(r['original'] for r in rows), NONPASS)

    def test_duplicate_identity_rejected(self):
        duplicate = copy.deepcopy(self.ledger)
        duplicate['rows'][1] = copy.deepcopy(duplicate['rows'][0])
        with self.assertRaises(ValueError):
            historical_rows(duplicate)

    def test_historical_upgrade_rejected(self):
        self.ledger['rows'][0]['new_result'] = 'PASS'
        with self.assertRaisesRegex(ValueError, 'historical_verdict_modified'):
            historical_rows(self.ledger)

    def test_grouping_does_not_relabel_old_fail(self):
        old = [{'suite': 'corpus', 'case_id': 'x', 'bodies': 32, 'original': 'FAIL',
                'ordinal': 2, 'classification': 'UNRESOLVED'}]
        fresh = [{'suite': 'corpus', 'case': 'x', 'bodies': 32, 'label': 'new',
                  'disposition': 'PASS'}]
        self.assertEqual(compare_groups(old, fresh)[0]['historical_counts'], {'FAIL': 1})
        self.assertEqual(compare_groups(old, fresh)[0]['fresh_counts'], {'PASS': 1})
        self.assertEqual(compare_groups(old, fresh)[0]['comparison_scope'], 'GROUP_COUNTS_ONLY')
        self.assertEqual(compare_groups(old, [])[0]['comparison_scope'], 'CARDINALITY_DIFFERS_OR_NOT_RUN')

    def test_missing_campaign_not_a_pass(self):
        with tempfile.TemporaryDirectory() as directory:
            report = build_report(Path(directory), 'linux', 'direct', SOURCE, TARGET, 'full')
        self.assertFalse(report['custody_valid'])
        self.assertEqual(len(report['custody_errors']), 7)
        self.assertEqual(report['fresh_counts'], {})
        self.assertFalse(report['historical_verdicts_changed'])


if __name__ == '__main__':
    unittest.main()
