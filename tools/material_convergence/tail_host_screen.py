#!/usr/bin/env python3
"""Bounded hardware selection for the original, unresolved AMD tail population."""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess

import admission_tail as timing

ROOT = Path(__file__).resolve().parents[2]
PLAN_PATH = ROOT / 'tools/material_convergence/tail_host_screen_plan.json'
PROTOCOL = 'MATERIAL-CLOSURE-003-ORIGINAL-AMD-SCREEN-001'
TARGET = 'AMD EPYC 7763 64-Core Processor'
CANDIDATE = 'c6ec40d9608d5dcac75b21d959b0288a495e746f'
MAXIMUM = 4
PREFIX = 'docs/audits/material-renaissance-admission-closure-003/performance/host-screen/'


def sha(raw: bytes) -> str:
    return hashlib.sha256(raw).hexdigest()


def validate_timing_request(raw: bytes) -> str:
    source = timing.validate_request(json.loads(raw))
    if source != CANDIDATE:
        raise ValueError('The timed candidate differs from the screened source')
    return source


def read_request(value: object, root: Path, plan_sha256: str) -> int:
    if not isinstance(value, dict) or set(value) != {'schema', 'protocol', 'allocation', 'prior_receipts'}:
        raise ValueError('Exact preregistered request fields are required')
    if value['schema'] != 'cybersand.material-tail-host-screen.request.v1' or value['protocol'] != PROTOCOL:
        raise ValueError('Unknown host-screen protocol')
    allocation = value['allocation']
    if type(allocation) is not int or not 1 <= allocation <= MAXIMUM:
        raise ValueError('Only four sequential allocations are authorized')
    prior = value['prior_receipts']
    if not isinstance(prior, list) or len(prior) != allocation - 1:
        raise ValueError('Every preceding allocation receipt is required')
    for index, item in enumerate(prior, 1):
        expected = PREFIX + f'allocation-{index:02d}.json'
        if (not isinstance(item, dict) or set(item) != {'path', 'sha256'} or item['path'] != expected or
                not isinstance(item['sha256'], str) or not re.fullmatch(r'[0-9a-f]{64}', item['sha256'])):
            raise ValueError('Prior receipt identity or fixed path is invalid')
        path = root / expected
        if path.is_symlink() or not path.is_file():
            raise ValueError('Prior receipt must be one retained regular file')
        raw = path.read_bytes()
        if sha(raw) != item['sha256']:
            raise ValueError('Prior original receipt bytes changed')
        previous = json.loads(raw)
        if (previous.get('protocol') != PROTOCOL or previous.get('allocation') != index or
                previous.get('plan_sha256') != plan_sha256 or previous.get('candidate_source') != CANDIDATE or
                previous.get('target_cpu_model') != TARGET or previous.get('maximum_allocations') != MAXIMUM):
            raise ValueError('Prior receipt belongs to another source, plan or allocation')
        if (previous.get('status') != 'unsupported-host' or previous.get('supported_host') is not False or
                previous.get('cpu_model') == TARGET or previous.get('stop_after_this_allocation') is not False):
            raise ValueError('The protocol stops after the first supported host or final allocation')
        if (not isinstance(previous.get('cpu_model'), str) or not previous['cpu_model'] or
                type(previous.get('run_id')) is not int or previous['run_id'] <= 0 or
                type(previous.get('run_attempt')) is not int or previous['run_attempt'] <= 0 or
                not re.fullmatch(r'[0-9a-f]{40}', previous.get('execution_source', ''))):
            raise ValueError('Prior allocation has no complete hosted execution identity')
    return allocation


