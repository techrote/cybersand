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
import os
from pathlib import Path
import re
import run_candidate_adversarial as admission
import run_coupled_matrix as matrix
import audit_candidate_campaigns as audit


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
