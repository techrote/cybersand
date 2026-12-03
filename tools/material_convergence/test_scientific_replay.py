"""Refuse stale source, reduced original populations and false retirement evidence."""
from copy import deepcopy
import json
import unittest

import scientific_replay as subject


class ScientificReplay(unittest.TestCase):
    def setUp(self):
        self.request = json.loads((subject.ROOT / "tools/material_convergence/scientific_replay_request.json").read_text())

    def test_frozen_original_request(self):
        subject.validate_request(self.request, subject.FINAL)

    def test_stale_candidate_and_changed_controls_are_refused(self):
        for field in ("candidate_ref", "botanical_control", "residency_control"):
            value = deepcopy(self.request)
            value[field] = "a" * 40
            with self.subTest(field=field), self.assertRaises(ValueError):
                subject.validate_request(value, subject.FINAL)
        with self.assertRaises(ValueError):
            subject.validate_request(self.request, "a" * 40)

    def test_partial_population_and_budget_override_are_refused(self):
        for change in ({"phases": ["monumental", "largest"]}, {"native_budget": 3600},
                       {"original_admission_changed": True}, {"original_admission_changed": 0}):
            value = {**self.request, **change}
            with self.subTest(change=change), self.assertRaises(ValueError):
                subject.validate_request(value, subject.FINAL)

    def rows(self):
        phases = ["process-baseline", "ordinary-resident", "botanical-resident", "cleared-live-world", "world-destroyed"]
        return [{"phase": phase, "generation": int(index > 0), "botanical_chunks": 512,
                 "configured_workers": 4, "observed_workers": 4,
                 "resident_chunks": 512 if index in (1, 2) else 0,
                 "process_threads": 1 if index in (0, 4) else 4,
                 "malloc_mapped_bytes": 0 if index in (0, 4) else 100}
                for index, phase in enumerate(phases)]

    def test_complete_residency_population(self):
        subject.validate_residency_rows(self.rows(), 1, 512, 4)

    def test_missing_phase_and_reordered_generation_are_refused(self):
        with self.assertRaises(ValueError):
            subject.validate_residency_rows(self.rows()[:-1], 1, 512, 4)
        rows = self.rows()
        rows[2]["generation"] = 2
        with self.assertRaises(ValueError):
            subject.validate_residency_rows(rows, 1, 512, 4)

    def test_unsupported_workers_and_smaller_resident_extent_are_refused(self):
        for key, value in (("observed_workers", 2), ("configured_workers", 2), ("resident_chunks", 511)):
            rows = self.rows()
            rows[1][key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                subject.validate_residency_rows(rows, 1, 512, 4)

    def test_remaining_thread_or_mapped_bytes_do_not_pass_retirement(self):
        for key, value in (("process_threads", 2), ("malloc_mapped_bytes", 1)):
            rows = self.rows()
            rows[-1][key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                subject.validate_residency_rows(rows, 1, 512, 4)

    def test_retained_apparatus_has_exact_historical_bytes(self):
        for path, expected in subject.RETAINED.items():
            self.assertEqual(expected, subject.digest_bytes((subject.ROOT / path).read_bytes()), path)


if __name__ == "__main__":
    unittest.main()
