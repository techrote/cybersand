"""Synthetic controls for the fail-closed measurement adapter.

These tests exercise evidence admission only. They do not qualify a producer,
the GDScript tap, a matched cohort, or any performance claim.
"""
from __future__ import annotations

import copy
import unittest

from measurement_observer import EvidenceError, adapt_trace


def fixture(*, material: str = "present"):
    receipt = {
        "complete": True,
        "failures": [],
        "capture_start_usec": 100,
        "capture_end_usec": 500,
        "capture_physical_tick_start": 20,
        "capture_native_tick_start": 4,
        "measurement_terminal": {"step": 23, "manual_steps": 3},
        "physical_owner_before": {"owner":"10", "worker":"11", "bridge":"12", "session":3, "epoch":4},
        "physical_owner_after": {"owner":"10", "worker":"11", "bridge":"12", "session":3, "epoch":4},
        "snapshot_capabilities": {
            "physics_world_generation": True,
            "last_native_tick_completed_usec": True,
            "physics_handoff_usec": True,
            "last_native_tick_world_generation": True,
            "last_native_tick_body_sample": True,
        },
        "input_tape": [{"tick": 0, "move": [1.0, 0.0]},
                       {"tick": 1, "move": [0.0, 1.0]}],
        "input_events": [{"input_index": 0, "requested_physical_tick": 0,
                           "accepted_physical_tick": 0, "move": [1.0, 0.0],
                           "time_usec": 130},
                          {"input_index": 1, "requested_physical_tick": 1,
                           "accepted_physical_tick": 1, "move": [0.0, 1.0],
                           "time_usec": 260}],
    }
    events = []
    steps = []
    for offset in range(3):
        step = 21 + offset
        callback_id = offset + 1
        callback_start = 140 + offset * 130
        callback_end = callback_start + 50
        process_frame = 10 + offset
        physics_frame = 20 + offset
        events.append({"event": "physics_callback", "callback_id": callback_id,
                       "start_usec": callback_start, "time_usec": callback_end,
                       "process_frame": process_frame, "physics_frame": physics_frame,
                       "before_step": step - 1, "after_step": step})
        native_tick = 4 if offset < 2 else 5
        completion_sample = 100 if offset < 2 else 103
        sample = 101 + offset
        move = [1.0, 0.0] if offset == 0 else [0.0, 1.0]
        native_completed = 370 if offset == 2 else 350
        handoff = 380 if offset == 2 else 360
        row = {
            "event": "rapier_step",
            "execution_kind": "physics_callback",
            "origin_callback_id": callback_id,
            "origin_callback_start_usec": callback_start,
            "origin_process_frame": process_frame,
            "origin_physics_frame": physics_frame,
            "measurement_execution": {
                "kind": "physics_callback", "execution_id": callback_id,
                "completed_clock": "source_completed_step_usec",
                "start_usec": callback_start, "completed_usec": callback_start + 20,
                "end_usec": callback_end, "process_frame": process_frame,
                "physics_frame": physics_frame,
            },
            "time_usec": callback_start + 30,
            "step": step,
            "manual_steps": offset + 1,
            "fixed_delta": 1 / 60,
            "world_generation": 7,
            "world_generation_field": "physics_world_generation",
            "render_world_generation": 7,
            "session": 3,
            "epoch": 4,
            "packet_failed": False,
            "response_refusal": "",
            "native_tick_used": native_tick,
            "completed_body_sample": sample,
            "native_completion_world_generation": 7,
            "native_completion_body_sample": completion_sample,
            "native_completed_usec": native_completed,
            "physics_handoff_usec": handoff,
            "native_snapshot_serial": 20 + offset,
            "response_accepted": True,
            "accepted_samples": [sample],
            "required_hard_revision": 9,
            "packet_hard_revision": 9,
            "installed_hard_revision": 9,
            "pending_hard_chunks": 0,
            "command_sequence": offset + 1,
            "command_deadline_tick": 26 + offset,
            "admitted_move": move,
            "control_generations": [3], "accepted_command_count": offset + 1,
            "measurement_input": {"before_step": step - 1, "preparation_usec": callback_start + 1,
                                  "epoch": 4, "session": 3, "instance_id": 1, "actor_slot": 0,
                                  "producer": "human", "sequence": offset + 1, "deadline_tick": 26 + offset,
                                  "accepted_commands": offset + 1, "input_index": min(offset, 1), "accepted_move": move},
        }
        if material == "present":
            row["measurement_material"] = {
                "publication_present": True, "render_world_generation": 7,
                "render_snapshot_serial": 20 + offset, "render_payload_bytes": 4096,
                "render_patch_count": 2, "render_channels": 2,
                "render_full_refresh": offset == 0,
            }
        elif material == "absent":
            row["render_world_generation"] = -1
            row["measurement_material"] = {
                "publication_present": False, "render_world_generation": -1,
                "render_snapshot_serial": 0, "render_payload_bytes": 0,
                "render_patch_count": 0, "render_channels": 1,
                "render_full_refresh": False,
            }
        steps.append(row)
        events.append({"event": "command_attempt", "time_usec": callback_start - 10,
                       "physical_tick": offset, "absolute_tick": 20 + offset,
                       "input_index": 0 if offset == 0 else 1, "move": move, "accepted": True,
                       "sequence_before": offset, "sequence_after": offset + 1,
                       "deadline_tick": 26 + offset, "instance_id": 1,
                       "actor_slot": 0, "epoch": 4, "producer": "human",
                       "ports": {"q": False, "e": False, "s": False, "boost": False},
                       "fire": False, "accepted_before": offset,
                       "accepted_after": offset + 1, "rejected_before": 0,
                       "rejected_after": 0, "accepted_move": move})
    events.append({"event": "native_completion_observed", "time_usec": 460,
                   "tick_index": 5, "world_generation": 7, "body_sample": 103})
    return receipt, events, steps


