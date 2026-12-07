"""Adversarial synthetic controls; never execute Godot or a workload."""
from copy import deepcopy
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

SPEC = importlib.util.spec_from_file_location("mature_readback", Path(__file__).with_name("readback.py"))
reader = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(reader)


def event(name, time, **fields):
    return {"type": "event", "event": name, "time_usec": time, **fields}


def snapshot():
    return {"generation": 1, "tick": 11, "serial": 20,
            "native_started_usec": 130, "native_completed_usec": 160,
            "published_usec": 170, "handoff_usec": 180,
            "main_received_usec": 190, "simulation_failed": False}


def finish(rows):
    rows = [r for r in rows if r.get("type") != "summary"]
    events = [r for r in rows if r.get("type") == "event"]
    workers = sum("kind" in r for r in events)
    return rows + [{"type": "summary", "schema": reader.SCHEMA, "status": "saved",
                    "frames": sum(r.get("type") == "frame" for r in rows),
                    "events": len(events)-workers, "worker_events": workers,
                    "dropped": 0, "events_dropped": 0, "worker_events_dropped": 0,
                    "max_frames": 12000, "max_events": 32768,
                    "worker_event_capacity": 16384, "elapsed_seconds": 1.0}]


def trace(completion=False, deferred=False):
    base = {"window_id": "rest-1", "phase": "mature-before-cut", "generation": 1,
            "starting_tick": 10, "step_serial": 5}
    fence = {"token": 88, "generation": 1, "tick": 10, "serial": 5}
    disposition = {**fence, "state": "completed", "reason": "healthy_publication"}
    if completion:
        fence.update(completion_publication=19, completion_step_serial=4)
        disposition.update({k: i for i, k in enumerate(reader.EPOCH_FIELDS, 1)})
    rows = [
        {"type": "header", "schema": reader.SCHEMA, "start_usec": 100,
         "settings": {"window_id": "rest-1"}},
        event("mature_step_before", 110, **base, step_requested=False, step_pending=False, fence={}),
        event("mature_step_admitted", 120, **base, step_requested=deferred, step_pending=True,
              fence={} if deferred else fence),
        event("main_receipt", 190, snapshot_serial=20, render_serial=30, native_tick=11,
              worker_handoff_usec=180),
        event("mature_step_acknowledged", 200, **base, step_requested=False, step_pending=False,
              target_tick=11, terminal_disposition={} if deferred else disposition,
              original_one_tick_ack_observed=True, snapshot=snapshot()),
        event("mature_observer_state", 210, window_id="rest-1", phase="mature-before-cut",
              states_dropped=0, steps_dropped=0, snapshot=snapshot()),
        # Actual pose format groups worker events after Main events. File
        # position cannot be used as a global monotonic clock.
        event("native_tick", 160, kind="native_tick", world_generation=1, tick_index=11,
              start_usec=130, completed_usec=160, worker_turn_started_usec=125),
        event("render_publication", 180, kind="render_publication", world_generation=1,
              tick_index=11, snapshot_serial=20, render_serial=30, revision=15,
              start_usec=162, completed_usec=165, handoff_usec=180, generated_usec=161),
    ]
    return finish(rows)


def named(rows, name):
    return next(r for r in rows if r.get("event") == name)


