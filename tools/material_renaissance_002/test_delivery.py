#!/usr/bin/env python3
"""Adversarial successor receipt guards; synthetic fixtures are not runtime evidence."""
from __future__ import annotations
import copy
import hashlib
import json
from pathlib import Path
import struct
import tempfile
import unittest
import qualification as q


def add_ramcache_inputs(candidate):
    """Synthetic source identities for verifier tests, never runtime evidence."""
    for name in q.RAMCACHE_SOURCES:
        candidate["execution_inputs"].setdefault(name, hashlib.sha256(name.encode()).hexdigest())


def synthetic_ramcache_value(candidate):
    samples = []
    for material, a, b, count, total in ((161, 0, 0, 1, 0), (162, 1, 0, 1, 1),
                                       (163, 48, 17, 1, 48), (164, 88, 0, 1, 88),
                                       (165, 0, 128, 24, 17), (166, 92, 128, 40, 92)):
        samples.append({"material": material, "x": material, "y": 80, "state_a": a,
                        "state_b": b, "temperature": 200, "count": count, "total_state_a": total})
    events = []
    for index, (area, handle, tick, digest) in enumerate((("b", 2, 0, "1" * 64),
                                                        ("a", 1, 17, "2" * 64),
                                                        ("b", 2, 0, "1" * 64))):
        counters = {"source_constructions": 4, "native_restorations": 0, "captures": 0,
                    "hot_activations": index}
        events.append({"stage": "HOT", "area": area, "physical_sha256": digest,
                       "before_counters": counters, "after_counters": dict(counters, hot_activations=index + 1),
                       "active": {"active": True, "failed": False, "handle": handle, "completed_tick": tick,
                                  "identity": {"area_id": area, "runtime_sha256": candidate["native_sha256"],
                                               "authored_source_sha256": "4" * 64}}})
    events.append({"stage": "WARM", "native_sha256": candidate["native_sha256"], "source_sha256": "4" * 64,
                   "completed_tick": 17, "capsule_sha256": "2" * 64, "physical_hash": "5" * 16,
                   "old_handle": 1, "fresh_handle": 3, "samples": samples})
    final = copy.deepcopy(samples)
    final[2]["state_b"] = 49
    final[3].update(state_a=76, total_state_a=76)
    final[4]["total_state_a"] = 0
    final[5].update(state_a=79, total_state_a=79)
    events.append({"stage": "CONTINUATION", "ticks": 32, "completed_tick": 49, "byte_exact": True,
                   "control": "uninterrupted authored-start native owner", "capsule_sha256": "3" * 64,
                   "control_sha256": "3" * 64, "physical_hash": "6" * 16,
                   "evolved_samples": copy.deepcopy(samples), "samples": final})
    return {"schema": "cybersand.material-renaissance-002.ramcache", "schema_version": 1,
            "status": "passed", "checks": 605, "failures": [], "native_backend": True,
            "native_sha256": candidate["native_sha256"], "expected_native_sha256": candidate["native_sha256"],
            "test_sha256": candidate["execution_inputs"][q.RAMCACHE_TEST],
            "sources": {"res://" + name.removeprefix("godot/"): candidate["execution_inputs"][name]
                        for name in q.RAMCACHE_SOURCES},
            "os": {"windows": "Windows", "linux": "Linux"}[candidate["platform"]],
            "godot": "4.7-stable (official)", "display": "headless", "configured_workers": 1,
            "extent": [512, 512], "material_ids": list(range(161, 167)), "events": events}


