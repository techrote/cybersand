#!/usr/bin/env python3
"""One prospective four-allocation ordinary-only cohort; no replacement draws.

The unchanged R2 amd_renewal.ordinary function owns all native builds, measured
windows and ordering. This apparatus only binds its separate source checkout,
records every host and runs the unchanged registered raw-interval reducer.
"""
from __future__ import annotations

import argparse
import hashlib
import importlib
import io
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tarfile

ROOT = Path(__file__).resolve().parents[2]
SOURCE = '7ce9fe403f50d1a7eab653d3e6c59ce74cf6cb11'
CONTROL = '2e8d81dd9510657e537e52a6e9e493e9576bf89c'
BRANCH = 'integration/megaflora-definitive-completion-008'
WORKFLOW = '.github/workflows/megaflora-008-amd-coverage.yml'
REQUEST = '.github/qualification/megaflora_008_amd_coverage_request.json'
SELF = 'tools/material_convergence/amd_coverage_008.py'
TEST = 'tools/material_convergence/test_amd_coverage_008.py'
COHORT = 'MEGAFLORA-008-AMD-HOST-COVERAGE-001'
TARGET_MODELS = ('AMD EPYC 9V45 96-Core Processor', 'AMD EPYC 9V74 80-Core Processor')
NATIVE_PATHS = ('native/include', 'native/src')
INPUT_PATHS = (*NATIVE_PATHS, 'native/bench/material_renaissance.cpp', 'tools',
               'godot/tests/support/ci_execution_policy.json')


def need(value, message):
    if not value:
        raise ValueError('008 AMD coverage: ' + message)


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def read(path):
    return json.loads(path.read_text())


def write(path, value):
    need(not path.exists(), 'receipt cannot be overwritten: ' + str(path))
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + '\n')


def git(root, *args):
    return subprocess.check_output(['git', *args], cwd=root)


def frozen_inputs(root, commit, paths):
    raw = git(root, 'archive', commit, *paths)
    with tarfile.open(fileobj=io.BytesIO(raw)) as archive:
        return {entry.name: sha(archive.extractfile(entry).read())
                for entry in archive.getmembers() if entry.isfile() and
                (entry.name.startswith('native/') or entry.name.endswith('.py') or entry.name in paths)}


def request_template(root):
    return {
        'schema': 'cybersand.megaflora008.amd-coverage-request.v1', 'cohort': COHORT,
        'source_commit': SOURCE, 'source_tree': git(root, 'rev-parse', SOURCE + '^{tree}').decode().strip(),
        'control_commit': CONTROL, 'allocations': [1, 2, 3, 4], 'maximum_attempts': 1,
        'target_models': list(TARGET_MODELS), 'execute_every_supported_amd_host': True,
        'retain_every_supported_failure_and_unsupported_screen': True,
        'replacement_draws_allowed': False, 'original_requirement_identities_changed': False,
        'mature_population_repeated': False, 'application_runtime_rebuilt_or_published': False,
        'native_benchmark_compilation': True,
        'physical_owner_acceptance': False, 'disposition': 'Draft/HOLD',
        'ordinary': {'native_processes': 108, 'raw_intervals': 156672,
                     'sizes': [512, 1024, 2048], 'workers': [1, 4], 'repeats': 3,
                     'ticks': 128, 'sparse_ticks': 4096, 'warmup': 32, 'mature_warmup': 1024,
                     'seed': 807, 'compiler': 'g++-13', 'median_floor': 0.95,
                     'p95_ceiling': 1.10, 'p99_ceiling': 1.10,
                     'native_process_timeout_seconds': 600, 'driver_timeout_seconds': 3600},
        'source_inputs_sha256': frozen_inputs(root, SOURCE, INPUT_PATHS),
        'control_native_inputs_sha256': frozen_inputs(root, CONTROL, NATIVE_PATHS),
        'apparatus_inputs_sha256': {name: sha((root / name).read_bytes())
                                   for name in (SELF, TEST, WORKFLOW)},
    }


def validate_request(value, expected):
    need(json.dumps(value, sort_keys=True) == json.dumps(expected, sort_keys=True),
         'closed prospective request or original inputs changed')


