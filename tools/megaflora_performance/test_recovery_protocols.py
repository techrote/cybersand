from __future__ import annotations

import copy
import unittest

import extended_controls
import recovery_protocols as protocol
import recovery_protocols_review as review


class MaturityContractTests(unittest.TestCase):
    def rows(self, quiet_start=8294, end=8550):
        return [{"tick": tick, "visited_cells": 0 if tick >= quiet_start else 1,
                 "active_blocks_after": 0 if tick >= quiet_start - 1 else 1} for tick in range(1, end + 1)]

    def test_first_cut_is_before_update_after_256_complete_quiet_updates(self):
        self.assertEqual(review.first_eligible_cut(self.rows()), (8550, 256))
        self.assertIsNone(review.first_eligible_cut(self.rows(end=8549))[0])

    def test_already_quiet_population_is_not_refused_for_more_than_256_quiet_updates(self):
        # The current expanded M2 fixture is later, but the observer's minimum
        # quiet duration must remain consistent with its native >= predicate.
        rows = self.rows(quiet_start=100, end=8193)
        event = {"before_tick": 8193, "consecutive_zero_work_rest": 8093,
                 "qualifying_start_tick": 8193 - 256}
        self.assertEqual(review.first_eligible_cut(rows), (8193, 8093))
        review.validate_cut_boundary(rows, event)
        for key, value in (("consecutive_zero_work_rest", 256), ("qualifying_start_tick", 100),
                           ("before_tick", 8194)):
            with self.subTest(key=key), self.assertRaises(ValueError):
                review.validate_cut_boundary(rows, event | {key: value})

    def test_single_quiet_tick_or_zero_growth_does_not_establish_rest(self):
        rows = self.rows()
        rows[8400]["visited_cells"] = 1
        self.assertIsNone(review.first_eligible_cut(rows)[0])
        rows = self.rows()
        rows[8400]["active_blocks_after"] = 1
        self.assertIsNone(review.first_eligible_cut(rows)[0])

    def test_equal_post_damage_duration_restores_all_358_missing_updates(self):
        self.assertEqual(protocol.POST_DAMAGE_UPDATES, 8193)
        self.assertEqual(review.endpoint("maturity-conditioned", 8550), 16384)
        self.assertEqual(review.endpoint("matched-post-damage", 8550), 16742)
        self.assertEqual(16742 - 8550 + 1, 8193)
        self.assertEqual(16384 - 8550 + 1, 7835)
        for mode, cut in (("historical", 8192), ("matched-post-damage", 8192), ("matched-post-damage", 16385)):
            with self.assertRaises(ValueError):
                review.endpoint(mode, cut)

    def test_original_registration_remains_separate(self):
        reg = protocol.registration([1, 4])
        self.assertFalse(reg["original_requirement_changed"])
        self.assertEqual(reg["historical"]["cut_before_tick"], 8192)
        self.assertEqual(reg["historical"]["total_ticks"], 16384)
        self.assertEqual(reg["historical"]["native_budget_seconds"], 600)
        ext = extended_controls.registration([1, 2], 2)
        self.assertEqual(ext["ticks"], 32768)
        self.assertEqual(ext["original_native_budget_seconds"], 600)
        self.assertEqual(ext["supplementary_native_budget_seconds"], 3600)
        self.assertTrue(ext["owner_adjudication_required"])

    def test_actual_process_must_join_the_built_linker_output(self):
        self.assertEqual(review.linked_output({"processes": [{"command": ["g++", "probe.cpp", "world.o", "-o", "/evidence/build/control/probe"]}]}),
                         "/evidence/build/control/probe")
        self.assertEqual(review.linked_output({"processes": [{"command": ["cl", "probe.cpp", "/FeC:/evidence/probe.exe"]}]}),
                         "C:/evidence/probe.exe")
        with self.assertRaises(ValueError):
            review.linked_output({"processes": [{"command": ["g++", "probe.cpp"]}]})


