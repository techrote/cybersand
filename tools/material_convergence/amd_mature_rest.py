#!/usr/bin/env python3
"""Bounded AMD-family renewal of one original final-source botanical population."""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tools/megaflora_performance'))
import timing

SOURCE = '58186571629d0eba0cd9616b14b04b60921c77a5'
CONTROL = '867b31fcb3bee9a7b092e74641e30053fe1bb27a'
PROTOCOL = 'MATERIAL-CLOSURE-003-AMD-MATURE-REST-001'
CASE = 'botanical-rested-cut-recovery-2048x1024'
MAXIMUM = 4
PLAN = 'tools/material_convergence/amd_mature_rest_plan.json'
REQUEST = 'tools/material_convergence/amd_mature_rest_request.json'
WORKFLOW = '.github/workflows/material-amd-mature-rest.yml'
PREFIX = 'docs/audits/material-renaissance-admission-closure-003/performance/amd-mature-rest/'
RETAINED = ('tools/megaflora_performance/compare.py', 'tools/megaflora_performance/timing.py',
            'native/bench/megaflora_scale.cpp')


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def require(condition, message):
    if not condition:
        raise ValueError('AMD mature-rest renewal: ' + message)


def git(*args):
    return subprocess.check_output(['git', *args], cwd=ROOT, text=True).strip()


def git_bytes(ref, path):
    return subprocess.check_output(['git', 'show', ref + ':' + path], cwd=ROOT)


def expected_plan():
    return {'schema': 'cybersand.material-closure-003.amd-mature-rest.plan.v1',
            'protocol': PROTOCOL, 'candidate_source': SOURCE, 'botanical_control': CONTROL,
            'case': CASE, 'workers': [1, 2, 4, 6], 'abba_blocks': 1, 'native_processes': 16,
            'planned_ticks': 49152, 'cut_before_tick': 32768, 'native_budget_seconds': 600,
            'native_process_watchdog_seconds': 1800, 'job_watchdog_minutes': 210,
            'captures': True, 'compiler': 'g++-13', 'runner': 'ubuntu-24.04',
            'maximum_allocations': MAXIMUM, 'run_attempt': 1,
            'eligibility': 'AMD-family x86_64, at least four logical CPUs and four affinity CPUs',
            'selection': 'Stop after the first eligible host regardless of benchmark outcome, or allocation four.',
            'unsupported_hosts': 'Retain every original receipt; do not execute a timing sample.',
            'ordinary_tail_requirement_claimed': False, 'original_gate_or_budget_changed': False,
            'retained_inputs': {p: sha(git_bytes(SOURCE, p)) for p in RETAINED}}


def classify(hardware, allocation):
    cpu = hardware.get('cpu_model')
    logical = hardware.get('logical_cpus')
    affinity = hardware.get('affinity')
    supported = (isinstance(cpu, str) and cpu.startswith('AMD ') and
                 hardware.get('machine') == 'x86_64' and type(logical) is int and logical >= 4 and
                 isinstance(affinity, list) and len(affinity) >= 4 and
                 all(type(x) is int and x >= 0 for x in affinity) and len(set(affinity)) == len(affinity))
    return {'supported_host': supported, 'status': 'supported-host' if supported else 'unsupported-host',
            'stop_after_this_allocation': supported or allocation == MAXIMUM}


