import copy
import json
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import exact_source_relay as relay
import run_native_spill as spill


def request():
    return {"schema": "cybersand.admission003.exact-source-request.v1",
        "repository": relay.REPOSITORY, "branch": relay.BRANCH,
        "source": "a" * 40, "tree": "b" * 40, "phase": "native-science"}


class OriginalSpillControls(unittest.TestCase):
    def test_original_complete_success_and_unmodified_failures(self):
        raw = b"PASS original check\nWAVE_SPILL: 47 tests; 0 failures (47 registered)\n"
        good = spill.verdict(raw, 0)
        self.assertEqual(good["status"], "passed")
        self.assertFalse(good["historical_failure_waived"])
        for bad, code in (
            (raw, 1), (raw, 124), (b"", 0), (raw + raw, 0),
            (b"WAVE_SPILL: 45 tests; 0 failures (47 registered)\n", 0),
            (b"WAVE_SPILL: 47 tests; 2 failures (47 registered)\n", 1),
            (b"FAIL disabled spill reproduces the base law: old fixed hash\n" + raw, 0),
            (b"WAVE_SPILL: 47 tests; 0 failures (48 registered)\n", 0),
        ):
            with self.subTest(raw=bad, code=code):
                row=spill.verdict(bad, code)
                self.assertEqual(row["status"], "failed")
                self.assertFalse(row["historical_failure_waived"])
                self.assertFalse(row["partial_population_accepted"])
        failed=spill.verdict(b"FAIL disabled spill reproduces the base law: original pin\n"
            b"FAIL stream draw zero is the earlier spill World: original pin\n"
            b"WAVE_SPILL: 47 tests; 2 failures (47 registered)\n",1)
        self.assertEqual(len(failed["original_failed_assertions"]),2)
        self.assertEqual(failed["literal_terminal_rows"][0]["failures"],2)

    def test_actual_source_input_mutation_refused(self):
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary)
            (root/"native/tests").mkdir(parents=True)
            (root/"native/tests/test_wave_spill.cpp").write_text("original pinned assertions\n")
            (root/"Makefile").write_text("original target\n")
            def git(*args):
                return subprocess.check_output(["git","-C",str(root),*args],stderr=subprocess.DEVNULL).decode().strip()
            git("init")
            git("add",".")
            git("-c","user.name=Fixture","-c","user.email=fixture@example.invalid","commit","-m","fixture")
            source,tree=git("rev-parse","HEAD"),git("rev-parse","HEAD^{tree}")
            observed=spill.snapshot(root,source,tree)
            self.assertIn("native/tests/test_wave_spill.cpp",observed)
            (root/"native/tests/test_wave_spill.cpp").write_text("altered assertions\n")
            with self.assertRaises(ValueError):spill.snapshot(root,source,tree)

    def test_scientific_phase_cannot_arm_publication_or_accept_extra_fields(self):
        good=request()
        relay.validate_request(good)
        for field in ("workflow","command","qualification_run","fresh_run","baseline"):
            bad=dict(good);bad[field]="arbitrary"
            with self.subTest(field=field),self.assertRaises(ValueError):relay.validate_request(bad)
        self.assertEqual(spill.TARGETS,{"normal":"wave-spill-test","asan-ubsan":"wave-spill-sanitize",
                                      "tsan":"wave-spill-thread-sanitize"})


class ScientificDispatchControls(unittest.TestCase):
    def fixture(self, root):
        for name in relay.SCIENTIFIC_WORKFLOWS:
            path=root/".github/workflows"/name
            path.parent.mkdir(parents=True,exist_ok=True)
            path.write_text("name: Original\non:\n  workflow_dispatch:\njobs: {}\n")
    def test_exact_two_original_manual_dispatches_and_source_seals(self):
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary);self.fixture(root);out=root/"out";out.mkdir()
            calls=[]
            def command(args,**kwargs):
                calls.append(args)
                if args[:2]==["git","show"]:
                    return (root/args[2].split(":",1)[1]).read_bytes()
                self.assertEqual(args[:3],["gh","workflow","run"])
                return b""
            with patch.object(relay,"git",return_value=""),patch.object(relay,"lease",return_value={"head":"a"*40}), \
                 patch.object(relay,"api",return_value={"workflow_runs":[]}),patch.object(relay,"call",side_effect=command):
                relay.dispatch_scientific(request(),root,out)
            receipt=json.loads((out/"scientific-dispatch.json").read_text())
            self.assertTrue(receipt["complete_dispatch"])
            self.assertFalse(receipt["qualification_claimed"])
            writes=[row for row in calls if row[0]=="gh"]
            self.assertEqual([row[3] for row in writes],list(relay.SCIENTIFIC_WORKFLOWS))
            self.assertTrue(all(row[-2:]==["--ref",relay.BRANCH] for row in writes))
    def test_ambiguous_write_is_recorded_and_never_retried(self):
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary);self.fixture(root);out=root/"out";out.mkdir();writes=[]
            def command(args,**kwargs):
                if args[:2]==["git","show"]:
                    return (root/args[2].split(":",1)[1]).read_bytes()
                writes.append(args)
                raise RuntimeError("dispatch outcome uncertain")
            with patch.object(relay,"git",return_value=""),patch.object(relay,"lease",return_value={}), \
                 patch.object(relay,"api",return_value={"workflow_runs":[]}),patch.object(relay,"call",side_effect=command):
                with self.assertRaisesRegex(RuntimeError,"uncertain"):relay.dispatch_scientific(request(),root,out)
            receipt=json.loads((out/"scientific-dispatch.json").read_text())
            self.assertEqual(len(writes),1)
            self.assertEqual(len(receipt["rows"]),1)
            self.assertIn("outcome not yet known",receipt["rows"][0]["status"])
            self.assertNotIn("complete_dispatch",receipt)
    def test_missing_manual_route_never_writes(self):
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary);self.fixture(root);out=root/"out";out.mkdir();writes=[]
            raw=b"name: Old guarded publisher\non:\n  push:\n"
            for name in relay.SCIENTIFIC_WORKFLOWS:(root/".github/workflows"/name).write_bytes(raw)
            def command(args,**kwargs):
                if args[:2]==["git","show"]:return raw
                writes.append(args);return b""
            with patch.object(relay,"git",return_value=""),patch.object(relay,"call",side_effect=command):
                with self.assertRaisesRegex(ValueError,"no manual route"):relay.dispatch_scientific(request(),root,out)
            self.assertEqual(writes,[])

if __name__=="__main__":unittest.main()

