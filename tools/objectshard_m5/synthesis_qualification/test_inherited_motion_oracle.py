"""Synthetic negative controls of the motion oracle; no execution evidence."""
import copy
import math
import unittest
from reduce_engine import reduce_transfer
from reduce_inherited_motion import reduce_micro_inheritance, world_com
from test_engine_oracle import synthetic_transfer
from test_micro_material_oracle import synthetic_micro


def synthetic_inheritance():
    transfer, actual = synthetic_micro()
    pose = [20, 40, .3, 20, 5, 1.25]
    c, s = math.cos(pose[2]), math.sin(pose[2])
    retained_pose = pose[:]
    retained_pose[3] += 2*s*pose[5]
    retained_pose[4] -= 2*c*pose[5]
    child = world_com(pose, [4, 0])+[pose[2], pose[3]-2*s*pose[5], pose[4]+2*c*pose[5], pose[5]]
    transfer["capture"].update(parent_pose=pose[:], proposed_pose=child[:])
    for key, motion in (("physical_before", pose), ("physical_frozen", pose), ("physical_after", retained_pose)):
        transfer[key]["completed_source_pose"] = motion[:]
        transfer[key]["pose"] = motion[:] if key == "physical_before" else pose[:3]+[0, 0, 0]
    actual.update(pose=child[:3], velocity=child[3:])
    slot = transfer["microfragment"]
    slot["installation"]["pose"] = child[:]
    slot["observation"]["physics_step"] = "4"
    retained = {"resource": "101", "space": "100", "mode": 2, "layer": 1, "mask": 1,
                "node_freeze": False, "shape_count": 1, "pose": retained_pose, "node_pose": pose[:3],
                "mass": 9, "com": [1.5, 1.5], "inertia": 13.5}
    final_slot = copy.deepcopy(slot)
    final_slot["completed_native_tick"] = "13"
    final_slot["observation"].update(completed_tick="12", physics_step="52", pose=[child[0]+1,child[1]+1,child[2]+.2,*child[3:]])
    row = {"case_id": "M5-supp-micro-inherited-motion-001", "transfer": transfer,
           "actual_micro_initial": actual, "actual_retained_parent_after_activation": retained,
           "completed_intervals": 12, "final": {"microfragment": final_slot},
           "velocity_residual": 0, "angular_velocity_residual": 0, "linear_momentum_residual": 0,
           "angular_momentum_residual": 0, "kinetic_energy_residual": 0, "initial_kinetic_energy": 0}
    return {"ok": True, "failures": [], "records": [row,
            {"case_id": row["case_id"]+"-disposal", "raw_resources_empty": True,
             "retained_micro_atoms_before": 9, "natural_material_retirement": False,
             "inventory_after_physical_retirement": copy.deepcopy(transfer["capture"]["atoms"]),
             "resource_retirement": {"body_freed": True, "natural_material_retirement": False,
                 "scope": "explicit_whole_owner_disposal", "resource_id": "500", "space_id": "100",
                 "owner_generation": "1", "completed_tick": "13", "shape_count": 1}}]}


class InheritedMotionOracleTests(unittest.TestCase):
    def test_stationary_domain_remains_strict(self):
        transfer = synthetic_transfer()
        transfer["capture"]["parent_pose"][3:5] = [60, 60]
        for key in ("physical_before", "physical_frozen", "physical_after"):
            transfer[key]["completed_source_pose"] = transfer["capture"]["parent_pose"][:]
        transfer["physical_before"]["pose"][3:5] = [60, 60]
        with self.assertRaises(ValueError): reduce_transfer(transfer)
        self.assertEqual(reduce_transfer(transfer, "translating_native")["atoms"], 9)
        transfer["physical_frozen"]["pose"][3] = 60
        with self.assertRaises(ValueError): reduce_transfer(transfer, "translating_native")

    def test_actual_motion_and_frontier_adverse_controls(self):
        self.assertTrue(reduce_micro_inheritance(synthetic_inheritance())["ok"])
        mutations = [
            lambda r: r["transfer"]["physical_frozen"]["pose"].__setitem__(3, 20),
            lambda r: r["transfer"]["physical_after"]["completed_source_pose"].__setitem__(3, 20),
            lambda r: r["actual_micro_initial"]["velocity"].__setitem__(0, 20),
            lambda r: r["actual_micro_initial"]["pose"].__setitem__(0, 24),
            lambda r: r["actual_retained_parent_after_activation"].update(node_freeze=True),
            lambda r: r["actual_retained_parent_after_activation"]["pose"].__setitem__(3, 20),
            lambda r: r["actual_retained_parent_after_activation"].update(space="999"),
            lambda r: r["final"]["microfragment"].update(completed_native_tick="14"),
            lambda r: r["final"]["microfragment"]["observation"].update(physics_step="56"),
            lambda r: r["final"]["microfragment"]["observation"].update(destination_generation="2"),
            lambda r: r["final"]["microfragment"]["inventory"].pop(),
        ]
        for i, mutate in enumerate(mutations):
            with self.subTest(case=i):
                report = synthetic_inheritance(); mutate(report["records"][0])
                with self.assertRaises(ValueError): reduce_micro_inheritance(report)


if __name__ == "__main__": unittest.main()
