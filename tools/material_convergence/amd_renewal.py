#!/usr/bin/env python3
"""Run a registered four-host AMD cohort without choosing favourable timings."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tools/megaflora_performance'))
import compare
import timing

BASELINE = '2e8d81dd9510657e537e52a6e9e493e9576bf89c'
BOTANICAL = '867b31fcb3bee9a7b092e74641e30053fe1bb27a'
CASE = 'botanical-rested-cut-recovery-2048x1024'
APPARATUS = Path('native/bench/material_renaissance.cpp')


def require(condition, message):
    if not condition:
        raise ValueError('AMD renewal: ' + message)


def screen(source, allocation):
    require(type(allocation) is int and 1 <= allocation <= 4, 'four-host cohort exceeded')
    require(compare.git('rev-parse', 'HEAD') == source == os.environ.get('GITHUB_SHA'),
            'execution must use the exact frozen workflow source')
    require(not compare.git('status', '--porcelain', '--untracked-files=no'), 'tracked source changed')
    run, attempt = os.environ.get('GITHUB_RUN_ID', ''), os.environ.get('GITHUB_RUN_ATTEMPT', '')
    require(run.isdecimal() and int(run) > 0 and attempt.isdecimal() and int(attempt) > 0,
            'hosted run and attempt identity required')
    hardware = timing.cpu()
    model, logical, affinity = (hardware.get(key) for key in ('cpu_model', 'logical_cpus', 'affinity'))
    supported = (isinstance(model, str) and model.startswith('AMD ') and
                 hardware.get('machine') == 'x86_64' and type(logical) is int and logical >= 4 and
                 isinstance(affinity, list) and len(affinity) >= 4)
    return {'schema': 'cybersand.material-closure-004.amd-host.v1', 'source_commit': source,
            'source_tree': compare.git('rev-parse', source + '^{tree}'),
            'run_id': int(run), 'run_attempt': int(attempt), 'allocation': allocation,
            'job': os.environ.get('GITHUB_JOB'), 'hardware': hardware, 'supported_host': supported,
            'original_contracts_changed': False, 'physical_owner_acceptance': False,
            'cohort': {'allocations': [1, 2, 3, 4], 'selection': 'All supported hosts execute; retain every outcome.',
                       'ordinary_repeats': 3, 'mature_abba_blocks': 1,
                       'unsupported_hosts_are_amd_passes': False}}


def ordinary(source, directory, compiler):
    directory.mkdir(parents=True)
    compiler_process = compare.execute([compiler, '--version'], directory / 'compiler-version.log', ROOT)
    require(compiler_process['returncode'] == 0, 'actual compiler identity could not be observed')
    compiler_identity = (directory / 'compiler-version.log').read_text()
    require('13.' in compiler_identity.splitlines()[0], 'the registered GCC 13 compiler changed')
    sources = compare.stage_sources(directory, BASELINE, ROOT, ROOT / APPARATUS,
                                    candidate_ref=source, apparatus_path=APPARATUS)
    binaries, builds = {}, {}
    for role in ('control', 'candidate'):
        stage = directory / 'sources' / role
        binary = directory / ('material-' + role)
        command = [compiler, '-std=c++20', '-O2', '-pthread', '-I', str(stage / 'native/include')]
        command += [str(stage / 'native/src' / (name + '.cpp')) for name in compare.CORE]
        command += [str(stage / APPARATUS), '-o', str(binary)]
        process = compare.execute(command, directory / (role + '-build.log'), ROOT, timeout=1800)
        builds[role] = {'source': sources[role], 'command': command, 'process': process,
                        'compiler': compiler_identity, 'compiler_process': compiler_process,
                        'compiler_binary_sha256': compare.digest(Path(compiler)),
                        'binary_sha256': compare.digest(binary) if binary.is_file() else None}
        compare.write(directory / 'native-builds.json', builds)
        require(process['returncode'] == 0 and compare.native_inputs(stage) == sources[role]['inputs'],
                'native compilation failed or source snapshot changed: ' + role)
        binaries[role] = binary
    command = [sys.executable, str(ROOT / 'tools/material_renaissance/benchmark.py'),
               '--baseline', str(binaries['control']), '--candidate', str(binaries['candidate']),
               '--candidate-source', source, '--compiler-description',
               'g++-13 -std=c++20 -O2 -pthread; identical original apparatus and source-bound native snapshots',
               '--output', str(directory / 'performance.json'), '--sizes', '512', '1024', '2048',
               '--workers', '1', '4', '--repeats', '3', '--ticks', '128', '--warmup', '32',
               '--mature-warmup', '1024', '--enforce']
    process = compare.execute(command, directory / 'execution.log', ROOT, timeout=3600)
    return process


def execute(source, allocation, directory):
    saved = json.loads((directory / 'host-screen.json').read_text())
    require(saved == screen(source, allocation) and saved['supported_host'],
            'host/source changed or actual host is unsupported')
    require(not (directory / 'execution.json').exists(), 'prior execution cannot be overwritten')
    compiler = shutil.which('g++-13')
    require(compiler is not None, 'the registered GCC 13 compiler is absent')
    result = {'schema': 'cybersand.material-closure-004.amd-execution.v1', 'source_commit': source,
              'host_screen_sha256': compare.digest(directory / 'host-screen.json'),
              'status': 'running', 'processes': {}, 'original_contracts_changed': False}
    compare.write(directory / 'execution.json', result)
    try:
        result['processes']['ordinary'] = ordinary(source, directory / 'ordinary', compiler)
        compare.write(directory / 'execution.json', result)
        command = [sys.executable, str(ROOT / 'tools/megaflora_performance/timing.py'),
                   '--control-ref', BOTANICAL, '--candidate-ref', source, '--compiler', compiler,
                   '--case', CASE, '--workers', '1', '2', '4', '6', '--blocks', '1', '--captures',
                   '--output', str(directory / 'mature')]
        result['processes']['mature'] = compare.execute(command, directory / 'mature.log', ROOT, timeout=10800)
        complete = all(row['returncode'] == 0 and not row.get('timed_out', False)
                       for row in result['processes'].values())
        import publication
        status = publication.performance_status.evaluate(source, directory / 'ordinary',
            'success' if result['processes']['ordinary']['returncode'] == 0 else 'failure')
        result['ordinary_disposition'] = status['registered_performance_status']['disposition']
        result['ordinary_thresholds_passed'] = status['registered_performance_eligible']
        result['status'] = 'completed' if complete and status['registered_performance_eligible'] else 'failed'
    except Exception as error:
        result.update(status='failed', error=str(error))
        raise
    finally:
        compare.write(directory / 'execution.json', result)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('command', choices=('screen', 'execute'))
    parser.add_argument('--source-sha', required=True)
    parser.add_argument('--allocation', required=True, type=int, choices=range(1, 5))
    parser.add_argument('--output', required=True, type=Path)
    args = parser.parse_args()
    directory = args.output.resolve()
    if args.command == 'screen':
        require(not directory.exists(), 'new host screen required')
        result = screen(args.source_sha, args.allocation)
        compare.write(directory / 'host-screen.json', result)
        with open(os.environ['GITHUB_OUTPUT'], 'a') as output:
            output.write('supported=' + str(result['supported_host']).lower() + '\n')
    else:
        result = execute(args.source_sha, args.allocation, directory)
    print(json.dumps(result, sort_keys=True))
    if args.command == 'execute' and result['status'] != 'completed':
        raise SystemExit(1)


if __name__ == '__main__':
    main()