def validate_request(value, root, plan_sha):
    require(isinstance(value, dict) and set(value) == {'schema', 'protocol', 'allocation', 'prior_receipts'},
            'exact request fields required')
    require(value['schema'] == 'cybersand.material-closure-003.amd-mature-rest.request.v1' and
            value['protocol'] == PROTOCOL, 'unknown protocol')
    allocation = value['allocation']
    require(type(allocation) is int and 1 <= allocation <= MAXIMUM, 'four-allocation cap exceeded')
    prior = value['prior_receipts']
    require(isinstance(prior, list) and len(prior) == allocation - 1, 'every earlier original receipt is required')
    seen_runs, seen_sources = set(), set()
    for index, item in enumerate(prior, 1):
        name = PREFIX + f'allocation-{index:02d}.json'
        require(isinstance(item, dict) and set(item) == {'path', 'sha256'} and item['path'] == name and
                re.fullmatch(r'[0-9a-f]{64}', str(item['sha256'])) is not None, 'invalid prior receipt path or digest')
        path = root / name
        require(path.is_file() and not path.is_symlink(), 'prior receipt is not a retained regular file')
        raw = path.read_bytes()
        require(sha(raw) == item['sha256'], 'prior raw receipt identity changed')
        previous = json.loads(raw)
        require(previous.get('schema') == 'cybersand.material-closure-003.amd-mature-rest.receipt.v1' and
                previous.get('protocol') == PROTOCOL and previous.get('allocation') == index and
                previous.get('maximum_allocations') == MAXIMUM and previous.get('plan_sha256') == plan_sha and
                previous.get('candidate_source') == SOURCE and previous.get('botanical_control') == CONTROL,
                'prior receipt belongs to a different plan, source or population')
        require(isinstance(previous.get('hardware'), dict) and
                isinstance(previous['hardware'].get('cpu_model'), str) and previous['hardware']['cpu_model'],
                'prior actual processor identity is absent')
        classification = classify(previous.get('hardware', {}), index)
        require(classification == {k: previous.get(k) for k in classification} and
                classification['supported_host'] is False and classification['stop_after_this_allocation'] is False,
                'stop after the first eligible host or final allocation')
        require(type(previous.get('run_id')) is int and previous['run_id'] > 0 and
                previous.get('run_attempt') == 1 and type(previous.get('run_attempt')) is int and
                re.fullmatch(r'[0-9a-f]{40}', previous.get('execution_source', '')) is not None,
                'prior receipt lacks original hosted execution identity')
        require(previous['run_id'] not in seen_runs and previous['execution_source'] not in seen_sources,
                'one hosted allocation cannot be counted twice')
        seen_runs.add(previous['run_id'])
        seen_sources.add(previous['execution_source'])
    return allocation


def receipt(request):
    require(request.resolve() == (ROOT / REQUEST).resolve() and not request.is_symlink(), 'request path changed')
    head = git('rev-parse', 'HEAD')
    require(head == os.environ.get('GITHUB_SHA'), 'observer is not the exact hosted checkout')
    run, attempt = os.environ.get('GITHUB_RUN_ID', ''), os.environ.get('GITHUB_RUN_ATTEMPT', '')
    require(run.isdecimal() and int(run) > 0 and attempt == '1', 'only original hosted attempts are authorized')
    names = (*RETAINED, PLAN, REQUEST, WORKFLOW, 'tools/material_convergence/amd_mature_rest.py',
             'tools/material_convergence/test_amd_mature_rest.py')
    inputs = {}
    for name in names:
        raw = (ROOT / name).read_bytes()
        require(raw == git_bytes(head, name), 'execution input differs from checkout: ' + name)
        if name in RETAINED:
            require(raw == git_bytes(SOURCE, name), 'original apparatus/controller changed: ' + name)
        inputs[name] = sha(raw)
    plan_raw = (ROOT / PLAN).read_bytes()
    require(json.loads(plan_raw) == expected_plan(), 'preregistered sources, workloads or bounds changed')
    allocation = validate_request(json.loads(request.read_bytes()), ROOT, sha(plan_raw))
    subprocess.run(['git', 'merge-base', '--is-ancestor', SOURCE, 'HEAD'], cwd=ROOT, check=True)
    subprocess.run(['git', 'diff', '--exit-code', SOURCE, '--', 'native/include', 'native/src'], cwd=ROOT, check=True)
    hardware = timing.cpu()
    return {'schema': 'cybersand.material-closure-003.amd-mature-rest.receipt.v1',
            'protocol': PROTOCOL, 'candidate_source': SOURCE, 'botanical_control': CONTROL,
            'allocation': allocation, 'maximum_allocations': MAXIMUM, 'hardware': hardware,
            'execution_source': head, 'execution_tree': git('rev-parse', 'HEAD^{tree}'),
            'run_id': int(run), 'run_attempt': int(attempt), 'job': os.environ.get('GITHUB_JOB'),
            'plan_sha256': sha(plan_raw), 'request_sha256': sha(request.read_bytes()),
            'execution_inputs': inputs, 'original_gate_or_budget_changed': False,
            'ordinary_tail_requirement_claimed': False, 'physical_owner_acceptance': False,
            **classify(hardware, allocation)}


