#!/usr/bin/env python3
"""Independent offline readback of R5 retained engine artifacts (not solver execution)."""
import argparse, hashlib, json, math, pathlib, statistics, zipfile
try:
    from orjson import loads
except ImportError:
    loads = json.loads
R5='26dc800174644d561a82a6406b2afe6d83bfba8b'; REF='caee385d5dc09e1f193d3db97b12d32a08be118b'
TREES={'candidate':'4557a8b6ec0f9ceaec9282e8a16a40a9e452f9e2','baseline':'a710810202326a855600dac39127351d6a0c9d41'}
PROFILES=dict(zip(['empty','intact16','single_cut','same_parent','multiple_parents','mixed_compact_native','dense4096'],zip([0,0,9,192,54,18,4096],[0,0,1,3,6,6,16])))
def check(c,m):
    if not c: raise ValueError(m)
def sha(b): return hashlib.sha256(b).hexdigest()
def q(a):
    a=sorted(a)
    return {k:a[math.ceil(v*len(a))-1] for k,v in [('p50',.5),('p95',.95),('p99',.99)]}|{'max':a[-1]} if a else {}
def read(z,n): return loads(z.read(n))
def verify_source(z,ref,p):
    inp=read(z,p+'-matched/inputs.json'); out={}
    for side,ar,commit in [('baseline',ref,REF),('candidate',z,R5)]:
        stem=p+'-native/'; sup=ar.read(stem+'m5-source-inputs.json'); s=loads(sup); m=read(ar,stem+'native-candidate.json'); src=inp['sources'][side]; rt=inp['runtimes'][side]
        check(s['commit']==src['source']==commit and s['tree']==src['tree']==TREES[side] and s['inputs']==src['inputs'] and s['clean'], 'source inventory mismatch')
        check(sha(sup)==rt['complete_m5_source_inventory_sha256'] and m==rt['native']['manifest'], 'supplement or native manifest differs')
        binary=ar.read(stem+m['artifact']); check(sha(binary)==rt['native']['runtime_sha256'], 'native binary hash')
        out[side]={'commit':commit,'tree':s['tree'],'inputs':len(s['inputs']),'supplement_sha256':sha(sup),'native_sha256':sha(binary),'declaration':src['inventory_declaration'],'rapier_sha256':rt['rapier_sha256'],'engine_sha256':rt['engine_sha256']}
    check(out['candidate']['rapier_sha256']==out['baseline']['rapier_sha256'] and out['candidate']['engine_sha256']==out['baseline']['engine_sha256'],'runtime drift')
    return out

