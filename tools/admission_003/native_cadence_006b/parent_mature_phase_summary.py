#!/usr/bin/env python3
"""Read original Mature phases and authenticated captures without equal-work credit.

This is an additive analysis, not an admission reader. The original terminal,
source, process and scope validators remain authoritative. Incomplete originals
retain their last actual progress row; no missing phase is synthesized.
"""
from __future__ import annotations
import argparse
import collections
import hashlib
import json
import math
from pathlib import Path
import statistics
import struct


def require(ok, why):
    if not ok: raise ValueError(why)


def unique(pairs):
    out={}
    for k,v in pairs:
        require(k not in out,'Duplicate JSON key: '+k);out[k]=v
    return out


def parse(s):
    return json.loads(s,object_pairs_hook=unique,parse_constant=lambda v: (_ for _ in ()).throw(ValueError(v)))


def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()


def number(v):return type(v) in (int,float) and math.isfinite(v) and v>=0


def distribution(values):
    require(values and all(number(v) for v in values),'Invalid nonnegative duration distribution')
    a=sorted(values)
    return {'count':len(a),'sum':sum(a),'mean':statistics.fmean(a),'p50':a[math.ceil(.5*len(a))-1],
            'p95':a[math.ceil(.95*len(a))-1],'p99':a[math.ceil(.99*len(a))-1],'worst':a[-1],
            'percentile_method':'nearest-rank'}


def read(log, expected_sha=None):
    log=Path(log);raw=log.read_bytes()
    require(len(raw)<=128*1024*1024,'Unbounded original log')
    digest=hashlib.sha256(raw).hexdigest()
    require(expected_sha is None or digest==expected_sha,'Original log changed after supervisor receipt')
    lines=raw.decode('utf-8',errors='strict').splitlines()
    progress=[parse(l.split(' ',1)[1]) for l in lines if l.startswith('MEGAFLORA_PERFORMANCE_PROGRESS ')]
    terminal=[parse(l.split(' ',1)[1]) for l in lines if l.startswith('MEGAFLORA_PERFORMANCE_APP_RESULT ')]
    require(len(terminal)<=1,'Duplicated original terminal')
    out={'schema':'cybersand.006b.original-mature-phase-summary.v1','log_sha256':digest,
         'original_terminal_present':bool(terminal),'phase_analysis_only':True,
         'original_admission_replaced':False,'fixed_work_equality_demonstrated':False,
         'progress_rows':len(progress),'last_observed_progress':progress[-1] if progress else None}
    if not terminal:
        out['interpretation']='Censored/failed original: only retained progress is available; no completion or absent-phase estimate.'
        return out
    d=terminal[0]
    require(d['schema']=='cybersand.megaflora-performance.app.v1','Original Mature schema changed')
    out.update(source_identity=d['source_identity'],checks=d['checks'],reported_ok=d['ok'],failures=d['failures'])
    p=d['performance'];samples=d['samples'];groups=collections.defaultdict(list)
    for row in samples:
        require(row['phase'] in ('growth','mature-before-cut','damage-response','mature-after-cut'),'Unknown original sample phase')
        require(all(type(row[k]) is int and row[k]>=0 for k in ('tick','visited_cells','scheduled_jobs','eligible_cores','moves','world_generation')),
                'Invalid original work counter')
        require(number(row['native_ms']) and number(row['acknowledgement_ms']),'Invalid original sample duration')
        groups[row['phase']].append(row)
    phases={}
    for name,rows in groups.items():
        zero=[r for r in rows if all(r[k]==0 for k in ('visited_cells','scheduled_jobs','eligible_cores','moves'))]
        active=[r for r in rows if r not in zero]
        phases[name]={'sample_count':len(rows),'first_tick':rows[0]['tick'],'last_tick':rows[-1]['tick'],
                      'world_generations':sorted({r['world_generation'] for r in rows}),
                      'native_ms':distribution([r['native_ms'] for r in rows]),
                      'zero_work_counter_samples':len(zero),'active_counter_samples':len(active)}
        if name=='growth':
            phases[name]['sampling']='Latest published native tick once per rendered frame; not all native executions.'
            for label,pop in (('sampled_active_native_ms',active),('sampled_settled_native_ms',zero)):
                phases[name][label]=distribution([r['native_ms'] for r in pop]) if pop else None
        else:
            require(all(b['tick']==a['tick']+1 and b['world_generation']==a['world_generation'] for a,b in zip(rows,rows[1:])),
                    'Original literal Step sample sequence changed')
            phases[name]['step_acknowledgement_ms']=distribution([r['acknowledgement_ms'] for r in rows])
            phases[name]['sampling']='One original literal Step per sample, after completed authoritative image acknowledgement.'
    literal=groups['mature-before-cut']+groups['mature-after-cut']
    out['phases']=phases
    out['literal_rest_steps']={'count':len(literal),'all_zero_work_counters':all(all(r[k]==0 for k in ('visited_cells','scheduled_jobs','eligible_cores','moves')) for r in literal),
                              'acknowledgement_ms':distribution([r['acknowledgement_ms'] for r in literal]) if literal else None,
                              'reported_native_ms':distribution([r['native_ms'] for r in literal]) if literal else None}
    out['play_windows']=d['play_windows']
    out['play_window_scope']='Original completed tick count is read after pause acknowledgement; elapsed is recorded before requesting that pause. No exact native cadence is inferred from their quotient.'
    first_growth=next((r for r in progress if r['phase']=='growth'),None)
    out['pre_growth_engine_elapsed_seconds']=first_growth['elapsed_msec']/1000 if first_growth else None
    out['pre_growth_scope']='Engine-origin elapsed includes startup, UI, fixture installation and census; it is not an isolated shader compile duration.'
    out['physical_work_counts']={k:p.get(k) for k in ('cut_cells','cut_tick','response_steps','response_rest_steps','regrown_cut_cells','live_edit_cells','live_edit_tick')}
    out['cut_acknowledgement_ms']=p.get('cut_acknowledgement_ms')
    out['live_edit_plus_at_least_64_ticks_ms']=p.get('live_edit_acknowledgement_ms')
    out['censuses']={k:p.get(k) for k in ('seed_census','mature_census','recovered_census','live_edit_census','reopened_census')}
    out['reopening_scope']=p.get('persistence_scope')
    out['natural_shutdown_reported']=p.get('natural_shutdown')
    captures=[]
    for frame in d['frames']:
        name=frame['file'];require(Path(name).name==name and name.endswith('.png'),'Capture path escaped original artifact directory')
        candidates=list(log.parent.glob('*-artifacts/'+name))
        require(len(candidates)==1,'Original capture missing or ambiguous: '+name)
        image=candidates[0];data=image.read_bytes()
        require(hashlib.sha256(data).hexdigest()==frame['sha256'],'Original PNG bytes differ: '+name)
        require(data[:8]==b'\x89PNG\r\n\x1a\n' and data[12:16]==b'IHDR','Invalid PNG header')
        width,height=struct.unpack('>II',data[16:24]);require([width,height]==[frame['width'],frame['height']],'Capture dimensions differ')
        w=frame['publication_witness'];require(w['native_revision']==w['uploaded_revision']
            and w['world_generation']==w['uploaded_world_generation'],'Capture native/uploaded image identity differs')
        captures.append({'file':name,'bytes':len(data),'sha256':frame['sha256'],'width':width,'height':height,'publication_witness':w})
    out['captures']=captures
    out['capture_scope']='Exact retained PNG bytes and dimensions joined to original publication witnesses; visual/physical-owner acceptance remains separate.'
    return out


