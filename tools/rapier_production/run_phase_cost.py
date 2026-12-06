#!/usr/bin/env python3
"""Attribute owned transaction costs without altering production authority.

Both configurations use one exact application source and identical authenticated
native/backend binaries. A staged subclass instruments complete methods in one
configuration. The other is an unchanged implementation control. This is
diagnostic attribution, not a corrected implementation or acceptance benchmark.
"""
from __future__ import annotations
import argparse
import json
import math
from pathlib import Path
import subprocess
import tempfile
import time

import inspect_hosted_campaigns as inspect
import inspect_observation_cost as observer_reader
import native_runtime
import run_candidate_adversarial as admission
import run_coupled_matrix as matrix
import run_observation_cost as observation
import run_owned_comparison as original

ROOT = Path(__file__).resolve().parents[2]
NAMES = ('uninstrumented', 'instrumented')
SESSION = 'tools/rapier_production/phase_cost_session.gd'
PROBE = 'tools/rapier_production/phase_cost_probe.gd'
PHASES = ['membership', 'admission_inclusive', 'command_admission', 'completed_dynamic_reads',
    'publication', 'native_pack', 'native_apply', 'observe_inclusive', 'observation_materialization',
    'active_pose_batch']


def stage(root, source, destination, backend, native, instrumented):
    observation.stage(root, source, destination, backend, native)
    project = destination / 'godot'
    (project / 'qualification/phase_observation_probe.gd').write_bytes((ROOT / observation.PROBE).read_bytes())
    (destination / original.FROZEN).write_bytes((ROOT / PROBE).read_bytes())
    if instrumented:
        owner = destination / original.OWNER
        (project / 'qualification/phase_original_owned.gd').write_bytes(owner.read_bytes())
        owner.write_bytes((ROOT / SESSION).read_bytes())
        # Attribute this exact existing interval; do not guess it by subtracting
        # independent noisy timers. The other staged source is byte unchanged.
        base = project / 'scripts/rapier_physics_bridge.gd'
        text = base.read_text()
        start = '\tvar active_body_rids: Array = ClassDB.class_call_static('
        end = '\tvar flush_start_usec: int = Time.get_ticks_usec()'
        admission.require(text.count(start) == text.count(end) == 1,
            'Active-pose diagnostic source boundaries changed')
        text = text.replace(start, '\tvar phase_active_pose_started: int = Time.get_ticks_usec()\n' + start, 1)
        text = text.replace(end, '\tcall("phase_record", 9, phase_active_pose_started)\n\n' + end, 1)
        base.write_text(text)
    return matrix.project_inventory(destination)


def inspect_phases(result, instrumented):
    admission.require(result.get('phase_cost_schema') == 'cybersand.rapier-production.phase-cost.v1',
        'Missing phase-cost schema')
    rows = result.get('phase_cost_samples')
    case = result['config']
    admission.require(isinstance(rows, list) and len(rows) == case['steps'], 'Incomplete phase-cost samples')
    for index, row in enumerate(rows):
        tick = int(case['warmup']) + index + 1
        admission.require(row.get('tick') == tick and row.get('instrumented') is instrumented,
            'Phase-cost instrumentation identity differs')
        if not instrumented:
            admission.require(set(row) == {'tick', 'instrumented'}, 'Uninstrumented phase claim')
            continue
        admission.require(row.get('names') == PHASES and all(isinstance(row.get(key), list)
            and len(row[key]) == len(PHASES) and all(type(v) is int and v >= 0 for v in row[key])
            for key in ('usec', 'calls')), 'Malformed phase costs')
        observed = int(bool(case['observe_every'] and (tick-1) % int(case['observe_every']) == 0))
        # Registered attribution workloads have no timed command batches and
        # exactly two live-membership fences per admitted completed step.
        admission.require(row['calls'] == [2, 1, 0, 1, 1, 1, 1, observed, observed, 1],
            'Missing, duplicated or unexpected phase invocation')
        admission.require(all(value == 0 or row['calls'][index] > 0 for index, value in enumerate(row['usec'])),
            'Uninvoked phase reported elapsed work')
    if not instrumented: return {'instrumented': False}
    return {'instrumented': True, 'phase_usec': {phase: inspect.distribution([row['usec'][index] for row in rows])
        for index, phase in enumerate(PHASES)}, 'phase_calls': {phase: sum(row['calls'][index] for row in rows)
        for index, phase in enumerate(PHASES)},
        'nesting': {'admission_inclusive': 'contains the first membership check',
            'command_admission': 'contains a membership check when commands exist; absent in measured free/sleeping profiles',
            'observe_inclusive': 'contains observation_materialization when the completed frontier is pending'},
        'additive_phase_total_valid': False}


