"""Process-owner controls only: no Godot execution or application acceptance."""
from contextlib import redirect_stdout
import io
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

import run_godot_regressions as runner
import run_windows_godot_regressions as windows
from godot_case_process import WindowsCaseProcess


FIXTURE = r'''
import ctypes, os, pathlib, subprocess, sys, time
from ctypes import wintypes as W
root=pathlib.Path(sys.argv[1]); mode=sys.argv[2]
if mode=="lock":
    path=pathlib.Path(os.environ["APPDATA"])/"Godot/app_userdata/Cyber Sand Reference Sandbox/logs/godot.log"
    path.parent.mkdir(parents=True,exist_ok=True);path.write_text("owned child log")
    api=ctypes.WinDLL("kernel32",use_last_error=True)
    api.CreateFileW.argtypes=[W.LPCWSTR,W.DWORD,W.DWORD,ctypes.c_void_p,W.DWORD,W.DWORD,W.HANDLE]
    api.CreateFileW.restype=W.HANDLE
    handle=api.CreateFileW(str(path),0x80000000,1,None,3,0x80,None)
    if handle==ctypes.c_void_p(-1).value:sys.exit(71)
    probe=api.CreateFileW(str(path),0x10000,7,None,3,0x80,None)
    denied=ctypes.get_last_error()
    if probe!=ctypes.c_void_p(-1).value or denied!=32:sys.exit(73)
    (root/"locked-child.json").write_text(__import__('json').dumps({"pid":os.getpid(),"path":str(path),"delete_access_error":denied}))
    while True:time.sleep(.02)
elif mode in ("timeout","early-success"):
    subprocess.Popen([sys.executable,__file__,str(root),"lock"])
    deadline=time.monotonic()+5
    while not (root/"locked-child.json").exists():
        if time.monotonic()>deadline:sys.exit(72)
        time.sleep(.01)
    print("owned lock established",flush=True)
    if mode=="early-success":sys.exit(0)
    while True:time.sleep(.02)
else:
    print("ordinary subsequent control passed",flush=True)
'''


class NoCapture:
    # Avoid platform debugger expense in this disposable process-owner control;
    # the actual monitor and hard watchdog still make the timeout decision.
    error = None
    def __init__(self, *args): pass
    def poll(self, now): pass
    def close(self, reason=None): pass


class ReceiptTests(unittest.TestCase):
    def test_cleanup_refusal_retains_process_receipt_and_fails_case(self):
        original = runner.cleanup_case_profile
        retained = []
        with tempfile.TemporaryDirectory() as directory, redirect_stdout(io.StringIO()):
            output=Path(directory)
            def cleanup(path, **kwargs):
                receipt=json.loads((output/"cleanup-control.process.json").read_text())
                self.assertFalse(receipt["timed_out"])
                self.assertEqual(receipt["returncode"],0)
                retained.append((path, kwargs))
                raise PermissionError("injected WinError 32")
            try:
                with mock.patch.object(runner,"case_command",return_value=[sys.executable,"-c","print('completed')"]), \
                        mock.patch.object(runner,"cleanup_case_profile",side_effect=cleanup):
                    record,failed=runner.run_case("unused",runner.Case("cleanup-control",(),5,1),output,"case")
                self.assertTrue(failed)
                self.assertEqual(record["status"],"failed")
                self.assertTrue(record["natural_completion"])
                self.assertIn("injected WinError 32",record["profile_cleanup"]["error"])
            finally:
                for path, kwargs in retained:self.assertEqual(original(path, **kwargs)["status"],"removed")

    def test_missing_child_during_profile_removal_retries_without_masking_receipt(self):
        path=Path(tempfile.mkdtemp(prefix="cybersand-godot-profile-")).resolve()
        identity=(path.stat().st_dev,path.stat().st_ino)
        remove=runner.shutil.rmtree
        try:
            with mock.patch.object(runner.shutil,"rmtree",side_effect=[FileNotFoundError("racing child"),None]) as deletion:
                result=runner.cleanup_case_profile(path,expected_identity=identity,wait_seconds=1)
            self.assertEqual(result["status"],"removed")
            self.assertEqual(deletion.call_count,2)
        finally:
            if path.exists():remove(path)

    def test_replaced_profile_directory_is_never_removed(self):
        path=Path(tempfile.mkdtemp(prefix="cybersand-godot-profile-")).resolve()
        identity=(path.stat().st_dev,path.stat().st_ino)
        try:
            with mock.patch.object(runner.shutil,"rmtree") as deletion:
                result=runner.cleanup_case_profile(path,expected_identity=(identity[0],identity[1]+1))
            self.assertEqual(result["status"],"failed")
            self.assertIn("identity changed",result["error"])
            deletion.assert_not_called()
        finally:
            runner.shutil.rmtree(path)

    def test_redirected_profile_is_never_removed(self):
        path=Path(tempfile.mkdtemp(prefix="cybersand-godot-profile-")).resolve()
        identity=(path.stat().st_dev,path.stat().st_ino)
        try:
            with mock.patch.object(Path,"is_junction",return_value=True), \
                    mock.patch.object(runner.shutil,"rmtree") as deletion:
                result=runner.cleanup_case_profile(path,expected_identity=identity)
            self.assertEqual(result["status"],"failed")
            self.assertIn("redirected",result["error"])
            deletion.assert_not_called()
        finally:
            runner.shutil.rmtree(path)

    def test_unproven_retirement_records_case_before_stopping_windows_scope(self):
        cases=[runner.Case("unsafe",(),5,1),runner.Case("unstarted",(),5,1)]
        report={"results":[],"log_sha256":{},"completed":False,"status":"running"}
        with tempfile.TemporaryDirectory() as directory:
            output=Path(directory)
            def run(_godot,case,_output,role,**kwargs):
                (output/(case.name+".log")).write_text("original outcome")
                return {"name":case.name,"role":role,"log":case.name+".log","status":"failed" if role=="case" else "passed",
                    "process_retirement":{"retired":role!="case"}},role=="case"
            with mock.patch.object(runner,"run_case",side_effect=run), \
                    self.assertRaisesRegex(RuntimeError,"did not retire"):
                windows.execute_cases("unused",output,report,cases)
            receipt=json.loads((output/"windows-execution.json").read_text())
            self.assertEqual([r["name"] for r in receipt["results"]],["import","unsafe"])
            self.assertFalse(receipt["completed"])
            self.assertEqual(receipt["status"],"failed")


