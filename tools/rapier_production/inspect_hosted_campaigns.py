#!/usr/bin/env python3
"""Separate complete, source-bound evidence from passing physical admission.

Historical FAIL and CONTROL_INVALID results remain failures or invalid controls.
This gate only permits a hosted campaign to be described as completely executed
when its original receipts, samples and independent motion checks are intact.
"""
from __future__ import annotations
import argparse
from collections import Counter
import json
import math
import os
from pathlib import Path
import re
import statistics
import run_candidate_adversarial as admission
import run_coupled_matrix as matrix
import audit_candidate_campaigns as audit


TIMING_COLUMNS = ['mutation_us', 'bridge_physics_us', 'pack_prepare_us', 'native_tick_us',
                  'apply_results_us', 'transaction_us', 'active_batch_count', 'space_step_us',
                  'command_latency_us', 'publication_us']


def distribution(values):
    values = sorted(values)
    def percentile(fraction):
        position = (len(values) - 1) * fraction
        low = math.floor(position)
        high = min(low + 1, len(values) - 1)
        return values[low] + (values[high] - values[low]) * (position - low)
    return {'count': len(values), 'median': statistics.median(values),
            'p95': percentile(.95), 'p99': percentile(.99), 'max': max(values)}


def inspect_workload_result(result, row, stdout, stderr):
    """Recompute admission from original samples, independently of attempt claims."""
    case = row['config']
    ticks = case['steps'] + case['warmup']
    admission.require(result.get('config') == case
        and result.get('native_workers') == case['workers'], 'Workload executed a different configuration')
    admission.require(not re.search(r'^\s*(SCRIPT ERROR:|ERROR:|FATAL:)', stdout + '\n' + stderr, re.M),
        'Original workload output contains runtime diagnostics')
    lines = [line[len('RAPIER_SYNTHESIS_WORKLOAD '):] for line in stdout.splitlines()
             if line.startswith('RAPIER_SYNTHESIS_WORKLOAD ')]
    admission.require(len(lines) == 1, 'Missing or duplicate workload terminal marker')
    terminal = json.loads(lines[0])
    admission.require(terminal == {'id': case['id'], 'ok': result.get('ok'),
        'checks': result.get('checks'), 'failures': result.get('failures')}, 'Workload terminal disagrees with original result')
    samples = result.get('timings', [])
    admission.require(result.get('timing_columns') == TIMING_COLUMNS and len(samples) == case['steps']
        and all(isinstance(sample, list) and len(sample) == len(TIMING_COLUMNS)
                and all(type(value) in (int, float) and math.isfinite(value) and value >= 0 for value in sample)
                for sample in samples), 'Malformed or nonfinite workload timing samples')
    admission.require(all(sum(sample[:5]) == sample[5] for sample in samples),
        'Coupled transaction differs from its measured contiguous phases')
    observations = result.get('observations', [])
    admission.require([observation.get('tick') for observation in observations] == list(range(1, ticks + 1, 30))
        and all(len(observation.get('bodies', [])) == case['bodies'] for observation in observations)
        and len(result.get('final_bodies', [])) == case['bodies'], 'Incomplete physical observation coverage')
    if row['status'] == 'pass':
        timing = {name: distribution([sample[index] for sample in samples])
                  for index, name in enumerate(TIMING_COLUMNS) if name.endswith('_us')}
        total = sum(sample[5] for sample in samples)
        admission.require(total > 0 and row.get('timing_us') == timing
            and row.get('transaction_steps_per_second') == len(samples) * 1e6 / total,
            'Claimed throughput or latency distribution differs from original samples')
        for key in ('trace_sha256', 'setup_us', 'teardown_us', 'maximum_anchor_error_pixels'):
            admission.require(row.get(key) == result.get(key), 'Workload summary differs from original result: ' + key)


