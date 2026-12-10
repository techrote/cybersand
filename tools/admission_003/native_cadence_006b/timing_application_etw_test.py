#!/usr/bin/env python3
"""Discriminating complete-cycle, boundary and identity controls (no ETW claim)."""
import copy
import unittest

from timing_application_etw import context_intervals, reduce_worker, validate_priority_snapshot
from timing_application_wpr import marker_identity


def event(stamp, opcode, *, cpu=0, new=7, old=0, state=0, reason=0):
    return {"kind": "event", "timestamp": stamp, "opcode": opcode, "version": 2, "cpu": cpu,
            "new_tid": new, "old_tid": old, "header_tid": 99, "header_pid": 4,
            "old_state": state, "old_reason": reason, "ready_flags": 1 if opcode == 50 else 0,
            "new_priority": 8 if opcode == 36 else 0, "old_priority": 8 if opcode == 36 else 0,
            "old_ideal_cpu": 0, "adjust_reason": 0, "adjust_increment": 0}


def cycle(start=100, ready=600, resumed=100600):
    return [event(start, 36, new=11, old=7, state=5, reason=6),
            event(ready, 50), event(resumed, 36, old=11)]


class ApplicationSchedulerControls(unittest.TestCase):
    def reduce(self, events):
        return reduce_worker(events, 1_000_000, 7)

    def test_ready_latency_is_separate_from_waiting(self):
        row = self.reduce(cycle())["complete_waiting_ready_running"][0]
        self.assertEqual(row["waiting_to_ready_ms"], .5)
        self.assertEqual(row["ready_to_running_ms"], 100)
        self.assertFalse(row["readier_cause_identified"])

    def test_preemption_needs_no_ready_event(self):
        values = [event(100, 36, new=11, old=7, state=1, reason=32), event(100600, 36, old=11)]
        result = self.reduce(values)
        self.assertEqual(len(result["complete_preempted_ready"]), 1)
        self.assertEqual(result["complete_waiting_ready_running"], [])

    def test_missing_ready_not_attributed(self):
        values = cycle()
        result = self.reduce([values[0], values[2]])
        self.assertEqual(result["complete_waiting_ready_running"], [])
        self.assertTrue(result["unknown_offcpu"][0]["ready_missing_for_waiting"])

    def test_partial_start_does_not_poison_later_complete_chain(self):
        result = self.reduce([event(20, 50), event(30, 36, old=11), *cycle()])
        self.assertEqual(len(result["complete_waiting_ready_running"]), 1)
        self.assertEqual(result["orphan_ready_events"], 1)
        self.assertEqual(result["orphan_switch_in_events"], 1)

    def test_duplicate_ready_excluded(self):
        values = cycle()
        result = self.reduce([values[0], values[1], event(700, 50), values[2]])
        self.assertEqual(result["complete_waiting_ready_running"], [])
        self.assertEqual(len(result["refused_or_boundary_intervals"]), 1)

    def test_cross_cpu_one_tick_is_ambiguous(self):
        values = cycle(start=100, ready=101, resumed=200)
        values[1]["cpu"] = 1
        self.assertEqual(self.reduce(values)["complete_waiting_ready_running"], [])

    def test_equal_stamps_are_ambiguous_even_same_cpu(self):
        self.assertEqual(self.reduce(cycle(100, 100, 200))["complete_waiting_ready_running"], [])

    def test_incomplete_end_remains_explicit(self):
        values = cycle()
        result = self.reduce(values[:2])
        self.assertEqual(result["complete_waiting_ready_running"], [])
        self.assertEqual(result["refused_or_boundary_intervals"][0]["reason"], "incomplete end-of-window interval")

    def test_unknown_out_state_does_not_become_ready_latency(self):
        values = cycle()
        values[0]["old_state"] = 3
        result = self.reduce([values[0], values[2]])
        self.assertEqual(result["complete_waiting_ready_running"], [])
        self.assertEqual(len(result["unknown_offcpu"]), 1)

    def test_inconsistent_cpu_occupancy_not_filled(self):
        values = cycle()
        values[-1]["old_tid"] = 22
        result = self.reduce(values)
        context = context_intervals(values, [], result["complete_waiting_ready_running"], 1_000_000)
        cpu = context[0]["cpu_observations"][0]
        self.assertEqual(cpu["known_covered_ms"], 0)
        self.assertEqual(cpu["unjoined_transition_ms"], 100)
        self.assertEqual(cpu["occupants"], [])

    def test_marker_refuses_wrong_execution_source_pid_type(self):
        execution, source = "a"*32, "b"*40
        value = {"schema": "cybersand.006b.fixed-work-trace-ready.v1", "execution_id": execution,
                 "source_revision": source, "account": {"valid": True, "process_id": 44, "thread_id": 7}}
        self.assertEqual(marker_identity(value, execution, source), value["account"])
        for label, replacement in (("execution_id", "c"*32), ("source_revision", "c"*40), ("schema", "wrong")):
            forged = copy.deepcopy(value)
            forged[label] = replacement
            with self.assertRaises(ValueError):
                marker_identity(forged, execution, source)
        for invalid in (True, 7.0, 0, -1, 2**32):
            forged = copy.deepcopy(value)
            forged["account"]["thread_id"] = invalid
            with self.assertRaises(ValueError):
                marker_identity(forged, execution, source)

    def test_read_only_policy_queries_keep_failure_and_type_contracts(self):
        value = {"begin_qpc": 100, "end_qpc": 101, "scope": "read-only",
                 "process_query": {"available": True, "access_mask": 0x1000, "error": 0},
                 "relative_thread_priority": {"available": True, "value": 0, "error": 0, "reason": ""},
                 "dynamic_boost_disabled": {"available": True, "value": False, "error": 0, "reason": ""},
                 "process_priority_class": {"available": True, "value": 0x20, "error": 0, "reason": ""}}
        validate_priority_snapshot(value)
        for key, field, forged_value in (("relative_thread_priority", "value", 0x7fffffff),
            ("relative_thread_priority", "value", 0.0), ("relative_thread_priority", "value", True),
            ("relative_thread_priority", "error", False), ("dynamic_boost_disabled", "value", 0),
            ("process_priority_class", "value", 0), ("process_priority_class", "value", 1),
            ("process_query", "available", False), ("process_query", "access_mask", 0x1fffff)):
            forged = copy.deepcopy(value)
            forged[key][field] = forged_value
            with self.assertRaises(ValueError):
                validate_priority_snapshot(forged)
        unavailable = copy.deepcopy(value)
        unavailable["relative_thread_priority"] = {"available": False, "value": None, "error": 6, "reason": "Win32 query failed"}
        validate_priority_snapshot(unavailable)


if __name__ == "__main__":
    unittest.main()
