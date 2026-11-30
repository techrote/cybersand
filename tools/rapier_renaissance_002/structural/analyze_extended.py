#!/usr/bin/env python3
"""Reduce retained structural quality/lifecycle controls without pooling fixtures."""
import argparse
from collections import defaultdict
import gzip
import hashlib
import json
import math
from pathlib import Path
import statistics


def digest(path):return hashlib.sha256(path.read_bytes()).hexdigest()
def read(path):
    raw=path.read_bytes()
    return json.loads(gzip.decompress(raw) if path.name.endswith('.gz') else raw)
def distribution(values):
    values=sorted(values)
    return None if not values else {'median':statistics.median(values),'min':values[0],'max':values[-1],'n':len(values)}


def independent_mass(rectangles,expected):
    width,height=map(int,expected['bounds']);assert [width,height]==expected['bounds']
    mask=bytearray(width*height);points=[]
    for raw in rectangles:
        x,y,w,h=map(int,raw);assert [x,y,w,h]==raw
        assert w>0 and h>0 and 0<=x<x+w<=width and 0<=y<y+h<=height
        for cy in range(y,y+h):
            for cx in range(x,x+w):
                assert mask[cy*width+cx]==0;mask[cy*width+cx]=1;points.append((cx+.5,cy+.5))
    assert hashlib.sha256(mask).hexdigest()==expected['union_sha256']
    extra=expected.get('mass_extra_cells',[]);assert len(extra)==len({tuple(v) for v in extra})
    for raw in extra:
        x,y=map(int,raw);assert [x,y]==raw
        assert 0<=x<width and 0<=y<height and mask[y*width+x]==0
        points.append((x+.5,y+.5))
    mass=len(points);com=[math.fsum(p[k] for p in points)/mass for k in [0,1]]
    inertia=math.fsum((x-com[0])**2+(y-com[1])**2+1/6 for x,y in points)
    assert mass==expected['mass'] and max(abs(x-y) for x,y in zip(com,expected['com']))<1e-10
    assert abs(inertia-expected['inertia'])<1e-6
    return {'mass':mass,'com':com,'inertia':inertia}


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--archive',required=True,type=Path);p.add_argument('--output',required=True,type=Path)
    args=p.parse_args()
    if args.output.exists():p.error('output exists')
    inventory=read(args.archive/'archive-inventory.json')
    for name,expected in inventory['files'].items():assert digest(args.archive/name)==expected
    groups=defaultdict(list);terrain=defaultdict(list);failures=[];trials=[]
    for experiment in inventory['experiments']:
        path=args.archive/experiment['path'];data=read(path)
        if not data.get('ok',False):failures.append({'experiment':experiment['path'],'build':data.get('build'),'run':data.get('run'),'result':data.get('result')})
        for record in data.get('results',[]):
            archive=path.parent/record['trace_file'];assert digest(archive)==record['trace_sha256']
            packet=read(archive);trace=packet['trace'];spec=trace.get('fixture',{})
            if data['schema'].endswith('.terrain.v1'):
                for row in trace['rows']:
                    assert row['actual']['union_readback_matches']
                    key=(experiment['path'],record['count'],row['operation'])
                    terrain[key].append({'repetition':record['repetition'],'queue_usec':row['queue_usec'],'process_usec':row['process_usec'],
                        'process_plus8_usec':row['process_usec']+sum(step['outer_usec'] for step in row['steps']),
                        'retained_rids':row['retained_rids'],'processed_chunks':row['processed_chunks'],'remaining_chunks':row['remaining_chunks']})
                continue
            if not trace.get('schema','').startswith('cybersand.rr002.structural.physics.'):continue
            assert trace['ok'] and not trace['errors']
            independent_mass(spec['before'],spec['original_oracle']);independent_mass(spec['after'],spec['changed_oracle'])
            changes={c['tick']:c for c in spec.get('mutations',[])}
            transitions=[];moments_error=0
            for mutation in trace['mutation_records']:
                tick=mutation['tick'];expected=spec['original_oracle'] if spec['variant']=='unchanged_control' else changes.get(tick,{}).get('oracle',spec['changed_oracle'])
                rectangles=spec['before'] if spec['variant']=='unchanged_control' else changes.get(tick,{}).get('rectangles',spec['after'])
                moments=independent_mass(rectangles,expected);actual=mutation['after']
                assert mutation['actual_shape_count']==len(rectangles)
                for value,want in [(actual['mass'],moments['mass']),(actual['inertia'],moments['inertia']),
                    (actual['com_x'],moments['com'][0]),(actual['com_y'],moments['com'][1])]:
                    error=abs(value-want)/(1+abs(want));moments_error=max(moments_error,error);assert error<1e-6
                steps=[r for r in trace['timings'] if tick<=r[0]<tick+8];assert len(steps)==8
                transitions.append({'tick':tick,'install_usec':mutation['install_usec'],'transition8_usec':mutation['install_usec']+sum(x[3] for x in steps),
                    'retained_rids':mutation['retained_rids'],'geometry_call_usec':mutation.get('geometry_call_usec'),
                    'joint_rebind_usec':mutation.get('joint_rebind_usec',0),'shape_transform_refresh_usec':mutation.get('shape_transform_refresh_usec',0)})
            post=[r for r in trace['samples'] if r['tick']>=spec['settle_steps']];tail=post[-120:]
            queries=trace.get('query_observations',[])
            assert all(row['erased']['own_body_hit']==row['erased']['expected_own_body_hit'] and row['retained']['own_body_hit'] for row in queries)
            boundary=trace.get('boundary_queries_after_final_step',[])
            result={'id':record['id'],'repeat':record['repeat'],'trace_sha256':record['trace_sha256'],
                'transition_count':len(transitions),'transition_total_usec':sum(r['transition8_usec'] for r in transitions),
                'within_process_transition_usec':distribution([r['transition8_usec'] for r in transitions]),
                'within_process_install_usec':distribution([r['install_usec'] for r in transitions]),
                'max_mass_property_relative_error':moments_error,'point_query_pairs':len(queries),
                'final_floor_gap':post[-1]['floor_gap'],'tail_floor_gap':distribution([r['floor_gap'] for r in tail]),
                'max_post_penetration':max(r['floor_penetration'] for r in post),
                'max_abs_post_omega':max(abs(r['omega']) for r in post),'final_sleeping':post[-1]['sleeping'],
                'COM_y_change':trace['mutation_records'][-1]['after']['com_y']-trace['mutation_records'][0]['before']['com_y'],
                'boundary_observations':boundary,'transitions':transitions,
                'neighbor_final_samples':trace.get('neighbor_last_samples',[])}
            if 'world_anchor_error' in post[0]:
                result['anchor_error_max']=max(r['world_anchor_error'] for r in post)
                result['anchor_error_final']=post[-1]['world_anchor_error'];result['reported_joint_types']=sorted({r['joint_type'] for r in post})
            if spec['motion']=='slide':result['horizontal_COM_travel']=post[-1]['world_com_x']-trace['mutation']['after']['world_com_x']
            key=(experiment['path'],spec['family'],spec['motion'],spec['variant'],record['initial_shapes'],spec.get('neighbor_bodies',0))
            groups[key].append(result);trials.append(result)
    output_groups=[]
    for key,rows in sorted(groups.items()):
        experiment,family,motion,variant,count,neighbors=key
        result={'experiment':experiment,'family':family,'motion':motion,'variant':variant,'initial_shapes':count,'neighbors':neighbors,'processes':len(rows),
            'per_process_transition_total_usec':distribution([r['transition_total_usec'] for r in rows]),
            'per_process_transition_median_usec':distribution([r['within_process_transition_usec']['median'] for r in rows]),
            'final_floor_gap':distribution([r['final_floor_gap'] for r in rows]),'post_penetration_max':max(r['max_post_penetration'] for r in rows),
            'COM_y_change_values':sorted({r['COM_y_change'] for r in rows}),'process_results':rows}
        if 'anchor_error_max' in rows[0]:result['anchor_error_max']=max(r['anchor_error_max'] for r in rows)
        if 'horizontal_COM_travel' in rows[0]:result['horizontal_COM_travel']=distribution([r['horizontal_COM_travel'] for r in rows])
        output_groups.append(result)
    terrain_groups=[]
    for (experiment,count,operation),rows in sorted(terrain.items()):
        terrain_groups.append({'experiment':experiment,'count':count,'operation':operation,'processes':len(rows),
            **{key:distribution([row[key] for row in rows]) for key in ['process_usec','process_plus8_usec','queue_usec']},'process_results':rows})
    output={'schema':'cybersand.rr002.structural.extended-analysis.v1','archive_inventory_sha256':digest(args.archive/'archive-inventory.json'),
        'analyzer_sha256':digest(Path(__file__)),'archive_verified':True,'physics_trials':len(trials),'groups':output_groups,'terrain_groups':terrain_groups,
        'failures':failures,'limits':['Per-edit observations in one process are correlated; repetition is the fresh-process boundary.',
            'Transition sums cover installation and eight following steps, not all between-edit time or the settling tail.',
            'Valid source receipts, equal local geometry and successful point queries are distinct from contact and constraint quality.',
            'Three-process ranges are descriptive, not confidence intervals or owner acceptance thresholds.']}
    args.output.parent.mkdir(parents=True,exist_ok=True)
    encoded=(json.dumps(output,indent=2)+'\n').encode()
    args.output.write_bytes(gzip.compress(encoded,mtime=0) if args.output.name.endswith('.gz') else encoded)
    print(json.dumps({'physics_trials':len(trials),'physics_groups':len(output_groups),'terrain_groups':len(terrain_groups),'retained_execution_failures':len(failures),'ok':True}))


if __name__=='__main__':main()
