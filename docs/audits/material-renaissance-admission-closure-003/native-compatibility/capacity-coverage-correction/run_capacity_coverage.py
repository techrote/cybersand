#!/usr/bin/env python3
"""Execute only the restored auxiliary capacity test with retained original flags."""
from pathlib import Path
import datetime
import hashlib
import json
import os
import platform
import re
import subprocess
import time

ROOT = Path('/workspace/scratch/53dd52080383/material-native-aux')
SOURCE = '8bb3277b448bc67047dc078bbb8f4ba8f81c0218'
PARENT = 'b2ef00fe3edc56726d612bb6f924bdc10927ad40'
HISTORICAL = Path('/workspace/scratch/53dd52080383/material-evidence/docs/audits/material-renaissance-admission-closure-003/native-compatibility')
OUT = Path('/workspace/scratch/53dd52080383/performance-a/capacity-coverage-8bb3277')
OUT.mkdir(exist_ok=True)


def git(*args):
    return subprocess.check_output(['git', *args], cwd=ROOT)


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def now():
    return datetime.datetime.now(datetime.timezone.utc).isoformat()


assert git('rev-parse', 'HEAD').decode().strip() == SOURCE
assert not git('status', '--porcelain').strip()
assert git('rev-list', '--parents', '-n', '1', SOURCE).decode().strip() == SOURCE + ' ' + PARENT
assert git('diff', '--name-only', PARENT, SOURCE).decode().splitlines() == ['native/tests/test_pressure_setup_capacity.cpp']
assert not git('diff', PARENT, SOURCE, '--', 'native/include', 'native/src', 'godot/native_extension').strip()
old = json.loads((HISTORICAL / 'focused-checks.json').read_text())
capacity = json.loads((HISTORICAL / 'capacity-check.json').read_text())
assert old['source_commit'] == capacity['source_commit'] == PARENT
assert old['status'] == capacity['status'] == 'passed'
objects = {}
for name in ('world.o', 'material_rules.o', 'scheduler_geometry.o', 'settled_world_discovery.o'):
    path = ROOT / 'build' / name
    actual = sha(path.read_bytes())
    assert actual == old['binary_sha256'][name], name
    objects[name] = {'path': str(path), 'sha256': actual, 'original_compilation_source': PARENT}
inputs = {}
for name in git('ls-files', 'native/include', 'native/src').decode().splitlines() + ['native/tests/test_pressure_setup_capacity.cpp']:
    raw = (ROOT / name).read_bytes()
    assert raw == git('show', SOURCE + ':' + name), name
    if name != 'native/tests/test_pressure_setup_capacity.cpp':
        assert sha(raw) == old['source_inputs'][name], name
    inputs[name] = sha(raw)
test = (ROOT / 'native/tests/test_pressure_setup_capacity.cpp').read_bytes()
(OUT / 'test_pressure_setup_capacity.cpp').write_bytes(test)
original = git('show', '0900f6088d95d213681f99d895604fb66e18e87b:native/tests/test_pressure_setup_capacity.cpp').decode()
start = original.index('    for (const auto oversized :')
stop = original.index('    exact_capacity(); atmospheric_rules(); actual_masks(); default_recipe_and_nonpressure();', start)
assert original[start:stop] in test.decode()
command = list(capacity['commands'][0]['command'])
assert command[:4] == ['taskset', '-c', '3,4', 'c++']
assert command[-2] == '-o'
command[-1] = str(OUT / 'test_pressure_setup_capacity')
report = {
    'schema': 'cybersand.material-closure-003.auxiliary-capacity-coverage.v1',
    'source_commit': SOURCE, 'source_tree': git('rev-parse', SOURCE + '^{tree}').decode().strip(),
    'parent_source': PARENT, 'original_assertion_source': '0900f6088d95d213681f99d895604fb66e18e87b',
    'changed_paths': ['native/tests/test_pressure_setup_capacity.cpp'],
    'production_native_inputs_changed': False,
    'test_changes': 'Restore the exact two pre-existing oversized-domain refusal assertions while preserving upstream heap ownership.',
    'restored_domains': [[0, 0, 8192, 1088], [0, 0, 8192, 8192]],
    'original_capacity_assertions': 83, 'expected_capacity_assertions': 85,
    'source_inputs_sha256': inputs, 'reused_verified_objects': objects,
    'original_focused_receipt_sha256': sha((HISTORICAL / 'focused-checks.json').read_bytes()),
    'original_capacity_receipt_sha256': sha((HISTORICAL / 'capacity-check.json').read_bytes()),
    'compiler': subprocess.check_output(['c++', '--version'], text=True),
    'hardware': {'platform': platform.platform(), 'logical_cpus': os.cpu_count(), 'process_affinity': [3, 4]},
    'started_utc': now(), 'commands': [], 'status': 'running',
    'other_native_populations_rerun': False, 'native_performance_claimed': False,
    'windows_execution_claimed': False, 'principal_source_modified': False,
    'reviewer_sha256': sha(Path(__file__).read_bytes()),
}


def write():
    (OUT / 'receipt.json').write_text(json.dumps(report, sort_keys=True, indent=2) + '\n')


def execute(name, args):
    log = OUT / (name + '.log')
    receipt = {'command': args, 'watchdog_seconds': 600, 'started_utc': now(), 'status': 'running'}
    report['commands'].append(receipt)
    write()
    started = time.monotonic()
    try:
        with log.open('wb') as stream:
            completed = subprocess.run(args, cwd=ROOT, stdout=stream, stderr=subprocess.STDOUT, timeout=600)
        receipt.update(returncode=completed.returncode, status='passed' if completed.returncode == 0 else 'failed')
    except subprocess.TimeoutExpired:
        receipt.update(returncode=None, status='incomplete', reason='Original functional watchdog expired')
    finally:
        receipt.update(elapsed_seconds=time.monotonic() - started, completed_utc=now(),
                       log_file=log.name, log_sha256=sha(log.read_bytes()))
        write()
    if receipt['status'] != 'passed':
        report.update(status=receipt['status'], completed_utc=now())
        write()
        raise SystemExit('Retained capacity failure: ' + log.read_text(errors='replace'))


write()
execute('build', command)
report['binary_sha256'] = sha((OUT / 'test_pressure_setup_capacity').read_bytes())
execute('run', ['taskset', '-c', '3,4', str(OUT / 'test_pressure_setup_capacity')])
observed = re.fullmatch(r'PRESSURE_SETUP_CAPACITY: (\d+) assertions; 0 failures\n', (OUT / 'run.log').read_text())
assert observed is not None and int(observed[1]) == 85
assert not git('status', '--porcelain').strip()
report.update(status='passed', actual_capacity_assertions=int(observed[1]), completed_utc=now())
write()
print(json.dumps({'status': report['status'], 'assertions': report['actual_capacity_assertions'],
                  'source': SOURCE, 'binary_sha256': report['binary_sha256'], 'receipt': str(OUT / 'receipt.json')}))