def campaign(path):
    path=Path(path);d=parse(path.read_text());require(d['schema']=='cybersand.006b.original-policy-abba.v1','Wrong original campaign')
    rows=[]
    for arm in d['executions']:
        process=arm['process'];directory=path.parent/arm['directory'];log=directory/process['log']
        summary=read(log,arm['log_sha256'])
        resources=process.get('process_tree_resources',{})
        rows.append({'order':arm['order'],'owner_policy':arm['owner_policy'],'supervisor_status':process['status'],
                     'natural_completion':process.get('natural_completion'),'seconds':process.get('seconds'),
                     'original_arm_failed':arm['failed'],'arm_errors':arm['errors'],
                     'sampled_whole_process_tree_cpu_seconds':resources.get('observed_cpu_seconds'),
                     'cpu_scope':'Original sampler across whole process including startup/retirement; not fixed-measured-tick CPU or energy.',
                     'phase_summary':summary})
    return {'schema':'cybersand.006b.original-mature-campaign-phases.v1','campaign_sha256':sha(path),
            'source':d['source'],'route':d['route'],'original_status':d['status'],'rows':rows,
            'fixed_work_equality_demonstrated':False,'admission_reader_replaced':False}


if __name__=='__main__':
    ap=argparse.ArgumentParser(description=__doc__);g=ap.add_mutually_exclusive_group(required=True)
    g.add_argument('--log',type=Path);g.add_argument('--campaign',type=Path);ap.add_argument('--output',type=Path,required=True)
    a=ap.parse_args();result=campaign(a.campaign) if a.campaign else read(a.log)
    a.output.parent.mkdir(parents=True,exist_ok=True);a.output.write_text(json.dumps(result,indent=2,sort_keys=True)+'\n')
    print(json.dumps({'output':str(a.output),'schema':result['schema'],'fixed_work_equality_demonstrated':False}))
