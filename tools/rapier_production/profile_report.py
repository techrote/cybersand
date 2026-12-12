#!/usr/bin/env python3
"""Report per-profile coupled latency distributions after independent raw audit."""
import argparse
from collections import Counter
import json
from pathlib import Path

import inspect_hosted_campaigns as inspect
import run_candidate_adversarial as admission


def build(root):
    integrity = inspect.inspect_matrix(root)
    original = admission.strict_json(root / 'summary.json')
    profiles, grouped = {}, {}
    for row in original['rows']:
        key, name, case = row['profile_key'], row['configuration'], row['config']
        directory = root / ('block-%02d-%s' % (row['block'], name)) / ('w%d' % case['workers']) / ('%s-r%02d' % (case['id'], row['attempt']))
        result = admission.strict_json(directory / 'result.json')
        group = grouped.setdefault((key, name), {'samples': [], 'setup': [], 'retirement': [], 'rates': [], 'process_status': []})
        group['process_status'].append(row['status'])
        if row['status'] != 'pass':
            continue
        group['samples'].extend(result['timings'])
        group['setup'].append(result['setup_us'])
        group['retirement'].append(result['teardown_us'])
        group['rates'].append(row['transaction_steps_per_second'])
    for profile in original['profiles']:
        key = 'w%d-%s' % (profile['workers'], profile['id'])
        result = {'workload': profile, 'comparisons': original['pairs'][key]['comparisons'], 'configurations': {}}
        for name in original['configurations']:
            group = grouped[(key, name)]
            value = {'process_status': dict(Counter(group['process_status'])), 'admitted_measured_ticks': len(group['samples'])}
            if group['samples']:
                value.update(semantic_ticks_per_second=inspect.distribution(group['rates']),
                    setup_us=inspect.distribution(group['setup']), retirement_us=inspect.distribution(group['retirement']),
                    latency_us={column: inspect.distribution([sample[index] for sample in group['samples']])
                        for index, column in enumerate(inspect.TIMING_COLUMNS) if column.endswith('_us')})
            result['configurations'][name] = value
        profiles[key] = result
    comparison_names = next(iter(original['pairs'].values()))['comparisons']
    comparisons = {}
    for comparison in comparison_names:
        valid = {key: profile['comparisons'][comparison] for key, profile in profiles.items()
                 if profile['comparisons'][comparison]['timing_comparable']}
        if not valid:
            comparisons[comparison] = {'admitted_profiles': 0}
            continue
        ratios = {key: value['semantic_throughput_ratio'] for key, value in valid.items()}
        paired = [ratio for value in valid.values() for ratio in value['paired_semantic_ratios']]
        comparisons[comparison] = {'admitted_profiles': len(valid),
            'profile_ratio_distribution': inspect.distribution(list(ratios.values())),
            'repetition_pair_ratio_distribution': inspect.distribution(paired),
            'minimum_profile': min(ratios, key=ratios.get), 'maximum_profile': max(ratios, key=ratios.get),
            'profiles_below_0_95': [key for key, ratio in ratios.items() if ratio < .95]}
    return {'schema': 'cybersand.rapier-production.coupled-profile-report.v1',
        'integrity': integrity, 'source': original['source'], 'engine': original['engine'],
        'configuration_identity': original['configuration_identity'], 'order': original['order'],
        'host_before': original['host_before'], 'host_after': original['host_after'],
        'host_contention_controlled': original['host_contention_controlled'],
        'comparisons': comparisons, 'profiles': profiles, 'performance_equivalence_claim': False,
        'historical_timing_pooling': False, 'owner_physical_acceptance': False,
        'scope': 'Same-profile semantic transactions and original raw samples; headless extracted workloads, no rendering FPS or owner hardware claim'}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--matrix', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    admission.require(not args.output.exists(), 'Preserve previous report; choose a new output')
    report = build(args.matrix.resolve())
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2, sort_keys=True, allow_nan=False) + '\n')
    print(json.dumps({'processes': report['integrity']['processes'],
        'ticks': report['integrity']['measured_ticks_with_complete_receipts'],
        'comparisons': {key: value.get('profile_ratio_distribution', {}).get('median')
                        for key, value in report['comparisons'].items()}}))


if __name__ == '__main__':
    main()