def write_synthetic_ramcache(directory, candidate, value=None):
    directory.mkdir(parents=True, exist_ok=True)
    if value is None:
        value = synthetic_ramcache_value(candidate)
    log = directory / "ramcache.log"
    log.write_text(q.RAMCACHE_MARKER + " " + json.dumps(value) + "\n", encoding="utf-8")
    q.custody.write(directory / "readback.json", value)
    process = {"status": "passed", "exit_code": 0, "log_sha256": q.custody.sha(log), "completion": value,
               "command": ["Godot.exe", "--headless", "--audio-driver", "Dummy", "--path", "source/godot",
                           "--script", "res://" + q.RAMCACHE_TEST.removeprefix("godot/")]}
    q.custody.write(directory / "ramcache.receipt.json", process)
    report = {"schema": q.RAMCACHE_SCHEMA, "status": "passed", "graphical": False,
              **{key: candidate[key] for key in ("platform", "source_commit", "source_tree", "native_sha256")},
              "candidate_sha256": hashlib.sha256(q.custody.canonical(candidate)).hexdigest(),
              "godot_version": q.custody.VERSION, "godot_sha256": "d" * 64, "process": process,
              "files_sha256": q.legacy.inventory(directory)}
    q.custody.write(directory / "execution.json", report)
    return report


