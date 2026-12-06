"""The recovered 4/6-worker censoring must not widen the old registration."""
import unittest

import extended_controls as protocol


class RegisteredForestPopulation(unittest.TestCase):
    def test_old_contract_remains_exact_and_rejects_new_worker_counts(self):
        self.assertEqual(protocol.registration([1, 2], 1), {
            "schema": "cybersand.material-closure-004.extended-controls-registration.v1",
            "case": "botanical-forest-8192x1024", "width": 8192, "height": 1024,
            "ticks": 32768, "workers": [1, 2], "blocks": 1,
            "first_order": ["control", "candidate", "candidate", "control"],
            "alternate_blocks": True, "original_native_budget_seconds": 600,
            "supplementary_native_budget_seconds": 3600, "wall_watchdog_seconds": 4200,
            "candidate_feasibility_native_seconds": 600, "native_timer_changed": False,
            "original_requirement_changed": False, "owner_adjudication_required": True,
        })
        for workers in ([4], [6], [1, 2, 4, 6]):
            with self.subTest(workers=workers), self.assertRaises(ValueError):
                protocol.registration(workers, 1)

    def test_complete_population_has_separate_apparatus_and_explicit_registration(self):
        population = protocol.COMPLETE_POPULATION
        for workers in ([1], [2], [4], [6], [1, 2, 4, 6]):
            with self.subTest(workers=workers):
                reg = protocol.registration(workers, 1, population)
                self.assertEqual(reg["registered_workers"], [1, 2, 4, 6])
                self.assertEqual(reg["candidate_feasibility_native_seconds"], 600)
                self.assertEqual(reg["ticks"], 32768)
                self.assertFalse(reg["original_requirement_changed"])
                self.assertEqual(reg["population"], population)
                self.assertEqual(reg["schema"],
                                 "cybersand.megaflora-008.extended-controls-registration.v1")
        self.assertNotEqual(protocol.apparatus(population), protocol.APPARATUS)
        self.assertEqual(protocol.apparatus(protocol.ORIGINAL_POPULATION), protocol.APPARATUS)

    def test_ambiguous_unregistered_or_duplicate_populations_are_refused(self):
        for workers in ([], [3], [8], [1, 1], [4, 2], [1, 2, 4, 6, 8]):
            with self.subTest(workers=workers), self.assertRaises(ValueError):
                protocol.registration(workers, 1, protocol.COMPLETE_POPULATION)
        with self.assertRaises(ValueError):
            protocol.registration([1], 1, "unknown")
        for blocks in (0, 3):
            with self.subTest(blocks=blocks), self.assertRaises(ValueError):
                protocol.registration([1], blocks, protocol.COMPLETE_POPULATION)


if __name__ == "__main__":
    unittest.main()
