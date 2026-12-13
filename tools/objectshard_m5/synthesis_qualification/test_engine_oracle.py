"""Synthetic adverse controls for numeric reduction; never engine evidence."""
import ast
import copy
import json
from pathlib import Path
import unittest
from canonical import component_digest, require
from reduce_engine import mass_properties, reduce_transfer, reduce_report


def synthetic_transfer():
    source = [{"source_index": y*7+x, "local_index": y*7+x, "material": 43,
               "state_a": 0, "state_b": 0, "temperature": 200, "role": 1,
               "incarnation": 2, "birth_tick": "1", "next_due_tick": "2"}
              for y in range(3) for x in (0, 1, 2, 4, 5, 6)]
    selected = [{**a, "local_index": (a["source_index"]//7)*3 + a["source_index"]%7-4}
                for a in source if a["source_index"]%7 >= 4]
    retained = [copy.deepcopy(a) for a in source if a["source_index"]%7 < 3]
    numeric = [{**a, "birth_tick": 1, "next_due_tick": 2} for a in selected]
    def shape(rectangle, rid):
        return {"shape_rid": str(rid), "rectangle": rectangle}
    def physical(value, revision, frozen, rectangles):
        mass, x, y, inertia = mass_properties(value, 7)
        return {"verified": True, "resource_id": "101", "instance_id": "102",
                "space_id": "0" if frozen else "100", "admitted_space_id": "100",
                "pose": [20, 40, 0, 0, 0, 0], "mass": mass, "inertia": inertia,
                "com": [x, y], "shapes": [shape(r, 200+i) for i, r in enumerate(rectangles)],
                "frozen": frozen, "geometry_revision": str(revision)}
    capture = {"contract_version": 1, "digest_scheme": "registry-fragment-atom-fnv64-v1",
               "source_id": "1", "source_generation": "1", "source_session": "1",
               "world_incarnation": "1", "captured_tick": "1", "component_root": 5,
               "component_digest": component_digest(5, numeric), "parent_payload_digest": "123",
               "geometry_revision": "2", "material_revision": "20", "topology_revision": "20",
               "source_bounds": [20.0, 40.0, 7.0, 3.0], "bounds": [24.0, 40.0, 3.0, 3.0],
               "mass": mass_properties(selected, 3), "parent_mass": mass_properties(source, 7),
               "parent_pose": [20, 40, 0, 0, 0, 0], "atoms": selected, "owns_material": False}
    before = {"id": "1", "generation": "1", "session": "1", "owns_inventory": True,
              "payload_digest": "123", "geometry_revision": "2", "material_revision": "20",
              "topology_revision": "20", "atoms": source}
    after = {**before, "payload_digest": "456", "geometry_revision": "3", "material_revision": "29",
             "topology_revision": "29", "atoms": retained}
    return {"schema": "cybersand.m5.actual-owner.v1", "ok": True, "phase": "Complete",
            "pending": False, "dynamic": False, "ordinary_full_body_limit": 16,
            "transaction": "18", "destination_generation": "1", "source_resource_id": "101",
            "source_object_id": "102", "world_identity": "2", "owner_generation": "1", "tick": 1,
            "capture": capture, "source_before": before, "source_after": after,
            "held_atoms": 0, "committed_atoms": 0, "world_credited_atoms": 0,
            "physical_before": physical(source, 2, False, [[0, 0, 3, 3], [4, 0, 3, 3]]),
            "physical_frozen": physical(source, 2, True, [[0, 0, 3, 3], [4, 0, 3, 3]]),
            "physical_after": physical(retained, 3, True, [[0, 0, 3, 3]]),
            "native_credit": [{"source_index": a["source_index"], "x": 20+a["source_index"]%7,
                               "y": 40+a["source_index"]//7, "material": 43, "state_a": 0,
                               "state_b": 0, "temperature": 200, "native_occupancy": False}
                              for a in selected],
            "installed_terrain": [{"id": 0, "revision": "2", "digest": "789", "resource_id": "103",
                                   "instance_id": "104", "space_id": "100", "verified": True,
                                   "shapes": [shape([24, 40, 3, 3], 205)]}],
            "full_body_count": 1, "active_full_body_count": 1, "motion_admitted": 0}


class EngineOracleTests(unittest.TestCase):
    def test_scoped_positive_does_not_authenticate_runtime(self):
        result = reduce_transfer(synthetic_transfer())
        self.assertEqual(result["atoms"], 9)
        self.assertEqual(result["material_tuple_partition"], "PASS")
        self.assertEqual(result["complete_world_inventory"], "NOT_PROVEN_BY_TRANSACTION_SUBTOTAL")
        self.assertEqual(result["runtime_attribution"], "REQUIRES_MATCHING_BUILD_AND_EXECUTION_CUSTODY")

    def test_custody_and_numeric_physical_adverse_controls(self):
        mutations = (
            lambda r: r["capture"].update(owns_material=True),
            lambda r: r["capture"].update(component_digest="1"),
            lambda r: r["source_after"]["atoms"].pop(),
            lambda r: r["source_after"]["atoms"][0].update(incarnation=3),
            lambda r: r["source_after"].update(generation="2"),
            lambda r: r["source_after"].update(geometry_revision="2"),
            lambda r: r["native_credit"].pop(),
            lambda r: r["native_credit"][0].update(material=2),
            lambda r: r["native_credit"][0].update(state_a=1),
            lambda r: r["native_credit"][0].update(temperature=201),
            lambda r: r["native_credit"][0].update(x=25),
            lambda r: r["native_credit"][0].update(native_occupancy=True),
            lambda r: r.update(held_atoms=9),
            lambda r: r.update(held_atoms=False),
            lambda r: r.update(held_atoms=[]),
            lambda r: r.update(committed_atoms=9),
            lambda r: r.update(tick=2),
            lambda r: r["physical_before"].update(space_id="999"),
            lambda r: r["physical_frozen"].update(space_id="100"),
            lambda r: r["physical_frozen"].update(frozen=False),
            lambda r: r["physical_after"].update(resource_id="999"),
            lambda r: r["physical_after"].update(mass=21),
            lambda r: r["physical_after"].update(inertia=100),
            lambda r: r["physical_after"]["com"].__setitem__(0, 3.5),
            lambda r: r["physical_after"]["pose"].__setitem__(4, 1),
            lambda r: r["physical_after"]["shapes"][0].update(rectangle=[0, 0, 7, 3]),
            lambda r: r["physical_after"]["shapes"][0].update(rectangle=[0, 0, 2, 3]),
            lambda r: r["physical_after"]["shapes"][0].update(rectangle=[.25, 0, 3, 3]),
            lambda r: r["installed_terrain"][0].update(resource_id="101"),
            lambda r: r["installed_terrain"][0].update(space_id="999"),
            lambda r: r["installed_terrain"][0]["shapes"][0].update(rectangle=[24, 40, 2, 3]),
            lambda r: r["installed_terrain"][0]["shapes"].append(copy.deepcopy(r["installed_terrain"][0]["shapes"][0])),
        )
        for i, mutate in enumerate(mutations):
            with self.subTest(case=i):
                record = synthetic_transfer(); mutate(record)
                with self.assertRaises(ValueError):
                    reduce_transfer(record)

    def test_actual_deferral_requires_unchanged_source_and_full_roster(self):
        transfer = synthetic_transfer()
        transfer.update(full_body_count=16, active_full_body_count=16)
        refusal = {"outcome": "Busy", "parent_fragment_deferred": True, "parent_split_pending": True,
                   "fragment_refusal_delta": 1, "full_body_count": 16,
                   "source_payload_before": "123", "source_payload_after": "123"}
        row = {"case_id": "synthetic-oracle-control-not-engine-evidence", "transfer": transfer,
               "physical_roster": [{"id": i+1, "rid": str(101+i*100), "shapes": 2} for i in range(16)],
               "ordinary_rigid_refusal": refusal, "initial_census": 303, "final_census": 303,
               "completed_intervals": 1, "after": {"tick": 2}, "segments": 4, "interval_usec": [2000]}
        report = {"ok": True, "failures": [], "records": [row]}
        self.assertEqual(reduce_report(report)["transfers"][0]["ordinary_capacity_relief"], "PASS")
        for key, bad in (("parent_fragment_deferred", False), ("parent_split_pending", False),
                         ("fragment_refusal_delta", 0), ("full_body_count", 17),
                         ("source_payload_after", "456"), ("outcome", "Accepted")):
            changed = copy.deepcopy(report); changed["records"][0]["ordinary_rigid_refusal"][key] = bad
            with self.assertRaises(ValueError):
                reduce_report(changed)
        report["records"].append(copy.deepcopy(row))
        with self.assertRaises(ValueError):
            reduce_report(report)

    def test_terminal_requires_exactly_one_boolean_success(self):
        tree = ast.parse(Path(__file__).with_name("build_and_run.py").read_text())
        function = next(x for x in tree.body if isinstance(x, ast.FunctionDef) and x.name == "terminal")
        namespace = {"json": json, "require": require}
        exec(compile(ast.Module(body=[function], type_ignores=[]), "terminal-only", "exec"), namespace)
        terminal = namespace["terminal"]
        self.assertEqual(terminal('M5_SYNTHESIS_RESULT {"ok":true}', "M5_SYNTHESIS_RESULT"), {"ok": True})
        for text in ("", 'M5_SYNTHESIS_RESULT {"ok":false}', 'M5_SYNTHESIS_RESULT {"ok":1}',
                     'M5_SYNTHESIS_RESULT {"status":"PASS"}',
                     'M5_SYNTHESIS_RESULT {"ok":true}\nM5_SYNTHESIS_RESULT {"ok":true}'):
            with self.assertRaises(ValueError):
                terminal(text, "M5_SYNTHESIS_RESULT")


if __name__ == "__main__":
    unittest.main()