class GalleryDeliveryGuards(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary.name)
        (self.root / "frames").mkdir()
        self.candidate = {"platform": "windows", "source_commit": "a" * 40, "source_tree": "b" * 40,
                          "native_sha256": "c" * 64,
                          "execution_inputs": {"godot/tests/material_renaissance_002_test.gd": "e" * 64}}
        self.graphical = True
        self.command = ["Godot.exe", "--audio-driver", "Dummy", "--path", "source/godot",
                        "--rendering-method", "gl_compatibility", "--max-fps", "30",
                        "--rendering-driver", "opengl3_angle",
                        "--script", "res://tests/material_renaissance_002_test.gd"]
        self.value = {"checks": 80, "failures": [], "display": "windows", "native_backend": True,
                      "godot": "4.7-stable (official)", "owner_acceptance": "PENDING",
                      "source_identity": {"native_sha256": "c" * 64, "os": "Windows",
                                          "godot": "4.7-stable (official)", "display": "windows",
                                          "test_sha256": "f" * 64},
                      "test_sha256": "e" * 64, "frames": [], "comparison_frames": [],
                      "native_material_witnesses": [
                          {"scene": name, "ordinary_workbench": True, "native_ticks": 1024,
                           "first_tick": 0, "last_tick": 1024, "world_generation": 10 + index}
                          for index, name in enumerate(q.LABORATORY_SCENES)]}
        self.value["authored_transitions"] = [
            {"scene": name, "previous_generation": 8 + index, "world_generation": 9 + index,
             "request_serial": index + 1, "applied_request_serial": index + 1,
             "request_applied": True, "native_tick": 0}
            for index, name in enumerate(("laboratory-authored-reopen",) + q.LABORATORY_SCENES)]
        by_scene = {w["scene"]: w for w in self.value["native_material_witnesses"]}
        def census(scene, region, bounds, initial, final):
            phases = by_scene[scene].setdefault("material_id_counts", {"before": {}, "after": {}})
            for phase, totals in (("before", initial), ("after", final)):
                phases[phase][region] = {"region": bounds, "counts": {str(k): v for k, v in totals.items()}}
        census("mr002-crystal-garden", "seeded", [26, 46, 132, 220],
               {122: 1, 161: 29039}, {122: 100, 161: 28940})
        census("mr002-crystal-garden", "unseeded", [354, 46, 132, 220],
               {122: 0, 161: 29040}, {122: 0, 161: 29040})
        census("mr002-foam-foundry", "oil_bowl", [26, 278, 216, 204],
               {16: 100, 135: 0, 136: 0, 137: 0, 163: 10},
               {16: 89, 135: 0, 136: 11, 137: 10, 163: 0})
        census("mr002-nutrient-conservatory", "fed", [10, 10, 492, 277],
               {139: 3, 140: 0, 150: 1, 154: 1, 155: 1, 166: 30},
               {139: 0, 140: 3, 150: 3, 154: 3, 155: 3, 166: 30})
        census("mr002-nutrient-conservatory", "unfed", [10, 289, 492, 213],
               {139: 0, 140: 0, 150: 1, 154: 1, 155: 1, 166: 0},
               {139: 0, 140: 0, 150: 2, 154: 2, 155: 2, 166: 0})
        next(w for w in self.value["native_material_witnesses"] if w["scene"] == "mr002-boundary-atelier")["recipe_readback"] = {
            "160,419": 145, "192,419": 164, "193,419": 0,
            "210,299": 164, "366,299": 164, "139,404": 140}
        for key, suffix in (("frames", ""), ("comparison_frames", "-before")):
            for name in q.LABORATORY_SCENES:
                path = self.root / "frames" / (name + suffix + ".png")
                path.write_bytes(b"\x89PNG\r\n\x1a\n" + struct.pack(">I", 13) + b"IHDR" + struct.pack(">II", 640, 400))
                self.value[key].append({"name": name + suffix, "file": path.name,
                                        "sha256": q.custody.sha(path), "width": 640, "height": 400,
                                        "publication_witness": {
                                            "world_generation": by_scene[name]["world_generation"],
                                            "uploaded_world_generation": by_scene[name]["world_generation"],
                                            "native_revision": 1 if suffix else 2,
                                            "uploaded_revision": 1 if suffix else 2,
                                            "native_tick": 0 if suffix else 1024, "render_serial": 1}})
        self.save()

    def tearDown(self):
        self.temporary.cleanup()

    def save(self):
        add_ramcache_inputs(self.candidate)
        write_synthetic_ramcache(self.root / "ramcache", self.candidate)
        log = self.root / "gallery.log"
        log.write_text(q.MARKER + " " + json.dumps(self.value) + "\n", encoding="utf-8")
        process = {"status": "passed", "exit_code": 0, "log_sha256": q.custody.sha(log),
                   "completion": self.value, "command": self.command}
        q.custody.write(self.root / "gallery.receipt.json", process)
        self.report = {"schema": q.SCHEMA, "status": "passed", "graphical": self.graphical,
                       **{k: self.candidate[k] for k in ("platform", "source_commit", "source_tree", "native_sha256")},
                       "candidate_sha256": hashlib.sha256(q.custody.canonical(self.candidate)).hexdigest(),
                       "godot_version": q.custody.VERSION, "godot_sha256": "d" * 64, "process": process,
                       "ramcache_sha256": q.custody.sha(self.root / "ramcache/execution.json"),
                       "files_sha256": q.legacy.inventory(self.root)}
        q.custody.write(self.root / "execution.json", self.report)

    def verify(self):
        return q.verify_gallery(self.root, self.candidate, self.graphical, "d" * 64)

    def test_complete_synthetic_record_is_structurally_valid(self):
        # The inherited source_identity test hash differs from this successor's
        # top-level test hash in the authentic native receipts.
        self.assertNotEqual(self.value["source_identity"]["test_sha256"], self.value["test_sha256"])
        self.assertEqual(self.verify()["status"], "passed")

    def test_registered_linux_graphical_and_both_headless_commands_are_valid(self):
        original = copy.deepcopy(self.value)
        for platform, display in (("linux", "X11"), ("linux", "headless"), ("windows", "headless")):
            with self.subTest(platform=platform, display=display):
                self.value = copy.deepcopy(original)
                self.candidate["platform"] = platform
                self.graphical = display != "headless"
                self.value["display"] = display
                self.value["source_identity"].update(
                    os={"linux": "Linux", "windows": "Windows"}[platform], display=display)
                self.command = ["Godot", "--audio-driver", "Dummy", "--path", "relocated/godot"]
                self.command += (["--rendering-method", "gl_compatibility", "--max-fps", "30"]
                                 if self.graphical else ["--headless"])
                self.command += ["--script", "res://tests/material_renaissance_002_test.gd"]
                self.save()
                self.assertEqual(self.verify()["status"], "passed")

    def test_process_command_is_required_after_receipt_inventory_resealing(self):
        self.report["process"].pop("command")
        q.custody.write(self.root / "gallery.receipt.json", self.report["process"])
        self.report["files_sha256"] = q.legacy.inventory(self.root)
        q.custody.write(self.root / "execution.json", self.report)
        with self.assertRaisesRegex(ValueError, "Gallery original process omitted"):
            self.verify()

    def test_wrong_script_mode_driver_or_extra_arguments_are_refused(self):
        original = list(self.command)
        variants = (
            None, [], "Godot.exe --headless",
            [""] + original[1:],
            original[:4] + [""] + original[5:],
            original[:-1] + ["res://tests/material_renaissance_test.gd"],
            original[:-2],
            original + ["--script", original[-1]],
            original[:5] + ["--headless", "--script", original[-1]],
            [argument.replace("gl_compatibility", "forward_plus") for argument in original],
            [argument.replace("opengl3_angle", "opengl3") for argument in original],
            original + ["--headless"],
        )
        for index, command in enumerate(variants):
            with self.subTest(index=index):
                self.command = command
                self.save()
                with self.assertRaisesRegex(ValueError, "Gallery original process"):
                    self.verify()

    def test_actual_platform_engine_and_display_cannot_be_relabelled(self):
        original = copy.deepcopy(self.value)
        mutations = (
            lambda value: value["source_identity"].pop("os"),
            lambda value: value["source_identity"].update(os="Linux"),
            lambda value: value.pop("godot"),
            lambda value: value["source_identity"].pop("godot"),
            lambda value: value.update(godot="4.7.2-stable (official)"),
            lambda value: value["source_identity"].update(godot="4.7.2-stable (official)"),
            lambda value: value["source_identity"].update(display="headless"),
            lambda value: value.update(display=""),
        )
        for index, mutate in enumerate(mutations):
            with self.subTest(index=index):
                self.value = copy.deepcopy(original)
                mutate(self.value)
                self.save()
                with self.assertRaisesRegex(ValueError, "Gallery native readback changed"):
                    self.verify()

    def test_actual_native_owner_required(self):
        self.value["native_backend"] = False; self.save()
        with self.assertRaises(ValueError): self.verify()

    def test_headless_cannot_count_as_graphical(self):
        self.value["display"] = "headless"; self.save()
        with self.assertRaises(ValueError): self.verify()

    def test_owner_acceptance_cannot_be_manufactured(self):
        self.value["owner_acceptance"] = "PASSED"; self.save()
        with self.assertRaises(ValueError): self.verify()

    def test_all_six_scenes_and_ticks_are_required(self):
        original = copy.deepcopy(self.value)
        for witnesses in (original["native_material_witnesses"][:-1],
                          [original["native_material_witnesses"][0]] * 6,
                          [dict(row, native_ticks=1023) for row in original["native_material_witnesses"]]):
            self.value["native_material_witnesses"] = witnesses; self.save()
            with self.assertRaises(ValueError): self.verify()

    def test_both_before_and_after_frames_are_required(self):
        for key in ("frames", "comparison_frames"):
            original = self.value[key]
            self.value[key] = original[:-1]; self.save()
            with self.assertRaises(ValueError): self.verify()
            self.value[key] = original

    def test_same_runtime_and_test_source_are_required(self):
        self.value["source_identity"]["native_sha256"] = "f" * 64; self.save()
        with self.assertRaises(ValueError): self.verify()
        self.value["source_identity"]["native_sha256"] = "c" * 64
        self.value["test_sha256"] = "f" * 64; self.save()
        with self.assertRaises(ValueError): self.verify()

    def test_stale_candidate_and_engine_are_refused(self):
        self.candidate["source_commit"] = "f" * 40
        with self.assertRaises(ValueError): self.verify()
        self.candidate["source_commit"] = "a" * 40
        with self.assertRaises(ValueError): q.verify_gallery(self.root, self.candidate, True, "f" * 64)

    def test_modified_frame_and_unsafe_path_are_refused(self):
        frame = self.value["frames"][0]
        frame["file"] = "../outside.png"; self.save()
        with self.assertRaises(ValueError): self.verify()
        frame["file"] = frame["name"] + ".png"; self.save()
        (self.root / "frames" / frame["file"]).write_bytes(b"changed")
        with self.assertRaises(ValueError): self.verify()

    def test_original_logs_and_receipts_are_sealed(self):
        (self.root / "gallery.log").write_text("substituted successful summary\n")
        with self.assertRaises(ValueError): self.verify()

    def test_reported_failure_is_never_a_pass(self):
        self.value["failures"] = ["failed paint acknowledgement"]; self.save()
        with self.assertRaises(ValueError): self.verify()

    def test_load_refusal_and_wrong_request_cannot_count_as_new_scene(self):
        original = copy.deepcopy(self.value["authored_transitions"])
        for changed in (
            {"world_generation": original[1]["previous_generation"]},
            {"applied_request_serial": 987}, {"request_applied": False}):
            self.value["authored_transitions"] = copy.deepcopy(original)
            self.value["authored_transitions"][1].update(changed)
            self.save()
            with self.assertRaises(ValueError): self.verify()

    def test_claimed_tick_total_must_match_native_boundary_difference(self):
        self.value["native_material_witnesses"][0]["last_tick"] = 10
        self.save()
        with self.assertRaises(ValueError): self.verify()

    def test_previous_world_or_revision_cannot_be_a_current_frame(self):
        original = copy.deepcopy(self.value["frames"][0]["publication_witness"])
        for changed in ({"uploaded_world_generation": 1}, {"uploaded_revision": 0}, {"native_tick": 0}):
            self.value["frames"][0]["publication_witness"] = dict(original, **changed)
            self.save()
            with self.assertRaises(ValueError): self.verify()

    def test_noop_crystal_and_unpaid_flora_are_not_recipe_evidence(self):
        witnesses = {w["scene"]: w for w in self.value["native_material_witnesses"]}
        for scene, region in (("mr002-crystal-garden", "seeded"), ("mr002-nutrient-conservatory", "fed")):
            phases = witnesses[scene]["material_id_counts"]
            original = copy.deepcopy(phases["after"][region])
            phases["after"][region] = copy.deepcopy(phases["before"][region])
            self.save()
            with self.assertRaises(ValueError): self.verify()
            phases["after"][region] = original

    def test_cured_foam_without_oil_accounting_is_refused(self):
        witness = next(w for w in self.value["native_material_witnesses"] if w["scene"] == "mr002-foam-foundry")
        witness["material_id_counts"]["after"]["oil_bowl"]["counts"]["136"] += 1
        self.save()
        with self.assertRaises(ValueError): self.verify()


    def test_gallery_cannot_omit_successor_ramcache(self):
        self.report.pop("ramcache_sha256")
        q.custody.write(self.root / "execution.json", self.report)
        with self.assertRaises(ValueError): self.verify()

    def test_gallery_reverifies_ramcache_semantics_after_inventory_is_resealed(self):
        changed = synthetic_ramcache_value(self.candidate)
        changed["events"][-1]["control"] = "another restored owner"
        write_synthetic_ramcache(self.root / "ramcache", self.candidate, changed)
        self.report["ramcache_sha256"] = q.custody.sha(self.root / "ramcache/execution.json")
        self.report["files_sha256"] = q.legacy.inventory(self.root)
        q.custody.write(self.root / "execution.json", self.report)
        with self.assertRaises(ValueError): self.verify()


