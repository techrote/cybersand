"""Fail-closed receipt checks; these synthetic rows are not native evidence."""
import unittest

import mutation_oracle as oracle


def complete_log():
    rows = [f"BOTANICAL_MUTATION_WORKERS family={family} chunk={chunk} configured={workers} "
            f"observed={0 if family == 'serial' else min(workers, 2)}"
            for family, chunk, workers in sorted(oracle.EXPECTED_WORKERS)]
    return "\n".join([*rows, "BOTANICAL_EPOCH_VETO overlaps=300 scans=200 releases=100",
                      "BOTANICAL_MUTATION PASS checks=33000 cache_hits=3000000 certificates=1700000", ""])


class MutationOracleReceipts(unittest.TestCase):
    def test_complete_scope_preserves_actual_worker_limits(self):
        result = oracle.inspect_log(complete_log())
        self.assertEqual(len(result["workers"]), 19)
        self.assertEqual(result["epoch_veto"]["releases"], 100)
        self.assertTrue(any(row["configured"] == 6 and row["observed"] == 2 for row in result["workers"]))
        self.assertFalse(result["wave_restore_support_claimed"])

    def test_missing_wave_or_geometry_is_not_full_coverage(self):
        for prefix in ("BOTANICAL_MUTATION_WORKERS family=wave chunk=128 configured=4",
                       "BOTANICAL_MUTATION_WORKERS family=phased chunk=18 configured=6"):
            with self.subTest(prefix=prefix), self.assertRaisesRegex(ValueError, "coverage"):
                oracle.inspect_log("\n".join(row for row in complete_log().splitlines()
                                             if not row.startswith(prefix)))

    def test_duplicate_scope_or_success_is_refused(self):
        for row in (complete_log().splitlines()[0], complete_log().splitlines()[-1]):
            with self.subTest(row=row), self.assertRaises(ValueError):
                oracle.inspect_log(complete_log() + row + "\n")

    def test_failed_or_empty_oracle_is_refused(self):
        for value in ("", complete_log() + "BOTANICAL_MUTATION FAIL checks=1\n",
                      complete_log().replace("cache_hits=3000000", "cache_hits=0")):
            with self.subTest(value=value[-80:]), self.assertRaises(ValueError):
                oracle.inspect_log(value)

    def test_refinement_must_actually_execute(self):
        for value in (complete_log().replace(" releases=100", " releases=0"),
                      complete_log().replace(" releases=100", " releases=201"),
                      complete_log().replace("BOTANICAL_EPOCH_VETO", "OLD_VETO")):
            with self.subTest(value=value[-160:]), self.assertRaisesRegex(ValueError, "refinement"):
                oracle.inspect_log(value)

    def test_actual_participants_cannot_exceed_requested_workers(self):
        value = complete_log().replace("configured=1 observed=1", "configured=1 observed=2")
        with self.assertRaisesRegex(ValueError, "participation"):
            oracle.inspect_log(value)


if __name__ == "__main__":
    unittest.main()
