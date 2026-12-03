#!/usr/bin/env python3
"""Paired exact-source observation demand costs, including actual consumer work.

This is additive to the historical five-way campaign. It never upgrades a fast
publication-only time when lazy work has moved into observe(). Physical probes
and source/runtime controls are inherited without changing their tolerances.
"""
from __future__ import annotations
import argparse
import json
import math
import re
from pathlib import Path
import statistics
import subprocess
import tempfile
import time

import inspect_hosted_campaigns as inspect
import native_runtime
import run_candidate_adversarial as admission
import run_coupled_matrix as matrix
import run_owned_comparison as original

ROOT = Path(__file__).resolve().parents[2]
PROBE = 'tools/rapier_production/observation_cost_probe.gd'
NAMES = original.NAMES
MODES = {'none':0,'sampled':30,'every_step':1}
COLUMNS = ['tick','transaction_us','consumer_us','inclusive_us','requested','invoked']
CAUSAL_PATHS = {
    'owner': [original.OWNER],
    'completed-transform-capture': [original.OWNER, 'godot/scripts/rapier_physics_bridge.gd'],
}


def source_changes(root, reference, candidate, scope):
    admission.require(scope in CAUSAL_PATHS, 'Unregistered observation causal scope')
    changed = admission.git(root,'diff','--name-only',reference,candidate,'--',
        'godot/scripts','godot/project.godot','godot/scenes','godot/native_extension','native').splitlines()
    admission.require(changed == CAUSAL_PATHS[scope],
        'Causal comparison requires precisely the registered implementation changes')
    return changed


def inspect_observation_result(result):
    case = result['config']
    # Godot parses JSON configuration numbers as float64 and may serialize an
    # exact integral value as 1.0. Preserve integer semantics without accepting
    # booleans, fractions or nonfinite values as an invocation schedule.
    admission.require(all(type(case.get(key)) in (int,float) and math.isfinite(case[key])
        and case[key] >= 0 and case[key] == int(case[key])
        for key in ('observe_every','warmup','steps','bodies')), 'Malformed observation configuration')
    interval,warmup,steps = (int(case[key]) for key in ('observe_every','warmup','steps'))
    admission.require(interval in MODES.values(), 'Unregistered observation schedule')
    admission.require(result.get('observation_cost_schema') == 'cybersand.rapier-production.observation-cost.v1'
        and result.get('observation_cost_columns') == COLUMNS, 'Observation cost schema changed')
    rows = result.get('observation_cost_samples')
    admission.require(isinstance(rows,list) and len(rows) == steps, 'Incomplete observation cost samples')
    expected_all = [tick+1 for tick in range(warmup+steps) if interval and tick % interval == 0 and case['bodies']]
    admission.require(type(result.get('observation_calls')) is int
        and result['observation_calls'] == len(expected_all), 'Requested observer calls were omitted or duplicated')
    trace = result.get('observation_trace',[])
    admission.require(isinstance(trace,list) and len(trace) == len(expected_all)
        and all(isinstance(row,list) and len(row) == 2 and row[0] == tick
            and isinstance(row[1],str) and re.fullmatch('[0-9a-f]{64}',row[1]) for tick,row in zip(expected_all,trace)),
        'Observer delivery trace is incomplete or out of order')
    for index, row in enumerate(rows):
        tick = warmup+index+1
        admission.require(isinstance(row,list) and len(row) == len(COLUMNS)
            and all(type(value) is int and value >= 0 for value in row), 'Nonfinite or malformed observation costs')
        requested = int(bool(interval and (tick-1) % interval == 0 and case['bodies']))
        admission.require(row[0] == tick and row[4] == row[5] == requested, 'Observer cadence or invocation mismatch')
        admission.require(row[1] == result['timings'][index][5], 'Observation transaction does not bind original phases')
        admission.require(row[3] == row[1]+row[2], 'Inclusive transaction excludes consumer cost')
    total = sum(row[3] for row in rows)
    admission.require(total > 0, 'Inclusive transaction has no elapsed cost')
    return {'calls_in_measured_window':sum(row[5] for row in rows),
        'inclusive_semantic_ticks_s':len(rows)*1e6/total,
        'latency_us':{name:inspect.distribution([row[index] for row in rows])
            for index,name in enumerate(COLUMNS) if name.endswith('_us')},
        'consumer_call_us':inspect.distribution([row[2] for row in rows if row[5]]) if any(row[5] for row in rows) else None,
        'observation_trace_sha256':admission.sha(json.dumps(trace,separators=(',',':')).encode())}