def perf(z,p):
    samples={}; inventory={}; maxad={}; maxbridge={}; mem={}
    for side in ['baseline','candidate']:
      maxad[side]=maxbridge[side]=0; mem[side]=[]
      for prof,(n,ad) in PROFILES.items():
       for w in [1,2,4,6]:
        for r in range(3):
         stem=f'{p}-matched/{side}-{prof}-w{w}-r{r}'; b=z.read(stem+'.log'); receipt=read(z,stem+'.process.json')
         check(sha(b)==receipt['log_sha256'] and receipt['joined'] and receipt['returncode']==0 and not receipt['diagnostics'],'process receipt '+stem)
         terms=[loads(l.split(b' ',1)[1]) for l in b.splitlines() if l.startswith(b'M5_RENAISSANCE_BENCHMARK ')]; check(len(terms)==1,'terminal count'); t=terms[0]
         check(t['ok'] and not t['failures'] and t['profile']==prof and t['workers_requested']==w and t['canonical_405_matched_cases']=='NOT_RUN' and not t['physical_owner_acceptance'],'benchmark semantics')
         rows=t['samples']; N=400 if prof=='dense4096' else 192; check(len(rows)==t['intervals_required']==N and t['initial_motion_active']==n==t['peak_motion_active'] and len(t['admissions'])==ad,'population mismatch')
         prev=n
         for i,x in enumerate(rows):
          check(x['interval']==i and x['tick']==i+rows[0]['tick'] and x['motion_active_before']==prev and x['motion_active']+x['deposited']==n,'tick/custody'); prev=x['motion_active']
          check(all(math.isfinite(x[k]) and x[k]>=0 for k in ['owner_interval_usec','native_tick_usec','motion_ns','publication_ns','last_mechanical_segment_usec','status_observation_usec']),'timing')
         check(prev==t['final_motion_active'] and prev+t['final_deposited']==n,'final custody')
         stages=[]; geom=[]
         for a in t['admissions']:
          check(a['accepted'] and all(s['accepted'] and s['duration_usec']>=0 for s in a['stages']) and sum(s['duration_usec'] for s in a['stages'])<=a['whole_admission_usec'],'admission')
          stages.extend(s['duration_usec'] for s in a['stages']);geom.extend(s['duration_usec'] for s in a['stages'] if s['operation']=='geometry')
         d={'owner':q([x['owner_interval_usec'] for x in rows]),'loaded':q([x['owner_interval_usec'] for x in rows if x['motion_active_before']]),'native':q([x['native_tick_usec'] for x in rows]),'motion':q([x['motion_ns']/1000 for x in rows]),'publication':q([x['publication_ns']/1000 for x in rows]),'last_mechanical_segment':q([x['last_mechanical_segment_usec'] for x in rows]),'status':q([x['status_observation_usec'] for x in rows]),'geometry':q(geom),'bridge':q(stages),'admission':q([a['whole_admission_usec'] for a in t['admissions']])}
         for a,k in [('admission',maxad),('bridge',maxbridge)]: k[side]=max(k[side],d[a].get('max',0))
         memory=[loads(l.split(b' ',1)[1]) for l in b.splitlines() if l.startswith(b'M5_BENCHMARK_PROCESS_MEMORY ')];check(len(memory)==1,'memory receipt');mem[side].append(memory[0].get('peak_rss_bytes'))
         samples[side,prof,w,r]=(d,t['traces']);inventory[stem]=receipt['log_sha256']
    ratios={}; adverse=[]; native_regress=[]
    for prof in PROFILES:
     for w in [1,2,4,6]:
      for k in samples['baseline',prof,w,0][0]:
       for quant in ['p50','p95','p99','max']:
        vals=[]
        for r in range(3):
         a,at=samples['baseline',prof,w,r];b,bt=samples['candidate',prof,w,r];check(at==bt,'semantic trace mismatch')
         if a[k].get(quant,0)>0 and quant in b[k]:
          v=b[k][quant]/a[k][quant];vals.append(v)
          if v>1 and k in ('loaded','native') and quant=='p99': adverse.append([prof,w,r,k,v])
        if vals:
         v=statistics.median(vals);ratios[f'{prof}/w{w}/{k}/{quant}']=v
         if k=='native' and quant=='p99' and v>1:native_regress.append([prof,w,v])
    return {'processes':len(samples),'pairs':len(samples)//2,'strata':len(PROFILES)*4,'all_sampled_traces_equal':True,'median_repeat_ratios':ratios,'p99_adverse_repeats':adverse,'native_p99_adverse_strata':native_regress,'max_admission_us':maxad,'max_bridge_us':maxbridge,'process_memory_max_bytes':{s:max(x for x in v if x is not None) for s,v in mem.items()},'memory_scope':'Godot child RSS' if p=='linux' else 'console launcher only; actual engine NOT_MEASURED','frame_gaps':'NOT_ISOLATED','raw_log_sha256':inventory}

def science(z,p,reg):
    result={}; rawhash={}; allpartial=set(); capacity=set(); focused={}
    def fixture(r):
        spec=r['input']; cid=r['case_id']; check(cid in reg and sha(spec['original_fixture_json'].encode())==reg[cid]==spec['original_fixture_sha256'] and not spec['original_matched_execution'],'fixture identity '+cid);return cid
    def trajectory(r):
        cid=fixture(r); spec=r['input']; rows=r['rows']; n=len(rows); init=r['initial']; seg=int(spec['segments_per_interval']);check(n<=120 and all(x['tick']==init['tick']+i and x['physics_step']==init['physics_step']+i*seg for i,x in enumerate(rows,1)),'completed steps '+cid)
        check(n==120 or 'failure' in r,'missing failure');return n
    for lane,expected in [('motion',60),('native',65),('compact-rest',15)]:
     stem=f'{p}-original-{lane}/actual-original-{lane}';receipt=read(z,stem+'.process.json'); h=hashlib.sha256(); counts=[]; ids=set(); failed=[]; overlap=[]; admissions=[]
     with z.open(stem+'.log') as f:
      for line in f:
       h.update(line)
       marker=line.split(b' ',1)[0]
       if (marker.endswith(b'PAIR_RESULT') and marker.startswith(b'M5_ORIGINAL_')) or marker==b'M5_ORIGINAL_COMPACT_REST_PAIR':
        obj=loads(line.split(b' ',1)[1]);cid=obj['case_id'];check(cid not in ids and len(obj['records'])==2,'pair identity');ids.add(cid)
        for r in obj['records']:
         check(r['case_id']==cid,'pair identity mismatch');n=trajectory(r);counts.append(n)
         if n<120:
          a=r['rows'][-1]['physical'];b=r['final']['physical'];delta=math.dist(a['pose'][:2],b['pose'][:2]);angle=abs(math.remainder(b['pose'][2]-a['pose'][2],2*math.pi));failed.append([cid,r['representation'],n+1,delta,angle,r['final']['physics_step']-r['rows'][-1]['physics_step']]);focused[cid]={'initial_full':obj['records'][0]['initial']['physical'],'initial_compact':r['initial']['physical'],'previous_pose':a['pose'],'refused_pose':b['pose'],'failure_interval':n+1}
         if lane=='native' and r['representation']=='native':
          for i,x in enumerate(r['rows'],1):
           for c in x['native_target_cells']:
            if c['mask']:
             overlap.append([cid,i,c['x'],c['y'],c['mask']]);
             if cid.startswith('M5-v1-0291-'):
              b=x['retained_physical'];px,py,th=b['pose'];corners=[]
              for s in b['shapes']:
               hx,hy=s['half_extents'];tx,ty=s['transform'][-2:];corners.extend(px+(tx+dx)*math.cos(th)-(ty+dy)*math.sin(th) for dx in [-hx,hx] for dy in [-hy,hy])
              focused.setdefault(cid,{'overlap':[]})['overlap'].append({'interval':i,'cell':[c['x'],c['y']],'mask':c['mask'],'rightmost_x_minus_cell_left':max(corners)-c['x']})
       elif marker==b'M5_ORIGINAL_COMPACT_REST_ADMISSION':
        a=loads(line.split(b' ',1)[1]);cid=fixture(a);admissions.append(cid)
     check(h.hexdigest()==receipt['log_sha256'] and receipt['joined'] and not receipt['diagnostics'] and receipt['terminal_count']==1,'science receipt');check(len(ids)==expected and len(counts)==expected*2,'science denominator '+lane);allpartial|=ids;rawhash[stem]=h.hexdigest();result[lane]={'identities':len(ids),'trajectories':len(counts),'completed_trajectories':sum(n==120 for n in counts),'completed_intervals':sum(counts),'failures':failed,'protected_occupancy':overlap,'census_ids':len(set(admissions))}
    stem=p+'-engine/test_object_shard_m5_original_cover_followup';b=z.read(stem+'.log');receipt=read(z,stem+'.process.json');check(sha(b)==receipt['log_sha256'] and receipt['joined'] and receipt['returncode']==0,'cover receipt');t=read(z,stem+'.terminal.json');check(t['ok'] and t['original405_matched_execution_count']==0 and len(t['records'])==4 and len(t['capacity_refusals'])==3,'cover population')
    allpartial|={fixture(r) for r in t['records']};check(sum(trajectory(r) for r in t['records'])==480,'cover intervals');capacity={r['case_id'] for r in t['capacity_refusals']};check(len(capacity)==3 and capacity<=reg.keys() and not (capacity&allpartial),'capacity identities');check(len(allpartial)==127,'partial population');rawhash[stem]=sha(b)
    return {'denominator':len(reg),'exact_matched':0,'partial_ids':sorted(allpartial),'capacity_only_ids':sorted(capacity),'unobserved_ids':sorted(reg.keys()-allpartial-capacity),'lanes':result,'focused':focused,'raw_log_sha256':rawhash}

def main():
    a=argparse.ArgumentParser();a.add_argument('platform',choices=['linux','windows']);a.add_argument('r5');a.add_argument('reference');a.add_argument('output');v=a.parse_args();p=v.platform
    with zipfile.ZipFile(v.r5) as z,zipfile.ZipFile(v.reference) as r:
     regs=[]
     for ar in [z,r]:
      d=read(ar,p+'-engine/common-405-execution-register.json');check(d['case_count']==405 and d['matched_executions']==0 and all(x['matched_status']=='NOT_RUN' for x in d['cases']),'original register');regs.append({x['case_id']:x['fixture_sha256'] for x in d['cases']})
     check(regs[0]==regs[1] and len(regs[0])==405,'register identity drift')
     out={'platform':p,'source_custody':verify_source(z,r,p),'performance':perf(z,p),'science':science(z,p,regs[0]),'original_register':regs[0]}
     pathlib.Path(v.output).write_text(json.dumps(out,indent=2,sort_keys=True)+'\n');print(p,'PASS retained evidence readback; physical adverse outcomes preserved')
if __name__=='__main__': main()
