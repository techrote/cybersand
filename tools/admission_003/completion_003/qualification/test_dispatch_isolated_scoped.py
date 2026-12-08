#!/usr/bin/env python3
"""Adversaries for the separate, non-publishing isolated original dispatch."""
import json
import hashlib
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch
import dispatch_isolated_scoped as target

SOURCE = "1" * 40
TREE = "2" * 40
def ref(source=target.TARGET_SOURCE):
    return {"ref":"refs/heads/"+target.BRANCH,"object":{"type":"commit","sha":source}}
def run(identity=100, source=target.TARGET_SOURCE):
    return {"id":identity,"head_sha":source,"head_branch":target.BRANCH,
            "event":"workflow_dispatch","path":".github/workflows/"+target.WORKFLOW}
def page(rows):
    return {"total_count":len(rows),"workflow_runs":rows}

class DispatchTests(unittest.TestCase):
    def exercise(self, *, previous=None, after=None, initial=None, pre=None, post_ref=None,
                 remote_tree=target.TARGET_TREE, write_error=None, returncode=0, metadata=None):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.output = Path(self.tmp.name)/"evidence"
        responses = [
            metadata or {"path":".github/workflows/"+target.WORKFLOW,"state":"active"},
            initial or ref(), {"sha":target.TARGET_SOURCE,"tree":{"sha":remote_tree}},
            previous or page([]), pre or ref(), post_ref or ref(),
            after or page([run()]),
        ]
        self.calls=[]; self.writes=[]
        def reader(endpoint):
            self.calls.append(endpoint)
            return responses.pop(0)
        def writer(request_path):
            receipt=json.loads((self.output/"dispatch.json").read_text())
            self.assertIn("write_attempted",receipt["status"])
            self.assertFalse(receipt["accepted_runtime_publication"])
            self.assertEqual(json.loads(request_path.read_text()),
                             {"ref":target.BRANCH})
            self.writes.append(str(request_path))
            if write_error:
                raise write_error
            return subprocess.CompletedProcess([],returncode,"","")
        with patch.object(target,"identity",return_value={"source":SOURCE,"tree":TREE,"support_sha256":{},"target_source":target.TARGET_SOURCE,"target_tree":target.TARGET_TREE}):
            return target.dispatch(Path("."),SOURCE,self.output,reader,writer)
    def test_exact_dispatch_once(self):
        result=self.exercise()
        self.assertEqual(len(self.writes),1)
        self.assertEqual(result["observed_new_run_ids"],[100])
        self.assertFalse(result["qualification_complete"])
    def test_observer_and_target_sources_remain_distinct(self):
        result=self.exercise()
        self.assertEqual(result["source"],SOURCE)
        self.assertEqual(result["target_source"],target.TARGET_SOURCE)
        self.assertNotEqual(result["source"],result["target_source"])
        self.assertTrue(any(endpoint.endswith("git/commits/"+target.TARGET_SOURCE) for endpoint in self.calls))
    def test_same_observer_source_is_not_a_target_duplicate(self):
        result=self.exercise(previous=page([run(99,SOURCE)]))
        self.assertEqual(result["observed_new_run_ids"],[100])
    def test_no_run_visible_is_pending_not_qualification(self):
        result=self.exercise(after=page([]))
        self.assertEqual(result["observed_new_run_ids"],[])
        self.assertIn("not yet observed",result["status"])
        self.assertEqual(len(self.writes),1)
    def test_prior_same_source_refuses_duplicate(self):
        with self.assertRaisesRegex(ValueError,"already exists"):
            self.exercise(previous=page([run(99)]))
        self.assertEqual(self.writes,[])
    def test_initial_wrong_source_refuses(self):
        with self.assertRaisesRegex(ValueError,"lease changed"):
            self.exercise(initial=ref("3"*40))
        self.assertEqual(self.writes,[])
    def test_prewrite_move_refuses(self):
        with self.assertRaisesRegex(ValueError,"lease changed"):
            self.exercise(pre=ref("3"*40))
        self.assertEqual(self.writes,[])
    def test_postwrite_move_retains_attempt_without_retry(self):
        with self.assertRaisesRegex(ValueError,"lease changed"):
            self.exercise(post_ref=ref("3"*40))
        self.assertEqual(len(self.writes),1)
        self.assertIn("request_accepted",json.loads((self.output/"dispatch.json").read_text())["status"])
    def test_wrong_remote_tree_refuses(self):
        with self.assertRaisesRegex(ValueError,"tree differs"):
            self.exercise(remote_tree="3"*40)
        self.assertEqual(self.writes,[])
    def test_disabled_workflow_refuses(self):
        with self.assertRaisesRegex(ValueError,"unavailable"):
            self.exercise(metadata={"path":".github/workflows/"+target.WORKFLOW,"state":"disabled_manually"})
        self.assertEqual(self.writes,[])
    def test_incomplete_prior_inventory_refuses(self):
        with self.assertRaisesRegex(ValueError,"Incomplete"):
            self.exercise(previous={"total_count":101,"workflow_runs":[]})
        self.assertEqual(self.writes,[])
    def test_ambiguous_new_runs_refuse(self):
        with self.assertRaisesRegex(ValueError,"Ambiguous"):
            self.exercise(after=page([run(100),run(101)]))
        self.assertEqual(len(self.writes),1)
    def test_timeout_is_uncertain_once(self):
        with self.assertRaises(subprocess.TimeoutExpired):
            self.exercise(write_error=subprocess.TimeoutExpired(["gh"],60))
        self.assertEqual(len(self.writes),1)
        self.assertIn("write_uncertain",json.loads((self.output/"dispatch.json").read_text())["status"])
    def test_nonzero_write_never_retries(self):
        with self.assertRaisesRegex(ValueError,"failed or uncertain"):
            self.exercise(returncode=1)
        self.assertEqual(len(self.writes),1)
    def test_wrong_event_or_branch_is_not_observed(self):
        wrong=run();wrong["event"]="push"
        other=run(101);other["head_branch"]="main"
        result=self.exercise(after=page([wrong,other]))
        self.assertEqual(result["observed_new_run_ids"],[])
    def test_ref_type_must_be_commit(self):
        row=ref();row["object"]["type"]="tag"
        with self.assertRaisesRegex(ValueError,"lease changed"):
            target.validate_ref(row,SOURCE)
    def test_wrong_repository_read_is_rejected(self):
        with self.assertRaisesRegex(ValueError,"repository"):
            target.api("repos/another/repository/actions/runs")
    def test_actual_support_change_is_rejected(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d);relative=target.SUPPORT[0];(p/relative).parent.mkdir(parents=True)
            (p/relative).write_text("changed")
            with patch.object(target,"git",side_effect=[(SOURCE+"\n").encode(),(TREE+"\n").encode(),b"original"]):
                with self.assertRaisesRegex(ValueError,"Uncommitted"):
                    target.identity(p,SOURCE)

    def identity_target_case(self, target_tree, target_workflow):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);data=b"original workflow"
            for path in target.SUPPORT:
                p=root/path;p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(data)
            output=[(SOURCE+"\n").encode(),(TREE+"\n").encode(),*[data]*len(target.SUPPORT),
                    (target_tree+"\n").encode(),target_workflow]
            with patch.object(target,"ORIGINAL_WORKFLOW_SHA256",hashlib.sha256(data).hexdigest()), patch.object(target,"git",side_effect=output):
                return target.identity(root,SOURCE)
    def test_target_tree_is_independently_pinned(self):
        with self.assertRaisesRegex(ValueError,"target source tree changed"):
            self.identity_target_case("3"*40,b"original workflow")
    def test_historical_target_workflow_is_independently_pinned(self):
        with self.assertRaisesRegex(ValueError,"target workflow changed"):
            self.identity_target_case(target.TARGET_TREE,b"changed workflow")

if __name__ == "__main__":
    unittest.main()
