#!/usr/bin/env python3
"""Independent replay of the original bounded compiler retirement witness."""
import hashlib
import json
import os
from pathlib import Path
import signal
import subprocess
import sys
import tempfile
import time

HELPER = Path('/tmp/ci-renaissance-001/custody-local/build-snapshot-bc35/tools/ci/parallel_native_compile.py')
OUTPUT = Path('/tmp/ci-renaissance-001/custody-local/build-review/repaired-descendant-retirement.json')

def identity(pid):
    try:
        fields = Path(f'/proc/{pid}/stat').read_text().rsplit(')', 1)[1].split()
        return {'pid': pid, 'state': fields[0], 'start': int(fields[19])}
    except FileNotFoundError:
        return None

def retired(original):
    row = identity(original['pid'])
    return row is None or row['start'] != original['start'] or row['state'] in ('Z', 'X')

with tempfile.TemporaryDirectory(prefix='compiler-retirement-independent-') as temporary:
    root = Path(temporary)
    source_paths = [root/'a.cpp', root/'b.cpp']
    for path in source_paths:
        path.write_bytes(b'')
    archive = root/'dependency.a'
    archive.write_bytes(b'')
    child = root/'child.py'
    child.write_text('import json,os,pathlib,signal,sys,time\n'
        'signal.signal(signal.SIGTERM,signal.SIG_IGN)\n'
        'fields=pathlib.Path("/proc/self/stat").read_text().rsplit(")",1)[1].split()\n'
        'pathlib.Path(sys.argv[1]).write_text(json.dumps({"pid":os.getpid(),"start":int(fields[19])}))\n'
        'print("CHILD_READY="+str(os.getpid()),flush=True)\n'
        'time.sleep(60)\n')
    driver = root/'driver'
    driver.write_text('#!/usr/bin/env python3\nimport os,pathlib,subprocess,sys,time\n'
        f'p=pathlib.Path({str(root)!r})/("child-"+str(os.getpid())+".json")\n'
        f'child=subprocess.Popen([sys.executable,{str(child)!r},str(p)])\n'
        'end=time.monotonic()+3\n'
        'while not p.exists() and time.monotonic()<end: time.sleep(.005)\n'
        'assert p.exists()\n'
        'print("DRIVER_READY",flush=True)\n'
        'time.sleep(60)\n')
    driver.chmod(0o755)
    evidence = root/'evidence'
    command = [sys.executable, str(HELPER), '--jobs', '2', '--evidence-dir', str(evidence), '--',
        str(driver), '-std=c++20', '-O3', '-fPIC', '-shared', *map(str, source_paths),
        str(archive), '-o', str(root/'runtime.so')]
    unrelated = subprocess.Popen(['sleep', '60'])
    proc = subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
    identities = []
    try:
        deadline = time.monotonic()+5
        while time.monotonic()<deadline:
            files = list(root.glob('child-*.json'))
            logs = list(evidence.glob('compile-*.log')) if evidence.exists() else []
            if len(files)==2 and len(logs)==2 and all('DRIVER_READY' in x.read_text() for x in logs):
                identities = [json.loads(x.read_text()) for x in files]
                break
            if proc.poll() is not None:
                break
            time.sleep(.01)
        if len(identities)!=2:
            raise RuntimeError('Original two-child apparatus did not become ready')
        proc.send_signal(signal.SIGTERM)
        stdout, stderr = proc.communicate(timeout=8)
        receipt = json.loads((evidence/'compilation.json').read_text())
        checks = {
            'helper_retains_signal_exit_143': proc.returncode==143,
            'both_original_term_ignoring_children_retired': all(retired(x) for x in identities),
            'unrelated_sibling_unchanged': unrelated.poll() is None,
            'not_complete': receipt.get('complete') is False,
            'no_output_success_hash': receipt.get('output_sha256') is None,
            'no_cleanup_error': receipt.get('cleanup_error') is None,
            'both_original_logs_hash_match': len(receipt['records'])==2 and all(
                hashlib.sha256((evidence/x['log']).read_bytes()).hexdigest()==x['log_sha256']
                for x in receipt['records']),
        }
        result = {'source':'bc35c19ca50ac645f99f2e28f89aa82d0cf4e977',
            'helper_sha256':hashlib.sha256(HELPER.read_bytes()).hexdigest(),
            'case':'original SIGTERM driver with same-group descendant ignoring SIGTERM',
            'checks':checks,'status':'passed' if all(checks.values()) else 'failed',
            'original_child_identities':identities,
            'child_state_after_helper_exit':[identity(x['pid']) for x in identities],
            'helper_exit':proc.returncode,'stdout':stdout,'stderr':stderr,'receipt':receipt}
        OUTPUT.write_text(json.dumps(result,indent=2)+'\n')
        print(json.dumps({'status':result['status'],'checks':checks},indent=2))
        if not all(checks.values()):
            raise SystemExit(1)
    finally:
        if proc.poll() is None:
            proc.kill()
            proc.communicate(timeout=3)
        for path in root.glob('child-*.json'):
            original = json.loads(path.read_text())
            if not retired(original):
                os.kill(original['pid'],signal.SIGKILL)
        unrelated.terminate()
        unrelated.wait(timeout=3)
