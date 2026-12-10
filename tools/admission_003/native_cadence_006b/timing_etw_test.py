"""Synthetic ETW-reducer controls; never Windows execution evidence."""
from __future__ import annotations

import copy
import json
from pathlib import Path
import tempfile
import unittest

from timing_etw_read import reduce_wait, validate_decoded


def event(stamp, opcode, new_tid=7, old_tid=0, old_state=0):
    return {"kind": "event", "timestamp": stamp, "opcode": opcode, "version": 2, "cpu": 0,
            "new_tid": new_tid, "old_tid": old_tid, "header_tid": 4, "header_pid": 4,
            "old_state": old_state, "old_reason": 6 if old_state == 5 else 0, "ready_flags": 1}


class SchedulerIntervalControls(unittest.TestCase):
    def reduce(self, events):
        return reduce_wait({"index": 0}, events, 1_000_000, 7)

    def chain(self):
        return [event(100, 36, new_tid=8, old_tid=7, old_state=5), event(250, 50), event(300, 36)]

    def test_ready_latency_is_separate_from_blocked_time(self):
        value = self.reduce(self.chain())
        self.assertEqual(value["status"], "OBSERVED")
        self.assertEqual(len(value["ready_cycles"]), 1)
        self.assertEqual(value["ready_cycles"][0]["waiting_to_ready_ms"], .15)
        self.assertEqual(value["ready_cycles"][0]["ready_to_running_ms"], .05)
        self.assertFalse(value["ready_cycles"][0]["readier_cause_identified"])

    def test_ready_preemption_is_not_timer_unblocking(self):
        value = self.reduce([event(100, 36, new_tid=8, old_tid=7, old_state=1), event(300, 36)])
        self.assertEqual(value["ready_cycles"], [])
        self.assertEqual(value["ready_preemptions"][0]["ready_ms"], .2)

    def test_missing_ready_event_remains_partial(self):
        self.assertEqual(self.reduce([self.chain()[0], self.chain()[-1]])["status"], "PARTIAL")

    def test_duplicate_ready_event_is_not_arbitrarily_selected(self):
        chain = self.chain()
        chain.insert(2, event(260, 50))
        value = self.reduce(chain)
        self.assertEqual(value["status"], "PARTIAL")
        self.assertEqual(value["ready_cycles"], [])

    def test_tied_cross_cpu_timestamps_are_ambiguous(self):
        chain = self.chain()
        chain[-1]["timestamp"] = chain[-2]["timestamp"]
        self.assertEqual(self.reduce(chain)["status"], "AMBIGUOUS_EQUAL_TIMESTAMPS")

    def test_incomplete_final_wait_is_retained(self):
        self.assertEqual(self.reduce(self.chain()[:-1])["status"], "PARTIAL")

    def test_adjacent_cross_cpu_tick_is_ambiguous(self):
        chain = self.chain()
        chain[-1]["timestamp"] = chain[-2]["timestamp"] + 1
        chain[-1]["cpu"] = 1
        self.assertEqual(self.reduce(chain)["status"], "AMBIGUOUS_CROSS_CPU_ORDER")

    def test_two_tick_cross_cpu_separation_is_resolvable(self):
        chain = self.chain()
        chain[-1]["timestamp"] = chain[-2]["timestamp"] + 2
        chain[-1]["cpu"] = 1
        self.assertEqual(self.reduce(chain)["status"], "OBSERVED")

    def test_api_return_without_blocking_is_allowed(self):
        self.assertEqual(self.reduce([])["ready_cycles"], [])

    def test_unknown_switched_out_state_is_not_ready_credit(self):
        value = self.reduce([event(100, 36, new_tid=8, old_tid=7, old_state=7), event(300, 36)])
        self.assertEqual(value["ready_cycles"], [])
        self.assertEqual(value["ready_preemptions"], [])
        self.assertEqual(value["unknown_offcpu"][0]["offcpu_ms"], .2)

    def test_two_complete_blocks_remain_two_intervals(self):
        chain = self.chain()
        chain += [event(400, 36, new_tid=8, old_tid=7, old_state=5), event(500, 50), event(600, 36)]
        self.assertEqual(len(self.reduce(chain)["ready_cycles"]), 2)

    def test_decoder_loss_clock_and_error_refusals(self):
        header = {"kind": "header", "schema": 1, "raw_timestamps": True, "clock_type": 1,
                  "frequency": 1_000_000, "events_lost": 0, "buffers_lost": 0, "processors": 4,
                  "provider_version": 1, "timer_expiration_observed": False}
        terminal = {"kind": "terminal", "process_trace_result": 0, "close_trace_result": 0,
                    "total_events": 3, "thread_events": 3, "ready_events": 1, "switch_events": 2,
                    "selected_events": 3, "truncated": False, "property_errors": []}
        reference = [header, *self.chain(), terminal]
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "decoded.jsonl"
            path.write_text("\n".join(json.dumps(row) for row in reference) + "\n")
            self.assertEqual(len(validate_decoded(path)[2]), 3)
            for row, key, value in [(0, "clock_type", 2), (0, "frequency", True), (0, "events_lost", 1),
                                    (0, "buffers_lost", 1), (0, "raw_timestamps", 1),
                                    (0, "extra", 0), (0, "processors", 0), (-1, "extra", 0),
                                    (1, "old_state", 128), (2, "ready_flags", -129),
                                    (-1, "process_trace_result", 5), (-1, "selected_events", 2),
                                    (-1, "truncated", True), (-1, "property_errors", [{"error": 2, "count": 1}])]:
                with self.subTest(key=key):
                    changed = copy.deepcopy(reference)
                    changed[row][key] = value
                    path.write_text("\n".join(json.dumps(r) for r in changed) + "\n")
                    with self.assertRaises(ValueError):
                        validate_decoded(path)

    def test_opt_in_context_identity_and_priority_schema(self):
        header = {"kind": "header", "schema": 2, "raw_timestamps": True, "clock_type": 1,
                  "frequency": 1_000_000, "events_lost": 0, "buffers_lost": 0, "processors": 4,
                  "provider_version": 1, "timer_expiration_observed": False, "priority_context": True}
        terminal = {"kind": "terminal", "process_trace_result": 0, "close_trace_result": 0,
                    "total_events": 5, "thread_events": 5, "ready_events": 1, "switch_events": 2,
                    "selected_events": 3, "selected_identities": 2, "truncated": False, "property_errors": []}
        chain = self.chain()
        for entry in chain:
            entry.update(new_priority=8 if entry["opcode"] == 36 else 0,
                         old_priority=8 if entry["opcode"] == 36 else 0,
                         old_ideal_cpu=0, adjust_reason=0, adjust_increment=0)
            if entry["opcode"] == 36:
                entry["ready_flags"] = 0
        reference = [header, *chain,
                     {"kind": "thread_identity", "timestamp": 10, "opcode": 1, "thread_id": 7, "process_id": 42},
                     {"kind": "thread_identity", "timestamp": 400, "opcode": 2, "thread_id": 7, "process_id": 42}, terminal]
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "context.jsonl"
            path.write_text("\n".join(json.dumps(row) for row in reference) + "\n")
            self.assertEqual(len(validate_decoded(path)[2]), 3)
            for row, key, value in [(0, "priority_context", False), (-1, "selected_identities", 1),
                                    (1, "new_priority", 128), (2, "adjust_increment", -129),
                                    (4, "thread_id", True), (4, "process_id", 2**32),
                                    (4, "opcode", 50), (4, "extra", 0),
                                    (1, "adjust_increment", 1), (2, "old_ideal_cpu", 1)]:
                with self.subTest(key=key, row=row):
                    changed = copy.deepcopy(reference)
                    changed[row][key] = value
                    path.write_text("\n".join(json.dumps(r) for r in changed) + "\n")
                    with self.assertRaises(ValueError):
                        validate_decoded(path)


if __name__ == "__main__":
    unittest.main()
