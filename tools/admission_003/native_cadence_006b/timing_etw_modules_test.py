#!/usr/bin/env python3
"""Synthetic admission controls, not actual Windows decoding or performance."""
import copy
import json
from pathlib import Path
import tempfile
import unittest
import timing_etw_modules as module


def fixture():
    head = {"kind": "header", "schema": "cybersand.006b.etw-modules.v1", "clock_type": 1, "frequency": 1000,
        "events_lost": 0, "buffers_lost": 0, "processors": 4, "target_pid": 41, "begin_qpc": 100, "end_qpc": 200,
        "raw_timestamps": True}
    body = [
        {"kind": "thread", "timestamp": 80, "opcode": 3, "version": 3, "process_id": 41, "thread_id": tid,
         "thread_name": "owner" if tid == 42 else "observed peer", "base_priority": 10} for tid in (42, 43)]
    body += [{"kind": "image", "timestamp": 90, "opcode": 3, "version": 2, "process_id": 41, "base": 4096,
              "size": 4096, "path": "C:\\test\\sample.dll"},
             {"kind": "sample", "timestamp": 140, "version": 2, "thread_id": 43, "instruction_pointer": 5000, "cpu": 0}]
    tail = {"kind": "terminal", "process_trace_result": 0, "close_trace_result": 0, "total_events": 100,
        "selected_records": 4, "thread_records": 2, "image_records": 1, "sample_records": 1, "name_records": 0,
        "truncated": False, "property_errors": [], "optional_property_errors": []}
    return head, tail, body


def validate(head, tail, body):
    with tempfile.TemporaryDirectory() as temp:
        path = Path(temp) / "events.jsonl"
        path.write_text("\n".join(json.dumps(r) for r in [head] + body + [tail]) + "\n")
        return module.validate_modules(path)


def reduced(head, body):
    context = [{"ready_qpc": 120, "switch_in_qpc": 160, "ready_ms": 40.0,
        "cpu_observations": [{"occupants": [{"thread_id": 43, "observed_process_ids": [41]}]}]}]
    return module.reduce_modules(head, body, 42, [], context)


class ModuleControls(unittest.TestCase):
    def test_positive(self):
        head, tail, body = fixture(); validate(head, tail, body)
        result = reduced(head, body)
        self.assertEqual(result["admitted_target_samples"], 1)
        self.assertEqual(result["long_ready_sample_modules"][0]["sample_modules"][0]["module"], "C:\\test\\sample.dll")
        self.assertFalse(result["sample_count_is_cpu_time"])

    def test_terminal_and_scalar_mutations(self):
        actions = [lambda h,t,b:h.update(frequency=True), lambda h,t,b:h.update(raw_timestamps=1),
            lambda h,t,b:h.update(events_lost=1), lambda h,t,b:h.update(clock_type=2),
            lambda h,t,b:h.update(end_qpc=100), lambda h,t,b:h.update(target_pid=0),
            lambda h,t,b:t.update(truncated=True), lambda h,t,b:t.update(property_errors=[{"error": 1}]),
            lambda h,t,b:t.update(sample_records=0), lambda h,t,b:t.update(selected_records=True),
            lambda h,t,b:t.update(process_trace_result=1), lambda h,t,b:t.update(total_events=0),
            lambda h,t,b:b[-1].update(timestamp=201), lambda h,t,b:b[-1].update(cpu=4),
            lambda h,t,b:b[-1].update(instruction_pointer=True), lambda h,t,b:b[0].update(base_priority=True),
            lambda h,t,b:b[0].update(process_id=True), lambda h,t,b:b[0].update(thread_name=5),
            lambda h,t,b:b[-2].update(size=0), lambda h,t,b:b[-2].update(base=(1<<64)-1),
            lambda h,t,b:b[-2].update(process_id=999), lambda h,t,b:b[-2].update(path="bad\0path"),
            lambda h,t,b:b[-2].update(opcode=9), lambda h,t,b:b[-1].update(extra=True)]
        for index, action in enumerate(actions):
            with self.subTest(index=index):
                head, tail, body = fixture(); action(head, tail, body)
                with self.assertRaises((ValueError, KeyError, TypeError)):
                    validate(head, tail, body)

    def test_end_rundown_does_not_map_earlier_sample(self):
        head, _, body = fixture(); body[-2].update(opcode=4, timestamp=210)
        self.assertEqual(reduced(head, body)["long_ready_sample_modules"][0]["sample_modules"][0]["module"], "<unmapped>")

    def test_unload_closes_range(self):
        head, _, body = fixture(); image = copy.deepcopy(body[-2]); image.update(opcode=2, timestamp=135); body.append(image)
        self.assertEqual(reduced(head, body)["long_ready_sample_modules"][0]["sample_modules"][0]["module"], "<unmapped>")

    def test_unjoined_replacement_invalidates_old_range(self):
        head, _, body = fixture(); image = copy.deepcopy(body[-2]); image.update(opcode=10, timestamp=150, path="different.dll"); body.append(image)
        result = reduced(head, body)
        self.assertEqual(result["long_ready_sample_modules"][0]["sample_modules"][0]["module"], "<unmapped>")
        self.assertTrue(result["image_lifetime_issues"])

    def test_one_tick_module_boundary_is_unmapped(self):
        head, _, body = fixture(); body[-2]["timestamp"] = 139
        self.assertEqual(reduced(head, body)["long_ready_sample_modules"][0]["sample_modules"][0]["module"], "<unmapped>")

    def test_thread_id_reuse_is_excluded(self):
        head, _, body = fixture(); row = copy.deepcopy(body[1]); row.update(process_id=90, timestamp=210); body.append(row)
        result = reduced(head, body)
        self.assertEqual(result["admitted_target_samples"], 0)
        self.assertIn(43, result["refused_thread_lifetimes"])

    def test_new_thread_lifetime_at_boundary_is_excluded(self):
        head, _, body = fixture(); body[1].update(opcode=1, timestamp=100)
        self.assertEqual(reduced(head, body)["admitted_target_samples"], 0)

    def test_owner_identity_must_exist(self):
        head, _, body = fixture(); body[0]["process_id"] = 44
        with self.assertRaises(ValueError): reduced(head, body)

    def test_overlapping_distinct_images_are_ambiguous(self):
        head, _, body = fixture(); image = copy.deepcopy(body[-2]); image.update(base=4500, size=1000, path="overlap.dll"); body.append(image)
        self.assertEqual(reduced(head, body)["long_ready_sample_modules"][0]["sample_modules"][0]["module"], "<ambiguous>")


if __name__ == "__main__":
    unittest.main()
