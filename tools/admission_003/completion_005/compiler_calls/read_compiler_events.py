#!/usr/bin/env python3
"""Fail-closed raw compiler-call trace reader; no application admission."""
from __future__ import annotations
import argparse,hashlib,json,math,re
from pathlib import Path


def require(v,m):
    if not v: raise ValueError(m)


def read_events(folder: Path):
    source=folder/'events.jsonl'
    require(source.is_file() and source.stat().st_size<=4*1024*1024,'Missing/excessive event journal')
    rows=[json.loads(x) for x in source.read_text().splitlines()]
    require(2<=len(rows)<=520 and rows[0].get('event')=='process_begin' and rows[-1].get('event')=='process_end','Complete natural process journal required')
    require(not any(r.get('event')=='observer_failure' for r in rows),'Observer reported failure')
    first,last=rows[0],rows[-1]
    require(first.get('debug_heap_policy')=='_NO_DEBUG_HEAP=1','Missing explicit standard-heap diagnostic policy')
    require(sum(r.get('event')=='process_begin' for r in rows)==sum(r.get('event')=='process_end' for r in rows)==1,'Duplicated process marker')
    require(first['pid']==last['pid'] and last['natural_exit'] is True and 0<=last['exit_code']<2**32,'Natural child identity differs')
    require(type(first['qpc_frequency']) is int and first['qpc_frequency']>0,'Invalid timing frequency')
    loaded=[r for r in rows if r.get('event')=='compiler_loaded'];require(len(loaded)==1,'Exactly one original compiler module required')
    require(loaded[0]['path'].lower().replace('\\','/').endswith('/system32/d3dcompiler_47.dll'),'Unexpected compiler module')
    calls=[];active={};threads=set();allowed={'process_begin','process_end','compiler_loaded','compiler_unloaded','compile_begin','compile_end'};module_active=False;unloaded=False;last_qpc=first['qpc']
    for row in rows:
        require(row.get('event') in allowed,'Unknown event')
        if 'qpc' in row:
            require(type(row['qpc']) is int and row['qpc']>=last_qpc,'Event clock reversed');last_qpc=row['qpc']
        if row['event']=='compiler_loaded':
            require(not module_active and not unloaded,'Duplicate/reloaded compiler');module_active=True
        elif row['event']=='compiler_unloaded':
            require(module_active and not active,'Compiler unload without live idle module');module_active=False;unloaded=True
        if row['event']=='compile_begin':
            require(module_active,'Compiler call outside loaded module lifetime')
            require(row['index']==len(calls) and row['index'] not in active and row['thread'] not in threads,'Duplicate/unordered/nested compiler begin')
            require(row['qpc']>=loaded[0]['qpc']>=first['qpc'],'Compiler begin predates module/process')
            require(row['input']==f"call-{row['index']:03}.hlsl",'Compiler input does not belong to this actual call ordinal')
            path=folder/row['input'];require(path.parent==folder and path.is_file() and not path.is_symlink(),'Unsafe or missing compiler input')
            raw=path.read_bytes();require(len(raw)==row['input_bytes'] and 0<len(raw)<=16*1024*1024,'Input bytes differ')
            require(hashlib.sha256(raw).hexdigest()==row['input_sha256'],'Captured input SHA256 differs from actual observed bytes')
            require(row['entry']=='main' and re.fullmatch('[pvghdc]s_[45]_[01]',row['profile']) is not None,'Unexpected actual shader target')
            require(type(row['flags']) is int and type(row['flags2']) is int and len(row['macros'])<32,'Compiler arguments differ')
            record=dict(row,input_sha256=hashlib.sha256(raw).hexdigest(),palette_program=b'f_m_material_colour' in raw)
            calls.append(record);active[row['index']]=record;threads.add(row['thread'])
        elif row['event']=='compile_end':
            require(row['index'] in active,'Missing/duplicate compiler return')
            record=active.pop(row['index']);require(record['thread']==row['thread'] and row['qpc']>=record['qpc'],'Compiler return identity or clock differs');threads.remove(row['thread'])
            require(type(row['hresult']) is int and 0<=row['hresult']<2**32,'Invalid HRESULT')
            expected=(row['qpc']-record['qpc'])/first['qpc_frequency']
            require(abs(row['wall_seconds']-expected)<=1e-6,'Wall time is not the actual QPC interval')
            for key in ['wall_seconds','compiler_thread_user_seconds','compiler_thread_kernel_seconds','process_user_seconds','process_kernel_seconds','observed_debug_event_handler_seconds']:
                require(type(row[key]) in (int,float) and math.isfinite(row[key]) and row[key]>=0,'Missing/nonfinite/negative CPU or time measurement')
            require(row['observed_debug_event_handler_seconds']<=row['wall_seconds']+1e-6,'Observed handler interval exceeds call interval')
            require(row['compiler_thread_user_seconds']<=row['process_user_seconds']+1e-6 and row['compiler_thread_kernel_seconds']<=row['process_kernel_seconds']+1e-6,'Thread CPU exceeds whole process CPU')
            record['return']=row
    require(not active and not threads and len(calls)==last['compiler_calls']>0,'Incomplete actual compiler population')
    require({p.name for p in folder.glob('*.hlsl')}=={c['input'] for c in calls},'Missing or unregistered retained input population')
    require(sum(c['input_bytes'] for c in calls)==last['retained_input_bytes']<=64*1024*1024,'Retained population differs')
    return {'schema':'cybersand.completion005.compiler-calls-readback.v2','status':'OBSERVED complete original compiler calls only','process':first,'termination':last,'compiler':loaded[0],'calls':calls,'palette_calls':[c for c in calls if c['palette_program']],'application_admission':False,'limitation':'Windows standard heap is explicitly requested to avoid debugger heap substitution. Observed handler intervals are bounded within each reported call interval; debug-event delivery and scheduling overhead remain unmeasured. Hardware debugger pauses and scheduling perturbation; separate helper calibration required. CPU identifies thread/process work, not a sampled call-stack attribution.'}


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--directory',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();r=read_events(a.directory.resolve());a.output.write_text(json.dumps(r,indent=2)+'\n');print(json.dumps({'status':r['status'],'calls':len(r['calls']),'palette_calls':len(r['palette_calls']),'actual_child_exit':r['termination']['exit_code']}));return 0
if __name__=='__main__':raise SystemExit(main())
