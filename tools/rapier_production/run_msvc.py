#!/usr/bin/env python3
"""Run the existing synchronous MSVC build inside the Windows campaign owner."""
from __future__ import annotations
import argparse
import ctypes
import hashlib
import json
import math
import os
from pathlib import Path, PureWindowsPath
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

        def retirement_proof(self):
            # Keep the original per-handle lifetime proof unchanged. A separate
            # post-cleanup seal binds the actual non-breakaway limits, empty
            # current Job membership and every handle we did retain. Neither a
            # PID notification nor a historical total is a substitute for an
            # individually retained historical process handle.
            proof = super().retirement_proof()
            proof['current_job_retirement'] = current_job_retirement(self)
            return proof
    return DiagnosticJob


def current_job_retirement(job):
    """Observe a closed compiler/campaign process frontier without widening it.

    QueryInformationJobObject's ActiveProcesses and process-id list describe
    current membership. TotalProcesses includes terminated historical members;
    TotalTerminatedProcesses counts limit violations, not all normal exits.
    https://learn.microsoft.com/windows/win32/api/winnt/ns-winnt-jobobject_basic_accounting_information
    """
    from ctypes import wintypes as w
    class BasicLimits(ctypes.Structure):
        _fields_ = [('process_time',ctypes.c_longlong),('job_time',ctypes.c_longlong),
            ('flags',w.DWORD),('minimum_working_set',ctypes.c_size_t),
            ('maximum_working_set',ctypes.c_size_t),('active_limit',w.DWORD),
            ('affinity',ctypes.c_size_t),('priority',w.DWORD),('scheduling',w.DWORD)]
    before = job._accounting()
    limits, members = BasicLimits(), job.ProcessIds()
    for kind, value in ((2,limits),(3,members)):
        if not job.api.QueryInformationJobObject(job.handle,kind,ctypes.byref(value),ctypes.sizeof(value),None):
            raise ctypes.WinError(ctypes.get_last_error())
    handles = {str(pid):int(job.api.WaitForSingleObject(handle,0)) for pid,handle in job.retained.items()}
    direct_status = None if job.process is None else job.process.poll()
    after = job._accounting()
    result = {'schema':'cybersand.rapier-production.current-job-retirement.v1',
        'scope':'Current exact non-breakaway Job plus all retained handles; historical handle coverage remains separate',
        'assigned_before_resume':job.assigned,'termination_requested':job.termination_requested,
        'limit_flags':int(limits.flags),'active_before':int(before.active),'active_after':int(after.active),
        'listed_processes':int(members.listed),'assigned_processes':int(members.assigned),
        'lifetime_before':int(before.total),'lifetime_after':int(after.total),
        'retained_handle_waits':handles,'direct_child_status':direct_status}
    result['complete'] = current_job_retirement_valid(result)
    return result


def current_job_retirement_valid(value):
    if not isinstance(value,dict) or value.get('schema') != 'cybersand.rapier-production.current-job-retirement.v1':
        return False
    numeric = ['limit_flags','active_before','active_after','listed_processes','assigned_processes',
        'lifetime_before','lifetime_after','direct_child_status']
    if any(type(value.get(key)) is not int for key in numeric):
        return False
    flags, waits = value['limit_flags'],value.get('retained_handle_waits')
    return (value.get('assigned_before_resume') is True and value.get('termination_requested') is True
        and flags & 0x2000 != 0 and flags & (0x800 | 0x1000) == 0
        and all(value[key] == 0 for key in ['active_before','active_after','listed_processes','assigned_processes'])
        and value['lifetime_before'] == value['lifetime_after'] and value['lifetime_after'] >= 1
        and isinstance(waits,dict) and bool(waits)
        and all(isinstance(pid,str) and pid.isdecimal() and int(pid)>0 and type(status) is int and status == 0
                for pid,status in waits.items()))


def require_current_job_retirement(proof):
    current = proof.get('current_job_retirement') if isinstance(proof,dict) else None
    if (not current_job_retirement_valid(current) or current.get('complete') is not True):
        raise owner.CampaignRetirementError('Current Job membership and retained-handle retirement are not proven')
    return current


