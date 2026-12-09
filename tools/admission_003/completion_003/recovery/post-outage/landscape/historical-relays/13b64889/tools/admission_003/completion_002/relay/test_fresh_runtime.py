import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import exact_source_relay as relay


def request():
    return {"schema": "cybersand.admission003.exact-source-request.v1", "repository": relay.REPOSITORY,
        "branch": relay.BRANCH, "source": "a" * 40, "tree": "b" * 40, "phase": "fresh-runtime"}


class FreshRuntimeDispatch(unittest.TestCase):
    def fixture(self, root, default="false"):
        path=root/relay.WORKFLOW
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text("name: Original\non:\n  workflow_dispatch:\n    inputs:\n      use_committed_selection:\n"
                        "        type: boolean\n        default: " + default + "\njobs: {}\n")
        return path

    def test_only_original_fresh_workflow_and_false_input_are_sent(self):
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary); self.fixture(root); out=root/"out"; out.mkdir(); calls=[]
            def command(args, **kwargs):
                calls.append(args)
                if args[:2]==["git","show"]: return (root/relay.WORKFLOW).read_bytes()
                return b""
            with patch.object(relay,"git",return_value=""), patch.object(relay,"lease",return_value={"head":"a"*40}), \
                 patch.object(relay,"api",return_value={"workflow_runs":[]}), patch.object(relay,"call",side_effect=command):
                relay.dispatch_fresh_runtime(request(),root,out)
            writes=[row for row in calls if row[0]=="gh"]
            self.assertEqual(writes,[["gh","workflow","run","cumulative-runtime-delivery-001.yml",
                "--repo",relay.REPOSITORY,"--ref",relay.BRANCH,"--raw-field","use_committed_selection=false"]])
            receipt=json.loads((out/"fresh-runtime-dispatch.json").read_text())
            self.assertTrue(receipt['complete_dispatch']); self.assertFalse(receipt['qualification_claimed'])
            self.assertFalse(receipt['runtime_publication_performed'])

    def test_uncertain_write_is_durable_and_never_retried(self):
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary); self.fixture(root); out=root/"out"; out.mkdir(); writes=[]
            def command(args, **kwargs):
                if args[:2]==["git","show"]: return (root/relay.WORKFLOW).read_bytes()
                writes.append(args); raise RuntimeError("uncertain dispatch")
            with patch.object(relay,"git",return_value=""), patch.object(relay,"lease",return_value={}), \
                 patch.object(relay,"api",return_value={"workflow_runs":[]}), patch.object(relay,"call",side_effect=command):
                with self.assertRaisesRegex(RuntimeError,"uncertain"): relay.dispatch_fresh_runtime(request(),root,out)
            receipt=json.loads((out/"fresh-runtime-dispatch.json").read_text())
            self.assertEqual(len(writes),1); self.assertIn('outcome not yet known',receipt['status'])
            self.assertNotIn('complete_dispatch',receipt)

    def test_source_or_input_drift_and_failed_lease_never_write(self):
        for condition in ('source','input','lease'):
            with self.subTest(condition=condition), tempfile.TemporaryDirectory() as temporary:
                root=Path(temporary); self.fixture(root,'true' if condition=='input' else 'false')
                out=root/'out'; out.mkdir(); writes=[]
                def command(args, **kwargs):
                    if args[:2]==['git','show']:
                        return b'changed source' if condition=='source' else (root/relay.WORKFLOW).read_bytes()
                    writes.append(args); return b''
                with patch.object(relay,'git',return_value=''), \
                     patch.object(relay,'lease',side_effect=ValueError('stale source')), \
                     patch.object(relay,'api',return_value={'workflow_runs':[]}),patch.object(relay,'call',side_effect=command):
                    with self.assertRaises(ValueError): relay.dispatch_fresh_runtime(request(),root,out)
                self.assertEqual(writes,[])

    def test_phase_cannot_carry_arbitrary_workflow_or_staging_inputs(self):
        relay.validate_request(request())
        for field in ('workflow','inputs','fresh_run','qualification_run','command'):
            with self.subTest(field=field), self.assertRaises(ValueError):
                relay.validate_request({**request(),field:'unapproved'})


if __name__=='__main__': unittest.main()