def context(environment, head):
    need(environment.get('GITHUB_REPOSITORY') == 'techrote/cybersand' and
         environment.get('GITHUB_REF') == 'refs/heads/' + BRANCH and
         environment.get('GITHUB_EVENT_NAME') == 'push' and
         environment.get('GITHUB_WORKFLOW_REF') == 'techrote/cybersand/' + WORKFLOW + '@refs/heads/' + BRANCH,
         'wrong prospective hosted workflow route')
    need(environment.get('GITHUB_SHA') == head and len(head) == 40 and
         all(character in '0123456789abcdef' for character in head),
         'actual apparatus HEAD must equal GITHUB_SHA; frozen source is separate')
    need(environment.get('GITHUB_RUN_ATTEMPT') == '1', 'reruns and replacement draws are forbidden')
    run = environment.get('GITHUB_RUN_ID', '')
    need(run.isdecimal() and int(run) > 0, 'actual hosted run identity is required')
    return {'apparatus_commit': head, 'run_id': int(run), 'run_attempt': 1,
            'workflow': WORKFLOW, 'cohort': COHORT}


def supported(hardware):
    count, affinity = hardware.get('logical_cpus'), hardware.get('affinity')
    return (isinstance(hardware.get('cpu_model'), str) and hardware['cpu_model'].startswith('AMD ') and
            hardware.get('machine') == 'x86_64' and type(count) is int and count >= 4 and
            isinstance(affinity, list) and len(affinity) >= 4 and len(set(affinity)) == len(affinity) and
            all(type(value) is int and value >= 0 for value in affinity))


def authenticate(root, frozen, environment):
    root, frozen = root.resolve(), frozen.resolve()
    need(root != frozen and not frozen.is_relative_to(root), 'separate frozen source checkout is required')
    actual = context(environment, git(root, 'rev-parse', 'HEAD').decode().strip())
    need(git(frozen, 'rev-parse', 'HEAD').decode().strip() == SOURCE, 'frozen checkout is another source')
    for directory in (root, frozen):
        need(not git(directory, 'status', '--porcelain', '--untracked-files=no').strip(), 'tracked checkout changed')
    request = read(root / REQUEST)
    validate_request(request, request_template(root))
    for name in (REQUEST, SELF, TEST, WORKFLOW):
        need((root / name).read_bytes() == git(root, 'show', 'HEAD:' + name), 'uncommitted apparatus input: ' + name)
    for name, expected in request['source_inputs_sha256'].items():
        path = frozen / name
        need(path.is_file() and not path.is_symlink() and sha(path.read_bytes()) == expected,
             'frozen native/driver input changed: ' + name)
    for directory in INPUT_PATHS:
        path = frozen / directory
        if path.is_dir():
            need(not list(path.rglob('*.pyc')), 'frozen Python bytecode was not part of registration')
    actual.update(source_commit=SOURCE, source_tree=request['source_tree'], control_commit=CONTROL,
                  request_sha256=sha((root / REQUEST).read_bytes()),
                  source_inputs_sha256=request['source_inputs_sha256'],
                  control_native_inputs_sha256=request['control_native_inputs_sha256'],
                  apparatus_inputs_sha256=request['apparatus_inputs_sha256'],
                  application_runtime_rebuilt_or_published=False, physical_owner_acceptance=False)
    return actual


def original(frozen):
    sys.path.insert(0, str(frozen / 'tools/material_convergence'))
    module = importlib.import_module('amd_renewal')
    need(module.ROOT.resolve() == frozen.resolve() and module.compare.ROOT.resolve() == frozen.resolve() and
         module.timing.ROOT.resolve() == frozen.resolve() and module.BASELINE == CONTROL,
         'original helper resolved outside the frozen source')
    return module


def screen(identity, hardware, allocation):
    need(type(allocation) is int and allocation in (1, 2, 3, 4), 'allocation outside the single bounded cohort')
    return {'schema': 'cybersand.megaflora008.amd-coverage-host.v1', **identity,
            'allocation': allocation, 'hardware': hardware, 'supported_host': supported(hardware),
            'target_model': hardware.get('cpu_model') in TARGET_MODELS,
            'unsupported_screen_is_measurement_pass': False}


