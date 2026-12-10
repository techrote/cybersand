#!/usr/bin/env python3
"""Adversarial restoration/value controls; these are not Windows execution."""
from __future__ import annotations
import copy
import json
from pathlib import Path
import tempfile
import unittest
import timing_owner_priority_experiment as experiment


class FakeClock:
    value = 1_000_000


class Completed:
    def __init__(self, clock, early=False):
        self.clock, self.early = clock, early
    def is_set(self):
        return False
    def wait(self, seconds):
        self.clock.value += int(seconds*1_000_000)
        return self.early


class Witness:
    def __init__(self, clock, account, failure=""):
        self.clock,self.failure = clock,failure
        self.frequency=1_000_000;self.current=0;self.closed=False;self.requests=[]
        self.identity={"thread_id":account["thread_id"],"process_id":account["process_id"],
                       "creation_filetime":123,"access_mask":0x0800,"policy_handle_access_mask":0x0c00}
    def qpc(self):
        self.clock.value+=1
        return self.clock.value
    def priority_snapshot(self):
        if self.failure=="query_after_apply" and self.current==1:
            raise ValueError("injected post-write query refusal")
        result={k:{"available":True,"error":0,"value":v} for k,v in {
            "relative_thread_priority":self.current,"dynamic_boost_disabled":False,"process_priority_class":0x8000}.items()}
        result.update(begin_qpc=self.qpc(),end_qpc=self.qpc())
        return result
    def set_relative(self,value):
        self.requests.append(value)
        okay=not(self.failure=="set_refusal" and value==1 or self.failure=="restore_refusal" and value==0)
        if okay:self.current=value
        return {"requested_relative_priority":value,"api_success":okay,"win32_error":0 if okay else 5,
                "before_qpc":self.qpc(),"after_qpc":self.qpc()}
    def close(self):
        self.closed=True
    def process_creation_id(self):
        return 321


def execute(assigned="owner_plus_one",failure="",early=False):
    clock=FakeClock();witnesses=[]
    with tempfile.TemporaryDirectory() as temp:
        root=Path(temp);marker=root/"marker.json"
        marker.write_text(json.dumps({"schema":"cybersand.006b.fixed-work-trace-ready.v1",
            "execution_id":"a"*32,"source_revision":"b"*40,
            "account":{"valid":True,"thread_id":41,"process_id":42}}))
        def factory(account):
            witness=Witness(clock,account,failure);witnesses.append(witness);return witness
        result={}
        experiment.control_worker(marker,Completed(clock,early),"a"*32,"b"*40,assigned,root/"receipt.json",result,factory,
                                  lambda account:{"engine_process":{"start_id":321}})
        return result,witnesses[0]


class Restoration(unittest.TestCase):
    def test_reference_never_writes(self):
        record,witness=execute("reference")
        self.assertEqual(record["status"],"RESTORED")
        self.assertEqual(witness.requests,[]);self.assertTrue(witness.closed)
    def test_positive_restores_once(self):
        record,witness=execute()
        self.assertEqual(record["status"],"RESTORED")
        self.assertEqual(witness.requests,[1,0]);self.assertEqual(witness.current,0);self.assertTrue(witness.closed)
    def test_post_apply_exception_restores(self):
        record,witness=execute(failure="query_after_apply")
        self.assertEqual(record["status"],"FAILED")
        self.assertEqual(witness.requests,[1,0]);self.assertEqual(witness.current,0);self.assertTrue(witness.closed)
    def test_set_refusal_retains_failure_and_restores(self):
        record,witness=execute(failure="set_refusal")
        self.assertEqual(record["status"],"FAILED")
        self.assertEqual(witness.requests,[1,0]);self.assertEqual(witness.current,0);self.assertTrue(witness.closed)
    def test_restore_refusal_is_not_success(self):
        record,witness=execute(failure="restore_refusal")
        self.assertEqual(record["status"],"FAILED")
        self.assertTrue(any("restoration failed" in error for error in record["errors"]));self.assertTrue(witness.closed)
    def test_early_exit_refuses_comparison(self):
        record,witness=execute(early=True)
        self.assertEqual(record["status"],"FAILED")
        self.assertEqual(witness.current,0);self.assertTrue(witness.closed)
    def test_adverse_receipts(self):
        good,_=execute()
        mutations=[
            lambda r:r.update(assigned_policy="reference"),lambda r:r.update(status="HOLDING"),
            lambda r:r.update(schema="unknown"),lambda r:r["before"]["relative_thread_priority"].update(value=1),
            lambda r:r["restored"]["relative_thread_priority"].update(value=1),
            lambda r:r["applied"]["relative_thread_priority"].update(value=2),
            lambda r:r["applied"]["process_priority_class"].update(value=0x80),
            lambda r:r["restored"]["dynamic_boost_disabled"].update(value=True),
            lambda r:r["before"]["relative_thread_priority"].update(available=False),
            lambda r:r["before"]["relative_thread_priority"].update(error=5),
            lambda r:r["applied"]["relative_thread_priority"].update(value=True),
            lambda r:r.update(requested_seconds=8.1),lambda r:r.update(requested_seconds=True),
            lambda r:r.update(early_application_completion=True),lambda r:r.update(frequency=0),
            lambda r:r.update(frequency=True),lambda r:r.update(actual_hold_seconds=8.3),
            lambda r:r.update(restore_begin_qpc=r["hold_begin_qpc"]+10_000_000,actual_hold_seconds=10.0),
            lambda r:r["native_owner"].update(access_mask=0x1fffff),
            lambda r:r["native_owner"].update(policy_handle_access_mask=0x1fffff),
            lambda r:r["changes"].pop(),lambda r:r["changes"][0].update(api_success=False),
            lambda r:r["changes"][0].update(requested_relative_priority=2),
            lambda r:r["changes"][1].update(requested_relative_priority=True),
            lambda r:r["changes"][1].update(win32_error=5),lambda r:r["changes"][0].update(before_qpc=-1),
            lambda r:r["changes"][1].update(after_qpc=0),lambda r:r.update(handles_closed=False),
            lambda r:r.update(errors=["injected"]),lambda r:r["applied"].update(begin_qpc=1),
            lambda r:r["restored"].update(begin_qpc=r["hold_begin_qpc"]),
            lambda r:r["before"].update(end_qpc=True),lambda r:r["changes"][0].update(before_qpc=r["hold_begin_qpc"]),
            lambda r:r.update(changed_policy_exposure_seconds=0.0),
            lambda r:r["changes"][-1].update(after_qpc=r["changes"][0]["before_qpc"]+10_000_000)]
        for index,mutation in enumerate(mutations):
            with self.subTest(index=index):
                bad=copy.deepcopy(good);mutation(bad)
                with self.assertRaises((ValueError,KeyError,TypeError)):
                    experiment.validate_policy(bad,"owner_plus_one")
        print(json.dumps({"negative_policy_receipts":len(mutations),"all_rejected":True,
                          "scope":"Value/restoration controls only; no Windows API execution"}))


if __name__=="__main__":
    unittest.main()