class SiteAccountingTests(unittest.TestCase):
    def fixture(self):
        removed = [{"x": 256, "y": 789, "material": 167, "state_b": 34},
                   {"x": 257, "y": 789, "material": 168, "state_b": 34}]
        events = [
            {"tick": 8550, "site": 0, "before_material": 0, "before_state_b": 0, "after_material": 167, "after_state_b": 34},
            {"tick": 8550, "site": 1, "before_material": 0, "before_state_b": 0, "after_material": 168, "after_state_b": 34},
            {"tick": 8551, "site": 0, "before_material": 167, "before_state_b": 34, "after_material": 0, "after_state_b": 0},
            {"tick": 8552, "site": 0, "before_material": 0, "before_state_b": 0, "after_material": 169, "after_state_b": 34}]
        positions = [
            {"tick": 8550, "occupied": 2, "same_material": 2, "same_material_role": 2, "same_material_role_parent": 2,
             "arrivals": 2, "departures": 0, "ever_occupied": 2},
            {"tick": 8551, "occupied": 1, "same_material": 1, "same_material_role": 1, "same_material_role_parent": 1,
             "arrivals": 0, "departures": 1, "ever_occupied": 2},
            {"tick": 8552, "occupied": 2, "same_material": 1, "same_material_role": 1, "same_material_role_parent": 1,
             "arrivals": 1, "departures": 0, "ever_occupied": 2}]
        return removed, events, positions

    def test_reoccupation_is_distinct_from_same_tissue_and_cumulative_arrivals(self):
        result = review.reduce_site_ledger(*self.fixture(), 8550, 8552)
        self.assertEqual(result["erased_sites_occupied_at_end"], 2)
        self.assertEqual(result["erased_sites_same_material_role_at_end"], 1)
        self.assertEqual(result["erased_site_arrivals"], 3)
        self.assertEqual(result["erased_site_departures"], 1)

    def test_missing_or_stale_events_and_missing_intermediate_rows_refuse(self):
        removed, events, positions = self.fixture()
        mutations = []
        omitted = copy.deepcopy(events)
        omitted.pop(2)
        mutations.append((removed, omitted, positions))
        stale = copy.deepcopy(events)
        stale[2]["before_state_b"] = 2
        mutations.append((removed, stale, positions))
        mutations.append((removed, events, [positions[0], positions[-1]]))
        duplicated = copy.deepcopy(events)
        duplicated.insert(0, duplicated[0])
        mutations.append((removed, duplicated, positions))
        for args in mutations:
            with self.assertRaises(ValueError):
                review.reduce_site_ledger(*args, 8550, 8552)

    def test_dense_checkpoint_disagrees_even_when_event_totals_match(self):
        with self.assertRaises(ValueError):
            review.reduce_site_ledger(*self.fixture(), 8550, 8552,
                                      checkpoint_states={8552: [(167, 34), (168, 34)]})


class StructuralObservationTests(unittest.TestCase):
    def test_parent_paths_distinguish_anchor_missing_and_cycle(self):
        # Stem at (1,0) points left to anchor; (3,0) points right to
        # (4,0), which points left. (7,0) has an absent parent above it.
        flora = {0: (167, 0, 0, 20), 1: (167, 0, 2 | 6 << 3, 20),
                 3: (167, 0, 2 | 2 << 3, 20), 4: (167, 0, 2 | 6 << 3, 20),
                 7: (167, 0, 2, 20)}
        self.assertEqual(review.graph_outcomes(flora), {0: "anchor", 1: "anchor", 3: "cycle", 4: "cycle", 7: "missing-parent"})

    def test_row_boundary_is_not_a_false_parent_connection(self):
        flora = {2047: (167, 0, 2 | 2 << 3, 20), 2048: (167, 0, 0, 20)}
        self.assertEqual(review.graph_outcomes(flora)[2047], "missing-parent")

    def test_development_is_not_nutrient_credit_and_donor_uses_full_carrier(self):
        raw = bytearray(review.HEADER + bytes(review.WIDTH * review.HEIGHT * review.CELL.size))
        samples = [(167, 3 << 8 | 10, 0, 20), (56, 65535, 0, 20), (134, 0, 0, 20),
                   (140, 0, 0, 20), (139, 0, 0, 20), (166, 300, 0, 20)]
        for index, item in enumerate(samples):
            review.CELL.pack_into(raw, len(review.HEADER) + index * review.CELL.size, *item)
        self.assertEqual(review.resource_totals(raw), {"botanical_credit": 10, "soil_credit_potential": 88,
                         "donor_credit_potential": 492, "total_credited_potential": 590})


if __name__ == "__main__":
    unittest.main()
