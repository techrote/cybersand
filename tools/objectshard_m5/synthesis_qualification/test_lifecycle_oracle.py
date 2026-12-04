"""Adverse value controls; no synthetic receipt is actual-engine evidence."""
import copy
import unittest
from reduce_lifecycle import reduce_lifecycle, motion_ledger, retired, closed_inventory
from test_engine_oracle import synthetic_transfer


def counts():
    value = [0]*256
    value[1], value[43] = 2048, 18
    return value


def partial_report():
    transfer = synthetic_transfer()
    prepared = {"ok": True, "phase": "Prepared", "pending": True, "tick": 1,
                "transaction": "17", "held_atoms": 0, "committed_atoms": 0,
                "world_credited_atoms": 0, "capture": {"owns_material": False}}
    cancelled = {**copy.deepcopy(prepared), "phase": "Cancelled", "pending": False}
    return {"ok": False, "failures": ["other actual lifecycle case failed"],
            "chemical_transformations_are_separate_observations": True,
            "canonical_405_matched_cases": "NOT_RUN",
            "completed_transfers": [{"case_id": "synthesis-lifecycle-after-cancellation", "transfer": transfer}],
            "records": [{"case_id": "synthesis-lifecycle-precommit-cancellation",
                         "initial_material_counts": counts(), "final_material_counts": counts(),
                         "preparation": prepared, "cancellation": cancelled, "stale_source": {"ok": False}}]}


def moving():
    return {"motion_active": "9", "motion_held": False,
            "motion": [{"serial": str(i+1), "material": 43, "position": [24+i%3, 40+i//3],
                        "velocity_q": [0, 9]} for i in range(9)],
            "debris": {"active": "9", "admitted": "9", "deposited": "0", "revoked": "0",
                       "launch_x": 0, "launch_y": 0, "gravity_y": 81, "clamp_y": 0,
                       "contact_x": 0, "contact_y": 0, "revoked_x": 0, "revoked_y": 0}}


class LifecycleOracleTests(unittest.TestCase):
    def test_failed_campaign_cannot_become_pass(self):
        report = partial_report()
        with self.assertRaises(ValueError):
            reduce_lifecycle(report)
        result = reduce_lifecycle(report, allow_failed=True)
        self.assertFalse(result["ok"])
        self.assertEqual(len(result["transfers"]), 1)
        self.assertEqual(result["chemical_closed_inventory"], "NOT_REGISTERED")
        report.update(ok=True, failures=[])
        with self.assertRaises(ValueError):
            reduce_lifecycle(report)

    def test_precommit_and_full_census_negative_controls(self):
        mutations = [
            lambda r: r["records"][0]["final_material_counts"].__setitem__(43, 17),
            lambda r: r["records"][0]["final_material_counts"].pop(),
            lambda r: r["records"][0]["initial_material_counts"].__setitem__(0, 1),
            lambda r: r["records"][0]["preparation"].update(held_atoms=9),
            lambda r: r["records"][0]["cancellation"].update(tick=2),
            lambda r: r["records"][0]["cancellation"].update(transaction="18"),
            lambda r: r["records"][0]["stale_source"].update(ok=True),
            lambda r: r["completed_transfers"].append(copy.deepcopy(r["completed_transfers"][0])),
        ]
        for i, mutate in enumerate(mutations):
            with self.subTest(case=i):
                report = partial_report(); mutate(report)
                with self.assertRaises(ValueError):
                    reduce_lifecycle(report, allow_failed=True)

    def test_motion_ledger_rejects_unaccounted_claim_or_impulse(self):
        self.assertEqual(motion_ledger(moving())["represented_momentum_q"], [0, 81])
        mutations = [
            lambda s: s["motion"].pop(),
            lambda s: s["motion"][1].update(serial="1"),
            lambda s: s["motion"][1].update(position=[24, 40]),
            lambda s: s["motion"][0].update(material=2),
            lambda s: s["motion"][0].update(velocity_q=[0, 10]),
            lambda s: s["debris"].update(gravity_y=80),
            lambda s: s["debris"].update(admitted="10"),
        ]
        for i, mutate in enumerate(mutations):
            with self.subTest(case=i):
                status = moving(); mutate(status)
                with self.assertRaises(ValueError):
                    motion_ledger(status)

    def test_retirement_requires_actual_population_and_bounded_duration(self):
        status = moving()
        status.update(motion_active="0", motion=[])
        status["debris"].update(active="0", deposited="9", contact_y=-81)
        rest = {"ok": True, "status": status, "completed_intervals": 3, "interval_usec": [10, 20, 30]}
        self.assertEqual(retired(rest, 9)["deposited"], 9)
        status["debris"].update(deposited="8", revoked="1")
        with self.assertRaises(ValueError):
            retired(rest, 9)
        status["debris"].update(deposited="9", revoked="0")
        rest["completed_intervals"] = 4
        with self.assertRaises(ValueError):
            retired(rest, 9)


if __name__ == "__main__":
    unittest.main()
