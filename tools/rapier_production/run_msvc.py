#!/usr/bin/env python3
"""Run the existing synchronous MSVC build inside the Windows campaign owner."""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT/'tools/ci'))
import bounded_campaign_process as owner
import execution_policy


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
    result = owner.run_campaign([os.environ.get('COMSPEC','cmd.exe'),'/d','/c',str(script)],
        cwd=ROOT, timeout=execution_policy.watchdog_seconds('native_suite_seconds'),
        record_path=out/'process-owner.json')
    text = log.read_text(errors='replace')
    print(text, end='')
    passed = re.findall(r'^([0-9]+) tests passed\s*$',text,re.M)
    if result.returncode != 0 or len(passed) != 1 or int(passed[0]) < 1 or '[fail]' in text or 'Build completed successfully.' not in text:
        raise RuntimeError('Original MSVC compilation or native execution failed; original log retained')
    for name in ['tests.exe','benchmark.exe','cybersand.dll']:
        shutil.copy2(ROOT/'build'/name,out/name)
    record = {'schema':'cybersand.rapier-production.msvc-native.v1','ok':True,
        'source':subprocess.check_output(['git','rev-parse','HEAD'],cwd=ROOT,text=True).strip(),
        'tree':subprocess.check_output(['git','rev-parse','HEAD^{tree}'],cwd=ROOT,text=True).strip(),
        'tests_passed':int(passed[0]),'command_scope':'Original synchronous build_windows_msvc.bat, unfiltered tests',
        'process_retirement_scope':'See original process-owner.json; short-lived descendant handle coverage may be unproven',
        'files_sha256':{f.name:hashlib.sha256(f.read_bytes()).hexdigest() for f in out.iterdir() if f.is_file()}}
    (out/'source-and-binaries.json').write_text(json.dumps(record,indent=2)+'\n',encoding='utf-8')
    print(json.dumps({'ok':True,'tests_passed':record['tests_passed']}))


if __name__=='__main__': main()