class RamcacheDeliveryGuards(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary.name)
        self.candidate = {"platform": "windows", "source_commit": "a" * 40, "source_tree": "b" * 40,
                          "native_sha256": "c" * 64, "execution_inputs": {}}
        add_ramcache_inputs(self.candidate)
        self.value = synthetic_ramcache_value(self.candidate)
        self.save()

    def tearDown(self):
        self.temporary.cleanup()

    def save(self):
        self.report = write_synthetic_ramcache(self.root, self.candidate, self.value)

    def seal_report(self):
        self.report["files_sha256"] = q.legacy.inventory(self.root)
        q.custody.write(self.root / "execution.json", self.report)

    def verify(self):
        return q.verify_ramcache(self.root, self.candidate, "d" * 64)

    def test_complete_synthetic_record_is_structurally_valid(self):
        self.assertEqual(self.verify()["status"], "passed")

    def test_native_engine_platform_and_test_identity_are_required(self):
        original = copy.deepcopy(self.value)
        for key, changed in (("native_backend", False), ("native_sha256", "f" * 64),
                             ("expected_native_sha256", "f" * 64), ("test_sha256", "f" * 64),
                             ("os", "Linux"), ("godot", "4.7.2-stable (official)"),
                             ("display", "windows"), ("configured_workers", 4)):
            with self.subTest(key=key):
                self.value = copy.deepcopy(original); self.value[key] = changed; self.save()
                with self.assertRaises(ValueError): self.verify()

    def test_all_helper_sources_are_bound(self):
        for path in self.value["sources"]:
            original = self.value["sources"][path]
            self.value["sources"][path] = "f" * 64; self.save()
            with self.subTest(path=path), self.assertRaises(ValueError): self.verify()
            self.value["sources"][path] = original
        self.value["sources"].pop("res://scripts/persistent_area_cache.gd"); self.save()
        with self.assertRaises(ValueError): self.verify()

    def test_exact_retention_sequence_is_required(self):
        original = copy.deepcopy(self.value["events"])
        for sequence in (original[:-1], original + [original[-1]], [original[0]] * 5,
                         [original[0], original[1], original[3], original[2], original[4]]):
            self.value["events"] = sequence; self.save()
            with self.assertRaises(ValueError): self.verify()

    def test_hot_handoff_cannot_rebuild_restore_or_capture(self):
        original = copy.deepcopy(self.value)
        for key in ("source_constructions", "native_restorations", "captures"):
            self.value = copy.deepcopy(original)
            self.value["events"][1]["after_counters"][key] += 1; self.save()
            with self.subTest(key=key), self.assertRaises(ValueError): self.verify()

    def test_hot_handoff_requires_real_source_bound_owner_and_returned_b(self):
        original = copy.deepcopy(self.value)
        mutations = (
            lambda events: events[0].update(area="a"),
            lambda events: events[1]["active"].update(completed_tick=0),
            lambda events: events[1]["active"]["identity"].update(runtime_sha256="f" * 64),
            lambda events: events[2].update(physical_sha256="f" * 64),
            lambda events: events[2]["active"].update(handle=99),
            lambda events: events[2]["after_counters"].update(hot_activations=2),
        )
        for mutate in mutations:
            self.value = copy.deepcopy(original); mutate(self.value["events"]); self.save()
            with self.assertRaises(ValueError): self.verify()

    def test_warm_restoration_requires_original_capsule_and_fresh_handle(self):
        original = copy.deepcopy(self.value)
        for changed in ({"fresh_handle": 1}, {"fresh_handle": True}, {"capsule_sha256": "f" * 64},
                        {"source_sha256": "f" * 64}, {"native_sha256": "f" * 64}, {"completed_tick": 0}):
            self.value = copy.deepcopy(original); self.value["events"][3].update(changed); self.save()
            with self.assertRaises(ValueError): self.verify()

    def test_lost_compact_state_cannot_be_a_successful_retention(self):
        original = copy.deepcopy(self.value)
        for index, changed in ((1, {"state_a": 0}), (2, {"state_b": 0}), (3, {"state_a": 96}),
                               (4, {"state_b": 0}), (5, {"state_a": 0}), (4, {"count": 0})):
            self.value = copy.deepcopy(original)
            self.value["events"][3]["samples"][index].update(changed)
            self.value["events"][4]["evolved_samples"] = copy.deepcopy(self.value["events"][3]["samples"])
            self.save()
            with self.subTest(index=index), self.assertRaises(ValueError): self.verify()
        self.value = copy.deepcopy(original)
        self.value["events"][3]["samples"][0]["material"] = 162; self.save()
        with self.assertRaises(ValueError): self.verify()

    def test_temperature_must_fit_native_signed_sixteen_bits(self):
        original = copy.deepcopy(self.value)
        for stage in (3, 4):
            for temperature in (-32769, 32768, True, 200.0):
                with self.subTest(stage=stage, temperature=temperature):
                    self.value = copy.deepcopy(original)
                    self.value["events"][stage]["samples"][0]["temperature"] = temperature
                    if stage == 3:
                        self.value["events"][4]["evolved_samples"] = copy.deepcopy(
                            self.value["events"][3]["samples"])
                    self.save()
                    with self.assertRaisesRegex(ValueError, "outside its native bounds"):
                        self.verify()

    def test_signed_temperature_endpoints_are_structurally_valid(self):
        # Synthetic compact-state shape checks, not observations of a hot or
        # cold runtime. Both endpoints are valid int16 values.
        original = copy.deepcopy(self.value)
        for temperature in (-32768, 32767):
            with self.subTest(temperature=temperature):
                self.value = copy.deepcopy(original)
                for event in self.value["events"][3:]:
                    event["samples"][0]["temperature"] = temperature
                self.value["events"][4]["evolved_samples"] = copy.deepcopy(
                    self.value["events"][3]["samples"])
                self.save()
                self.assertEqual(self.verify()["status"], "passed")

    def test_continuation_requires_independent_uninterrupted_exact_control(self):
        original = copy.deepcopy(self.value)
        for changed in ({"control": "independently restored owner"}, {"byte_exact": False},
                        {"byte_exact": 1}, {"ticks": 31}, {"completed_tick": 48},
                        {"control_sha256": "f" * 64},
                        {"capsule_sha256": "2" * 64, "control_sha256": "2" * 64},
                        {"capsule_sha256": "unknown", "control_sha256": "unknown"}):
            self.value = copy.deepcopy(original); self.value["events"][4].update(changed); self.save()
            with self.assertRaises(ValueError): self.verify()

    def test_continuation_requires_actual_state_progress_not_only_later_clock(self):
        original = copy.deepcopy(self.value)
        for index, changed in ((2, {"state_b": 17}), (3, {"state_a": 88, "total_state_a": 88}),
                               (4, {"total_state_a": 17}), (5, {"state_a": 92, "total_state_a": 92})):
            self.value = copy.deepcopy(original); self.value["events"][4]["samples"][index].update(changed); self.save()
            with self.assertRaises(ValueError): self.verify()

    def test_original_native_readback_and_log_must_agree(self):
        changed = copy.deepcopy(self.value); changed["checks"] += 1
        q.custody.write(self.root / "readback.json", changed); self.seal_report()
        with self.assertRaises(ValueError): self.verify()

    def test_failure_wrong_script_and_nonzero_exit_are_refused(self):
        self.value["failures"] = ["memory was lost"]; self.save()
        with self.assertRaises(ValueError): self.verify()
        self.value["failures"] = []; self.save()
        original = copy.deepcopy(self.report["process"])
        for changed in ({"exit_code": 1}, {"exit_code": False}, {"status": "failed"},
                        {"command": ["Godot.exe", "--headless", "--script", "res://tests/material_renaissance_ramcache_test.gd"]}):
            receipt = dict(original, **changed)
            self.report["process"] = receipt
            q.custody.write(self.root / "ramcache.receipt.json", receipt); self.seal_report()
            with self.assertRaises(ValueError): self.verify()

    def test_duplicate_completion_is_not_original_execution(self):
        log = self.root / "ramcache.log"
        log.write_text(log.read_text() * 2)
        self.report["process"]["log_sha256"] = q.custody.sha(log)
        q.custody.write(self.root / "ramcache.receipt.json", self.report["process"]); self.seal_report()
        with self.assertRaises(ValueError): self.verify()

    def test_source_and_engine_reports_cannot_be_relabelled(self):
        original = copy.deepcopy(self.report)
        for changed in ({"source_commit": "f" * 40}, {"source_tree": "f" * 40},
                        {"native_sha256": "f" * 64}, {"platform": "linux"},
                        {"godot_sha256": "f" * 64}, {"candidate_sha256": "f" * 64}):
            self.report = dict(original, **changed); self.seal_report()
            with self.assertRaises(ValueError): self.verify()

    def test_missing_and_unlisted_artifacts_are_refused(self):
        self.report["files_sha256"].pop("readback.json")
        q.custody.write(self.root / "execution.json", self.report)
        with self.assertRaises(ValueError): self.verify()
        self.save()
        (self.root / "unlisted-success.txt").write_text("replacement summary")
        with self.assertRaises(ValueError): self.verify()


