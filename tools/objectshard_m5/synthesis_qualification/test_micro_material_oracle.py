"""Synthetic compact credit controls; never actual physical evidence."""
import copy
import math
import unittest
from test_engine_oracle import synthetic_transfer
from reduce_micro_material import reduce_micro_transfer, reduce_compact_disposal, raw_physical


def synthetic_micro():
    r = synthetic_transfer()
    r.update(destination="microfragment", native_credit=[], held_inventory=[], full_body_count=16, active_full_body_count=16)
    r["capture"]["proposed_pose"] = [24, 40, 0, 0, 0, 0]
    r["microfragment"] = {"active": True, "quarantined": False, "capacity_slots": 1, "capacity_atoms": 64,
        "capacity_shapes": 16, "inventory": copy.deepcopy(r["capture"]["atoms"]), "completed_native_tick": "1",
        "observation": {"transaction": "18", "destination_generation": "1", "owner_generation": "1", "resource_id": "500",
            "space_id": "100", "component_digest": r["capture"]["component_digest"], "completed_tick": "1"},
        "installation": {"resource_id": "500", "space_id": "100", "admitted_space_id": "100", "installed": True,
                         "verified": True, "pose": [24, 40, 0, 0, 0, 0]}}
    a = {"direct_state_available": True, "resource_id": "500", "space_id": "100", "component_digest": r["capture"]["component_digest"],
        "owner_generation": "1", "destination_generation": "1", "mass": 9, "inertia": 13.5,
        "effective_inverse_mass": 1/9, "effective_inverse_inertia": 1/13.5, "com": [1.5, 1.5], "effective_local_com": [1.5, 1.5],
        "pose": [24, 40, 0], "velocity": [0, 0, 0], "shapes": [{"resource_id": "501", "half_extents": [1.5, 1.5],
        "transform": [1, 0, 0, 1, 1.5, 1.5]}]}
    return r, a


class MicroMaterialOracleTests(unittest.TestCase):
    def test_completed_orientation_retains_native_winding(self):
        r, a = synthetic_micro()
        capture = reduce_micro_transfer(r, a)[0]["capture"]
        for winding in (-3, -1, 0, 1, 2):
            with self.subTest(winding=winding):
                pose = [24, 40, winding*math.tau, 0, 0, 0]
                self.assertEqual(raw_physical(a, capture, 500, 100, pose)["mass"], 9)
        # A full turn is an equivalent completed orientation, not evidence of
        # permitted continuous angular travel within a mechanical segment.
        for angle in (0.001, math.pi, -math.pi):
            with self.subTest(wrong_phase=angle):
                with self.assertRaises(ValueError):
                    raw_physical(a, capture, 500, 100, [24, 40, math.tau+angle, 0, 0, 0])
        for angle in (math.tau, -math.tau, math.nan, math.inf, -math.inf, True):
            with self.subTest(invalid_actual=angle):
                changed = copy.deepcopy(a); changed["pose"][2] = angle
                with self.assertRaises(ValueError):
                    raw_physical(changed, capture, 500, 100, [24, 40, 0, 0, 0, 0])

    def test_physical_retirement_preserves_material_authority(self):
        r, a = synthetic_micro()
        source, reduced = reduce_micro_transfer(r, a)
        disposal = {"raw_resources_empty": True, "natural_material_retirement": False,
            "retained_micro_atoms_before": 9, "inventory_after_physical_retirement": copy.deepcopy(r["capture"]["atoms"]),
            "resource_retirement": {"body_freed": True, "natural_material_retirement": False,
                "scope": "explicit_whole_owner_disposal", "resource_id": "500", "space_id": "100",
                "owner_generation": "1", "completed_tick": "1", "shape_count": 1}}
        def check(value): return reduce_compact_disposal(value, source["capture"], 500, 100, 1, 1, 1)
        self.assertEqual(check(disposal)["exact_material_atoms_retained_until_world_disposal"], 9)
        for mutate in (lambda d: d["inventory_after_physical_retirement"].pop(),
                       lambda d: d["resource_retirement"].update(resource_id="501"),
                       lambda d: d["resource_retirement"].update(body_freed=False),
                       lambda d: d["resource_retirement"].update(completed_tick="2"),
                       lambda d: d["resource_retirement"].update(natural_material_retirement=True)):
            changed = copy.deepcopy(disposal); mutate(changed)
            with self.assertRaises(ValueError): check(changed)

    def test_credit_value_proof_and_adverse_controls(self):
        r, a = synthetic_micro()
        self.assertEqual(reduce_micro_transfer(r, a)[1]["atoms"], 9)
        mutations = [
            lambda r, a: r["microfragment"]["inventory"].pop(),
            lambda r, a: r["microfragment"]["inventory"][0].update(state_a=1),
            lambda r, a: r["microfragment"].update(capacity_slots=2),
            lambda r, a: r["microfragment"].update(quarantined=True),
            lambda r, a: r["microfragment"]["observation"].update(transaction="19"),
            lambda r, a: r["microfragment"]["observation"].update(completed_tick="2"),
            lambda r, a: r["native_credit"].append({"material": 43}),
            lambda r, a: a.update(resource_id="101"), lambda r, a: a.update(space_id="200"),
            lambda r, a: a.update(owner_generation="2"), lambda r, a: a.update(component_digest="0"),
            lambda r, a: a.update(mass=25), lambda r, a: a["pose"].__setitem__(0, 25),
            lambda r, a: a["shapes"][0].update(half_extents=[2.5, 1.5])]
        for i, mutate in enumerate(mutations):
            with self.subTest(case=i):
                r, a = synthetic_micro(); mutate(r, a)
                with self.assertRaises(ValueError): reduce_micro_transfer(r, a)


if __name__ == "__main__": unittest.main()