def run_compiler_stage(command, *, cwd, output, timeout, stage, grace_seconds=1.0, job_factory=None):
    """Own one synchronous compiler and explicitly end its service lifetime.

    This contract is limited to the compiler launch sites in the original BAT.
    Native tests never enter it. A compiler may leave a helper service after its
    own exit; after a bounded natural drain we retire that exact non-breakaway
    Job, retain its exit code, and wait every retained handle. Earlier short-lived
    members remain explicitly unproven in the generic lifetime receipt.
    """
    if os.name != 'nt' or not command or any(not isinstance(x, str) or '\0' in x for x in command):
        raise ValueError('Compiler service ownership requires actual Windows and a value command')
    if isinstance(timeout, bool) or not isinstance(timeout,(int,float)) or not math.isfinite(timeout) or timeout <= 0:
        raise ValueError('Compiler deadline must be finite and positive')
    if (isinstance(grace_seconds,bool) or not isinstance(grace_seconds,(int,float))
            or not math.isfinite(grace_seconds) or not 0 <= grace_seconds <= 30):
        raise ValueError('Compiler natural drain must be bounded to zero through thirty seconds')
    output = Path(output)
    output.mkdir(parents=True, exist_ok=False)
    path = output/'compiler-process.json'
    record = {'schema':'cybersand.rapier-production.compiler-service.v1', 'stage':stage,
        'command':command, 'timeout_seconds':timeout, 'service_cleanup_ok':False,
        'scope':'Explicit MSVC compiler-service lifetime only; native tests use strict campaign ownership',
        'retirement_scope':'Current exact Job and retained handles; historical handle coverage remains separately reported'}
    def write():
        temporary = path.with_suffix('.tmp')
        temporary.write_text(json.dumps(record,indent=2)+'\n',encoding='utf-8')
        temporary.replace(path)
    write()
    job = process = None
    outcome = cleanup_error = None
    began = time.monotonic()
    try:
        job = (job_factory or windows_job_with_diagnostics(output,grace_seconds))()
        process = job.launch(command,Path(cwd))
        record['pid'] = process.pid
        write()
        process.wait(timeout=timeout)
        record['returncode'] = process.returncode
        # Keep the original success/failure status. This deliberately does not
        # reinterpret a compiler error as success after cleaning its helpers.
        record['compiler_left_service_descendants'] = bool(job.active())
    except BaseException as error:
        outcome = error
    finally:
        if job is not None and process is None:
            process = job.process
        try:
            if job is not None:
                deadline = time.monotonic()+10.0
                job.terminate()
                if process is not None:
                    process.wait(timeout=max(0.001,deadline-time.monotonic()))
                while job.active():
                    if time.monotonic() >= deadline:
                        raise owner.CampaignRetirementError('Compiler service Job did not retire within cleanup deadline')
                    time.sleep(0.02)
                record['retirement_proof'] = job.retirement_proof()
                require_current_job_retirement(record['retirement_proof'])
                record['service_cleanup_ok'] = True
                record['compiler_service_forced_retirement'] = bool(record.get('compiler_left_service_descendants'))
            else:
                record['retirement_proof'] = {'complete':True,'scope':'No compiler process created'}
        except BaseException as error:
            cleanup_error = error
            record['service_cleanup_ok'] = False
        finally:
            if job is not None:
                try:
                    job.close()
                except BaseException as error:
                    cleanup_error = error
                    record['service_cleanup_ok'] = False
    record.update(returncode=process.returncode if process is not None else None,
        timed_out=isinstance(outcome,subprocess.TimeoutExpired),elapsed_seconds=time.monotonic()-began,
        original_error=repr(outcome) if outcome else '',cleanup_error=repr(cleanup_error) if cleanup_error else '')
    write()
    if cleanup_error is not None:
        raise owner.CampaignRetirementError('Compiler service retirement failed') from cleanup_error
    if outcome is not None:
        raise outcome
    return process.returncode


def compiler_phase(arguments):
    if arguments == ['/?']:
        return 'identity'
    outputs = [argument[4:] for argument in arguments if argument.lower().startswith('/fe:')]
    names = {'tests.exe':'tests','benchmark.exe':'benchmark','cybersand.dll':'shared'}
    if len(outputs) != 1 or PureWindowsPath(outputs[0]).name.lower() not in names:
        raise ValueError('Unexpected compiler invocation outside the three original BAT build stages')
    return names[PureWindowsPath(outputs[0]).name.lower()]


def compiler_entry(directory, command):
    if command and command[0] == '--': command = command[1:]
    executable = shutil.which(command[0]) if command else None
    if executable is None or Path(executable).name.lower() != 'cl.exe':
        raise ValueError('Compiler hook must invoke the installed cl.exe directly')
    phase = compiler_phase(command[1:])
    exact = str(Path(executable).resolve())
    output = directory.resolve()/(phase+'-'+str(os.getpid()))
    result = run_compiler_stage([exact,*command[1:]],cwd=ROOT,output=output,
        timeout=execution_policy.watchdog_seconds('native_suite_seconds'),stage=phase)
    record_path = output/'compiler-process.json'
    record = json.loads(record_path.read_text())
    record['compiler_sha256'] = hashlib.sha256(Path(exact).read_bytes()).hexdigest()
    record_path.write_text(json.dumps(record,indent=2)+'\n',encoding='utf-8')
    return result


def native_terminal(text, returncode):
    passed = re.findall(r'^([0-9]+) tests passed\s*$',text,re.M)
    exits = re.findall(r'^CYBERSAND_MSVC_TEST_EXIT=(-?[0-9]+)\s*$',text,re.M)
    if (type(returncode) is not int or returncode != 0 or len(passed) != 1 or int(passed[0]) < 1
            or len(exits) != 1 or int(exits[0]) != 0 or '[fail]' in text
            or text.count('Build completed successfully.') != 1):
        raise RuntimeError('Original MSVC compilation or native execution failed; original log retained')
    return int(passed[0])