class CurrentCataloguePresentationGuards(unittest.TestCase):
    """Synthetic custody fixtures; no runtime or rendered-pixel evidence."""

    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        (self.root / "frames").mkdir()
        self.candidate = dict(platform="windows", source_commit="a" * 40,
                              source_tree="b" * 40, native_sha256="c" * 64)
        self.atlas = self.root / "frames" / q.legacy.PRESENTATION_ATLAS
        self.log = self.root / "material-presentation.log"
        self.log.write_text("MATERIAL_PRESENTATION_RENDER: actual pixels passed "
                            "(synthetic receipt only, all 198 ID slots, bounds)\n")
        self.save((576, 408))

    def save(self, actual, declared=None):
        declared = actual if declared is None else declared
        self.atlas.write_bytes(b"\x89PNG\r\n\x1a\n" + struct.pack(">I", 13) + b"IHDR" +
                               struct.pack(">II", *actual))
        process = dict(status="passed", exit_code=0, log_sha256=q.custody.sha(self.log))
        q.custody.write(self.root / "material-presentation.receipt.json", process)
        report = dict(schema="cybersand.material-renaissance.presentation", status="passed",
                      graphical=True, godot_version=q.custody.VERSION, godot_sha256="d" * 64,
                      **self.candidate,
                      candidate_sha256=hashlib.sha256(q.custody.canonical(self.candidate)).hexdigest(),
                      process=process,
                      atlas=dict(file="frames/" + q.legacy.PRESENTATION_ATLAS,
                                 sha256=q.custody.sha(self.atlas), width=declared[0], height=declared[1]),
                      files_sha256=q.legacy.inventory(self.root, ("presentation.json",)))
        q.custody.write(self.root / "presentation.json", report)

    def test_complete_198_slot_grid_is_admitted(self):
        self.assertEqual(q.verify_presentation(self.root, self.candidate, "d" * 64)["status"], "passed")

    def test_old_or_incomplete_grid_is_refused_after_consistent_rehash(self):
        for size in ((576, 336), (576, 384), (576, 432), (575, 408)):
            with self.subTest(size=size):
                self.save(size)
                with self.assertRaises(ValueError):
                    q.verify_presentation(self.root, self.candidate)

    def test_claimed_dimensions_cannot_hide_missing_slots(self):
        for actual, declared in (((576, 384), (576, 408)), ((576, 408), (576, 336))):
            with self.subTest(actual=actual, declared=declared):
                self.save(actual, declared)
                with self.assertRaises(ValueError):
                    q.verify_presentation(self.root, self.candidate)


if __name__ == "__main__":
    unittest.main()