class ReadbackTests(unittest.TestCase):
    def reduce(self, rows):
        result = reader.reduce_rows(rows)
        self.assertFalse(result["cost_attribution_supported"])
        self.assertFalse(result["application_admission_credit"])
        return result

    def test_fast_completed_positive_and_grouped_file_order(self):
        result = self.reduce(trace())
        self.assertTrue(result["diagnostic_complete"], result)
        self.assertEqual(result["step_counts"]["fast_completed"], 1)
        self.assertEqual(result["native_call_intervals"][0]["call_wall_usec"], 30)
        self.assertEqual(len(result["native_to_main_joins"]), 1)
        self.assertEqual(result["steps"][0]["observer_boundaries_usec"],
                         {"before": 110, "admitted": 120, "acknowledged": 200})

    def test_offered_fence_does_not_prove_accepted_completion_origin(self):
        rows = trace(completion=True)
        result = self.reduce(rows)
        self.assertTrue(result["diagnostic_complete"])
        self.assertEqual(result["step_counts"]["accepted_completion_proof"], 1)
        terminal = named(rows, "mature_step_acknowledged")["terminal_disposition"]
        for key in reader.EPOCH_FIELDS: terminal.pop(key)
        result = self.reduce(rows)
        self.assertEqual(result["step_counts"]["accepted_completion_proof"], 0)
        self.assertEqual(result["steps"][0]["completion_origin"], "offered_only")

    def test_each_stale_terminal_identity_refuses_fast_completion(self):
        for field in ("token", "generation", "tick", "serial"):
            with self.subTest(field=field):
                rows = trace(completion=True)
                named(rows, "mature_step_acknowledged")["terminal_disposition"][field] += 1
                result = self.reduce(rows)
                self.assertFalse(result["diagnostic_complete"])
                self.assertEqual(result["step_counts"]["fast_completed"], 0)
                self.assertEqual(result["step_counts"]["accepted_completion_proof"], 0)

    def test_cancelled_origin_and_execution_are_separate(self):
        rows = trace(completion=True)
        ack = named(rows, "mature_step_acknowledged")
        ack["terminal_disposition"].update(state="cancelled", reason="owner_fence_changed")
        ack["original_one_tick_ack_observed"] = False
        result = self.reduce(rows)
        self.assertEqual(result["step_counts"]["accepted_completion_proof"], 1)
        self.assertEqual(result["step_counts"]["fast_completed"], 0)
        self.assertFalse(result["diagnostic_complete"])

    def test_snapshot_failure_cannot_acknowledge(self):
        rows = trace(completion=True)
        named(rows, "mature_step_acknowledged")["snapshot"]["simulation_failed"] = True
        result = self.reduce(rows)
        self.assertFalse(result["diagnostic_complete"])
        self.assertEqual(result["steps"][0]["acknowledgement"], "unobserved")

    def test_deferred_ack_and_missing_ack_never_prove_legacy_execution(self):
        rows = trace(deferred=True)
        result = self.reduce(rows)
        self.assertTrue(result["diagnostic_complete"])
        self.assertEqual(result["steps"][0]["acknowledgement"], "original_one_tick_observed")
        self.assertFalse(result["legacy_execution_proven_from_deferred"])
        rows = finish([r for r in rows if r.get("event") != "mature_step_acknowledged"])
        result = self.reduce(rows)
        self.assertFalse(result["diagnostic_complete"])
        self.assertEqual(result["steps"][0]["admission"], "deferred_at_observation")

    def test_stale_or_false_admission_fence_is_unknown(self):
        for field in ("token", "generation", "tick", "serial"):
            rows = trace()
            fence = named(rows, "mature_step_admitted")["fence"]
            fence[field] = False if field == "token" else fence[field]+1
            result = self.reduce(rows)
            self.assertEqual(result["steps"][0]["admission"], "unknown")
            self.assertFalse(result["diagnostic_complete"])


    def test_repeated_snapshot_native_stamps_are_not_additional_ticks(self):
        rows = trace()
        rows.insert(5, deepcopy(named(rows, "mature_observer_state")))
        result = self.reduce(finish(rows))
        self.assertTrue(result["diagnostic_complete"])
        self.assertEqual(len(result["native_call_intervals"]), 1)
        self.assertEqual(result["unique_snapshot_anchors"], 1)

    def test_repeated_native_events_deduplicate_and_conflicts_refuse(self):
        rows = trace()
        duplicate = deepcopy(named(rows, "native_tick"))
        rows.insert(-1, duplicate)
        result = self.reduce(finish(rows))
        self.assertEqual(result["duplicate_native_events"], 1)
        self.assertEqual(len(result["native_call_intervals"]), 1)
        duplicate["completed_usec"] += 1
        self.assertFalse(self.reduce(finish(rows))["diagnostic_complete"])

    def test_material_upload_matches_own_identity_never_step_cost(self):
        rows = trace()
        rows.insert(5, event("texture_upload", 188, world_generation=1, native_tick=11,
                             render_serial=30, revision=15, native_completed_usec=160,
                             generated_usec=161, start_usec=181, completed_usec=188))
        result = self.reduce(finish(rows))
        self.assertTrue(result["material_uploads"][0]["material_identity_joined"])
        self.assertFalse(result["material_uploads"][0]["step_cost_assigned"])
        named(rows, "texture_upload")["native_tick"] = 9
        result = self.reduce(finish(rows))
        self.assertFalse(result["diagnostic_complete"])
        self.assertFalse(result["material_uploads"][0]["material_identity_joined"])

    def test_missing_footer_and_each_overflow_are_incomplete(self):
        self.assertFalse(self.reduce(trace()[:-1])["diagnostic_complete"])
        for field in ("dropped", "events_dropped", "worker_events_dropped"):
            rows = trace(); rows[-1][field] = 1
            self.assertFalse(self.reduce(rows)["diagnostic_complete"])

    def test_existing_K_upload_interval_has_no_point_time(self):
        rows = trace()
        upload = event("texture_upload", 188, world_generation=1, native_tick=11,
                       render_serial=30, revision=15, native_completed_usec=160,
                       generated_usec=161, start_usec=181, completed_usec=188)
        upload.pop("time_usec")
        rows.insert(5, upload)
        result = self.reduce(finish(rows))
        self.assertTrue(result["diagnostic_complete"], result)
        self.assertNotIn("time_usec", upload)
        self.assertEqual(result["material_uploads"][0]["cpu_submission_completed_usec"], 188)
        upload.pop("completed_usec")
        self.assertFalse(self.reduce(finish(rows))["diagnostic_complete"])

    def test_physics_observer_loss_requires_explicit_zero_when_events_observed(self):
        rows = trace()
        rows.insert(3, event("mature_physics_callback", 150, window_id="rest-1"))
        rows = finish(rows)
        self.assertFalse(self.reduce(rows)["diagnostic_complete"])
        named(rows, "mature_observer_state")["physics_dropped"] = 0
        result = self.reduce(rows)
        self.assertTrue(result["diagnostic_complete"])
        self.assertEqual(result["diagnostic_node_physics_callbacks"], 1)
        self.assertFalse(result["cost_attribution_supported"])
        for value in (1, -1, True, "0", None):
            with self.subTest(value=value):
                named(rows, "mature_observer_state")["physics_dropped"] = value
                self.assertFalse(self.reduce(rows)["diagnostic_complete"])
        # Loss is still a gap even when every supplemental callback was lost.
        rows = trace(); named(rows, "mature_observer_state")["physics_dropped"] = 1
        self.assertFalse(self.reduce(rows)["diagnostic_complete"])
        for field in ("states_dropped", "steps_dropped"):
            rows = trace(); named(rows, "mature_observer_state")[field] = 1
            self.assertFalse(self.reduce(rows)["diagnostic_complete"])

    def test_missing_native_and_receipt_join_are_explicit(self):
        rows = finish([r for r in trace() if r.get("event") != "native_tick"])
        self.assertFalse(self.reduce(rows)["diagnostic_complete"])
        rows = trace(); named(rows, "main_receipt")["worker_handoff_usec"] += 1
        result = self.reduce(rows)
        self.assertFalse(result["diagnostic_complete"])
        self.assertFalse(result["native_to_main_joins"])

    def test_unknown_clock_stays_null_without_fabricated_interval(self):
        rows = trace()
        for name in ("mature_step_acknowledged", "mature_observer_state"):
            named(rows, name)["snapshot"]["published_usec"] = -1
        result = self.reduce(rows)
        self.assertFalse(result["diagnostic_complete"])
        self.assertIsNone(result["native_to_main_joins"][0]["published_usec"])

    def test_reversed_noninteger_clock_boolean_identity_and_bad_layout(self):
        rows = trace(); named(rows, "native_tick")["completed_usec"] = 129
        self.assertFalse(self.reduce(rows)["diagnostic_complete"])
        rows = trace(); named(rows, "mature_step_admitted")["time_usec"] = "120"
        self.assertFalse(self.reduce(rows)["diagnostic_complete"])
        rows = trace(); rows.insert(0, rows.pop())
        self.assertFalse(self.reduce(rows)["diagnostic_complete"])
        rows = trace(); named(rows, "main_receipt")["snapshot_serial"] = True
        self.assertFalse(self.reduce(rows)["diagnostic_complete"])

    def test_duplicate_step_stage_is_ambiguous(self):
        rows = trace(); rows.insert(3, deepcopy(named(rows, "mature_step_admitted")))
        result = self.reduce(finish(rows))
        self.assertFalse(result["diagnostic_complete"])
        self.assertEqual(result["steps"][0]["admission"], "unknown")

    def test_partial_completion_epochs_are_not_an_accepted_origin(self):
        rows = trace(completion=True)
        named(rows, "mature_step_acknowledged")["terminal_disposition"].pop(reader.EPOCH_FIELDS[0])
        result = self.reduce(rows)
        self.assertFalse(result["diagnostic_complete"])
        self.assertEqual(result["step_counts"]["accepted_completion_proof"], 0)

    def test_reused_token_on_different_request_is_refused(self):
        rows = trace()
        extra = [deepcopy(r) for r in rows if str(r.get("event", "")).startswith("mature_step_")]
        for row in extra:
            row["step_serial"] = 6
            if row.get("fence"): row["fence"]["serial"] = 6
            if row.get("terminal_disposition"): row["terminal_disposition"]["serial"] = 6
        result = self.reduce(finish(rows[:-1]+extra))
        self.assertFalse(result["diagnostic_complete"])
        self.assertTrue(any("token reused" in s for s in result["issues"]))

    def test_publication_clock_count_and_capacity_corruption(self):
        rows = trace(); named(rows, "render_publication")["completed_usec"] = 161
        self.assertFalse(self.reduce(rows)["diagnostic_complete"])
        rows = trace(); rows[-1]["events"] -= 1
        self.assertFalse(self.reduce(rows)["diagnostic_complete"])
        rows = trace(); rows[-1]["worker_event_capacity"] *= 2
        self.assertFalse(self.reduce(rows)["diagnostic_complete"])

    def test_unknown_external_loss_and_unobserved_native_are_incomplete(self):
        rows = trace(); named(rows, "mature_observer_state").pop("states_dropped")
        self.assertFalse(self.reduce(rows)["diagnostic_complete"])
        rows = trace(); row = named(rows, "native_tick")
        row.update(event="native_tick_failed", kind="native_tick_failed")
        result = self.reduce(rows)
        self.assertFalse(result["diagnostic_complete"])
        self.assertFalse(result["native_call_intervals"])

    def test_boolean_target_does_not_match_integer_tick(self):
        rows = trace(); named(rows, "mature_step_acknowledged")["target_tick"] = True
        self.assertFalse(self.reduce(rows)["diagnostic_complete"])

    def test_duplicate_json_member_and_oversized_line_refuse(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory)/"trace.jsonl"
            path.write_text('{"type":"header","type":"summary"}\n', encoding="utf-8")
            result = reader.read_trace(path)
            self.assertFalse(result["diagnostic_complete"])
            self.assertTrue(any("duplicate JSON member" in s for s in result["issues"]))
            path.write_text("x"*100+"\n", encoding="utf-8")
            with patch.object(reader, "MAX_LINE_BYTES", 20):
                result = reader.read_trace(path)
            self.assertFalse(result["diagnostic_complete"])
            self.assertEqual(result["input"]["bytes_read"], 21)

    def test_parser_retains_partial_and_refuses_nonfinite_json(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory)/"trace.jsonl"
            path.write_text("\n".join(json.dumps(r) for r in trace())+"\n", encoding="utf-8")
            self.assertTrue(reader.read_trace(path)["diagnostic_complete"])
            with path.open("a", encoding="utf-8") as stream:
                stream.write('{"type":"event","time_usec":NaN}\n')
            result = reader.read_trace(path)
            self.assertFalse(result["diagnostic_complete"])
            self.assertTrue(any("NaN" in text for text in result["issues"]))
            path.write_text('{"type":', encoding="utf-8")
            self.assertFalse(reader.read_trace(path)["diagnostic_complete"])


if __name__ == "__main__":
    unittest.main()