@unittest.skipUnless(os.name=="nt","Requires actual Windows Job and sharing handles")
class ActualWindowsTests(unittest.TestCase):
    def test_timeout_lock_child_retires_and_next_case_executes(self):
        with tempfile.TemporaryDirectory() as directory, redirect_stdout(io.StringIO()):
            output=Path(directory);fixture=output/"fixture.py";fixture.write_text(FIXTURE)
            cases=[runner.Case("locked-timeout",(),2,1),runner.Case("subsequent",(),5,1)]
            report={"results":[],"log_sha256":{},"completed":False,"status":"running"}
            # An unrelated process must survive Job-scoped cleanup.
            unrelated=subprocess.Popen([sys.executable,"-c","import time;time.sleep(30)"],
                creationflags=subprocess.CREATE_NO_WINDOW)
            def command(_godot,case):
                return [sys.executable,str(fixture),str(output),"timeout" if case.name=="locked-timeout" else "ordinary"]
            try:
                with mock.patch.object(runner,"case_command",side_effect=command), \
                        mock.patch.object(runner.process_monitor,"_Capture",NoCapture), \
                        mock.patch.object(runner,"_capture_timeout_snapshot") as snapshot:
                    windows.execute_cases("unused",output,report,cases)
                timed=report["results"][1]
                self.assertEqual([r["status"] for r in report["results"]],["passed","timeout","passed"])
                self.assertTrue(report["completed"])
                self.assertEqual(report["executed_case_count"],2)
                self.assertEqual(report["status"],"failed")
                self.assertFalse(timed["natural_completion"])
                self.assertIsNone(timed["returncode"])
                self.assertEqual((timed["timeout_kind"],timed["timeout_seconds"]),("case_deadline",2))
                self.assertGreaterEqual(timed["seconds"],2)
                self.assertTrue(timed["process_retirement"]["retired"])
                child=json.loads((output/"locked-child.json").read_text())
                self.assertEqual(child["delete_access_error"],32)
                self.assertIn(child["pid"],timed["process_retirement"]["live_pids"])
                self.assertEqual(timed["profile_cleanup"]["status"],"removed")
                self.assertFalse(Path(child["path"]).exists())
                self.assertIsNone(unrelated.poll())
                snapshot.assert_called_once()
                durable=json.loads((output/"locked-timeout.process.json").read_text())
                self.assertTrue(durable["timed_out"])
                self.assertIn("TIMEOUT (case_deadline)",(output/"locked-timeout.log").read_text())
                evidence=os.environ.get("CYBERSAND_RETIREMENT_TEST_EVIDENCE")
                if evidence:
                    target=Path(evidence);target.mkdir(parents=True,exist_ok=True)
                    (target/"actual-windows-timeout.json").write_text(json.dumps({
                        "scope":"Actual disposable Python parent/child with Windows delete-sharing denial; no Godot acceptance",
                        "host":sys.platform,"python":sys.version,"report":report,"locked_child":child,
                        "unrelated_survived":unrelated.poll() is None},indent=2)+"\n")
            finally:
                unrelated.kill();unrelated.wait(timeout=5)

    def test_successful_root_with_live_child_remains_failure(self):
        with tempfile.TemporaryDirectory() as directory, redirect_stdout(io.StringIO()):
            output=Path(directory);fixture=output/"fixture.py";fixture.write_text(FIXTURE)
            with mock.patch.object(runner,"case_command",return_value=[sys.executable,str(fixture),str(output),"early-success"]):
                record,failed=runner.run_case("unused",runner.Case("unjoined-control",(),5,1),output,"case")
            self.assertTrue(failed)
            self.assertEqual(record["status"],"failed")
            self.assertEqual(record["returncode"],0)
            self.assertTrue(record["process_retirement"]["parent_left_live_descendants"])
            self.assertTrue(record["process_retirement"]["retired"])
            self.assertEqual(record["profile_cleanup"]["status"],"removed")

    def test_assignment_refusal_never_resumes_and_keeps_failure_receipt(self):
        class Refused(WindowsCaseProcess):
            def __init__(self):
                super().__init__()
                self.api.AssignProcessToJobObject=lambda *args:False
        with tempfile.TemporaryDirectory() as directory, redirect_stdout(io.StringIO()):
            output=Path(directory);marker=output/"resumed"
            command=[sys.executable,"-c",f"from pathlib import Path;Path({str(marker)!r}).touch()"]
            with mock.patch.object(runner,"WindowsCaseProcess",Refused), \
                    mock.patch.object(runner,"case_command",return_value=command):
                record,failed=runner.run_case("unused",runner.Case("assignment-refusal",(),5,1),output,"case")
            self.assertTrue(failed)
            self.assertTrue(record["launch_error"])
            self.assertTrue(record["process_retirement"]["retired"])
            self.assertFalse(marker.exists())
            self.assertTrue((output/"assignment-refusal.process.json").exists())


if __name__=="__main__":unittest.main()