def execute_original(screen, request, output):
    saved = json.loads(screen.read_text())
    require(saved == receipt(request) and saved['supported_host'], 'screen identity/hardware changed or unsupported')
    require(not output.exists(), 'native evidence output must be new')
    command = [sys.executable, str(ROOT / 'tools/megaflora_performance/timing.py'),
               '--control-ref', CONTROL, '--candidate-ref', SOURCE, '--compiler', 'g++-13',
               '--case', CASE, '--workers', '1', '2', '4', '6', '--blocks', '1', '--captures',
               '--output', str(output)]
    binding = {'command': command, 'source': SOURCE, 'control': CONTROL,
               'host_screen_sha256': sha(screen.read_bytes()), 'status': 'running',
               'ordinary_tail_requirement_claimed': False, 'physical_owner_acceptance': False}
    destination = output.parent / 'execution-result.json'
    destination.write_text(json.dumps(binding, indent=2) + '\n')
    started = time.monotonic()
    process = subprocess.run(command, cwd=ROOT)
    binding.update(returncode=process.returncode, wall_seconds=time.monotonic() - started,
                   status='original-population-failed')
    try:
        report_path = output / 'report.json'
        require(process.returncode != 0 or report_path.is_file(), 'successful producer omitted its original report')
        if report_path.is_file():
            report = json.loads(report_path.read_text())
            binding['report_sha256'] = sha(report_path.read_bytes())
            require(report['source_inputs']['candidate']['commit'] == SOURCE and
                    report['source_inputs']['control']['commit'] == CONTROL and report['hardware'] == saved['hardware'] and
                    report['cases'] == [CASE] and report['workers'] == [1, 2, 4, 6] and
                    report['abba_blocks'] == 1 and report['native_budget_seconds'] == 600,
                    'executed source, hardware or original population changed')
            if process.returncode == 0:
                require(report['status'] == 'passed' and len(report['groups']) == 4, 'complete original matrix missing')
                for group in report['groups']:
                    require(group['qualified_comparison'] and [(r['sequence'], r['role']) for r in group['runs']] ==
                            list(enumerate(('control', 'candidate', 'candidate', 'control'))), 'ABBA population changed')
                    for run in group['runs']:
                        result = run['result']
                        require(result['complete'] and run['process']['returncode'] == 0 and
                                run['process']['timeout_seconds'] == 1800 and result['summary']['planned_ticks'] == 49152 and
                                result['summary']['completed_ticks'] == 49152 and result['damage']['cut_tick'] == 32768 and
                                result['rest_nonwrap']['ticks'] > 0, 'original complete growth/rest/cut window changed')
                binding['status'] = 'completed-original-population'
    except Exception as error:
        binding.update(status='original-report-validation-failed', error=str(error))
        raise
    finally:
        destination.write_text(json.dumps(binding, indent=2) + '\n')
    return process.returncode


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--request', type=Path, required=True)
    parser.add_argument('--screen', type=Path, required=True)
    parser.add_argument('--execute', action='store_true')
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    if args.execute:
        require(args.output is not None, 'execution output required')
        raise SystemExit(execute_original(args.screen, args.request, args.output))
    result = receipt(args.request)
    args.screen.parent.mkdir(parents=True, exist_ok=True)
    with args.screen.open('x', encoding='utf-8') as stream:
        json.dump(result, stream, indent=2)
        stream.write('\n')
    with Path(os.environ['GITHUB_OUTPUT']).open('a') as stream:
        stream.write('supported=' + str(result['supported_host']).lower() + '\n')
    print(json.dumps(result))


if __name__ == '__main__':
    main()
