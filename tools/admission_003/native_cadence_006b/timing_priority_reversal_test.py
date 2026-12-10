#!/usr/bin/env python3
"""Synthetic observer/lifetime controls; no actual Windows API or timing claim."""
import copy
import json
from pathlib import Path
import tempfile
import unittest

import timing_priority_reversal_wpr as reversal
import timing_owner_priority_controls as existing


class Completed(existing.Completed):
    def __init__(self, clock, early_wait=0):
        super().__init__(clock); self.early_wait = early_wait; self.calls = 0; self.ended = False
    def wait(self, seconds):
        self.calls += 1; self.clock.value += int(seconds * 1_000_000)
        self.ended = self.ended or self.calls == self.early_wait
        return self.ended
    def is_set(self):
        return self.ended


class ReadOnly(existing.Witness):
    def __init__(self, clock, account):
        super().__init__(clock, account)
        self.identity.pop("policy_handle_access_mask")
        self.identity["handle_retained_through_trace"] = True

    def priority_snapshot(self):
        result = super().priority_snapshot()
        result.update(process_query={"available": True, "access_mask": 0x1000, "error": 0},
                      scope="Synthetic read-only policy snapshot")
        for name in ("relative_thread_priority", "dynamic_boost_disabled", "process_priority_class"):
            result[name]["reason"] = ""
        return result


def exercise(assigned="owner_plus_one", failure="", early_wait=0):
    clock = existing.FakeClock(); event = Completed(clock, early_wait)
    temp = tempfile.TemporaryDirectory(); directory = Path(temp.name)
    marker = directory / "marker.json"
    marker.write_text(json.dumps({"schema": "cybersand.006b.fixed-work-trace-ready.v1", "execution_id": "a" * 32,
        "source_revision": "b" * 40, "account": {"valid": True, "thread_id": 41, "process_id": 42}}))
    witnesses = []
    def factory(account):
        witness = existing.Witness(clock, account, failure); witnesses.append(witness); return witness
    def controller(*args, **kwargs):
        return reversal.policy.control_worker(*args, **kwargs, witness_factory=factory)
    readonly = []
    def outer_factory(account):
        witness = ReadOnly(clock, account); readonly.append(witness); return witness
    instance = reversal.ReversalCompletion(event, marker, "a" * 32, "b" * 40, assigned, directory,
        lambda account: {"engine_process": {"start_id": 321}}, outer_factory, controller)
    error = None
    try:
        instance.wait(12)
    except ValueError as caught:
        error = caught
    result = copy.deepcopy(instance.record)
    saved = json.loads(instance.receipt.read_text())
    temp.cleanup()
    return result, saved, witnesses, readonly, error