def adapt(data, role="P"):
    return adapt_trace(data[0], data[1] + data[2], source_role=role)


def single_segment_fixture():
    receipt, events, steps = fixture()
    receipt["input_tape"] = receipt["input_tape"][:1]
    receipt["input_events"] = receipt["input_events"][:1]
    events[:] = [event for event in events
                 if event.get("event") != "command_attempt" or event["physical_tick"] == 0]
    for row in steps[1:]:
        row["command_sequence"] = 1
        row["command_deadline_tick"] = 26
        row["admitted_move"] = [1.0, 0.0]
        row["measurement_input"].update(sequence=1, deadline_tick=26, accepted_commands=1, input_index=0, accepted_move=[1.0, 0.0])
    return receipt, events, steps


class MeasurementObserverTests(unittest.TestCase):
    def test_repeated_semantic_tick_with_new_physical_samples_is_valid(self):
        result = adapt(fixture())
        self.assertEqual(result["genuine_physical_steps"], 3)
        self.assertEqual(result["same_semantic_tick_physical_advances"], 1)
        self.assertEqual(result["steps_with_exact_consumed_command"], 3)
        self.assertEqual(result["input_segments"], 2)

    def test_all_registered_input_segments_are_admitted_and_consumed_at_boundaries(self):
        result = adapt(fixture())
        self.assertEqual(result["steps_with_exact_consumed_command"], 3)
        data = fixture()
        data[1][:] = [row for row in data[1]
                      if not (row["event"] == "command_attempt" and row["physical_tick"] == 1)]
        with self.assertRaisesRegex(EvidenceError, "command admission"):
            adapt(data)

    def test_live_command_lease_can_cover_multiple_physical_completions(self):
        result = adapt(single_segment_fixture())
        self.assertEqual(result["steps_with_exact_consumed_command"], 3)
        self.assertEqual(result["input_segments"], 1)

    def test_explicit_absent_and_present_material_publication_are_valid(self):
        data = fixture(material="absent")
        self.assertEqual(adapt(data, "C")["material_publication_rows"]["absent"], 3)
        with self.assertRaisesRegex(EvidenceError, "invalid render-world generation"):
            adapt(data, "P")
        for row in data[2]:
            row["render_world_generation"] = row["measurement_material"]["render_world_generation"] = 0
        self.assertEqual(adapt(data, "P")["material_publication_rows"]["absent"], 3)
        with self.assertRaisesRegex(EvidenceError, "invalid render-world generation"):
            adapt(data, "C")
        self.assertEqual(adapt(fixture(material="present"))["material_publication_rows"]["present"], 3)
        retained = fixture()
        retained[2][0]["measurement_material"]["render_payload_bytes"] = 0
        retained[2][0]["measurement_material"]["render_patch_count"] = 0
        self.assertEqual(adapt(retained)["material_publication_rows"]["present"], 3)

    def test_late_observation_is_distinguished_from_late_execution(self):
        receipt, events, steps = fixture()
        completion = next(row for row in events if row["event"] == "native_completion_observed")
        self.assertGreater(completion["time_usec"], steps[-1]["time_usec"])
        self.assertGreater(completion["time_usec"], steps[-1]["measurement_execution"]["completed_usec"])
        self.assertLessEqual(steps[-1]["native_completed_usec"],
                             steps[-1]["measurement_execution"]["start_usec"])
        result = adapt((receipt, events, steps))
        self.assertEqual(result["semantic_native_tick_end"], 5)

    def test_legacy_main_retains_render_generation_as_owner(self):
        receipt, events, steps = fixture()
        receipt["snapshot_capabilities"] = {key: False for key in receipt["snapshot_capabilities"]}
        for row in steps:
            row["world_generation_field"] = "render_world_generation"
            row["native_completion_world_generation"] = row["native_completion_body_sample"] = None
            row["native_completed_usec"] = row["physics_handoff_usec"] = None
            row["measurement_execution"]["completed_clock"] = "post_complete_hook_entry_upper_bound"
            row["completed_body_sample"] = 101 + steps.index(row)
            row["response_accepted"] = True
            row["accepted_samples"] = [row["completed_body_sample"]]
            row["render_world_generation"] = 7
            row.pop("measurement_material")
        next(event for event in events if event["event"] == "native_completion_observed")["time_usec"] = 399
        result = adapt((receipt, events, steps), role="M")
        self.assertEqual(result["material_publication_rows"]["legacy-render-owner"], 3)

    def test_same_tick_reused_body_sample_is_refused(self):
        data = fixture()
        data[2][1]["completed_body_sample"] = data[2][0]["completed_body_sample"]
        data[2][1]["accepted_samples"] = [data[2][1]["completed_body_sample"]]
        with self.assertRaisesRegex(EvidenceError, "reused or regressed"):
            adapt(data)

    def test_native_tick_regression_is_refused(self):
        data = fixture()
        data[2][1]["native_tick_used"] = 3
        with self.assertRaisesRegex(EvidenceError, "regressed"):
            adapt(data)

    def test_missing_duplicate_or_reordered_physical_completion_is_refused(self):
        missing = fixture()
        missing[2].pop(1)
        with self.assertRaisesRegex(EvidenceError, "missing, duplicated or reordered"):
            adapt(missing)
        duplicate = fixture()
        duplicate[2][1]["step"] = duplicate[2][0]["step"]
        with self.assertRaisesRegex(EvidenceError, "missing, duplicated or reordered"):
            adapt(duplicate)

    def test_capture_must_start_with_its_first_genuine_completion(self):
        data = fixture()
        data[2][0]["step"] += 1
        with self.assertRaisesRegex(EvidenceError, "omitted its first genuine"):
            adapt(data)

    def test_absent_generation_alone_or_absence_with_payload_is_refused(self):
        data = fixture()
        data[2][0]["render_world_generation"] = -1
        with self.assertRaisesRegex(EvidenceError, "material-publication evidence missing"):
            del data[2][0]["measurement_material"]
            adapt(data)
        data = fixture()
        data[2][0]["measurement_material"]["publication_present"] = False
        data[2][0]["render_world_generation"] = -1
        data[2][0]["measurement_material"]["render_world_generation"] = -1
        data[2][0]["measurement_material"]["render_snapshot_serial"] = 9
        with self.assertRaisesRegex(EvidenceError, "complete empty-publication witness"):
            adapt(data, "C")

    def test_foreign_owner_and_mismatched_material_generation_are_refused(self):
        data = fixture()
        data[2][0]["world_generation"] = 8
        with self.assertRaisesRegex(EvidenceError, "native completion owner"):
            adapt(data)
        data = fixture()
        data[2][0]["measurement_material"]["render_world_generation"] = 8
        with self.assertRaisesRegex(EvidenceError, "disagrees"):
            adapt(data)

    def test_missing_or_future_native_completion_cannot_credit_advanced_tick(self):
        data = fixture()
        data[1][:] = [row for row in data[1] if row["event"] != "native_completion_observed"]
        with self.assertRaisesRegex(EvidenceError, "matching native completion observation"):
            adapt(data)
        data = fixture()
        data[2][-1]["native_completed_usec"] = 430
        data[2][-1]["physics_handoff_usec"] = 440
        callback = next(row for row in data[1]
                        if row.get("event") == "physics_callback" and row["callback_id"] == 3)
        callback["start_usec"] = 450
        callback["time_usec"] = 500
        data[2][-1]["origin_callback_start_usec"] = 450
        data[2][-1]["time_usec"] = 480
        data[2][-1]["measurement_execution"].update({
            "start_usec": 450, "completed_usec": 460, "end_usec": 500,
        })
        event = next(row for row in data[1] if row["event"] == "native_completion_observed")
        event["time_usec"] = 425
        with self.assertRaisesRegex(EvidenceError, "observation precedes actual native completion"):
            adapt(data)

    def test_first_capture_row_advancing_past_registered_native_tick_requires_completion_proof(self):
        data = fixture()
        for row in data[2]:
            row.update(native_tick_used=5, native_completion_world_generation=7,
                       native_completion_body_sample=100, native_completed_usec=None,
                       physics_handoff_usec=None)
        data[1][:] = [event for event in data[1]
                      if event["event"] != "native_completion_observed"]
        with self.assertRaisesRegex(EvidenceError, "matching native completion observation"):
            adapt(data)

    def test_modern_role_requires_completion_and_handoff_clock_capabilities(self):
        data = fixture()
        data[0]["snapshot_capabilities"]["last_native_tick_completed_usec"] = False
        data[0]["snapshot_capabilities"]["physics_handoff_usec"] = False
        with self.assertRaisesRegex(EvidenceError, "readiness clocks"):
            adapt(data)

    def test_repeated_semantic_tick_completion_sample_must_not_be_ahead_of_physical_sample(self):
        data = fixture()
        for row in data[2][:2]:
            row["native_completion_body_sample"] = 999
        with self.assertRaisesRegex(EvidenceError, "native completion owner"):
            adapt(data)

    def test_origin_callback_and_measured_execution_must_match(self):
        data = fixture()
        data[2][0]["origin_callback_id"] = 999
        with self.assertRaisesRegex(EvidenceError, "no retained real origin"):
            adapt(data)
        data = fixture()
        data[2][0]["execution_kind"] = "physics_continuation"
        with self.assertRaisesRegex(EvidenceError, "label differs"):
            adapt(data)

    def test_late_input_missed_transition_and_foreign_command_refuse(self):
        data = fixture()
        data[0]["input_events"].clear()
        with self.assertRaisesRegex(EvidenceError, "transitions were missed"):
            adapt(data)
        data = fixture()
        data[0]["input_events"][1]["accepted_physical_tick"] = 2
        with self.assertRaisesRegex(EvidenceError, "transition was missing, late"):
            adapt(data)
        data = fixture()
        data[0]["input_events"][0]["time_usec"] = 125
        with self.assertRaisesRegex(EvidenceError, "timestamp precedes its actual command"):
            adapt(data)
        data = fixture()
        data[1][:] = [row for row in data[1] if not (row["event"] == "command_attempt" and row["physical_tick"] == 1)]
        with self.assertRaisesRegex(EvidenceError, "command admission"):
            adapt(data)
        data = fixture()
        command = next(row for row in data[1] if row["event"] == "command_attempt")
        command["epoch"] = 99
        with self.assertRaisesRegex(EvidenceError, "admission or lease is invalid"):
            adapt(data)

    def test_native_ready_inside_outer_callback_before_physical_preparation(self):
        data=fixture()
        step=data[2][-1]
        start=step["measurement_execution"]["start_usec"]
        step["physics_handoff_usec"]=start+5
        step["measurement_input"]["preparation_usec"]=start+8
        self.assertEqual(adapt(data)["genuine_physical_steps"],3)
        step["physics_handoff_usec"]=start+9
        with self.assertRaisesRegex(EvidenceError,"before physical pre-step transaction"):
            adapt(data)

    def test_stale_or_unobserved_held_service_refuses(self):
        data = fixture()
        held = data[2][1]
        origin = next(row for row in data[1] if row.get("event") == "physics_callback" and row["callback_id"] == 2)
        origin["after_step"] = origin["before_step"]
        held["execution_kind"] = "held_service"
        held["time_usec"] = 390
        held["measurement_execution"] = {
            "kind": "held_service", "execution_id": 50,
            "completed_clock": "source_completed_step_usec",
            "start_usec": 340, "completed_usec": 350, "end_usec": 370,
            "process_frame": 99, "physics_frame": 99,
        }
        held["measurement_input"]["preparation_usec"] = 341
        with self.assertRaisesRegex(EvidenceError, "lacks its separate service-execution event"):
            adapt(data)
        service = {
            "event": "held_service_execution", "execution_id": 50,
            "origin_callback_id": 2, "origin_callback_start_usec": origin["start_usec"],
            "origin_held_usec": origin["time_usec"] - 1, "required_revision": 9,
            "origin_process_frame": origin["process_frame"], "origin_physics_frame": origin["physics_frame"],
            "before_step": 21, "after_step": 22,
            "start_usec": 340, "step_completed_usec": 350, "end_usec": 370,
            "process_frame": 99, "physics_frame": 99,
            "world_generation": 7, "session": 3, "epoch": 4,
            "body_sample": held["completed_body_sample"],
            "command_sequence": held["command_sequence"],
            "command_deadline_tick": held["command_deadline_tick"],
        }
        ticket = {**data[0]["physical_owner_before"], "tick":21, "manual_steps":1, "sample":102,
                  "bridge_sample":102, "installed_revision":9, "generations":[3], "accepted_commands":2,
                  "sequences":[2], "deadlines":[27]}
        service.update(origin_ticket_identity=ticket.copy(), executed_ticket_identity=ticket.copy())
        data[1].append(service)
        self.assertEqual(adapt(data)["execution_provenance_rows"]["held_service"], 1)
        data[1][-1]["executed_ticket_identity"] = {"ticket": 2}
        with self.assertRaisesRegex(EvidenceError, "ticket identity"):
            adapt(data)

        early = fixture()
        held = early[2][1]
        origin = next(row for row in early[1]
                      if row.get("event") == "physics_callback" and row["callback_id"] == 2)
        origin["after_step"] = origin["before_step"]
        held["time_usec"] = 250
        held["execution_kind"] = "held_service"
        held["measurement_execution"] = {
            "kind": "held_service", "execution_id": 50,
            "completed_clock": "source_completed_step_usec",
            "start_usec": 200, "completed_usec": 220, "end_usec": 240,
            "process_frame": 99, "physics_frame": 99,
        }
        early[0]["input_events"][1]["time_usec"] = 190
        next(row for row in early[1] if row.get("event") == "command_attempt"
             and row["physical_tick"] == 1)["time_usec"] = 180
        early[1].append({**service, "start_usec": 200,
                         "step_completed_usec": 220, "end_usec": 240})
        with self.assertRaisesRegex(EvidenceError, "before its retained origin callback ended"):
            adapt(early)

    def test_same_frame_continuation_requires_one_real_advancing_attempt(self):
        data = fixture()
        row = data[2][1]
        callback = next(event for event in data[1]
                        if event["event"] == "physics_callback" and event["callback_id"] == 2)
        callback["after_step"] = callback["before_step"]
        row["execution_kind"] = "physics_continuation"
        row["time_usec"] = 370
        row["measurement_execution"] = {
            "kind": "physics_continuation", "execution_id": 2,
            "completed_clock": "source_completed_step_usec",
            "start_usec": 330, "completed_usec": 340, "end_usec": 360,
            "process_frame": 99, "physics_frame": callback["physics_frame"],
        }
        row["measurement_input"]["preparation_usec"] = 331
        attempt = {
            "event": "physics_continuation", "origin_callback_id": 2,
            "origin_callback_start_usec": callback["start_usec"],
            "origin_process_frame": callback["process_frame"],
            "origin_physics_frame": callback["physics_frame"],
            "before_step": 21, "after_step": 22, "advanced": True,
            "status": "ready", "start_usec": 330, "time_usec": 360,
            "process_frame": 99,
        }
        data[1].append(attempt)
        self.assertEqual(adapt(data)["execution_provenance_rows"]["physics_continuation"], 1)
        data[1].append(copy.deepcopy(attempt))
        with self.assertRaisesRegex(EvidenceError, "one actual advancing attempt"):
            adapt(data)

        early = fixture()
        row = early[2][1]
        callback = next(event for event in early[1]
                        if event["event"] == "physics_callback" and event["callback_id"] == 2)
        callback["after_step"] = callback["before_step"]
        row["execution_kind"] = "physics_continuation"
        row["time_usec"] = 250
        row["measurement_execution"] = {
            "kind": "physics_continuation", "execution_id": 2,
            "completed_clock": "source_completed_step_usec",
            "start_usec": 200, "completed_usec": 220, "end_usec": 240,
            "process_frame": 99, "physics_frame": callback["physics_frame"],
        }
        early[0]["input_events"][1]["time_usec"] = 190
        next(event for event in early[1] if event.get("event") == "command_attempt"
             and event["physical_tick"] == 1)["time_usec"] = 180
        early[1].append({**attempt, "start_usec": 200, "time_usec": 240})
        with self.assertRaisesRegex(EvidenceError, "before its retained origin callback ended"):
            adapt(early)


