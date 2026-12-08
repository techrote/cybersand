#!/usr/bin/env python3
"""Linux observer executions and Win32 API stubs; no Windows timing claim."""
import os
from pathlib import Path, PureWindowsPath
import shutil
import subprocess
import time
import tempfile
import unittest
from unittest.mock import patch
import instrument
import readback
import owned_call
import json
import sys

class PollDiagnosticControls(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory(); self.addCleanup(self.temp.cleanup)
        self.root=Path(self.temp.name)
        header=self.root/instrument.HEADER; header.parent.mkdir(parents=True)
        header.write_bytes(instrument.patched_header((instrument.ROOT/instrument.HEADER).read_bytes()))
        observer=self.root/"tools/admission_003/completion_002/cadence/poll_observer.hpp"
        observer.parent.mkdir(parents=True)
        shutil.copyfile(instrument.HERE/"poll_observer.hpp",observer)
    def compile(self,source,name,extra=()):
        file=self.root/name; file.parent.mkdir(parents=True,exist_ok=True); file.write_text(source)
        executable=self.root/(file.stem+".exe")
        subprocess.run(["g++","-std=c++20","-O2","-pthread",*extra,str(file),"-o",str(executable)],
                       check=True,capture_output=True,timeout=60)
        return executable
    def run_observed(self,executable,label):
        mapping=self.root/(label+".bin")
        result=subprocess.run([str(executable)],env=os.environ|{"CYBERSAND_POLL_DIAGNOSTIC_FILE":str(mapping)},
                              capture_output=True,timeout=30)
        self.assertEqual(result.returncode,0,result.stderr.decode())
        return result,readback.readback(mapping)
    def test_exact_original_patch_and_changed_header_refusal(self):
        raw=(instrument.ROOT/instrument.HEADER).read_bytes()
        self.assertIn(b"kMaximumWorkerPollDelayUsec = 1'000'000",instrument.patched_header(raw))
        with self.assertRaises(ValueError): instrument.patched_header(raw+b"\n")
    def test_linux_producer_and_windows_consumer_share_exact_git_path_keys(self):
        class WindowsFile(PureWindowsPath):
            def is_file(self): return True
        windows_root=PureWindowsPath("D:/a/cybersand/cybersand")
        actual=list(instrument.HERE.glob("*"))
        expected=instrument.observer_inputs(instrument.ROOT,actual)
        windows_files=[WindowsFile(windows_root / path) for path in expected]
        original_digest=instrument.digest
        def read_windows(path):
            return original_digest(instrument.ROOT / path.relative_to(windows_root).as_posix())
        with patch.object(instrument,"digest",side_effect=read_windows):
            observed=instrument.observer_inputs(windows_root,windows_files)
        self.assertEqual(observed,expected)
        self.assertTrue(all("\\" not in path for path in observed))
        with patch.object(instrument,"digest",return_value="0"*64):
            self.assertNotEqual(instrument.observer_inputs(windows_root,windows_files),expected)
    def test_helper_has_no_unshipped_cross_compiler_dll_dependencies(self):
        command=instrument.helper_command("pinned-llvm-mingw-g++",self.root/"probe.exe")
        self.assertEqual(command[0],"pinned-llvm-mingw-g++")
        self.assertIn("-static",command)
        self.assertIn(str(instrument.ROOT/"native/bench/worker_poll_wait.cpp"),command)
        good="\tDLL Name: KERNEL32.dll\n\tDLL Name: api-ms-win-crt-runtime-l1-1-0.dll\n"
        self.assertEqual(instrument.helper_imports(good),["KERNEL32.dll","api-ms-win-crt-runtime-l1-1-0.dll"])
        # These are the two actual imports of the failed Windows executable
        # (source7576cf6b, artifact16132552522, NTSTATUS0xC0000135).
        for missing in ("libc++.dll","libunwind.dll","libwinpthread-1.dll"):
            with self.subTest(missing=missing),self.assertRaisesRegex(ValueError,"non-system"):
                instrument.helper_imports(good+"\tDLL Name: "+missing+"\n")
        for malformed in ("",good+"\tDLL Name: C:\\other.dll\n",good+"\tDLL Name: kernel32.dll\n"):
            with self.assertRaises(ValueError):instrument.helper_imports(malformed)
    def test_existing_api_failure_and_lifetime_suite_on_instrumented_branch(self):
        original=(instrument.ROOT/"native/tests/test_worker_poll_wait_win32.cpp").read_text()
        source="#include <cstdint>\nstd::uint32_t GetLastError() { return 123; }\n"+original
        binary=self.compile(source,"native/tests/observed_win32.cpp",
            ("-DCYBERSAND_POLL_OBSERVER_TEST_PORTABLE","-I"+str(instrument.ROOT/"native/tests/support/worker_poll_win32")))
        result,report=self.run_observed(binary,"stubs")
        self.assertIn(b"checks=23 failures=0",result.stdout)
        self.assertTrue(all(t["retired"]==1 for t in report["threads"]))
        self.assertEqual(sum(t["create_failures"] for t in report["threads"]),1)
        self.assertEqual(sum(t["arm_failures"] for t in report["threads"]),1)
        self.assertEqual(sum(t["wait_failures"] for t in report["threads"]),1)
        self.assertEqual(sum(t["fallback_calls"] for t in report["threads"]),4)
        self.assertGreater(report["threads_dropped"],0)
    def test_fixed_storage_saturation_keeps_counts_and_drops(self):
        source='#include "poll_observer.hpp"\nint main(){using namespace cybersand::poll_diagnostic; for(unsigned i=0;i<4200000;++i){Observation sample(250);fallback();}}\n'
        binary=self.compile(source,"saturation.cpp",("-I"+str(instrument.HERE),))
        _,report=self.run_observed(binary,"saturated"); thread=report["threads"][0]
        self.assertEqual(thread["calls"],4200000); self.assertEqual(thread["samples"],2048)
        self.assertGreater(thread["dropped_samples"],0); self.assertEqual(thread["retired"],1)
        self.assertEqual(report["bytes"],readback.FILE_BYTES)
    def test_mapping_cannot_overwrite_existing_file(self):
        source='#include "poll_observer.hpp"\nint main(){cybersand::poll_diagnostic::Observation sample(250);}\n'
        binary=self.compile(source,"existing.cpp",("-I"+str(instrument.HERE),))
        path=self.root/"retained.bin";path.write_bytes(b"original evidence")
        subprocess.run([str(binary)],env=os.environ|{"CYBERSAND_POLL_DIAGNOSTIC_FILE":str(path)},check=True,timeout=5)
        self.assertEqual(path.read_bytes(),b"original evidence")

    def test_censored_process_leaves_bounded_partial_observations(self):
        source='#include "poll_observer.hpp"\n#include <cstdio>\nint main(){using namespace cybersand::poll_diagnostic; for(unsigned i=0;;++i){Observation sample(250);fallback();if(i==1000){std::puts("sampling");std::fflush(stdout);}}}\n'
        binary=self.compile(source,"censored.cpp",("-I"+str(instrument.HERE),))
        path=self.root/"censored.bin"
        process=subprocess.Popen([str(binary)],env=os.environ|{"CYBERSAND_POLL_DIAGNOSTIC_FILE":str(path)},stdout=subprocess.PIPE)
        try:
            self.assertEqual(process.stdout.readline(),b"sampling\n")
            process.kill(); process.wait(timeout=5)
        finally:
            if process.poll() is None: process.kill();process.wait(timeout=5)
            process.stdout.close()
        report=readback.readback(path)
        self.assertEqual(report["threads"][0]["retired"],0)
        self.assertGreater(report["threads"][0]["samples"],0)
        self.assertEqual(path.stat().st_size,readback.FILE_BYTES)

    def test_compiler_timeout_retires_descendants_before_returning(self):
        pidfile=self.root/"descendant.txt"
        script="import subprocess,sys,time,pathlib; p=subprocess.Popen([sys.executable,'-c','import time;time.sleep(60)']); pathlib.Path(sys.argv[1]).write_text(str(p.pid));time.sleep(60)"
        result=owned_call.execute([sys.executable,"-c",script,str(pidfile)],cwd=self.root,env=os.environ,
                                  log=self.root/"owned.log",timeout=1)
        self.assertTrue(result["timed_out"] and result["tree_closed"] and result["had_survivors"])
        with self.assertRaises(ProcessLookupError): os.kill(int(pidfile.read_text()),0)

    def test_compiler_cancellation_keeps_owned_cleanup_receipt(self):
        script="import os,signal,time;time.sleep(.1);os.kill(os.getppid(),signal.SIGTERM);time.sleep(60)"
        with self.assertRaises(owned_call.ProcessCancelled):
            owned_call.execute([sys.executable,"-c",script],cwd=self.root,env=os.environ,
                               log=self.root/"cancel.log",timeout=5)
        receipt=json.loads((self.root/"cancel.process.json").read_text())
        self.assertTrue(receipt["cancelled"] and receipt["tree_closed"])
        self.assertFalse(receipt["cleanup_uncertain"])

if __name__=="__main__": unittest.main()