def inspect_matrix(root):
    report = admission.strict_json(root / 'summary.json')
    admission.require(report.get('schema') == 'cybersand.rapier-production.coupled-matrix.v1'
        and report.get('complete') is True and not report.get('error')
        and not any(report.get('source_drift', {}).values()), 'Incomplete or changed coupled campaign')
    rows = report['rows']
    configurations, profiles, repetitions = report['configurations'], report['profiles'], report['repetitions']
    expected = {(name, 'w%d-%s' % (profile['workers'], profile['id']), repeat)
                for name in configurations for profile in profiles for repeat in range(repetitions)}
    actual = [(row['configuration'], row['profile_key'], row['attempt']) for row in rows]
    admission.require(len(actual) == len(expected) == report['expected_processes'] and set(actual) == expected,
        'Missing or duplicate coupled process')
    checked_ticks = 0
    for row in rows:
        case = row['config']
        admission.require(re.fullmatch(r'[a-z0-9_]+', case['id'])
            and row['configuration'] in matrix.AVAILABLE_CONFIGURATIONS, 'Unexpected coupled profile identity')
        directory = root / ('block-%02d-%s' % (row['block'], row['configuration'])) / ('w%d' % case['workers']) / ('%s-r%02d' % (case['id'], row['attempt']))
        original = admission.strict_json(directory / 'attempt.json')
        admission.require(all(row.get(key) == value for key, value in original.items()), 'Coupled attempt receipt changed')
        admission.require(admission.strict_json(directory / 'config.json') == case, 'Coupled configuration changed')
        for key, name in [('result_sha256', 'result.json'), ('stdout_sha256', 'stdout.txt'), ('stderr_sha256', 'stderr.txt')]:
            admission.require(admission.digest(directory / name) == row.get(key), 'Coupled raw evidence changed: ' + name)
        result = admission.strict_json(directory / 'result.json')
        ticks = case['steps'] + case['warmup']
        admission.require(not row.get('timed_out') and row.get('returncode') in (0, 1)
            and not row.get('runtime_diagnostics') and set(row.get('problems', [])) <= {'process_failed', 'fixture_failed'},
            'Coupled process failed to execute the registered work')
        admission.require(result.get('completed_ticks') == ticks and result.get('manual_steps') == ticks
            and result.get('body_count') == case['bodies'] and len(result.get('timings', [])) == case['steps'],
            'Incomplete coupled semantic work or timing samples')
        admission.require(result.get('failures', []) == row['fixture_failures']
            and (result.get('ok') is True) == (row['status'] == 'pass'), 'Coupled physical result was relabelled')
        inspect_workload_result(result, row, (directory / 'stdout.txt').read_text(errors='replace'),
                                (directory / 'stderr.txt').read_text(errors='replace'))
        checked_ticks += case['steps']
    recomputed = matrix.summarize(rows, profiles, configurations, repetitions)
    admission.require(recomputed == report['pairs'], 'Coupled comparison claims differ from independent recomputation')
    return {'summary_sha256': admission.digest(root / 'summary.json'), 'execution_valid': True,
            'processes': len(rows), 'measured_ticks_with_complete_receipts': checked_ticks,
            'physical_counts': dict(Counter(row['status'] for row in rows)),
            'physical_all_pass': all(row['status'] == 'pass' for row in rows),
            'all_traces_exact': all(pair['all_traces_exact'] for pair in recomputed.values()),
            'admitted_pairwise_comparisons': sum(comparison['timing_comparable']
                for pair in recomputed.values() for comparison in pair['comparisons'].values()),
            'configuration_identity': report.get('configuration_identity', {}),
            'performance_equivalence_claim': False}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--matrix', type=Path, required=True)
    parser.add_argument('--campaign', type=Path, action='append', required=True)
    parser.add_argument('--expected-source', required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    admission.require(not args.output.exists(), 'Preserve previous evidence: output must be new')
    result = {'schema': 'cybersand.rapier-production.hosted-evidence-integrity.v1', 'execution_valid': False,
              'physical_admission_pass': False, 'owner_physical_acceptance': False,
              'disposition': 'Draft/HOLD', 'historical_verdicts_changed': False, 'campaigns': []}
    try:
        result['matrix'] = inspect_matrix(args.matrix.resolve())
        raw_matrix = admission.strict_json(args.matrix / 'summary.json')
        admission.require(raw_matrix['source']['candidate']['head'] == args.expected_source, 'Unexpected matrix candidate source')
        adapters = set()
        for path in args.campaign:
            info, rows = audit.campaign(path.resolve(), 'candidate')
            admission.require(info['identity']['target_source'] == args.expected_source, 'Unexpected adversarial candidate source')
            admission.require(info['adapter'] not in adapters, 'Duplicate direct/owned campaign scope')
            admission.require(all(not row.get('errors') and isinstance(row.get('semantic_steps'), int)
                and row['semantic_steps'] >= 0 for row in rows), 'Adversarial apparatus or execution errors remain')
            adapters.add(info['adapter'])
            result['campaigns'].append({key: value for key, value in info.items() if key != 'identity'})
        admission.require(adapters == {'direct', 'owned'}, 'Both actual direct and owned campaigns are required')
        result['physical_counts'] = dict(sum((Counter(row['counts']) for row in result['campaigns']), Counter()))
        result['execution_valid'] = True
        result['physical_admission_pass'] = result['matrix']['physical_all_pass'] and not any(
            result['physical_counts'].get(kind, 0) for kind in ['FAIL', 'DEGRADED', 'CONTROL_INVALID'])
    except (OSError, ValueError, KeyError, TypeError) as error:
        result['error'] = type(error).__name__ + ': ' + str(error)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True, allow_nan=False) + '\n')
    if os.environ.get('GITHUB_STEP_SUMMARY'):
        with open(os.environ['GITHUB_STEP_SUMMARY'], 'a', encoding='utf-8') as summary:
            summary.write('## Production evidence integrity\n\n')
            summary.write('Completed and independently bound execution: **%s**.\n\n' % result['execution_valid'])
            summary.write('Physical admission passed: **%s**. Draft/HOLD; physical owner acceptance remains outstanding.\n\n' % result['physical_admission_pass'])
            summary.write('Retained physical dispositions: `%s`. No performance-equivalence claim.\n' % result.get('physical_counts', {}))
    print(json.dumps({key: result.get(key) for key in ['execution_valid', 'physical_admission_pass', 'physical_counts', 'error']}))
    return 0 if result['execution_valid'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