class HeldBindingTests(unittest.TestCase):
    def fixture(self):
        origin={"owner":"1","bridge":"2","worker":"3","epoch":4,"session":5,"generations":[0],
                "installed_revision":9,"tick":20,"manual_steps":10,"sample":11,"bridge_sample":11,
                "accepted_commands":30,"sequences":[30],"deadlines":[26]}
        executed=dict(origin,accepted_commands=31,sequences=[31])
        callbacks={index:{"callback_id":index,"start_usec":index*100,"time_usec":index*100+50,
                          "process_frame":index,"physics_frame":index,"after_step":20} for index in (1,2)}
        commands=[{"accepted":True,"sequence_after":n,"accepted_after":n,"absolute_tick":20,"deadline_tick":26,"time_usec":t}
                  for n,t in ((30,90),(31,190))]
        def binding(index,identity):
            return {"kind":"callback_hold","time_usec":index*100+40,
                    "origin":{k:callbacks[index][k] for k in ("callback_id","start_usec","process_frame","physics_frame")},
                    "ticket":{"identity":identity,"commands":[{"move":[1,0]}],"world_generation":7,"required_revision":9}}
        service={"origin_ticket_identity":origin,"executed_ticket_identity":executed,"origin_callback_id":1,
                 "origin_ticket_commands":[{"move":[1,0]}],"executed_ticket_commands":[{"move":[1,0]}],
                 "origin_held_usec":130,"start_usec":300,"world_generation":7,"required_revision":9,
                 "ticket_bindings":[binding(1,origin),binding(2,executed)]}
        return service,callbacks,{},commands
    def test_real_command_renewal_requires_exact_witness_chain(self):
        from measurement_observer import _validate_ticket_bindings
        args=self.fixture()
        self.assertEqual(_validate_ticket_bindings(*args),args[0]["executed_ticket_identity"])
        for mutation in ("omit","world","command","generation","admission"):
            service,callbacks,held,commands=copy.deepcopy(args)
            if mutation=="omit":service["ticket_bindings"].pop()
            if mutation=="world":service["ticket_bindings"][1]["ticket"]["world_generation"]=8
            if mutation=="command":service["ticket_bindings"][1]["ticket"]["commands"]=[]
            if mutation=="generation":service["ticket_bindings"][1]["ticket"]["identity"]["generations"]=[99]
            if mutation=="admission":commands.pop()
            with self.subTest(mutation=mutation),self.assertRaises(EvidenceError):
                _validate_ticket_bindings(service,callbacks,held,commands)


if __name__ == "__main__":
    unittest.main()
