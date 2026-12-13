#!/usr/bin/env python3
"""Select only the reviewed two/four-worker dependency build configurations.

This is resource admission, not build or behavioural qualification. Unknown,
restricted or non-hosted environments retain the existing two-worker setting.
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import sys

import execution_telemetry
import execution_policy

ROOT = Path(__file__).resolve().parents[2]
FOUR_WORKER_MEMORY_BYTES = 4 * 1024 ** 3


def cgroup_capacity(root: Path = Path('/sys/fs/cgroup'),
                    membership: Path = Path('/proc/self/cgroup')) -> dict:
    """Respect every observable ancestor limit in a unified cgroup hierarchy."""
    lines = membership.read_text(encoding='utf-8').splitlines()
    if len(lines) != 1 or not lines[0].startswith('0::/'):
        raise ValueError('Unified cgroup membership unavailable')
    relative = Path(lines[0][4:])
    if relative.is_absolute() or '..' in relative.parts:
        raise ValueError('Cgroup membership is outside its mounted hierarchy')
    root = root.resolve()
    controllers = (root / 'cgroup.controllers').read_text(encoding='ascii').split()
    if not {'cpu', 'memory'}.issubset(controllers):
        raise ValueError('CPU and memory cgroup controllers are not observable')
    current = (root / relative).resolve()
    if not current.is_relative_to(root) or not current.is_dir():
        raise ValueError('Current cgroup is not observable')
    cpu_limits, memory_headroom, nodes = [], [], 0
    while True:
        nodes += 1
        cpu = current / 'cpu.max'
        if cpu.exists():
            fields = cpu.read_text(encoding='ascii').split()
            if len(fields) != 2 or not fields[1].isdigit() or int(fields[1]) < 1:
                raise ValueError('Invalid cgroup CPU allowance')
            if fields[0] != 'max':
                if not fields[0].isdigit() or int(fields[0]) < 1:
                    raise ValueError('Invalid cgroup CPU quota')
                cpu_limits.append(int(fields[0]) / int(fields[1]))
        maximum = current / 'memory.max'
        if maximum.exists():
            value = maximum.read_text(encoding='ascii').strip()
            if value != 'max':
                used = (current / 'memory.current').read_text(encoding='ascii').strip()
                if not value.isdigit() or not used.isdigit():
                    raise ValueError('Invalid cgroup memory allowance')
                memory_headroom.append(max(0, int(value) - int(used)))
        if current == root:
            break
        current = current.parent
    return {'complete': True, 'observed_hierarchy_nodes': nodes,
            'cpu_quota_capacity': min(cpu_limits) if cpu_limits else None,
            'memory_headroom_bytes': min(memory_headroom) if memory_headroom else None}


def observe_host() -> dict:
    record = {'platform': sys.platform, 'runner_environment': os.environ.get('RUNNER_ENVIRONMENT'),
              'github_actions': os.environ.get('GITHUB_ACTIONS') == 'true',
              'logical_cpus': os.cpu_count(), 'affinity_cpus': None,
              'available_memory_bytes': None, 'cgroup': {'complete': False}, 'limitations': []}
    try:
        record['affinity_cpus'] = len(os.sched_getaffinity(0))
        lines = Path('/proc/meminfo').read_text(encoding='ascii').splitlines()
        matches = [re.fullmatch(r'MemAvailable:\s+(\d+)\s+kB', line) for line in lines]
        matches = [match for match in matches if match]
        if len(matches) != 1:
            raise ValueError('Unique MemAvailable observation unavailable')
        record['available_memory_bytes'] = int(matches[0][1]) * 1024
        record['cgroup'] = cgroup_capacity()
    except (AttributeError, ArithmeticError, OSError, UnicodeError, ValueError):
        record['limitations'].append('Complete CPU, memory and cgroup observation unavailable')
    return record


def select_jobs(host: dict, maximum: int) -> tuple[int, str]:
    if maximum not in (2, 4) or type(maximum) is not int:
        raise ValueError('Only reviewed two/four-worker configurations are admissible')
    if maximum == 2:
        return 2, 'four-worker-configuration-not-admitted-for-target'
    if (host.get('platform') != 'linux' or host.get('runner_environment') != 'github-hosted'
            or host.get('github_actions') is not True):
        return 2, 'outside-reviewed-hosted-linux-environment'
    cpu, affinity, memory = (host.get(name) for name in ('logical_cpus', 'affinity_cpus', 'available_memory_bytes'))
    group = host.get('cgroup', {})
    if (any(type(value) is not int or value < 1 for value in (cpu, affinity, memory))
            or not isinstance(group, dict) or group.get('complete') is not True
            or not {'cpu_quota_capacity', 'memory_headroom_bytes', 'observed_hierarchy_nodes'}.issubset(group)
            or type(group['observed_hierarchy_nodes']) is not int or group['observed_hierarchy_nodes'] < 1):
        return 2, 'resource-observation-incomplete'
    quota, headroom = group.get('cpu_quota_capacity'), group.get('memory_headroom_bytes')
    if quota is not None:
        if type(quota) not in (int, float) or not 0 < quota < float('inf'):
            return 2, 'resource-observation-incomplete'
        cpu = min(cpu, quota)
    if headroom is not None:
        if type(headroom) is not int or headroom < 0:
            return 2, 'resource-observation-incomplete'
        memory = min(memory, headroom)
    if min(cpu, affinity) < 4 or memory < FOUR_WORKER_MEMORY_BYTES:
        return 2, 'reviewed-four-worker-resource-floor-unavailable'
    return 4, 'reviewed-four-worker-resource-floor-observed'


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--target', choices=('linux', 'windows'), required=True)
    parser.add_argument('--maximum', type=int, choices=(2, 4), default=2)
    parser.add_argument('--expected-source', required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    source = execution_telemetry.source_identity(ROOT)
    if (not re.fullmatch(r'[a-f0-9]{40}', args.expected_source)
            or source.get('commit') != args.expected_source
            or os.environ.get('GITHUB_SHA') != args.expected_source
            or 'tracked_delta_sha256' not in source or source['tracked_delta_sha256'] is not None
            or not re.fullmatch(r'[a-f0-9]{40}', str(source.get('tree', '')))
            or any(not re.fullmatch(r'[1-9][0-9]*', str(source.get(key, '')))
                   for key in ('run_id', 'run_attempt'))
            or not isinstance(source.get('job'), str) or not source['job']):
        raise ValueError('Capacity observation requires the exact workflow execution source')
    clean = subprocess.run(['git', '-C', str(ROOT), 'diff', '--quiet', '--no-ext-diff', 'HEAD', '--'],
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                           timeout=execution_policy.watchdog_seconds('operation_seconds'))
    if clean.returncode != 0:
        raise ValueError('Tracked checkout is changed or its clean state is unavailable')
    host = observe_host()
    jobs, reason = select_jobs(host, args.maximum)
    record = {'schema': 'cybersand-native-build-capacity-v1', 'source': source,
              'target': args.target, 'maximum_admitted_jobs': args.maximum,
              'selected_scons_jobs': jobs, 'reason': reason, 'host': host,
              'qualification': 'not-established-by-resource-observation',
              'limitation': 'Pre-build resource snapshot is not peak-memory or future capacity assurance.'}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(record, indent=2, sort_keys=True, allow_nan=False) + '\n', encoding='utf-8')
    with Path(os.environ['GITHUB_OUTPUT']).open('a', encoding='utf-8') as output:
        output.write(f'scons_jobs={jobs}\n')
    print(json.dumps({'selected_scons_jobs': jobs, 'reason': reason}, sort_keys=True))
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