def status_reduction(frozen, ordinary, output, process):
    command = [sys.executable, '-B', str(frozen / 'tools/material_renaissance_002/performance_status.py'),
               '--source-sha', SOURCE, '--job-result', 'success' if process.get('returncode') == 0 else 'failure',
               '--performance', str(ordinary), '--output', str(output)]
    result = subprocess.run(command, cwd=frozen, capture_output=True, text=True, timeout=180)
    need(result.returncode == 0, 'unchanged registered raw-interval reducer failed: ' + result.stderr)
    return read(output)


def ordinary_custody(directory, identity, module):
    inputs, builds = read(directory / 'source-inputs.json'), read(directory / 'native-builds.json')
    expected = {'control': identity['control_native_inputs_sha256'],
                'candidate': {name: value for name, value in identity['source_inputs_sha256'].items()
                              if name.startswith(('native/include/', 'native/src/'))}}
    need(inputs['apparatus_sha256'] == identity['source_inputs_sha256']['native/bench/material_renaissance.cpp'],
         'ordinary native benchmark apparatus differs')
    for role, commit in (('control', CONTROL), ('candidate', SOURCE)):
        need(inputs[role]['commit'] == commit and inputs[role]['dirty'] is False and
             inputs[role]['inputs'] == expected[role] == module.compare.native_inputs(directory / 'sources' / role),
             'native source snapshot differs: ' + role)
        build = builds[role]
        need(build['source'] == inputs[role] and build['process']['returncode'] == 0 and
             build['binary_sha256'] == sha((directory / ('material-' + role)).read_bytes()) and
             build['process']['log_sha256'] == sha((directory / (role + '-build.log')).read_bytes()),
             'actual native build/binary custody differs: ' + role)
    report = read(directory / 'performance.json')
    need(report['hardware']['cpu_model'] == identity['hardware']['cpu_model'] and
         report['hardware']['logical_cpus'] == identity['hardware']['logical_cpus'], 'ordinary execution host differs')
    for role, executable in (('baseline', 'control'), ('candidate', 'candidate')):
        need(report['executables'][role]['sha256'] == builds[executable]['binary_sha256'], 'executed binary differs')
    raw = [json.loads(line) for line in (directory / 'performance.runs.jsonl').read_text().splitlines() if line]
    need(len(raw) == 108 and sum(len(row['tick_ms']) for row in raw) == 156672,
         'original complete 108-process population differs')
    return {'native_processes': len(raw), 'raw_intervals': sum(len(row['tick_ms']) for row in raw),
            'source_inputs_sha256': sha((directory / 'source-inputs.json').read_bytes()),
            'native_builds_sha256': sha((directory / 'native-builds.json').read_bytes()),
            'report_sha256': sha((directory / 'performance.json').read_bytes()),
            'raw_rows_sha256': sha((directory / 'performance.runs.jsonl').read_bytes())}


def outcome(process, registered):
    return ('passed' if process.get('returncode') == 0 and not process.get('timed_out', False) and
            registered.get('registered_performance_eligible') is True else 'failed')


