#!/usr/bin/env python3
"""Synthetic adversaries for the additive reader; no application qualification."""
import copy
import json
import math
from pathlib import Path
import struct
import tempfile
import unittest
import run_emission_target_controls as target


class Controls(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.temp = tempfile.TemporaryDirectory()
        cls.root = Path(cls.temp.name)
        cls.raw = cls.root / "raw"
        cls.raw.mkdir()
        cls.log = cls.root / "fixture.log"
        cls.inputs = {path: str((index % 9) + 1) * 64 for index, path in enumerate(target.INPUTS)}
        cls.control = {"ok": True, "pixels": 10, "differences": [], "format": 11, "error": ""}
        cls.footer = {"schema": "cybersand.emission-target-reuse.correctness.v1", "failures": 0, "checks": 1000,
            "rows": len(target.ROWS) * 2, "row_names": target.ROWS, "shader_sha256": target.EMISSION,
            "engine": {"hash": target.ENGINE}, "helper_sha256": cls.inputs["godot/scripts/emission_presentation_reuse.gd"],
            "fixture_sha256": cls.inputs["godot/tests/probe_emission_target_reuse.gd"],
            "readback_helper_sha256": cls.inputs["godot/tests/hdr_framebuffer_readback.gd"],
            "driver": "opengl3_angle", "renderer": "synthetic reader-control only", "synchronous_renderer": True,
            "natural_shutdown": True, "original_mature_qualification": False, "performance_qualification": False}
        cls.original_rows = []
        for fmt in (2, 3):
            for name in target.ROWS:
                admitted, enabled = name not in target.REFUSED, name not in target.DISABLED
                size = [36, 18] if name == "resized" else [32, 16]
                value = 2.0 if name in target.VISIBLE else 0.0 if name in ("cull_hidden", "source_layer_hidden") else 0.5
                raw = struct.pack("<f", value) * (size[0] * size[1] * 4)
                status = {"active": admitted, "pending_draw": False, "default_enabled": False,
                          "guarded_reuses": 2 if admitted else 0, "fills": 1}
                row = {"name": name, "image_format": fmt, "expected_reuse": admitted, "observed_returned_reuse": admitted,
                    "enabled": enabled, "shader_sha256": target.EMISSION, "publication_count": 2,
                    "current_rid": 11, "previous_rid": 12, "target_rid": 13,
                    "current_plane_sha256": "a" * 64, "previous_plane_sha256": "b" * 64, "program_plane_sha256": "c" * 64,
                    "status": status, "foreign_texture_callback_seen": True, "foreign_texture_callback_refused": True,
                    "foreign_frame_callback_seen": True}
                for stage in ("first", "steady"):
                    state = dict(status, guarded_reuses=(1 if stage == "first" else 2) if admitted else 0)
                    result = {"exact": True, "candidate_mode": 0 if admitted or not enabled else 4,
                              "candidate_status": state}
                    for arm in ("literal", "reuse"):
                        filename = f"{fmt}-{name}-{arm}-{stage}.rgbaf"
                        (cls.raw / filename).write_bytes(raw)
                        result[arm] = {"file": filename, "sha256": target.sha(raw), "bytes": len(raw),
                            "size": size, "format": 11, "finite": True, "positive": value > 0, "hdr": value > 1}
                    row[stage] = result
                cls.original_rows.append(row)

    @classmethod
    def tearDownClass(cls):
        cls.temp.cleanup()

    def setUp(self):
        self.rows = copy.deepcopy(self.original_rows)
        self.foot = copy.deepcopy(self.footer)
        self.transport = dict(self.control)

    def write(self):
        self.log.write_text(
            "EMISSION_TARGET_REUSE_HDR_CONTROL " + json.dumps(self.transport) + "\n" +
            "".join("EMISSION_TARGET_REUSE_ROW " + json.dumps(row) + "\n" for row in self.rows) +
            "EMISSION_TARGET_REUSE " + json.dumps(self.foot) + "\n", encoding="utf-8")

    def validate(self):
        self.write()
        return target.read_component(self.log, self.raw, self.inputs)

    def row(self, name, fmt=2):
        return next(row for row in self.rows if row["name"] == name and row["image_format"] == fmt)

    def test_complete_fixed_raw_population(self):
        result = self.validate()
        self.assertEqual(result["rows"], 84)
        self.assertEqual(result["raw_frames"], 336)
        self.assertFalse(result["performance_qualification"])

    def test_missing_or_reordered_original_rows(self):
        self.rows[0], self.rows[1] = self.rows[1], self.rows[0]
        with self.assertRaisesRegex(ValueError, "sequence"):
            self.validate()

    def test_source_or_engine_substitution(self):
        self.foot["engine"]["hash"] = "0" * 40
        with self.assertRaisesRegex(ValueError, "source/engine"):
            self.validate()

    def test_original_hdr_control_cannot_be_skipped(self):
        self.transport["pixels"] = 9
        with self.assertRaisesRegex(ValueError, "HDR transport"):
            self.validate()

    def test_threaded_or_unobserved_renderer_refused(self):
        self.foot["synchronous_renderer"] = False
        with self.assertRaisesRegex(ValueError, "renderer scope"):
            self.validate()

    def test_first_frame_mismatch_is_not_hidden_by_steady(self):
        self.rows[0]["first"]["reuse"]["sha256"] = "0" * 64
        with self.assertRaisesRegex(ValueError, "digest"):
            self.validate()

    def test_unreturned_fill_cannot_be_reuse(self):
        self.rows[0]["status"]["pending_draw"] = True
        with self.assertRaisesRegex(ValueError, "Unreturned"):
            self.validate()

    def test_default_on_is_not_accepted(self):
        self.rows[0]["status"]["default_enabled"] = True
        with self.assertRaisesRegex(ValueError, "default-on"):
            self.validate()

    def test_foreign_callback_requires_actual_nested_refusal(self):
        self.row("foreign_texture_callback")["foreign_texture_callback_refused"] = False
        with self.assertRaisesRegex(ValueError, "Nested foreign"):
            self.validate()

    def test_native_wrapper_must_stay_refused(self):
        self.row("wrapped_texture_callback")["observed_returned_reuse"] = True
        with self.assertRaisesRegex(ValueError, "reuse/refusal"):
            self.validate()

    def test_disabled_publication_does_not_claim_rendering(self):
        self.row("disabled_publication")["steady"]["candidate_mode"] = 4
        with self.assertRaisesRegex(ValueError, "scheduling"):
            self.validate()

    def test_previous_history_identity_is_required(self):
        self.rows[0]["previous_rid"] = self.rows[0]["current_rid"]
        with self.assertRaisesRegex(ValueError, "history/target"):
            self.validate()

    def test_actual_returned_counter_required(self):
        self.rows[0]["steady"]["candidate_status"]["guarded_reuses"] = 1
        with self.assertRaisesRegex(ValueError, "returned observations"):
            self.validate()

    def test_nonzero_and_hdr_adversaries_cannot_be_zeroed(self):
        record = self.row("live_hdr_owned_program", 3)["first"]["literal"]
        record["hdr"] = False
        with self.assertRaisesRegex(ValueError, "HDR claim"):
            self.validate()

    def test_raw_path_escape_refused(self):
        self.rows[0]["first"]["literal"]["file"] = "../foreign.rgbaf"
        with self.assertRaisesRegex(ValueError, "path"):
            self.validate()

    def test_frame_format_or_dimensions_refused(self):
        self.rows[0]["first"]["literal"]["format"] = 5
        with self.assertRaisesRegex(ValueError, "format"):
            self.validate()

    def test_duplicate_and_nonfinite_json_refused(self):
        for value in ('{"a":1,"a":2}', '{"value":NaN}', '{"value":Infinity}'):
            with self.subTest(value=value), self.assertRaises(ValueError):
                target.strict_json(value)

    def test_nonfinite_actual_hdr_bytes_refused(self):
        with tempfile.TemporaryDirectory() as directory:
            raw = struct.pack("<ffff", math.inf, 0, 0, 0)
            path = Path(directory) / "nonfinite.rgbaf"
            path.write_bytes(raw)
            record = {"file": path.name, "size": [1, 1], "bytes": 16, "format": 11,
                      "sha256": target.sha(raw), "finite": True, "positive": True}
            with self.assertRaisesRegex(ValueError, "finiteness"):
                target.frame(Path(directory), record, path.name)

    def test_main_requires_actual_nonzero_hits_and_new_fill(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            source, native = "1" * 40, "2" * 64
            identity = {"source_sha": source, "native_sha256": native, "expected_native_sha256": native,
                "emission_reuse_fixture_sha256": self.inputs["godot/tests/probe_emission_target_main.gd"],
                "emission_reuse_helper_sha256": self.inputs["godot/scripts/emission_presentation_reuse.gd"],
                "emission_shader_sha256": target.EMISSION, "emission_main_sha256": self.inputs["godot/scripts/main.gd"],
                "performance_app_sha256": self.inputs["godot/tests/test_megaflora_performance_app.gd"],
                "performance_fixture_sha256": self.inputs["godot/tests/fixtures/megaflora_performance_rest_cut.json"]}
            raw = struct.pack("<ffff", 1, 0.5, 0.25, 1)
            domain = bytearray(32)
            domain[172 >> 3] |= 1 << (172 & 7)
            rows = []
            for ordinal, name in enumerate(("original_seed_installation", "ordinary_world_replacement")):
                state = {"active": True, "pending_draw": False, "default_enabled": False, "fills": ordinal + 1,
                         "guarded_reuses": 3}
                row = {"name": name, "exact": True, "glow_enabled": True, "composite_visible": True,
                    "generation": ordinal + 1, "tick": 0, "publication_count": 2 + ordinal,
                    "current_rid": 20 + ordinal * 2, "previous_rid": 21 + ordinal * 2, "target_rid": 50,
                    "domain": bytes(domain).hex(), "before": dict(state, guarded_reuses=2), "after": state}
                for arm in ("literal", "retained"):
                    filename = name + "-" + arm + ".rgbaf"
                    (root / filename).write_bytes(raw)
                    row[arm] = {"file": filename, "size": [1, 1], "bytes": 16, "format": 11,
                                "sha256": target.sha(raw), "finite": True, "positive": True}
                rows.append(row)
            footer = {"schema": "cybersand.emission-target-main.correctness.v1", "ok": True, "failures": [],
                "native_backend": True, "natural_shutdown": True, "original_mature_qualification": False,
                "retired_status": {"retired": True, "active": False, "pending_draw": False,
                                   "program_valid": False, "reason": "retired"},
                "performance_qualification": False, "physical_owner_acceptance": False,
                "driver": "opengl3_angle", "renderer": "synthetic reader-control only", "source_identity": identity, "rows": rows}
            log = root / "main.log"
            def save():
                log.write_text("EMISSION_TARGET_MAIN_HDR_CONTROL " + json.dumps(self.control) + "\n" +
                    "".join("EMISSION_TARGET_MAIN_ROW " + json.dumps(row) + "\n" for row in rows) +
                    "EMISSION_TARGET_MAIN_RESULT " + json.dumps(footer) + "\n")
            save()
            self.assertEqual(target.read_main(log, root, self.inputs, source, native)["rows"], 2)
            for key, invalid in (("retired", False), ("active", True), ("pending_draw", True),
                                 ("program_valid", True), ("reason", "material_domain_revoked")):
                with self.subTest(retirement_field=key):
                    previous = footer["retired_status"][key]
                    footer["retired_status"][key] = invalid
                    save()
                    with self.assertRaisesRegex(ValueError, "terminal retirement"):
                        target.read_main(log, root, self.inputs, source, native)
                    footer["retired_status"][key] = previous
            rows[1]["after"]["fills"] = 1
            save()
            with self.assertRaisesRegex(ValueError, "replacement"):
                target.read_main(log, root, self.inputs, source, native)


class StepControls(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.log = self.root / "step.log"
        self.source, self.native = "e" * 40, "f" * 64
        self.inputs = {path: str(index % 9 + 1) * 64 for index, path in enumerate(target.INPUTS)}
        self.inputs["godot/tests/probe_paused_step_lifetime.gd"] = target.STEP_BASE_SHA
        self.control = {"ok": True, "pixels": 10, "differences": [], "format": 11, "error": ""}
        self.rows = []
        generations, ticks, fills = [1,1,1,2,2,3,3,4,4], [0,1,1,0,0,0,0,0,0], [1,2,2,3,3,4,4,5,5]
        raw = struct.pack("<ffff", 0,0,0,0)
        for index, name in enumerate(target.STEP_LABELS):
            gen, tick = generations[index], ticks[index]
            state = {"generation": gen, "tick": tick, "revision": tick + 1, "simulation_revision": tick + 1,
                "uploaded_generation": gen, "uploaded_revision": tick + 1,
                "current_rid": 20 + gen * 2, "previous_rid": 21 + gen * 2, "target_rid": 60, "program_rid": 70,
                "publication_count": fills[index] + 1, "current_sha256": f"{gen:032x}{tick:032x}",
                "previous_sha256": "a" * 64, "domain": "09" + "00" * 31}
            status = {"retired": False, "active": True, "pending_draw": False, "program_valid": True,
                "default_enabled": False, "fills": fills[index], "guarded_reuses": 5}
            row = {"label": name, "state": state, "before": dict(status, guarded_reuses=2),
                "after": status, "exact": True, "glow_enabled": True, "composite_visible": True}
            for arm in ("literal", "retained"):
                name_raw = name + "-" + arm + ".rgbaf"
                (self.root / name_raw).write_bytes(raw)
                row[arm] = {"file": name_raw, "size": [1,1], "bytes": 16, "format": 11,
                    "sha256": target.sha(raw), "finite": True, "positive": False}
            self.rows.append(row)
        binary, json_raw = b"genuine-immutable-packet-test", b'{"source":"synthetic-reader-adversary"}'
        (self.root / "real-step-lifetime-packet-00.bin").write_bytes(binary)
        (self.root / "real-step-lifetime-packet-00.json").write_bytes(json_raw)
        self.packet = {"artifact": "real-step-lifetime-packet-00.bin",
            "json_artifact": "real-step-lifetime-packet-00.json", "artifact_written": True,
            "owner_running": True, "sha256": target.sha(binary), "retired_sha256": target.sha(binary),
            "json_sha256": target.sha(json_raw), "retired_json_sha256": target.sha(json_raw),
            "completion_disposition": {}}
        def delivery(gen):
            return {"before": {"generation": gen, "tick": 1 if gen == 1 else 0, "rejected": 0},
                "after": {"generation": gen, "tick": 1 if gen == 1 else 0, "rejected": 1},
                "delivery": {"captured_sha256": target.sha(binary), "delivery_sha256": target.sha(binary)}}
        def gate(gen):
            return {"extracted": True, "returned": True, "timed_out": False, "admitted": False,
                "tick_before": 0, "tick_after": 0, "generation_before": gen, "generation_after": gen,
                "command": {"token": gen}, "release_from_stop": True}
        self.events = [
            {"label": "duplicate_completion_same_world", "observation": delivery(1)},
            {"label": "cancel_and_replace", "gate": gate(2),
                "cancelled": {"state": "cancelled", "reason": "superseded_by_control"},
                "before": {"generation": 2, "tick": 0}, "after": {"generation": 3, "tick": 0}},
            {"label": "late_completion_after_replacement", "observation": delivery(3)},
            {"label": "stop_join", "gate": gate(4), "worker_joined": True, "host_freed": True,
                "disposition": {"state": "cancelled"}, "packets": [self.packet]},
        ]
        self.base = {"schema": "cybersand.real-step-lifetime.v1", "checks": 62, "failures": [],
            "source_revision": self.source, "fixture_sha256": self.inputs["godot/tests/probe_emission_target_step.gd"],
            "original33_sha256": self.inputs["godot/tests/test_workbench_step_material_completion.gd"],
            "original_delivery_worker_sha256": self.inputs["godot/tests/play_life010_live_delivery_worker.gd"],
            "lifetime_observations": self.events}
        self.footer = {"schema": "cybersand.emission-target-step.correctness.v1", "checks": 100, "failures": [],
            "installs": 3, "natural_shutdown": True, "source": self.source, "native_sha256": self.native,
            "driver": "opengl3_angle", "renderer": "synthetic reader-control", "engine": {"hash": target.ENGINE},
            "fixture_sha256": self.inputs["godot/tests/probe_emission_target_step.gd"],
            "base_fixture_sha256": target.STEP_BASE_SHA,
            "helper_sha256": self.inputs["godot/scripts/emission_presentation_reuse.gd"],
            "main_sha256": self.inputs["godot/scripts/main.gd"], "shader_sha256": target.EMISSION,
            "original_mature_qualification": False, "performance_qualification": False,
            "retired_status": {"retired": True, "active": False, "pending_draw": False,
                "program_valid": False, "reason": "retired"}, "rows": self.rows}

        self.camera = []
        def camera_state(generation, active, view_index):
            def callback(slot, kind, owner, method, texture_id, texture_rid, bound=0):
                return {"slot": slot, "kind": kind, "flags": 0, "method": method, "custom": True,
                    "bound": bound, "unbound": 0, "bound_texture_id": texture_id if bound else 0,
                    "object_id": owner, "object_class": "TextureRect" if kind in ("main", "grid") else "RefCounted",
                    "scripted": kind not in ("main", "grid"), "object_path": "",
                    "texture_id": texture_id, "texture_rid": texture_rid}
            callbacks = [
                callback("current", "publication", 103, "_changed", 201, 301, 1),
                callback("previous", "publication", 103, "_changed", 202, 302, 1),
                callback("current", "main", 102, "TextureRect::_texture_changed", 201, 301),
            ]
            if active:
                callbacks.append(callback("current", "grid", 101, "TextureRect::_texture_changed", 201, 301))
            return {"view": list(target.CAMERA_PRESETS[view_index]), "view_index": view_index,
                "palette_requested": True, "grid_active": active,
                "grid_reason": "grid_active" if active else "direct_path_cheaper_or_capacity",
                "grid_drawable_id": 101, "main_drawable_id": 102, "certificate_id": 103,
                "companion_id": 104, "callbacks": callbacks, "held_claim": False,
                "frontier": {"generation": generation, "tick": 0, "revision": 1, "simulation_revision": 1,
                    "extent": [512,512], "current_sha256": f"{generation:064x}", "previous_sha256": "a"*64}}
        for index, label in enumerate(target.CAMERA_LABELS):
            before = camera_state(index + 1, index == 0, 0 if index == 0 else 1)
            after = camera_state(index + 1, False, 1)
            self.camera.append({"label": label, "before": before, "after": after,
                "transitions": [copy.deepcopy(after)] if index == 0 else [],
                "only_ordinary_camera_control": True, "maximum_cycles": 4, "native_frontier_unchanged": True,
                "original_main_sha256": self.inputs["godot/scripts/main.gd"],
                "original_cache_sha256": self.inputs["godot/scripts/palette_presentation_cache.gd"]})
        self.footer["camera_preconditions"] = self.camera

    def tearDown(self):
        self.temp.cleanup()

    def validate(self):
        self.log.write_text("EMISSION_TARGET_STEP_HDR_CONTROL " + json.dumps(self.control) + "\n" +
            "".join("EMISSION_TARGET_STEP_CAMERA " + json.dumps(row) + "\n" for row in self.camera) +
            "".join("EMISSION_TARGET_STEP_ROW " + json.dumps(row) + "\n" for row in self.rows) +
            "EMISSION_TARGET_STEP_RESULT " + json.dumps(self.footer) + "\n" +
            "REAL_STEP_LIFETIME_RESULT " + json.dumps(self.base) + "\n", encoding="utf-8")
        return target.read_step(self.log, self.root, self.inputs, self.source, self.native)


    def test_actual_lifetime_and_zero_target_are_valid(self):
        result = self.validate()
        self.assertEqual((result["rows"], result["raw_frames"]), (9,18))
        self.assertFalse(result["performance_qualification"])

    def test_first_completed_step_is_not_assumed_reserved(self):
        self.packet["completion_disposition"] = {"state": "completed", "route": "ordinary"}
        self.assertEqual(self.validate()["status"], "passed")

    def test_graphical_and_source_identity_required(self):
        self.footer["driver"] = "headless"
        with self.assertRaisesRegex(ValueError, "graphical"):
            self.validate()

    def test_exact_base_seam_required(self):
        self.inputs["godot/tests/probe_paused_step_lifetime.gd"] = "0" * 64
        with self.assertRaisesRegex(ValueError, "inherited"):
            self.validate()

    def test_real_held_claim_required(self):
        self.events[1]["gate"]["extracted"] = False
        with self.assertRaisesRegex(ValueError, "held native claim"):
            self.validate()

    def test_no_native_tick_after_cancellation(self):
        self.events[3]["gate"]["tick_after"] = 1
        with self.assertRaisesRegex(ValueError, "held native claim"):
            self.validate()

    def test_timeout_or_admitted_claim_is_not_cancellation(self):
        for field in ("timed_out", "admitted"):
            with self.subTest(field=field):
                self.events[1]["gate"][field] = True
                with self.assertRaisesRegex(ValueError, "held native claim"):
                    self.validate()
                self.events[1]["gate"][field] = False

    def test_actual_returned_reuse_required(self):
        self.rows[4]["after"]["guarded_reuses"] = 2
        with self.assertRaisesRegex(ValueError, "return was unobserved"):
            self.validate()

    def test_changed_step_requires_new_fill(self):
        self.rows[1]["before"]["fills"] = self.rows[1]["after"]["fills"] = 1
        with self.assertRaisesRegex(ValueError, "changed Step"):
            self.validate()

    def test_stale_native_delivery_is_refused_before_mutation(self):
        self.events[2]["observation"]["after"]["tick"] = 2
        with self.assertRaisesRegex(ValueError, "before mutation"):
            self.validate()

    def test_ordinary_stop_must_join_native_owner(self):
        self.events[3]["worker_joined"] = False
        with self.assertRaisesRegex(ValueError, "stop/join"):
            self.validate()

    def test_terminal_target_cannot_be_live(self):
        self.footer["retired_status"]["active"] = True
        with self.assertRaisesRegex(ValueError, "retirement"):
            self.validate()

    def test_retained_packet_bytes_are_independently_rehashed(self):
        (self.root / self.packet["artifact"]).write_bytes(b"modified")
        with self.assertRaisesRegex(ValueError, "packet bytes"):
            self.validate()

    def test_exact_hdr_files_and_sequence_are_required(self):
        self.rows[0], self.rows[1] = self.rows[1], self.rows[0]
        with self.assertRaisesRegex(ValueError, "sequence"):
            self.validate()

    def test_raw_hdr_and_epoch_types_cannot_be_forged(self):
        self.rows[4]["state"]["tick"] = False
        with self.assertRaisesRegex(ValueError, "epoch field"):
            self.validate()


    def test_actual_grid_camera_preconditions_are_retained(self):
        self.assertEqual(self.validate()["camera_preconditions"], self.camera)

    def test_camera_observations_cannot_be_missing_or_reordered(self):
        self.camera[0], self.camera[1] = self.camera[1], self.camera[0]
        with self.assertRaisesRegex(ValueError, "preconditions"):
            self.validate()

    def test_first_actual_grid_consumer_must_be_observed(self):
        self.camera[0]["before"] = copy.deepcopy(self.camera[0]["after"])
        self.camera[0]["transitions"] = []
        with self.assertRaisesRegex(ValueError, "grid listener"):
            self.validate()

    def test_foreign_consumer_cannot_be_named_as_grid(self):
        callback = self.camera[0]["before"]["callbacks"][-1]
        for key, value in (("object_id", 999), ("method", "_texture_changed"),
                           ("scripted", True), ("unbound", 1), ("bound", 1), ("flags", 1)):
            with self.subTest(field=key):
                original = callback[key]
                callback[key] = value
                with self.assertRaises(ValueError):
                    self.validate()
                callback[key] = original

    def test_unknown_callback_is_not_a_camera_precondition(self):
        self.camera[0]["before"]["callbacks"][-1]["kind"] = "foreign"
        with self.assertRaisesRegex(ValueError, "Unknown"):
            self.validate()

    def test_grid_retirement_must_be_real(self):
        self.camera[0]["after"]["grid_active"] = True
        with self.assertRaisesRegex(ValueError, "grid consumer"):
            self.validate()

    def test_ordinary_requested_policy_cannot_be_disabled(self):
        self.camera[0]["after"]["palette_requested"] = False
        with self.assertRaisesRegex(ValueError, "ordinary unheld"):
            self.validate()

    def test_camera_cannot_run_during_held_native_claim(self):
        for row in self.camera:
            with self.subTest(label=row["label"]):
                row["before"]["held_claim"] = True
                with self.assertRaisesRegex(ValueError, "ordinary unheld"):
                    self.validate()
                row["before"]["held_claim"] = False

    def test_every_native_frontier_field_must_stay_exact(self):
        for key, value in (("generation", 2), ("tick", 1), ("revision", 2),
                           ("simulation_revision", 2), ("extent", [513,512]),
                           ("current_sha256", "f"*64), ("previous_sha256", "f"*64)):
            with self.subTest(field=key):
                row = self.camera[0]["transitions"][0]["frontier"]
                original = row[key]
                row[key] = value
                with self.assertRaises(ValueError):
                    self.validate()
                row[key] = original

    def test_camera_frontier_types_are_not_boolean_or_float_aliases(self):
        for key, value in (("tick", False), ("extent", [512.0,512])):
            with self.subTest(field=key):
                row = self.camera[0]["before"]["frontier"]
                original = row[key]
                row[key] = value
                with self.assertRaisesRegex(ValueError, "frontier"):
                    self.validate()
                row[key] = original

    def test_original_next_preset_and_four_cycle_bound_are_required(self):
        self.camera[0]["transitions"][0]["view_index"] = 3
        self.camera[0]["transitions"][0]["view"] = [960,540]
        with self.assertRaisesRegex(ValueError, "next original preset"):
            self.validate()

    def test_initial_view_must_match_original_preset(self):
        self.camera[0]["before"]["view"] = [321,180]
        with self.assertRaisesRegex(ValueError, "ordinary unheld"):
            self.validate()

    def test_more_than_four_cycles_is_not_a_bounded_precondition(self):
        self.camera[0]["transitions"] *= 5
        with self.assertRaisesRegex(ValueError, "four original"):
            self.validate()

    def test_direct_reason_must_come_from_original_cost_policy(self):
        self.camera[1]["before"]["grid_reason"] = "disabled_by_test"
        self.camera[1]["after"]["grid_reason"] = "disabled_by_test"
        with self.assertRaisesRegex(ValueError, "direct-render policy"):
            self.validate()

    def test_both_exact_source_hashes_are_required(self):
        for key in ("original_main_sha256", "original_cache_sha256"):
            with self.subTest(field=key):
                original = self.camera[0][key]
                self.camera[0][key] = "f"*64
                with self.assertRaisesRegex(ValueError, "source"):
                    self.validate()
                self.camera[0][key] = original

    def test_publication_callback_must_bind_its_actual_texture(self):
        self.camera[0]["before"]["callbacks"][0]["bound_texture_id"] = 202
        with self.assertRaisesRegex(ValueError, "publication callback"):
            self.validate()

    def test_current_main_consumer_cannot_be_alias_substituted(self):
        self.camera[0]["before"]["callbacks"][2]["object_id"] = 101
        with self.assertRaisesRegex(ValueError, "TextureRect"):
            self.validate()

    def test_camera_result_cannot_omit_last_transition(self):
        self.camera[0]["after"]["view_index"] = 2
        self.camera[0]["after"]["view"] = [640,360]
        with self.assertRaisesRegex(ValueError, "direct-render policy"):
            self.validate()

    def test_actual_camera_receipts_are_not_reason_strings_only(self):
        self.camera[0]["only_ordinary_camera_control"] = False
        with self.assertRaisesRegex(ValueError, "source or bounded control"):
            self.validate()

    def test_authored_initial_view_can_differ_from_retained_cycle_index(self):
        self.camera[0]["before"]["view"] = [480, 270]
        self.assertEqual(self.camera[0]["before"]["view_index"], 0)
        self.assertEqual(self.validate()["camera_preconditions"], self.camera)

    def test_authored_view_with_last_index_requires_four_genuine_cycles(self):
        row = self.camera[0]
        row["before"]["view_index"] = 3
        row["before"]["view"] = [480, 270]
        row["transitions"] = []
        for index in range(4):
            state = copy.deepcopy(row["before"] if index < 3 else row["after"])
            state["view_index"] = index
            state["view"] = list(target.CAMERA_PRESETS[index])
            row["transitions"].append(state)
        row["after"] = copy.deepcopy(row["transitions"][-1])
        self.assertEqual(self.validate()["camera_preconditions"], self.camera)

    def test_every_actual_cycle_still_requires_its_exact_preset(self):
        self.camera[0]["before"]["view"] = [480, 270]
        self.camera[0]["transitions"][0]["view"] = [640, 360]
        with self.assertRaisesRegex(ValueError, "next original preset"):
            self.validate()

    def signed_camera_ids(self):
        # Adjacent signed identities are intentionally not representable as
        # distinct IEEE754 doubles. The reader must preserve Python integers.
        identities = {103: -9223371933154801923, 104: -9223371933188356352,
                      201: -9223371625158670001, 202: -9223371625158670000}
        for row in self.camera:
            for state in [row["before"], *row["transitions"], row["after"]]:
                for key in ("certificate_id", "companion_id"):
                    state[key] = identities.get(state[key], state[key])
                for callback in state["callbacks"]:
                    for key in ("object_id", "texture_id", "bound_texture_id"):
                        callback[key] = identities.get(callback[key], callback[key])
        return identities

    def test_signed_refcounted_ids_retain_adjacent_integer_identity(self):
        identities = self.signed_camera_ids()
        self.assertEqual(identities[202] - identities[201], 1)
        result = self.validate()
        callbacks = result["camera_preconditions"][0]["before"]["callbacks"]
        self.assertEqual(callbacks[0]["texture_id"], identities[201])
        self.assertEqual(callbacks[1]["texture_id"], identities[202])

    def test_camera_owner_ids_require_nonzero_signed64_integers(self):
        self.signed_camera_ids()
        state = self.camera[0]["before"]
        original = state["certificate_id"]
        for invalid in (0, True, float(original), str(original), -(1 << 63) - 1, 1 << 63):
            with self.subTest(value=invalid):
                state["certificate_id"] = invalid
                with self.assertRaisesRegex(ValueError, "owner identities"):
                    self.validate()
        state["certificate_id"] = original

    def test_callback_ids_require_exact_signed64_types_and_bounds(self):
        self.signed_camera_ids()
        callback = self.camera[0]["before"]["callbacks"][0]
        for key in ("object_id", "texture_id", "bound_texture_id"):
            original = callback[key]
            for invalid in (0, True, float(original), str(original), -(1 << 63) - 1, 1 << 63):
                with self.subTest(field=key, value=invalid):
                    callback[key] = invalid
                    with self.assertRaises(ValueError):
                        self.validate()
            callback[key] = original

    def test_adjacent_signed_owner_is_not_the_same_certificate(self):
        self.signed_camera_ids()
        self.camera[0]["before"]["callbacks"][0]["object_id"] += 1
        with self.assertRaisesRegex(ValueError, "publication callback binding"):
            self.validate()

    def test_adjacent_signed_bound_texture_is_not_the_same_history(self):
        self.signed_camera_ids()
        self.camera[0]["before"]["callbacks"][0]["bound_texture_id"] += 1
        with self.assertRaisesRegex(ValueError, "publication callback binding"):
            self.validate()

    def test_signed_current_and_previous_objects_must_remain_distinct(self):
        identities = self.signed_camera_ids()
        callback = self.camera[0]["before"]["callbacks"][1]
        callback["texture_id"] = callback["bound_texture_id"] = identities[201]
        with self.assertRaisesRegex(ValueError, "Both genuine publication histories"):
            self.validate()


if __name__ == "__main__":
    unittest.main()