def stage(root, source, destination, backend, native):
    original.stage(root,source,destination,backend,native)
    # The historical stage helper installs its additive sleeping probe. Replace
    # only that shared measurement entry point with this registered successor.
    (destination/original.FROZEN).write_bytes((ROOT/PROBE).read_bytes())
    return matrix.project_inventory(destination)


def compare(rows, profiles, repetitions):
    pairs = {}
    for profile in profiles:
        key = 'w%d-%s' % (profile['workers'],profile['id'])
        groups = {name:sorted((row for row in rows if row['configuration'] == name and row['profile_key'] == key),
            key=lambda row:row['attempt']) for name in NAMES}
        valid = all(len(group) == repetitions and [row['attempt'] for row in group] == list(range(repetitions))
            and all(row['status'] == 'pass' for row in group) for group in groups.values())
        combined = [row for group in groups.values() for row in group]
        physical_exact = valid and len({row.get('trace_sha256') for row in combined}) == 1
        observed_exact = valid and len({row['observation_cost']['observation_trace_sha256'] for row in combined}) == 1
        pair = {'physical_all_pass':valid,'physical_trace_exact':physical_exact,'observation_trace_exact':observed_exact,
            'timing_comparable':physical_exact and observed_exact,'configurations':{}}
        if pair['timing_comparable']:
            for name, group in groups.items():
                pair['configurations'][name] = {
                    'inclusive_semantic_ticks_s':statistics.median(row['observation_cost']['inclusive_semantic_ticks_s'] for row in group),
                    'original_transaction_semantic_ticks_s':statistics.median(row['transaction_steps_per_second'] for row in group),
                    'inclusive_latency_us':{q:[row['observation_cost']['latency_us']['inclusive_us'][q] for row in group]
                        for q in ('median','p95','p99','max')},
                    'consumer_latency_us':{q:[row['observation_cost']['latency_us']['consumer_us'][q] for row in group]
                        for q in ('median','p95','p99','max')},
                    'publication_median_us':[row['timing_us']['publication_us']['median'] for row in group],
                    'original_process_seconds':[row['elapsed_seconds'] for row in group]}
            control,candidate = (pair['configurations'][name] for name in NAMES)
            pair['inclusive_throughput_ratio'] = candidate['inclusive_semantic_ticks_s']/control['inclusive_semantic_ticks_s']
            pair['original_transaction_ratio'] = candidate['original_transaction_semantic_ticks_s']/control['original_transaction_semantic_ticks_s']
            pair['inclusive_paired_ratios'] = [groups[NAMES[1]][i]['observation_cost']['inclusive_semantic_ticks_s']
                /groups[NAMES[0]][i]['observation_cost']['inclusive_semantic_ticks_s'] for i in range(repetitions)]
        pairs[key] = pair
    return pairs


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--target-root',type=Path,required=True)
    parser.add_argument('--backend-source-root',type=Path)
    parser.add_argument('--reference-source',required=True)
    parser.add_argument('--candidate-source',required=True)
    parser.add_argument('--causal-scope',choices=tuple(CAUSAL_PATHS),default='owner',
        help='Exact admitted source paths; default retains the historical owner-only comparison')
    parser.add_argument('--rapier-build',type=Path,required=True)
    parser.add_argument('--expected-build-source',required=True)
    parser.add_argument('--native-build',type=Path,required=True)
    parser.add_argument('--godot',type=Path,required=True)
    parser.add_argument('--output',type=Path,required=True)
    parser.add_argument('--workers',type=int,nargs='+',default=[1,4])
    parser.add_argument('--populations',type=int,nargs='+',default=[16,64,128,256])
    parser.add_argument('--modes',choices=tuple(MODES),nargs='+',default=list(MODES))
    parser.add_argument('--phases',choices=['active','sleeping'],nargs='+',default=['active','sleeping'])
    parser.add_argument('--repetitions',type=int,choices=range(2,9),default=4)
    parser.add_argument('--wall-budget',type=float,default=3600)
    args = parser.parse_args()
    root, output, engine = args.target_root.resolve(),args.output.resolve(),args.godot.resolve()
    admission.require(not output.exists(),'Choose a new output; preserve original measurements')
    for values, permitted in ((args.workers,{1,2,4,6}),(args.populations,{1,16,32,64,128,256}),
            (args.modes,set(MODES)),(args.phases,{'active','sleeping'})):
        admission.require(bool(values) and len(set(values)) == len(values) and set(values) <= permitted,'Unregistered profile')
    admission.require(math.isfinite(args.wall_budget) and args.wall_budget > 0,'Finite positive wall budget required')
    for source in (args.reference_source,args.candidate_source):
        admission.require(bool(admission.SHA1.fullmatch(source)),'Exact immutable source commits required')
    changed = source_changes(root,args.reference_source,args.candidate_source,args.causal_scope)
    matrix.tracked_identity(root)
    backend_root = args.backend_source_root.resolve() if args.backend_source_root else root
    backend = admission.verify_build(backend_root,args.rapier_build,args.expected_build_source,engine)
    native = native_runtime.verify(root,args.native_build,backend['platform'])
    for source in (args.reference_source,args.candidate_source):
        for relative,digest in backend['backend_input_sha256'].items():
            admission.require(admission.sha(admission.blob(root,source,relative)) == digest,
                'Compared backend source differs from admitted runtime')
        for relative,digest in native['manifest']['source_inputs'].items():
            admission.require(admission.sha(admission.blob(root,source,relative).replace(b'\r\n',b'\n')) == digest,
                'Compared native input differs from admitted runtime')
        admission.require(native_runtime.inputs(root,source) == native['manifest']['build_inputs'],'Native build tooling differs')
        admission.require(admission.blob(root,source,original.FROZEN) == (ROOT/original.FROZEN).read_bytes(),'Frozen physical oracle changed')
    apparatus = matrix.apparatus_identity(ROOT)
    for relative in (PROBE,'tools/rapier_production/run_owned_comparison.py',original.WRAPPER,
            Path(__file__).relative_to(ROOT).as_posix(),'tools/rapier_production/inspect_hosted_campaigns.py',
            'tools/rapier_production/inspect_observation_cost.py'):
        raw = (ROOT/relative).read_bytes()
        admission.require(raw == admission.blob(ROOT,apparatus['head'],relative),'Uncommitted observation apparatus')
        apparatus['source_sha256'][relative] = admission.sha(raw)
    profiles = [{'id':'%s_%d_observe_%s' % (phase,count,mode),'scenario':'free' if phase == 'active' else 'sleeping',
        'bodies':count,'phase':phase,'observe_every':MODES[mode],'observation_mode':mode,'warmup':60,'steps':180,
        'workers':workers,'extent':[1024,512]} for workers in args.workers for count in args.populations
        for phase in args.phases for mode in args.modes]
    output.mkdir(parents=True)
    summary = output/'summary.json'
    report = {'schema':'cybersand.rapier-production.observation-cost-comparison.v1','complete':False,'ok':False,
        'source':{name:{'head':source,'tree':admission.git(root,'rev-parse',source+'^{tree}')}
            for name,source in zip(NAMES,(args.reference_source,args.candidate_source))},
        'source_difference':changed,'causal_scope':args.causal_scope,
        'apparatus':apparatus,'engine_sha256':admission.digest(engine),
        'backend':{key:value for key,value in backend.items() if key != 'library'},
        'native':{key:value for key,value in native.items() if key != 'library'},
        'profiles':profiles,'repetitions':args.repetitions,'rows':[],'negative_controls':[],'pairs':{},
        'host_before':matrix.host_context(),'host_contention_controlled':False,'ordering':'interleaved ABBA',
        'expected_processes':len(profiles)*len(NAMES)*args.repetitions,
        'performance_equivalence_claim':False,'owner_physical_acceptance':False,
        'scope':'Actual observer demand inside inclusive timer; raw direct-state oracle outside timer on both variants; headless, not rendering FPS'}
    workloads = matrix.load_module(ROOT/'tools/rapier_synthesis/run_workloads.py','observation_cost_workloads')
    deadline = time.monotonic()+args.wall_budget
    try:
        with tempfile.TemporaryDirectory(prefix='cybersand-observation-cost-') as temporary:
            stages,inventory = {},{}
            for name in NAMES:
                destination = Path(temporary)/name;destination.mkdir()
                inventory[name] = stage(root,report['source'][name]['head'],destination,backend,native)
                stages[name] = destination
                with (output/(name+'-import.log')).open('wb') as stream:
                    process = subprocess.run([str(engine),'--headless','--audio-driver','Dummy','--path',str(destination/'godot'),
                        '--editor','--quit'],stdout=stream,stderr=subprocess.STDOUT,timeout=120)
                text = (output/(name+'-import.log')).read_text(errors='replace')
                admission.require(process.returncode == 0 and 'ERROR:' not in text,'Observer comparison import failed')
            report['staging'] = inventory
            for name in NAMES:
                for control in ('omit_observe','exclude_observe_cost','stale_observe','timed_delay'):
                    case = dict(profiles[0],id='control_'+control,scenario='free',bodies=16,workers=1,
                        observe_every=1,observation_mode='every_step',warmup=0,steps=12,control=control,backend='owned')
                    directory = output/('controls-'+name);directory.mkdir(exist_ok=True)
                    row = workloads.run(stages[name],engine,directory,case,0,120)
                    result = original.inspect_attempt(directory,row)
                    try:
                        checked = inspect_observation_result(result)
                        rejected = ''
                    except ValueError as error:
                        checked = None;rejected = str(error)
                    if control == 'omit_observe':
                        detected = (row['status'] == 'fail' and 'requested_observation_delivered' in row['fixture_failures']
                            and rejected == 'Requested observer calls were omitted or duplicated')
                    elif control == 'exclude_observe_cost':
                        detected = row['status'] == 'pass' and rejected == 'Inclusive transaction excludes consumer cost'
                    elif control == 'stale_observe':
                        detected = row['status'] == 'fail' and 'publication_matches_completed_step' in row['fixture_failures']
                    else:
                        detected = row['status'] == 'pass' and checked is not None and all(sample[2] >= 1800 for sample in result['observation_cost_samples'])
                    report['negative_controls'].append(dict(row,configuration=name,detected=detected,audit_refusal=rejected))
                    matrix.write(summary,report)
                    admission.require(detected,'Observer timing or delivery control was not detected: '+control)
            for block,name,profile,repeat in matrix.schedule(profiles,NAMES,args.repetitions,'interleaved'):
                remaining = deadline-time.monotonic()
                admission.require(remaining > 1,'Observer comparison exhausted wall budget')
                directory = output/('block-%02d-%s' % (block,name))/('w%d' % profile['workers'])
                directory.mkdir(parents=True,exist_ok=True)
                row = workloads.run(stages[name],engine,directory,dict(profile,backend='owned'),repeat,min(120,remaining))
                result = original.inspect_attempt(directory,row)
                row.update(configuration=name,profile_key='w%d-%s' % (profile['workers'],profile['id']),block=block,
                    observation_cost=inspect_observation_result(result))
                report['rows'].append(row);matrix.write(summary,report)
                print(name,row['profile_key'],row['status'],flush=True)
            report['source_drift'] = {name:matrix.project_inventory(stages[name]) != inventory[name] for name in NAMES}
            report['pairs'] = compare(report['rows'],profiles,args.repetitions)
            # Observer demand itself must leave the independent physical trace
            # unchanged, beyond paired agreement within one observation mode.
            trajectories = {}
            for row in report['rows']:
                c = row['config'];key = '%s-w%d-%s-%d' % (row['configuration'],c['workers'],c['phase'],c['bodies'])
                trajectories.setdefault(key,set()).add(row.get('trace_sha256'))
            report['observer_demand_preserves_trajectory'] = all(len(value) == 1 and None not in value for value in trajectories.values())
            report['complete'] = len(report['rows']) == report['expected_processes'] and not any(report['source_drift'].values())
            report['ok'] = report['complete'] and report['observer_demand_preserves_trajectory'] and all(p['timing_comparable'] for p in report['pairs'].values())
    except (OSError,ValueError,KeyError,TypeError,subprocess.SubprocessError) as error:
        report['error'] = type(error).__name__+': '+str(error)
    finally:
        report['host_after'] = matrix.host_context();matrix.write(summary,report)
    print(json.dumps({'ok':report['ok'],'processes':len(report['rows']),'error':report.get('error')}))
    return 0 if report['ok'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
