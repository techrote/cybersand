"""Synthetic negative-control reader tests; no application execution."""
import copy
import json
import os
from pathlib import Path
from types import SimpleNamespace
import unittest
import response_retirement_pair as pair

class ExpectedPredecessor(unittest.TestCase):
    def setUp(self):
        self.process = {"exit_code":1,"timed_out":False,"cleanup_confirmed":True}
        retired = {key:1 for key in ("native_tick","revision","world_generation","physical_tick","manual_steps","session","epoch","offered_sample","bridge_sample","waiting_sample","prepared_sample","completed_sample","previous_revision","response_usec")}
        retired.update(native_failed=False,worker_thread_started=False)
        self.data = {"schema":"workbench-response-retirement-v1","checks":23,"failures":list(pair.FAILURES),
                     "headless":True,"normal_cleanup":True,"observations":{"constructed_ordering":True,
                     "threaded_reproduction":False,"same_native_sample_refused":True,"retired":retired}}
    def log(self, data=None):
        return "".join("ERROR: WB_RESPONSE_RETIREMENT_CHECK "+label+"\n   at: push_error (variant.cpp)\n" for label in pair.FAILURES)+pair.MARKER+json.dumps(data or self.data)+"\n"
    def test_exact_constructed_native_counterexample_only(self):
        self.assertEqual(pair.expected_before(self.log(),self.process),self.data)
    def test_parser_native_and_cleanup_errors_are_not_counterexamples(self):
        for bad in ("SCRIPT ERROR: bad","ERROR: unrelated native failure","ObjectDB instances leaked","RID allocations of type body","resources still in use at exit", "WARNING: ObjectDB instances were leaked at exit", "WARNING: 31 RIDs of type Canvas were leaked."):
            with self.subTest(bad=bad),self.assertRaises(ValueError):
                pair.expected_before(bad+"\n"+self.log(),self.process)
    def test_natural_failure_and_exact_assertion_population_are_required(self):
        for replacement in ({"exit_code":0},{"timed_out":True},{"cleanup_confirmed":False}):
            with self.subTest(replacement=replacement),self.assertRaises(ValueError):
                pair.expected_before(self.log(),{**self.process,**replacement})
        for key,value in (("checks",22),("checks",True),("failures",[]),("normal_cleanup",False),("headless",False)):
            changed=copy.deepcopy(self.data);changed[key]=value
            with self.subTest(key=key),self.assertRaises(ValueError):
                pair.expected_before(self.log(changed),self.process)
    def test_missing_actual_native_control_and_duplicate_footer_are_refused(self):
        for key in ("constructed_ordering","threaded_reproduction","same_native_sample_refused","retired"):
            changed=copy.deepcopy(self.data);del changed["observations"][key]
            with self.subTest(key=key),self.assertRaises(ValueError):
                pair.expected_before(self.log(changed),self.process)
        with self.assertRaises(ValueError):
            pair.expected_before(self.log()+pair.MARKER+json.dumps(self.data)+"\n",self.process)

class OwnedProcessBoundary(unittest.TestCase):
    def test_uncertain_cleanup_blocks_every_later_owned_launch(self):
        calls = []
        def execute(command, log, *, timeout):
            calls.append(command)
            return {"exit_code": None, "timed_out": True, "cleanup_confirmed": False}
        common = SimpleNamespace(environment=lambda *a, **kw: dict(os.environ))
        owner = SimpleNamespace(execute=execute)
        record = {}
        arguments = (common, owner, ["synthetic-unexecuted"], Path("synthetic.log"),
                     Path("profile"), Path("source"), {}, 900, record)
        self.assertFalse(pair.execute_owned(*arguments)["cleanup_confirmed"])
        self.assertTrue(record["ownership_uncertain"])
        with self.assertRaises(ValueError):
            pair.execute_owned(*arguments)
        self.assertEqual(len(calls), 1)

if __name__=="__main__":
    unittest.main()