class ReversalControls(unittest.TestCase):
    def test_reference_has_three_bands_and_no_policy_writes(self):
        record, saved, witnesses, readonly, error = exercise("reference")
        self.assertIsNone(error); self.assertEqual(record, saved)
        self.assertEqual(witnesses[0].requests, [])
        self.assertTrue(readonly[0].closed)
        reversal.validate_reversal(record)

    def test_intervention_restores_before_post(self):
        record, saved, witnesses, readonly, error = exercise()
        self.assertIsNone(error); self.assertEqual(record, saved)
        self.assertEqual(witnesses[0].requests, [1, 0]); self.assertEqual(witnesses[0].current, 0)
        self.assertTrue(readonly[0].closed)
        self.assertEqual(record["bands"]["post"]["begin_qpc"], record["policy_control"]["changes"][1]["after_qpc"])

    def test_post_write_read_failure_restores(self):
        record, _, witnesses, readonly, error = exercise(failure="query_after_apply")
        self.assertIsNotNone(error); self.assertEqual(record["status"], "FAILED")
        self.assertEqual(witnesses[0].requests, [1, 0]); self.assertEqual(witnesses[0].current, 0)
        self.assertTrue(readonly[0].closed)

    def test_early_pre_never_mutates(self):
        record, _, witnesses, readonly, error = exercise(early_wait=1)
        self.assertIsNotNone(error); self.assertFalse(witnesses); self.assertTrue(readonly[0].closed)

    def test_early_intervention_restores(self):
        record, _, witnesses, readonly, error = exercise(early_wait=2)
        self.assertIsNotNone(error); self.assertEqual(witnesses[0].current, 0)
        self.assertEqual(witnesses[0].requests, [1, 0]); self.assertTrue(readonly[0].closed)

    def test_early_post_already_restored(self):
        record, _, witnesses, readonly, error = exercise(early_wait=3)
        self.assertIsNotNone(error); self.assertEqual(witnesses[0].current, 0); self.assertTrue(readonly[0].closed)

    def test_actual_capture_identity_and_bounds(self):
        record, _, _, _, _ = exercise()
        capture = {"status": "CAPTURED_UNDECODED", "frequency": record["frequency"],
                   "begin_qpc": record["bands"]["pre"]["begin_qpc"] - 10,
                   "end_qpc": record["bands"]["post"]["end_qpc"] + 10, "native_owner": record["native_owner"]}
        reversal.validate_reversal(record, capture)
        bad = copy.deepcopy(capture); bad["native_owner"]["creation_filetime"] += 1
        with self.assertRaises(ValueError): reversal.validate_reversal(record, bad)
        bad = copy.deepcopy(capture); bad["end_qpc"] = record["bands"]["post"]["end_qpc"] - 1
        with self.assertRaises(ValueError): reversal.validate_reversal(record, bad)
        bad = copy.deepcopy(capture); bad["begin_qpc"] = record["before_pre"]["begin_qpc"] + 1
        with self.assertRaises(ValueError): reversal.validate_reversal(record, bad)
        bad = copy.deepcopy(capture); bad["end_qpc"] = record["after_post"]["end_qpc"] - 1
        with self.assertRaises(ValueError): reversal.validate_reversal(record, bad)

    def test_outer_read_only_snapshot_schema_and_brackets(self):
        good, _, _, _, _ = exercise()
        mutations = [
            lambda r: r["before_pre"].update(begin_qpc=True),
            lambda r: r["before_pre"].update(end_qpc=float(r["before_pre"]["end_qpc"])),
            lambda r: r["before_pre"].update(begin_qpc=r["before_pre"]["end_qpc"]+1),
            lambda r: r["before_pre"].update(end_qpc=r["bands"]["pre"]["begin_qpc"]+1),
            lambda r: r["after_post"].update(begin_qpc=r["bands"]["post"]["end_qpc"]-1),
            lambda r: r["after_post"].update(end_qpc=0),
            lambda r: r["before_pre"].update(extra=True),
            lambda r: r["before_pre"].pop("scope"),
            lambda r: r["after_post"].update(scope=False),
            lambda r: r["before_pre"]["process_query"].update(available=1),
            lambda r: r["before_pre"]["process_query"].update(access_mask=0x1fffff),
            lambda r: r["after_post"]["process_query"].update(error=False),
            lambda r: r["before_pre"]["process_query"].update(extra=True),
            lambda r: r["before_pre"]["relative_thread_priority"].update(error=False),
            lambda r: r["after_post"]["dynamic_boost_disabled"].update(reason="query failed"),
            lambda r: r["before_pre"]["process_priority_class"].pop("reason"),
            lambda r: r["after_post"]["relative_thread_priority"].update(extra=True),
        ]
        for index, mutate in enumerate(mutations):
            with self.subTest(index=index):
                bad = copy.deepcopy(good); mutate(bad)
                with self.assertRaises((ValueError, KeyError, TypeError)):
                    reversal.validate_reversal(bad)

    def test_adverse_band_witnesses(self):
        good, _, _, _, _ = exercise()
        mutations = [lambda r: r.update(status="HOLDING"), lambda r: r.update(frequency=True),
            lambda r: r.update(application_completed_during_phases=True), lambda r: r.update(read_only_handle_closed=False),
            lambda r: r.update(errors=["failure"]), lambda r: r["bands"]["pre"].update(begin_qpc=True),
            lambda r: r["bands"]["pre"].update(end_qpc=r["bands"]["intervention"]["end_qpc"]),
            lambda r: r["bands"]["intervention"].update(begin_qpc=r["policy_control"]["changes"][0]["before_qpc"]),
            lambda r: r["bands"]["intervention"].update(end_qpc=r["policy_control"]["changes"][1]["after_qpc"]),
            lambda r: r["bands"]["post"].update(begin_qpc=r["policy_control"]["changes"][1]["before_qpc"]),
            lambda r: r["bands"]["post"].update(end_qpc=r["bands"]["post"]["end_qpc"] + 4_000_000),
            lambda r: r["native_owner"].update(creation_filetime=321),
            lambda r: r["after_post"]["relative_thread_priority"].update(value=1),
            lambda r: r["before_pre"]["dynamic_boost_disabled"].update(value=True),
            lambda r: r["bands"].update(extra={"begin_qpc": 1, "end_qpc": 2})]
        for index, mutate in enumerate(mutations):
            with self.subTest(index=index):
                bad = copy.deepcopy(good); mutate(bad)
                with self.assertRaises((ValueError, KeyError, TypeError)):
                    reversal.validate_reversal(bad)


if __name__ == "__main__":
    unittest.main()