def cohort_status(rows):
    need(len(rows) == 4 and {row['allocation'] for row in rows} == {1, 2, 3, 4}, 'all four actual allocations are required')
    for row in rows:
        need(row['supported_host'] is supported(row['hardware']), 'host support cannot be relabelled')
        need(row['status'] in (('passed', 'failed') if row['supported_host'] else ('unsupported-host-screen-only',)),
             'unsupported host cannot receive measurement credit')
    coverage = {model: [row['allocation'] for row in rows if row['supported_host'] and
                       row['hardware']['cpu_model'] == model] for model in TARGET_MODELS}
    failures = [row['allocation'] for row in rows if row['status'] == 'failed']
    status = 'failed' if failures else ('passed' if all(coverage.values()) else 'incomplete-model-coverage')
    return {'status': status, 'supported_failures': failures, 'model_allocations': coverage,
            'all_supported_outcomes_retained': True, 'missing_models': [m for m, a in coverage.items() if not a],
            'historical_failures_replaced': False, 'original_requirement_identities_changed': False}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('command', choices=('register', 'screen', 'execute', 'collect'))
    parser.add_argument('--source-root', required=True, type=Path)
    parser.add_argument('--output', required=True, type=Path)
    parser.add_argument('--allocation', type=int)
    parser.add_argument('--input', type=Path)
    args = parser.parse_args()
    frozen, output = args.source_root.resolve(), args.output.resolve()
    need(not output.is_relative_to(frozen), 'evidence must remain outside immutable source')
    identity = authenticate(ROOT, frozen, os.environ)
    if args.command == 'register':
        write(output / 'registration.json', identity)
        return 0
    module = original(frozen)
    if args.command == 'screen':
        need(not output.exists(), 'a fresh host-screen directory is required')
        value = screen(identity, module.timing.cpu(), args.allocation)
        write(output / 'host-screen.json', value)
        with open(os.environ['GITHUB_OUTPUT'], 'a') as stream:
            stream.write('supported=' + str(value['supported_host']).lower() + '\n')
        return 0
    if args.command == 'collect':
        need(args.input is not None, 'actual four-allocation artifacts are required')
        rows = []
        for path in sorted(args.input.resolve().glob('*/host-screen.json')):
            saved = read(path)
            need(all(saved.get(k) == v for k, v in identity.items()), 'allocation belongs to another source/apparatus/run')
            need(path.parent.name == ('megaflora-008-amd-coverage-allocation-' + str(saved['allocation']) + '-' +
                 identity['apparatus_commit'] + '-' + str(identity['run_id']) + '-1'), 'artifact allocation identity differs')
            row = {'allocation': saved['allocation'], 'hardware': saved['hardware'],
                   'supported_host': saved['supported_host'], 'host_screen_sha256': sha(path.read_bytes())}
            if saved['supported_host']:
                receipt = read(path.parent / 'execution.json')
                need(receipt['host_screen_sha256'] == row['host_screen_sha256'], 'execution host receipt differs')
                row['status'] = 'failed'
                if receipt['status'] == 'passed':
                    custody = ordinary_custody(path.parent / 'ordinary', saved, module)
                    need(custody == receipt['ordinary_custody'], 'actual retained ordinary bytes differ')
                    reduced = status_reduction(frozen, path.parent / 'ordinary',
                        output / ('allocation-' + str(saved['allocation']) + '-registered-status.json'), receipt['process'])
                    row['status'] = outcome(receipt['process'], reduced)
            else:
                need(not (path.parent / 'execution.json').exists(), 'unsupported host has a native execution receipt')
                row['status'] = 'unsupported-host-screen-only'
            rows.append(row)
        result = {**identity, **cohort_status(rows), 'allocations': rows}
        write(output / 'cohort.json', result)
        print(json.dumps({k: result[k] for k in ('status', 'supported_failures', 'missing_models')}))
        return 0 if result['status'] == 'passed' else (1 if result['status'] == 'failed' else 2)
    saved = read(output / 'host-screen.json')
    need(saved == screen(identity, module.timing.cpu(), args.allocation) and saved['supported_host'],
         'host/source changed or allocation is unsupported')
    need(not (output / 'execution.json').exists() and not (output / 'ordinary').exists(), 'execution cannot be repeated')
    result = {'schema': 'cybersand.megaflora008.amd-coverage-execution.v1', **identity,
              'host_screen_sha256': sha((output / 'host-screen.json').read_bytes()), 'status': 'failed'}
    try:
        compiler = shutil.which('g++-13')
        need(compiler is not None, 'registered GCC13 compiler is absent')
        result['process'] = module.ordinary(SOURCE, output / 'ordinary', compiler)
        reduced = status_reduction(frozen, output / 'ordinary', output / 'registered-status.json', result['process'])
        result['registered_status_sha256'] = sha((output / 'registered-status.json').read_bytes())
        result['registered_performance_eligible'] = reduced['registered_performance_eligible']
        result['ordinary_custody'] = ordinary_custody(output / 'ordinary', saved, module)
        need(identity == authenticate(ROOT, frozen, os.environ) and saved['hardware'] == module.timing.cpu(),
             'immutable source or host changed during measurement')
        result['status'] = outcome(result['process'], reduced)
    except Exception as error:
        result['error'] = str(error)
    write(output / 'execution.json', result)
    print(json.dumps({'status': result['status'], 'allocation': args.allocation, 'source_commit': SOURCE}))
    return 0 if result['status'] == 'passed' else 1


if __name__ == '__main__':
    raise SystemExit(main())
