import pathlib,subprocess,json,time,hashlib,statistics,math,os,platform,sys
root=pathlib.Path(sys.argv[1]).resolve()
output=root/'results'
output.mkdir(exist_ok=False)
roles=('baseline','frozen','candidate')
orders=[]
for repeat in range(12):
 rotated=roles[repeat%3:]+roles[:repeat%3]
 orders.append(rotated if (repeat//3)%2==0 else rotated[::-1])
metadata={'schema':'cybersand.material-closure-003.ordinary-triplet.v1','host':platform.platform(),'cpu_model':next(l.strip() for l in pathlib.Path('/proc/cpuinfo').read_text().splitlines() if l.startswith('model name')),'affinity':[3,4,5,6],'compiler':subprocess.check_output(['g++','--version'],text=True).splitlines()[0],'cases':[[512,4],[1024,4],[512,1]],'orders':orders,'other_host_work':'Other material and Rapier lanes share this host; task affinity is not exclusive hardware or a replacement for AMD qualification.','binaries':{r:hashlib.sha256((root/(r+'-ordinary')).read_bytes()).hexdigest() for r in roles},'started_utc':time.strftime('%Y-%m-%dT%H:%M:%SZ',time.gmtime())}
metadata['build_custody']=json.loads((root/'build-custody.json').read_text())
metadata['controller_sha256']=hashlib.sha256(pathlib.Path(__file__).read_bytes()).hexdigest()
metadata['load_at_start']=list(os.getloadavg())
(output/'execution.json').write_text(json.dumps(metadata,indent=2)+'\n')
rows=[]
for side,workers in metadata['cases']:
 for repeat,order in enumerate(orders):
  for role in order:
   cmd=['taskset','-c','3-6',str(root/(role+'-ordinary')),'--scene','active_liquids','--size',str(side),'--workers',str(workers),'--ticks','128','--warmup','32','--seed','807']
   start=time.monotonic();proc=subprocess.run(cmd,capture_output=True,text=True,timeout=300)
   name=f'{side}-w{workers}-r{repeat:02d}-{role}'
   (output/(name+'.stdout')).write_text(proc.stdout);(output/(name+'.stderr')).write_text(proc.stderr)
   receipt={'command':cmd,'returncode':proc.returncode,'wall_seconds':time.monotonic()-start,'natural_exit':proc.returncode>=0}
   (output/(name+'-process.json')).write_text(json.dumps(receipt,indent=2)+'\n')
   if proc.returncode:raise RuntimeError(name+' exited '+str(proc.returncode))
   row=json.loads(proc.stdout)
   assert row['workers']==row['observed_workers']==workers
   assert row['first_tick']==32 and row['last_tick']==160 and len(row['tick_ms'])==128
   assert row['living_cells']==0 and row['nano_cells']==0
   assert math.isclose(sum(row['tick_ms']),row['elapsed_ms'],rel_tol=1e-9,abs_tol=1e-9)
   for key,q in [('median_tick_ms',.5),('p95_tick_ms',.95),('p99_tick_ms',.99)]:
    assert math.isclose(row[key],sorted(row['tick_ms'])[math.ceil(q*128)-1],rel_tol=1e-9)
   row.update(role=role,repeat=repeat,command=cmd,wall_seconds=receipt['wall_seconds'])
   rows.append(row)
   with (output/'runs.jsonl').open('a') as f:f.write(json.dumps(row)+'\n')
   print(name,round(row['ticks_per_second'],3),'p99',row['p99_tick_ms'],flush=True)
 summaries=[]
 for size,w in metadata['cases']:
  case=[r for r in rows if r['side']==size and r['workers']==w]
  if len(case)!=36:continue
  equality=('setup_tuple_digest','final_tuple_digest','visited_cells','moved_cells','scheduled_cores','water_quantity','mean_active_blocks','maximum_active_blocks')
  assert all(len({r[k] for r in case})==1 for k in equality)
  summaries_for_roles={r:{k:statistics.median(x[k] for x in case if x['role']==r) for k in ['ticks_per_second','median_tick_ms','p95_tick_ms','p99_tick_ms']} for r in roles}
  for r in roles:
   summaries_for_roles[r]['per_repeat_p99_ms']=[x['p99_tick_ms'] for x in case if x['role']==r]
   summaries_for_roles[r]['worst_tick_ms']=max(x['maximum_tick_ms'] for x in case if x['role']==r)
  ratios={r:{reference:{'throughput':summaries_for_roles[r]['ticks_per_second']/summaries_for_roles[reference]['ticks_per_second'],'p99':summaries_for_roles[r]['p99_tick_ms']/summaries_for_roles[reference]['p99_tick_ms'],'p95':summaries_for_roles[r]['p95_tick_ms']/summaries_for_roles[reference]['p95_tick_ms'],'p50':summaries_for_roles[r]['median_tick_ms']/summaries_for_roles[reference]['median_tick_ms']} for reference in ['baseline','frozen']} for r in ['frozen','candidate']}
  summaries.append({'size':size,'workers':w,'roles':summaries_for_roles,'ratios':ratios,'identical_work':{k:case[0][k] for k in equality},'epoch_wraps':[]})
 (output/'summary.json').write_text(json.dumps({'disposition':'DEVELOPMENT_ONLY_NOT_AMD_ADMISSION','all_original_samples_retained':True,'groups':summaries},indent=2)+'\n')
assert len(rows)==108 and sum(len(r['tick_ms']) for r in rows)==13824
assert all(hashlib.sha256((root/(r+'-ordinary')).read_bytes()).hexdigest()==metadata['binaries'][r] for r in roles)
print('COMPLETE: 108 processes; 13,824 measured intervals; all original observations retained',flush=True)
