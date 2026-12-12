#!/usr/bin/env python3
"""Reopen original observer receipts and recompute inclusive paired costs."""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import re

import run_candidate_adversarial as admission
import run_coupled_matrix as matrix
import run_observation_cost as observation
import run_owned_comparison as original


def inspect_attempt(directory, row):
    case = row['config']
    admission.require(re.fullmatch(r'[a-z0-9_]+', case['id']) is not None,
        'Nonlocal observation profile name')
    path = directory / ('%s-r%02d' % (case['id'], row['attempt']))
    receipt = admission.strict_json(path / 'attempt.json')
    admission.require(all(row.get(key) == value for key, value in receipt.items()),
        'Observer attempt receipt changed')
    admission.require(admission.strict_json(path / 'config.json') == case,
        'Observer configuration changed')
    result = original.inspect_attempt(directory, row)
    admission.require(result.get('failures') == row.get('fixture_failures')
        and (result.get('ok') is True) == (row['status'] == 'pass')
        and row.get('returncode') == (0 if row['status'] == 'pass' else 1),
        'Observer physical result was relabelled')
    return result


def inspect_campaign(root, reference, candidate, apparatus=None, causal_scope='owner'):
    report = admission.strict_json(root / 'summary.json')
    admission.require(report.get('schema') == 'cybersand.rapier-production.observation-cost-comparison.v1'
        and report.get('complete') is True and report.get('ok') is True
        and not report.get('error') and report.get('source_drift') == {name:False for name in original.NAMES},
        'Incomplete, failed or changed observation campaign')
    admission.require(report['source'] == {name:{'head':source,
        'tree':admission.git(observation.ROOT, 'rev-parse', source+'^{tree}')}
        for name,source in zip(original.NAMES,(reference,candidate))},
        'Observation comparison source identity differs')
    admission.require(report.get('causal_scope','owner') == causal_scope,
        'Observation causal scope differs from the requested comparison')
    actual_changes = observation.source_changes(observation.ROOT,reference,candidate,causal_scope)
    admission.require(report['source_difference'] == actual_changes
        and report.get('ordering') == 'interleaved ABBA', 'Observation causal scope or ordering differs')
    if apparatus:
        admission.require(report['apparatus']['head'] == apparatus, 'Observation apparatus source differs')
    for relative, digest in report['apparatus']['source_sha256'].items():
        admission.require(admission.sha(admission.blob(observation.ROOT, report['apparatus']['head'], relative)) == digest,
            'Observation apparatus committed input differs: '+relative)
    profiles, repetitions, rows = report['profiles'], report['repetitions'], report['rows']
    admission.require(type(repetitions) is int and 2 <= repetitions <= 8 and bool(profiles),
        'Missing observation replication scope')
    for profile in profiles:
        admission.require(profile['workers'] in (1,2,4,6) and profile['bodies'] in (1,16,32,64,128,256)
            and profile['phase'] in ('active','sleeping') and profile['observation_mode'] in observation.MODES
            and profile['observe_every'] == observation.MODES[profile['observation_mode']]
            and profile['warmup'] == 60 and profile['steps'] == 180 and profile['extent'] == [1024,512]
            and profile['scenario'] == ('free' if profile['phase'] == 'active' else 'sleeping')
            and profile['id'] == '%s_%d_observe_%s' % (profile['phase'],profile['bodies'],profile['observation_mode']),
            'Unregistered observation profile')
    expected = [(block,name,'w%d-%s' % (profile['workers'],profile['id']),repeat)
        for block,name,profile,repeat in matrix.schedule(profiles,original.NAMES,repetitions,'interleaved')]
    actual = [(row['block'],row['configuration'],row['profile_key'],row['attempt']) for row in rows]
    admission.require(actual == expected and len(set(actual)) == len(actual) == report['expected_processes'],
        'Missing, reordered or duplicate observation process')
    trajectories, final_states = {}, {}
    checked_ticks = 0
    for row in rows:
        case = row['config']
        directory = root / ('block-%02d-%s' % (row['block'],row['configuration'])) / ('w%d' % case['workers'])
        result = inspect_attempt(directory,row)
        checked = observation.inspect_observation_result(result)
        admission.require(row['status'] == 'pass' and checked == row['observation_cost'],
            'Observer timing claim differs from original samples')
        trajectories.setdefault((row['configuration'],case['workers'],case['phase'],case['bodies']),set()).add(row['trace_sha256'])
        final_hash = admission.sha(json.dumps(result['final_bodies'],sort_keys=True,separators=(',',':'),allow_nan=False).encode())
        # Source variants, independent repeats and all observer cadences must
        # agree on the final completed state as well as the original sampled
        # trajectory. This does not claim observation of every solver step.
        final_states.setdefault((case['workers'],case['phase'],case['bodies']),set()).add(final_hash)
        checked_ticks += case['steps']
    admission.require(all(len(values) == 1 and None not in values for values in trajectories.values())
        and report.get('observer_demand_preserves_trajectory') is True,
        'Observer demand changed the physical trajectory')
    admission.require(all(len(values) == 1 for values in final_states.values()),
        'Observer demand or source changed the final completed body state')
    controls = report['negative_controls']
    wanted = {(name,control) for name in original.NAMES
        for control in ('omit_observe','exclude_observe_cost','stale_observe','timed_delay')}
    admission.require(len(controls) == len(wanted)
        and {(row['configuration'],row['config']['control']) for row in controls} == wanted,
        'Missing or duplicate observer apparatus control')
    for row in controls:
        result = inspect_attempt(root / ('controls-'+row['configuration']),row)
        try:
            checked = observation.inspect_observation_result(result)
            rejection = ''
        except ValueError as error:
            checked = None
            rejection = str(error)
        control = row['config']['control']
        if control == 'omit_observe':
            detected = row['status'] == 'fail' and 'requested_observation_delivered' in row['fixture_failures'] and rejection == 'Requested observer calls were omitted or duplicated'
        elif control == 'exclude_observe_cost':
            detected = row['status'] == 'pass' and rejection == 'Inclusive transaction excludes consumer cost'
        elif control == 'stale_observe':
            detected = row['status'] == 'fail' and 'publication_matches_completed_step' in row['fixture_failures']
        else:
            detected = row['status'] == 'pass' and checked is not None and all(sample[2] >= 1800 for sample in result['observation_cost_samples'])
        admission.require(detected and row['detected'] is True and row['audit_refusal'] == rejection,
            'Observer control did not demonstrate its specified failure')
    pairs = observation.compare(rows,profiles,repetitions)
    admission.require(pairs == report['pairs'] and all(pair['timing_comparable'] for pair in pairs.values()),
        'Observation paired claim differs from raw recomputation')
    return {'schema':'cybersand.rapier-production.observation-readback.v1','execution_valid':True,
        'summary_sha256':admission.digest(root/'summary.json'),'source':report['source'],
        'apparatus':report['apparatus']['head'],'causal_scope':causal_scope,
        'source_difference':actual_changes,'engine_sha256':report['engine_sha256'],
        'processes':len(rows),'measured_ticks':checked_ticks,'controls_detected':len(controls),
        'profiles':len(profiles),'observer_demand_preserves_trajectory':True,
        'physical_exactness_scope':'Original sampled completed states plus final completed state; not every internal step',
        'final_completed_states_exact':True,
        'comparisons':pairs,'owner_physical_acceptance':False,'performance_equivalence_claim':False}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--campaign',type=Path,required=True)
    parser.add_argument('--expected-reference',required=True)
    parser.add_argument('--expected-candidate',required=True)
    parser.add_argument('--expected-apparatus')
    parser.add_argument('--expected-causal-scope',choices=tuple(observation.CAUSAL_PATHS),default='owner')
    parser.add_argument('--output',type=Path,required=True)
    args = parser.parse_args()
    admission.require(not args.output.exists(),'Preserve original evidence: readback output must be new')
    result = inspect_campaign(args.campaign.resolve(),args.expected_reference,args.expected_candidate,
        args.expected_apparatus,args.expected_causal_scope)
    matrix.write(args.output,result)
    print(json.dumps({key:result[key] for key in ('execution_valid','processes','measured_ticks','controls_detected','profiles')}))


if __name__ == '__main__':
    main()