def inspect_campaign(root):
    report = admission.strict_json(root / 'summary.json')
    admission.require(report.get('complete') is True and report.get('ok') is True and not report.get('error')
        and report.get('source_drift') == {name: False for name in NAMES}, 'Incomplete phase-cost campaign')
    for relative, digest in report['apparatus']['source_sha256'].items():
        admission.require(admission.sha(admission.blob(ROOT, report['apparatus']['head'], relative)) == digest,
            'Phase apparatus committed input differs')
    expected = [(block, name, 'w%d-%s' % (case['workers'], case['id']), repeat)
        for block, name, case, repeat in matrix.schedule(report['profiles'], NAMES, report['repetitions'], 'interleaved')]
    admission.require([(r['block'],r['configuration'],r['profile_key'],r['attempt']) for r in report['rows']] == expected,
        'Missing, reordered or duplicated attribution process')
    signatures, results = {}, []
    for row in report['rows']:
        case = row['config']
        directory = root / ('block-%02d-%s' % (row['block'],row['configuration'])) / ('w%d' % case['workers'])
        result = observer_reader.inspect_attempt(directory,row)
        observed = observation.inspect_observation_result(result)
        phases = inspect_phases(result,row['configuration'] == 'instrumented')
        admission.require(row['status'] == 'pass' and observed == row['observation_cost'] and phases == row['phase_cost'],
            'Phase-cost claim differs from original raw evidence')
        final = admission.sha(json.dumps(result['final_bodies'],sort_keys=True,separators=(',',':'),allow_nan=False).encode())
        signatures.setdefault((case['workers'],case['phase'],case['bodies']),set()).add((row['trace_sha256'],final))
        results.append({'configuration':row['configuration'],'profile_key':row['profile_key'],'attempt':row['attempt'],
            'observation_cost':observed,'phase_cost':phases})
    admission.require(all(len(value) == 1 for value in signatures.values()), 'Instrumentation changed physical states')
    return {'schema':'cybersand.rapier-production.phase-cost-readback.v1','execution_valid':True,
        'summary_sha256':admission.digest(root/'summary.json'),'source':report['source'],
        'apparatus':report['apparatus']['head'],'processes':len(results),'profiles':len(report['profiles']),
        'exact_sampled_and_final_states':True,'results':results,'performance_equivalence_claim':False,
        'scope':'Diagnostic instrumentation with uninstrumented controls; method timers overlap and perturb execution'}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--target-root',type=Path,required=True)
    parser.add_argument('--source',required=True)
    parser.add_argument('--backend-source-root',type=Path)
    parser.add_argument('--rapier-build',type=Path,required=True)
    parser.add_argument('--expected-build-source',required=True)
    parser.add_argument('--native-build',type=Path,required=True)
    parser.add_argument('--godot',type=Path,required=True)
    parser.add_argument('--output',type=Path,required=True)
    parser.add_argument('--workers',type=int,nargs='+',default=[1,4])
    parser.add_argument('--populations',type=int,nargs='+',default=[64,256])
    parser.add_argument('--modes',choices=tuple(observation.MODES),nargs='+',default=['none','every_step'])
    parser.add_argument('--phases',choices=['active','sleeping'],nargs='+',default=['active','sleeping'])
    parser.add_argument('--repetitions',type=int,choices=range(2,5),default=2)
    parser.add_argument('--wall-budget',type=float,default=1200)
    args=parser.parse_args()
    root,output,engine=args.target_root.resolve(),args.output.resolve(),args.godot.resolve()
    admission.require(not output.exists(),'Choose a new output; preserve original attribution')
    admission.require(bool(admission.SHA1.fullmatch(args.source)),'Exact immutable source required')
    for values,allowed in ((args.workers,{1,2,4,6}),(args.populations,{16,64,128,256}),
            (args.modes,set(observation.MODES)),(args.phases,{'active','sleeping'})):
        admission.require(bool(values) and len(values)==len(set(values)) and set(values)<=allowed,'Unregistered profile')
    admission.require(math.isfinite(args.wall_budget) and args.wall_budget>0,'Finite positive wall budget required')
    backend=admission.verify_build(args.backend_source_root.resolve() if args.backend_source_root else root,
        args.rapier_build,args.expected_build_source,engine)
    native=native_runtime.verify(root,args.native_build,backend['platform'])
    for relative,digest in backend['backend_input_sha256'].items():
        admission.require(admission.sha(admission.blob(root,args.source,relative))==digest,'Backend input differs')
    for relative,digest in native['manifest']['source_inputs'].items():
        admission.require(admission.sha(admission.blob(root,args.source,relative).replace(b'\r\n',b'\n'))==digest,'Native input differs')
    admission.require(native_runtime.inputs(root,args.source)==native['manifest']['build_inputs'],'Native build tooling differs')
    admission.require(admission.blob(root,args.source,original.FROZEN)==(ROOT/original.FROZEN).read_bytes(),'Frozen physical oracle changed')
    apparatus=matrix.apparatus_identity(ROOT)
    for relative in (SESSION,PROBE,observation.PROBE,'tools/rapier_production/run_observation_cost.py',
            'tools/rapier_production/run_owned_comparison.py','tools/rapier_production/inspect_observation_cost.py',
            Path(__file__).relative_to(ROOT).as_posix()):
        raw=(ROOT/relative).read_bytes()
        admission.require(raw==admission.blob(ROOT,apparatus['head'],relative),'Uncommitted phase apparatus')
        apparatus['source_sha256'][relative]=admission.sha(raw)
    profiles=[{'id':'%s_%d_observe_%s'%(phase,count,mode),'scenario':'free' if phase=='active' else 'sleeping',
        'phase':phase,'bodies':count,'workers':workers,'observe_every':observation.MODES[mode],
        'observation_mode':mode,'warmup':60,'steps':180,'extent':[1024,512]}
        for workers in args.workers for count in args.populations for phase in args.phases for mode in args.modes]
    output.mkdir(parents=True)
    report={'schema':'cybersand.rapier-production.phase-cost-campaign.v1','source':{'head':args.source,
        'tree':admission.git(root,'rev-parse',args.source+'^{tree}')},'apparatus':apparatus,
        'engine_sha256':admission.digest(engine),'backend':{k:v for k,v in backend.items() if k!='library'},
        'native':{k:v for k,v in native.items() if k!='library'},'profiles':profiles,'repetitions':args.repetitions,
        'ordering':'interleaved ABBA','rows':[],'complete':False,'ok':False,'host_before':matrix.host_context(),
        'performance_equivalence_claim':False,'owner_physical_acceptance':False,
        'scope':'Uninstrumented exact source versus additive diagnostic subclass; no production behavior correction'}
    workloads=matrix.load_module(ROOT/'tools/rapier_synthesis/run_workloads.py','phase_cost_workloads')
    deadline=time.monotonic()+args.wall_budget
    try:
        with tempfile.TemporaryDirectory(prefix='cybersand-phase-cost-') as temporary:
            stages,inventory={},{}
            for name in NAMES:
                destination=Path(temporary)/name;destination.mkdir()
                inventory[name]=stage(root,args.source,destination,backend,native,name=='instrumented')
                stages[name]=destination
                with (output/(name+'-import.log')).open('wb') as stream:
                    process=subprocess.run([str(engine),'--headless','--audio-driver','Dummy','--path',str(destination/'godot'),
                        '--editor','--quit'],stdout=stream,stderr=subprocess.STDOUT,timeout=120)
                text=(output/(name+'-import.log')).read_text(errors='replace')
                admission.require(process.returncode==0 and 'ERROR:' not in text,'Phase-cost import failed')
            report['staging']=inventory
            for block,name,case,repeat in matrix.schedule(profiles,NAMES,args.repetitions,'interleaved'):
                remaining=deadline-time.monotonic();admission.require(remaining>1,'Attribution exhausted wall budget')
                directory=output/('block-%02d-%s'%(block,name))/('w%d'%case['workers']);directory.mkdir(parents=True,exist_ok=True)
                row=workloads.run(stages[name],engine,directory,dict(case,backend='owned'),repeat,min(120,remaining))
                result=original.inspect_attempt(directory,row)
                row.update(configuration=name,profile_key='w%d-%s'%(case['workers'],case['id']),block=block,
                    observation_cost=observation.inspect_observation_result(result),
                    phase_cost=inspect_phases(result,name=='instrumented'))
                report['rows'].append(row);matrix.write(output/'summary.json',report)
                print(name,row['profile_key'],row['status'],flush=True)
            report['source_drift']={name:matrix.project_inventory(stages[name])!=inventory[name] for name in NAMES}
            report['complete']=len(report['rows'])==len(profiles)*len(NAMES)*args.repetitions and not any(report['source_drift'].values())
            report['ok']=report['complete'] and all(row['status']=='pass' for row in report['rows'])
    except (OSError,ValueError,KeyError,TypeError,subprocess.SubprocessError) as error:
        report['error']=type(error).__name__+': '+str(error)
    finally:
        report['host_after']=matrix.host_context();matrix.write(output/'summary.json',report)
    if report['ok']:
        try: matrix.write(output/'independent-readback.json',inspect_campaign(output))
        except (OSError,ValueError,KeyError,TypeError) as error:
            report['ok']=False;report['error']='Readback: '+str(error);matrix.write(output/'summary.json',report)
    print(json.dumps({'ok':report['ok'],'processes':len(report['rows']),'error':report.get('error')}))
    return 0 if report['ok'] else 1


if __name__=='__main__':
    raise SystemExit(main())