def classify(cpu_model: str, allocation: int) -> dict:
    supported = cpu_model == TARGET
    return {'cpu_model': cpu_model, 'supported_host': supported,
            'status': 'supported-host' if supported else 'unsupported-host',
            'stop_after_this_allocation': supported or allocation == MAXIMUM,
            'admission_requirement_closed': False, 'physical_owner_acceptance': False}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--request', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    plan_raw = PLAN_PATH.read_bytes()
    plan = json.loads(plan_raw)
    expected = {'schema': 'cybersand.material-tail-host-screen.plan.v1', 'protocol': PROTOCOL,
                'target_cpu_model': TARGET, 'maximum_allocations': MAXIMUM,
                'candidate_source': CANDIDATE, 'registered_control': timing.LEGACY,
                'frozen_material': timing.FROZEN, 'cases': [list(x) for x in timing.CASES],
                'repeats': timing.REPEATS, 'seed': 807, 'warmup_ticks': 32, 'measured_ticks': 128,
                'runner': 'ubuntu-24.04', 'compiler': 'g++-13',
                'selection': 'First exact CPU-model match only; stop regardless of its timing outcome.',
                'nonmatching_outcomes': 'Retain every unsupported allocation; do not execute timing.',
                'timing_driver_sha256': sha((ROOT / 'tools/material_convergence/admission_tail.py').read_bytes()),
                'registered_reducer_sha256': sha((ROOT / 'tools/material_renaissance/benchmark.py').read_bytes())}
    if plan != expected:
        raise ValueError('Preregistered source, apparatus or bounded population changed')
    request = json.loads(args.request.read_text())
    allocation = read_request(request, ROOT, sha(plan_raw))
    timing_request = (ROOT / 'tools/material_convergence/admission_tail_request.json').read_bytes()
    validate_timing_request(timing_request)
    head = timing.git('rev-parse', 'HEAD')
    if head != os.environ.get('GITHUB_SHA'):
        raise ValueError('Host screen requires the exact hosted execution checkout')
    run_id, attempt = os.environ.get('GITHUB_RUN_ID', ''), os.environ.get('GITHUB_RUN_ATTEMPT', '')
    if not run_id.isdecimal() or not attempt.isdecimal() or int(run_id) <= 0 or int(attempt) != 1:
        raise ValueError('Each allocation permits only its original hosted run attempt')
    subprocess.run(['git', 'merge-base', '--is-ancestor', CANDIDATE, 'HEAD'], cwd=ROOT, check=True)
    subprocess.run(['git', 'diff', '--exit-code', CANDIDATE, '--', 'native/include', 'native/src'], cwd=ROOT, check=True)
    for relative in ('tools/material_convergence/admission_tail.py', 'tools/material_renaissance/benchmark.py',
                     'tools/material_convergence/admission_tail_request.json',
                     'tools/material_convergence/tail_host_screen.py', 'tools/material_convergence/tail_host_screen_plan.json'):
        if (ROOT / relative).read_bytes() != subprocess.check_output(['git', 'show', 'HEAD:' + relative], cwd=ROOT):
            raise ValueError('Execution input changed: ' + relative)
    cpu = timing.benchmark.cpu_model() or 'unavailable'
    receipt = {'schema': 'cybersand.material-tail-host-screen.receipt.v1', 'protocol': PROTOCOL,
               'allocation': allocation, 'maximum_allocations': MAXIMUM, 'target_cpu_model': TARGET,
               'candidate_source': CANDIDATE, 'execution_source': head,
               'execution_tree': timing.git('rev-parse', 'HEAD^{tree}'),
               'run_id': int(run_id), 'run_attempt': int(attempt), 'job': os.environ.get('GITHUB_JOB'),
               'plan_sha256': sha(plan_raw), 'request_sha256': sha(args.request.read_bytes()),
               'timing_request_sha256': sha(timing_request),
               'driver_sha256': sha(Path(__file__).read_bytes()),
               'logical_cpus': os.cpu_count(), 'cpu_affinity': sorted(os.sched_getaffinity(0)),
               'runner_environment': {key: os.environ.get(key) for key in ('RUNNER_OS', 'RUNNER_ARCH', 'ImageOS', 'ImageVersion')},
               **classify(cpu, allocation)}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    with args.output.open('x', encoding='utf-8') as handle:
        json.dump(receipt, handle, indent=2)
        handle.write('\n')
    with Path(os.environ['GITHUB_OUTPUT']).open('a', encoding='utf-8') as handle:
        handle.write('supported=' + str(receipt['supported_host']).lower() + '\n')
    print(json.dumps(receipt))


if __name__ == '__main__':
    main()
