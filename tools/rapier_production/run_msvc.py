#!/usr/bin/env python3
"""Run the existing synchronous MSVC build inside the Windows campaign owner."""
from __future__ import annotations
import argparse
import ctypes
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT/'tools/ci'))
import bounded_campaign_process as owner
import execution_policy


def windows_job_with_diagnostics(out, grace_seconds=30):
    original_job = owner._WindowsJob
    class DiagnosticJob(original_job):
        drained = False

        def active(self):
            active = super().active()
            if active and not self.drained and self.process.poll() == 0 and not self.termination_requested:
                self.drained = True
                # MSVC can leave its VCTIP telemetry child after synchronous CL
                # completion. Join the exact Job's remaining processes for a
                # bounded natural-exit interval; never ignore or detach them.
                # The unchanged owner still refuses any survivor and records
                # incomplete lifetime-handle coverage as unproven.
                self._retain_members()
                began = time.monotonic()
                deadline = began + grace_seconds
                while active and time.monotonic() < deadline:
                    time.sleep(0.05)
                    active = super().active()
                (out/'natural-descendant-drain.json').write_text(json.dumps({
                    'seconds':time.monotonic()-began, 'maximum_seconds':grace_seconds,
                    'active_after':len(active), 'retained_pids':sorted(self.retained),
                    'scope':'Exact owned Job; no process-name exclusion or termination'},indent=2)+'\n')
            return active

        def _retain_members(self):
            super()._retain_members()
            from ctypes import wintypes as w
            query = self.api.QueryFullProcessImageNameW
            query.argtypes = [w.HANDLE, w.DWORD, w.LPWSTR, ctypes.POINTER(w.DWORD)]
            query.restype = w.BOOL
            rows = []
            for pid, handle in self.retained.items():
                buffer = ctypes.create_unicode_buffer(32768)
                length = w.DWORD(len(buffer))
                known = bool(query(handle, 0, buffer, ctypes.byref(length)))
                rows.append({'pid':pid, 'image':buffer.value if known else None,
                             'query_error':None if known else ctypes.get_last_error(),
                             'wait_status':self.api.WaitForSingleObject(handle, 0)})
            (out/'retained-process-images.json').write_text(json.dumps(rows,indent=2)+'\n')
    return DiagnosticJob


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--developer-command', type=Path, required=True)
    p.add_argument('--output', type=Path, required=True)
    a = p.parse_args()
    if os.name != 'nt' or not a.developer_command.is_file():
        raise ValueError('Actual Windows and installed MSVC developer command required')
    out = a.output.resolve(); out.mkdir(parents=True, exist_ok=False)
    log = out/'command.log'
    compiler = out/'compiler.txt'
    script = out/'execute-msvc.cmd'
    script.write_text('@echo off\nset VSCMD_SKIP_SENDTELEMETRY=1\ncall "'+str(a.developer_command)+'" -no_logo -arch=x64 > "'+str(out/'environment-setup.log')+'" 2>&1\n'
        'if errorlevel 1 exit /b 1\ncl > "'+str(compiler)+'" 2>&1\n'
        'call build_windows_msvc.bat >> "'+str(log)+'" 2>&1\nexit /b %errorlevel%\n',
        encoding='utf-8', newline='\r\n')
    original_job = owner._WindowsJob
    owner._WindowsJob = windows_job_with_diagnostics(out)
    try:
        result = owner.run_campaign([os.environ.get('COMSPEC','cmd.exe'),'/d','/c',str(script)],
            cwd=ROOT, timeout=execution_policy.watchdog_seconds('native_suite_seconds'),
            record_path=out/'process-owner.json')
    except BaseException:
        if log.exists(): print(log.read_text(errors='replace'), end='')
        raise
    finally:
        owner._WindowsJob = original_job
        # Failed executions remain reproducible; these copies carry no PASS
        # claim and source-and-binaries.json is created only after all gates.
        for name in ['tests.exe','benchmark.exe','cybersand.dll']:
            artifact = ROOT/'build'/name
            if artifact.is_file(): shutil.copy2(artifact,out/name)
    text = log.read_text(errors='replace')
    print(text, end='')
    passed = re.findall(r'^([0-9]+) tests passed\s*$',text,re.M)
    if result.returncode != 0 or len(passed) != 1 or int(passed[0]) < 1 or '[fail]' in text or 'Build completed successfully.' not in text:
        raise RuntimeError('Original MSVC compilation or native execution failed; original log retained')
    record = {'schema':'cybersand.rapier-production.msvc-native.v1','ok':True,
        'source':subprocess.check_output(['git','rev-parse','HEAD'],cwd=ROOT,text=True).strip(),
        'tree':subprocess.check_output(['git','rev-parse','HEAD^{tree}'],cwd=ROOT,text=True).strip(),
        'tests_passed':int(passed[0]),'command_scope':'Original synchronous build_windows_msvc.bat, unfiltered tests',
        'process_retirement_scope':'See original process-owner.json; short-lived descendant handle coverage may be unproven',
        'files_sha256':{f.name:hashlib.sha256(f.read_bytes()).hexdigest() for f in out.iterdir() if f.is_file()}}
    (out/'source-and-binaries.json').write_text(json.dumps(record,indent=2)+'\n',encoding='utf-8')
    print(json.dumps({'ok':True,'tests_passed':record['tests_passed']}))


if __name__=='__main__': main()