def compiler_receipts(directory):
    paths = sorted(directory.glob('*/compiler-process.json'))
    values = [json.loads(path.read_text()) for path in paths]
    if len(values) != 4 or {value.get('stage') for value in values} != {'identity','tests','benchmark','shared'}:
        raise RuntimeError('Incomplete or duplicated compiler-service invocation registry')
    for value in values:
        if (value.get('schema') != 'cybersand.rapier-production.compiler-service.v1'
                or type(value.get('returncode')) is not int or value.get('returncode') != 0
                or value.get('service_cleanup_ok') is not True
                or value.get('timed_out') or value.get('original_error') or value.get('cleanup_error')
                or not re.fullmatch('[0-9a-f]{64}',value.get('compiler_sha256',''))):
            raise RuntimeError('Compiler status or bounded service retirement failed')
        require_current_job_retirement(value.get('retirement_proof'))
    if len({value['compiler_sha256'] for value in values}) != 1:
        raise RuntimeError('Compiler identity changed between synchronous build stages')
    return {path.relative_to(directory.parent).as_posix():value for path,value in zip(paths,values)}


def cmd_quote(value):
    value = str(value)
    if any(character in value for character in ['"','%','\n','\r']):
        raise ValueError('Unsupported command-script path characters')
    return '"'+value+'"'


def windows_exit_status(returncode):
    # Python's Windows SystemExit accepts a signed C long. Preserve all DWORD
    # status bits, including compiler NTSTATUS failures above INT_MAX.
    if type(returncode) is not int or not -(1 << 31) <= returncode < (1 << 32):
        raise ValueError('Windows process status must fit the original 32 bits')
    return ctypes.c_int32(returncode).value


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--developer-command', type=Path)
    p.add_argument('--output', type=Path)
    p.add_argument('--compiler-stage-output',type=Path)
    p.add_argument('command',nargs=argparse.REMAINDER)
    a = p.parse_args()
    if a.compiler_stage_output is not None:
        return compiler_entry(a.compiler_stage_output,a.command)
    if os.name != 'nt' or a.developer_command is None or not a.developer_command.is_file() or a.output is None or a.command:
        raise ValueError('Actual Windows and installed MSVC developer command required')
    out = a.output.resolve(); out.mkdir(parents=True, exist_ok=False)
    log = out/'command.log'
    compiler = out/'compiler.txt'
    script = out/'execute-msvc.cmd'
    stages = out/'compiler-stages'
    prefix = cmd_quote(sys.executable)+' '+cmd_quote(Path(__file__).resolve())+' --compiler-stage-output '+cmd_quote(stages)+' --'
    script.write_text('@echo off\nsetlocal DisableDelayedExpansion\nset VSCMD_SKIP_SENDTELEMETRY=1\ncall '+cmd_quote(a.developer_command)+' -no_logo -arch=x64 > '+cmd_quote(out/'environment-setup.log')+' 2>&1\n'
        'if errorlevel 1 exit /b 1\nset "CYBERSAND_MSVC_COMPILER_PREFIX='+prefix+'"\n'
        '%CYBERSAND_MSVC_COMPILER_PREFIX% cl /? < NUL > '+cmd_quote(compiler)+' 2>&1\n'
        'if not "%errorlevel%"=="0" exit /b %errorlevel%\n'
        'call build_windows_msvc.bat >> '+cmd_quote(log)+' 2>&1\nexit /b %errorlevel%\n',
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
    passed = native_terminal(text,result.returncode)
    stage_records = compiler_receipts(stages)
    outer = json.loads((out/'process-owner.json').read_text(encoding='utf-8'))
    current_retirement = require_current_job_retirement(outer.get('retirement_proof'))
    if outer.get('parent_left_descendants') is not False or outer.get('timed_out') or outer.get('retirement_error'):
        raise owner.CampaignRetirementError('Strict native campaign owner did not close naturally')
    record = {'schema':'cybersand.rapier-production.msvc-native.v1','ok':True,
        'source':subprocess.check_output(['git','rev-parse','HEAD'],cwd=ROOT,text=True).strip(),
        'tree':subprocess.check_output(['git','rev-parse','HEAD^{tree}'],cwd=ROOT,text=True).strip(),
        'tests_passed':passed,'command_scope':'Original synchronous build_windows_msvc.bat, unchanged compiler arguments and unfiltered native tests',
        'build_recipe_sha256':hashlib.sha256((ROOT/'build_windows_msvc.bat').read_bytes()).hexdigest(),
        'compiler_service_records':stage_records,
        'current_job_retirement':current_retirement,
        'process_retirement_scope':'See original process-owner.json; short-lived descendant handle coverage may be unproven',
        'files_sha256':{f.relative_to(out).as_posix():hashlib.sha256(f.read_bytes()).hexdigest()
                        for f in sorted(out.rglob('*')) if f.is_file()}}
    (out/'source-and-binaries.json').write_text(json.dumps(record,indent=2)+'\n',encoding='utf-8')
    print(json.dumps({'ok':True,'tests_passed':record['tests_passed']}))
    return 0


if __name__=='__main__':
    result = main()
    raise SystemExit(windows_exit_status(result) if os.name == 'nt' else result)
