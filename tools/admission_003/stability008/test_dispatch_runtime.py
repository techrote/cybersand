#!/usr/bin/env python3
"""Adversaries for the separate, non-publishing isolated original dispatch."""
import json
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch
import dispatch_runtime as target

SOURCE = "1" * 40
TREE = "2" * 40
def ref(source=SOURCE):
    return {"ref":"refs/heads/"+target.BRANCH,"object":{"type":"commit","sha":source}}
def run(identity=100, source=SOURCE):
    return {"id":identity,"head_sha":source,"head_branch":target.BRANCH,
            "event":"workflow_dispatch","path":".github/workflows/"+target.WORKFLOW}
def page(rows):
    return {"total_count":len(rows),"workflow_runs":rows}

class DispatchTests(unittest.TestCase):
    def setUp(self):
        target.configure("fresh")
    def tearDown(self):
        target.configure("fresh")
    def exercise(self, *, previous=None, after=None, initial=None, pre=None, post_ref=None,
                 remote_tree=TREE, write_error=None, returncode=0, metadata=None):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.output = Path(self.tmp.name)/"evidence"
        responses = [
            metadata or {"path":".github/workflows/"+target.WORKFLOW,"state":"active"},
            initial or ref(), {"sha":SOURCE,"tree":{"sha":remote_tree}},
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
                             {"ref":target.BRANCH,"inputs":target.INPUTS})
            self.writes.append(str(request_path))
            if write_error:
                raise write_error
            return subprocess.CompletedProcess([],returncode,"","")
        with patch.object(target,"identity",return_value={"source":SOURCE,"tree":TREE,"support_sha256":{}}):
            return target.dispatch(Path("."),SOURCE,self.output,reader,writer)
    def test_exact_dispatch_once(self):
        result=self.exercise()
        self.assertEqual(len(self.writes),1)
        self.assertEqual(result["observed_new_run_ids"],[100])
        self.assertFalse(result["qualification_complete"])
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
            p=Path(d);relative=target.support()[0];(p/relative).parent.mkdir(parents=True)
            (p/relative).write_text("changed")
            with patch.object(target,"git",side_effect=[(SOURCE+"\n").encode(),(TREE+"\n").encode(),b"original"]):
                with self.assertRaisesRegex(ValueError,"Uncommitted"):
                    target.identity(p,SOURCE)

    def test_selected_dispatch_preserves_original_workflow(self):
        target.configure("selected")
        result=self.exercise()
        self.assertEqual(result["workflow"],"cumulative-runtime-delivery-001.yml")
        self.assertEqual(result["inputs"],{"use_committed_selection":"true"})
        self.assertEqual(result["mode"],"selected")
        self.assertFalse(result["accepted_runtime_publication"])
    def test_published_checkout_dispatch_is_read_only_qualification(self):
        target.configure("published-checkout")
        result=self.exercise()
        self.assertEqual(result["workflow"],"cumulative-production-published-runtime.yml")
        self.assertEqual(result["inputs"],{})
        self.assertFalse(result["merge_authorized"])
        self.assertFalse(result["principal_ref_mutated"])
    def test_arbitrary_mode_is_refused(self):
        with self.assertRaisesRegex(ValueError,"Unsupported"):
            target.configure("publish-or-merge")
    def test_original_workflow_hash_refuses_changed_populations(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)
            reads=[(SOURCE+"\n").encode(),(TREE+"\n").encode()]
            for relative in target.support():
                file=p/relative;file.parent.mkdir(parents=True,exist_ok=True)
                file.write_bytes(b"different original workflow")
                reads.append(file.read_bytes())
            with patch.object(target,"git",side_effect=reads):
                with self.assertRaisesRegex(ValueError,"workflow bytes changed"):
                    target.identity(p,SOURCE)

    def test_publication_only_commit_uses_unchanged_request(self):
        with patch.object(target,"git",return_value=("\n".join(target.PUBLICATION_FILES)+"\n").encode()):
            self.assertEqual(target.resolved_mode(Path("."),SOURCE,"selected"),"published-checkout")
            self.assertEqual(target.resolved_mode(Path("."),SOURCE,"fresh"),"fresh")
    def test_application_change_cannot_be_publication_only(self):
        changed=list(target.PUBLICATION_FILES)+["godot/scripts/main.gd"]
        with patch.object(target,"git",return_value=("\n".join(changed)+"\n").encode()):
            self.assertEqual(target.resolved_mode(Path("."),SOURCE,"selected"),"selected")
    def test_empty_commit_cannot_be_publication_only(self):
        with patch.object(target,"git",return_value=b""):
            self.assertEqual(target.resolved_mode(Path("."),SOURCE,"selected"),"selected")

    def test_published_art_is_exact_original_observer_without_inputs(self):
        target.configure("art-workbench")
        result=self.exercise()
        self.assertEqual(result["workflow"],"art-session-logging.yml")
        self.assertEqual(result["inputs"],{})
        self.assertFalse(result["merge_authorized"])

    def test_art_observer_requires_real_eight_path_publication(self):
        changed=("\n".join(target.PUBLICATION_FILES)+"\n").encode()
        with patch.object(target,"git",return_value=changed):
            self.assertEqual(target.requested_mode(Path("."),SOURCE,"selected",True),"art-workbench")
            with self.assertRaisesRegex(ValueError,"publication-only"):
                target.requested_mode(Path("."),SOURCE,"published-checkout",True)
        with patch.object(target,"git",return_value=b"godot/scripts/main.gd\n"):
            with self.assertRaisesRegex(ValueError,"publication-only"):
                target.requested_mode(Path("."),SOURCE,"selected",True)

    def test_art_observer_cannot_be_armed_by_editing_runtime_request(self):
        with self.assertRaisesRegex(ValueError,"Unsupported versioned"):
            target.requested_mode(Path("."),SOURCE,"art-workbench")

if __name__ == "__main__":
    unittest.main()
