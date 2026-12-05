#!/usr/bin/env python3
"""Actual Windows controls for bounded compiler-descendant joining and refusal."""
from __future__ import annotations
import argparse
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time
import unittest
from unittest import mock
import run_msvc


class CompilerAdmissionControls(unittest.TestCase):
    terminal = '192 tests passed\nCYBERSAND_MSVC_TEST_EXIT=0\nBuild completed successfully.\n'

    @staticmethod
    def current_retirement():
        return {'schema':'cybersand.rapier-production.current-job-retirement.v1','complete':True,
            'assigned_before_resume':True,'termination_requested':True,'limit_flags':0x2000,
            'active_before':0,'active_after':0,'listed_processes':0,'assigned_processes':0,
            'lifetime_before':7,'lifetime_after':7,'retained_handle_waits':{'1234':0},'direct_child_status':0}

    def test_current_retirement_is_independent_of_historical_handle_coverage(self):
        proof = {'complete':False,'job_lifetime_processes':7,'retained_job_pids':[1234],
            'current_job_retirement':self.current_retirement()}
        self.assertTrue(run_msvc.require_current_job_retirement(proof)['complete'])
        self.assertFalse(proof['complete'],'Current seal must not relabel missing historical handles')
        for key,value in [('complete',False),('assigned_before_resume',False),('termination_requested',False),
                ('limit_flags',0),('limit_flags',0x2800),('limit_flags',0x3000),('active_before',1),
                ('active_after',1),('listed_processes',1),('assigned_processes',1),('lifetime_after',8),
                ('direct_child_status',None),('direct_child_status',False),('retained_handle_waits',{}),
                ('retained_handle_waits',{'1234':258}),('retained_handle_waits',{'1234':False}),
                ('retained_handle_waits',{'0':0})]:
            changed = self.current_retirement();changed[key]=value
            with self.subTest(key=key,value=value):
                with self.assertRaises(run_msvc.owner.CampaignRetirementError):
                    run_msvc.require_current_job_retirement({'current_job_retirement':changed})

    def test_real_native_terminal_requires_all_independent_witnesses(self):
        self.assertEqual(run_msvc.native_terminal(self.terminal,0),192)
        for text,status in [
            (self.terminal.replace('CYBERSAND_MSVC_TEST_EXIT=0\n',''),0),
            (self.terminal.replace('EXIT=0','EXIT=7'),0),
            (self.terminal.replace('EXIT=0','EXIT=-1073741571'),0),
            (self.terminal+'CYBERSAND_MSVC_TEST_EXIT=0\n',0),
            (self.terminal.replace('192 tests passed','0 tests passed'),0),
            (self.terminal+'192 tests passed\n',0),
            (self.terminal.replace('Build completed successfully.',''),0),
            (self.terminal+'[fail] retained negative\n',0),
            (self.terminal,7),(self.terminal,0xc00000fd),(self.terminal,False)]:
            with self.subTest(text=text,status=status):
                with self.assertRaises(RuntimeError): run_msvc.native_terminal(text,status)

    def test_compiler_phase_is_limited_to_original_build_outputs(self):
        self.assertEqual(run_msvc.compiler_phase(['/?']),'identity')
        for name,phase in [('tests.exe','tests'),('benchmark.exe','benchmark'),('cybersand.dll','shared')]:
            self.assertEqual(run_msvc.compiler_phase(['/nologo','/Fe:build\\'+name]),phase)
        for args in [[],['/?','/other'],['/Fe:unknown.exe'],['/Fe:tests.exe','/Fe:benchmark.exe']]:
            with self.assertRaises(ValueError): run_msvc.compiler_phase(args)

    def test_command_paths_preserve_spaces_and_refuse_expansion(self):
        self.assertEqual(run_msvc.cmd_quote('C:\\compiler directory\\cl.exe'),'"C:\\compiler directory\\cl.exe"')
        for value in ['C:\\%injected%\\tool.exe','bad"quote','bad\nline','bad\rline']:
            with self.assertRaises(ValueError): run_msvc.cmd_quote(value)
        for value in [0, 7, -1073741571, 0xc00000fd]:
            self.assertEqual(run_msvc.windows_exit_status(value) & 0xffffffff,value & 0xffffffff)
        for value in [False,1 << 32,-(1 << 31)-1]:
            with self.assertRaises(ValueError): run_msvc.windows_exit_status(value)

    def test_compiler_receipts_require_each_exact_stage_and_cleanup(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            paths = []
            for stage in ['identity','tests','benchmark','shared']:
                folder = root/stage;folder.mkdir()
                path = folder/'compiler-process.json';paths.append(path)
                path.write_text(json.dumps({'schema':'cybersand.rapier-production.compiler-service.v1',
                    'stage':stage,'returncode':0,'service_cleanup_ok':True,'compiler_sha256':'a'*64,
                    'retirement_proof':{'complete':False,'current_job_retirement':self.current_retirement()},
                    'timed_out':False,'original_error':'','cleanup_error':''}))
            self.assertEqual(len(run_msvc.compiler_receipts(root)),4)
            original = json.loads(paths[1].read_text())
            for key,value in [('returncode',7),('returncode',False),('service_cleanup_ok',False),
                              ('timed_out',True),('cleanup_error','refused'),('compiler_sha256','b'*64),
                              ('stage','identity'),('retirement_proof',{'complete':True})]:
                changed = dict(original);changed[key]=value;paths[1].write_text(json.dumps(changed))
                with self.subTest(key=key,value=value):
                    with self.assertRaises(RuntimeError): run_msvc.compiler_receipts(root)
            paths[1].write_text(json.dumps(original));paths[3].unlink()
            with self.assertRaises(RuntimeError): run_msvc.compiler_receipts(root)


@unittest.skipUnless(os.name == 'nt', 'Requires actual Windows Job objects')
class ActualCompilerProcessControls(unittest.TestCase):
    output: Path

    def exercise(self, name, delay, exit_code, grace):
        folder = self.output / name
        folder.mkdir(parents=True, exist_ok=False)
        outsider = subprocess.Popen([sys.executable, '-c', 'import time;time.sleep(60)'])
        command = [sys.executable, '-c',
            'import subprocess,sys;subprocess.Popen([sys.executable,"-c",'
            + repr('import time;time.sleep(' + str(delay) + ')')
            + ']);sys.exit(' + str(exit_code) + ')']
        job = run_msvc.windows_job_with_diagnostics(folder, grace)
        record = folder / 'process-owner.json'
        try:
            with mock.patch.object(run_msvc.owner, '_WindowsJob', job):
                if exit_code == 0 and delay > grace:
                    with self.assertRaises(run_msvc.owner.CampaignRetirementError):
                        run_msvc.owner.run_campaign(command, cwd=folder, timeout=20, record_path=record)
                else:
                    result = run_msvc.owner.run_campaign(command, cwd=folder, timeout=20, record_path=record)
                    self.assertEqual(result.returncode, exit_code)
            value = json.loads(record.read_text())
            self.assertTrue(value['retired'], 'Exact retained process handles must prove retirement')
            self.assertTrue(run_msvc.require_current_job_retirement(value['retirement_proof'])['complete'])
            self.assertEqual(value['parent_left_descendants'], delay > grace or exit_code != 0)
            self.assertIsNone(outsider.poll(), 'Unrelated process must survive every cleanup path')
            if exit_code == 0:
                drain = json.loads((folder / 'natural-descendant-drain.json').read_text())
                self.assertEqual(drain['active_after'] == 0, delay < grace)
            else:
                self.assertFalse((folder / 'natural-descendant-drain.json').exists())
        finally:
            outsider.kill()
            outsider.wait(timeout=10)

    def test_natural_child_completion_is_joined(self):
        self.exercise('natural-completion', .5, 0, 3)

    def test_success_with_surviving_child_still_refuses(self):
        self.exercise('surviving-child-refusal', 30, 0, .2)

    def test_original_nonzero_is_preserved(self):
        self.exercise('original-failure', 30, 7, .2)

    def test_negative_windows_status_is_not_success(self):
        folder = self.output / 'signed-status'
        folder.mkdir(parents=True, exist_ok=False)
        with mock.patch.object(run_msvc.owner, '_WindowsJob', run_msvc.windows_job_with_diagnostics(folder, .2)):
            result = run_msvc.owner.run_campaign(
                [os.environ['COMSPEC'], '/d', '/c', 'exit /b -1073741571'],
                cwd=folder, timeout=20, record_path=folder / 'process-owner.json')
        self.assertEqual(result.returncode & 0xffffffff, 0xc00000fd)
        self.assertNotEqual(result.returncode, 0)

    def test_short_lived_descendants_preserve_historical_gap_and_close_current_job(self):
        folder = self.output/'short-lived-descendants'
        folder.mkdir(parents=True,exist_ok=False)
        command = [sys.executable,'-c','import subprocess,sys;'
            '[subprocess.run([sys.executable,"-c","pass"],check=True) for _ in range(6)]']
        with mock.patch.object(run_msvc.owner,'_WindowsJob',run_msvc.windows_job_with_diagnostics(folder,.1)):
            result = run_msvc.owner.run_campaign(command,cwd=folder,timeout=20,record_path=folder/'process-owner.json')
        self.assertEqual(result.returncode,0)
        record = json.loads((folder/'process-owner.json').read_text())
        proof = record['retirement_proof']
        self.assertFalse(proof['complete'],'Ended short-lived processes were not individually retained')
        self.assertFalse(record['retired'],'Retain the original strict historical proof verdict')
        self.assertGreater(proof['job_lifetime_processes'],len(proof['retained_job_pids']))
        self.assertTrue(run_msvc.require_current_job_retirement(proof)['complete'])
        self.assertFalse(record['parent_left_descendants'])

    def compiler_exercise(self,name,exit_code=0,timeout=False,cleanup_refusal=False):
        folder = self.output/name
        folder.mkdir(parents=True,exist_ok=False)
        stage = folder/'compiler'
        late = folder/'late-helper-write.txt'
        outsider = subprocess.Popen([sys.executable,'-c','import time;time.sleep(60)'])
        child = 'import time;from pathlib import Path;time.sleep(1);Path('+repr(str(late))+').write_text("late");time.sleep(30)'
        code = ('import subprocess,sys,time,ctypes;subprocess.Popen([sys.executable,"-c",'+repr(child)+']);'
                + ('time.sleep(30)' if timeout else 'ctypes.windll.kernel32.ExitProcess(ctypes.c_uint('+str(exit_code)+'))'))
        factory = None
        if cleanup_refusal:
            base = run_msvc.windows_job_with_diagnostics(stage,.05)
            class RefusedCompletion(base):
                def terminate(self):
                    super().terminate()
                    raise run_msvc.owner.CampaignRetirementError('deliberate compiler cleanup receipt refusal')
            factory = RefusedCompletion
        try:
            invoke = lambda: run_msvc.run_compiler_stage([sys.executable,'-c',code],cwd=folder,
                output=stage,timeout=.2 if timeout else 20,stage='synthetic-compiler-control',
                grace_seconds=.05,job_factory=factory)
            if timeout:
                with self.assertRaises(subprocess.TimeoutExpired): invoke()
            elif cleanup_refusal:
                with self.assertRaises(run_msvc.owner.CampaignRetirementError): invoke()
            else:
                self.assertEqual(invoke(),exit_code)
            receipt = json.loads((stage/'compiler-process.json').read_text())
            self.assertEqual(receipt['service_cleanup_ok'],not cleanup_refusal)
            self.assertEqual(receipt['timed_out'],timeout)
            if not timeout:
                self.assertEqual(receipt['returncode'],exit_code)
            if not cleanup_refusal:
                self.assertTrue(receipt['retirement_proof']['complete'])
                self.assertTrue(run_msvc.require_current_job_retirement(receipt['retirement_proof'])['complete'])
            if not timeout and not cleanup_refusal:
                self.assertTrue(receipt['compiler_left_service_descendants'])
                self.assertTrue(receipt['compiler_service_forced_retirement'])
            time.sleep(1.05)
            self.assertFalse(late.exists(),'Retired compiler service cannot mutate evidence after return')
            self.assertIsNone(outsider.poll(),'Unrelated process survives compiler service retirement')
        finally:
            outsider.kill();outsider.wait(timeout=10)

    def test_compiler_service_is_explicitly_retired(self):
        self.compiler_exercise('compiler-service-retirement')

    def test_compiler_nonzero_status_is_preserved(self):
        self.compiler_exercise('compiler-service-original-failure',exit_code=7)

    def test_compiler_ntstatus_bits_are_preserved(self):
        self.compiler_exercise('compiler-service-ntstatus',exit_code=0xc00000fd)
        script = ('import sys;sys.path.insert(0,'+repr(str(Path(run_msvc.__file__).parent))+');'
                  'import run_msvc;sys.exit(run_msvc.windows_exit_status(0xc00000fd))')
        result = subprocess.run([sys.executable,'-c',script],check=False,timeout=20)
        self.assertEqual(result.returncode & 0xffffffff,0xc00000fd)

    def test_compiler_timeout_remains_a_failure(self):
        self.compiler_exercise('compiler-service-timeout',timeout=True)

    def test_compiler_cleanup_refusal_cannot_pass(self):
        self.compiler_exercise('compiler-service-refused-cleanup',cleanup_refusal=True)

    def test_native_test_survivor_after_compiler_still_refuses(self):
        folder = self.output/'nested-compiler-and-surviving-test'
        folder.mkdir(parents=True,exist_ok=False)
        outsider = subprocess.Popen([sys.executable,'-c','import time;time.sleep(60)'])
        compiler_code = 'import subprocess,sys;subprocess.Popen([sys.executable,"-c","import time;time.sleep(30)"])'
        script = ('import sys,subprocess;from pathlib import Path;sys.path.insert(0,'+repr(str(Path(run_msvc.__file__).parent))+');'
            'import run_msvc;'
            'result=run_msvc.run_compiler_stage([sys.executable,"-c",'+repr(compiler_code)+'],cwd=Path('+repr(str(folder))+'),'
            'output=Path('+repr(str(folder/'compiler'))+'),timeout=20,stage="synthetic-compiler-control",grace_seconds=.05);'
            'assert result==0;'
            'subprocess.Popen([sys.executable,"-c","import time;time.sleep(30)"]);'
            'print("NATIVE_TEST_COMPLETE=0");sys.exit(0)')
        try:
            with mock.patch.object(run_msvc.owner,'_WindowsJob',run_msvc.windows_job_with_diagnostics(folder,.1)):
                with self.assertRaises(run_msvc.owner.CampaignRetirementError):
                    run_msvc.owner.run_campaign([sys.executable,'-c',script],cwd=folder,timeout=30,
                        record_path=folder/'process-owner.json')
            compiler = json.loads((folder/'compiler/compiler-process.json').read_text())
            parent = json.loads((folder/'process-owner.json').read_text())
            self.assertTrue(compiler['service_cleanup_ok'])
            self.assertEqual(compiler['returncode'],0)
            self.assertTrue(parent['parent_left_descendants'])
            self.assertIsNone(outsider.poll(),'Strict test cleanup cannot affect an unrelated process')
        finally:
            outsider.kill();outsider.wait(timeout=10)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    if os.name != 'nt':
        raise RuntimeError('These controls must execute on Windows; a skip cannot qualify the gate')
    args.output.mkdir(parents=True, exist_ok=False)
    ActualCompilerProcessControls.output = args.output.resolve()
    suite = unittest.TestSuite([unittest.defaultTestLoader.loadTestsFromTestCase(CompilerAdmissionControls),
        unittest.defaultTestLoader.loadTestsFromTestCase(ActualCompilerProcessControls)])
    expected = suite.countTestCases()
    result = unittest.TextTestRunner(verbosity=2).run(suite)
    receipt = {'schema':'cybersand.rapier-production.msvc-process-controls.v1',
        'ok':result.wasSuccessful() and result.testsRun == expected and not result.skipped,
        'tests':result.testsRun, 'failures':len(result.failures), 'errors':len(result.errors),
        'scope':'Actual owned Windows processes; no native simulation or physical acceptance claim'}
    (args.output / 'controls.json').write_text(json.dumps(receipt, indent=2) + '\n')
    return 0 if receipt['ok'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
