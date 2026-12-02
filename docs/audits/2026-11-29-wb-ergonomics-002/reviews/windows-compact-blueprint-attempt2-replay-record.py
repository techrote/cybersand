import json,hashlib,math,itertools,statistics
from pathlib import Path
BASE=Path('/workspace/scratch/a3c140785e6e/evidence/remote-receipts/producer-15326105655')
SRC='421376abe3ce60b33368c9822f6b25c3d3765edd'; TREE='4577e81c4f70967a423200d4f50436da92fb6b4d'
def sha(b):return hashlib.sha256(b).hexdigest()
def canon(v):return (json.dumps(v,sort_keys=True,ensure_ascii=False,separators=(',',':'),allow_nan=False)+'\n').encode()
def read(p):return json.loads(p.read_bytes())
def pct(v,p):
 a=sorted(v);x=(len(a)-1)*p/100;l=math.floor(x);h=math.ceil(x);return a[l]+(a[h]-a[l])*(x-l)
def stats(v):return {'count':len(v),'min':min(v),'median':statistics.median(v),'max':max(v)}
def paired(v):
 samples=[statistics.median(a) for a in itertools.product(v,repeat=len(v))]
 return dict(stats(v),values=v,descriptive_bootstrap95=[pct(samples,2.5),pct(samples,97.5)])
def target(x):return 'above_diagnostic_target' if x[0]>5 else ('within_sample_diagnostic_target' if x[1]<=5 else 'inconclusive_interval_crosses_target')
errors=[]
def ck(v,m):
 if not v:errors.append(m)
def eq(a,b,label):
 if isinstance(a,(float,int)) and not isinstance(a,bool) and isinstance(b,(float,int)) and not isinstance(b,bool):ck(math.isclose(a,b,rel_tol=1e-10,abs_tol=1e-10),label)
 elif isinstance(a,dict):
  for k,v in a.items():ck(isinstance(b,dict) and k in b,label+'.'+k+' present');eq(v,b.get(k) if isinstance(b,dict) else None,label+'.'+k)
 elif isinstance(a,list):
  ck(isinstance(b,list) and len(a)==len(b),label+' length')
  if isinstance(b,list):
   for i,(x,y) in enumerate(zip(a,b)):eq(x,y,label+'['+str(i)+']')
 else:ck(a==b,label)
results=[]
for root in ['wb-windows-benchmark','wb-windows-blueprint']:
 p=BASE/root; before={str(f.relative_to(p)):sha(f.read_bytes()) for f in p.rglob('*') if f.is_file()}
 reg=read(p/'registration.json'); campaign=read(p/'campaign.json'); summary=read(p/'summary.json'); rh=sha((p/'registration.json').read_bytes())
 ck(reg['source']=={'source_commit':SRC,'source_tree':TREE},root+' source')
 ck(campaign['registration_sha256']==rh==summary['registration_sha256'],root+' registration')
 ck(reg['source_inputs']['sha256']==campaign['source_inputs_after_sha256']==summary['source_inputs_sha256'],root+' source continuity')
 ck(reg['source_inputs']['matches_committed_inputs'] and not reg['source_inputs']['local_delta_paths'],root+' declared exact input population')
 ck(len(reg['source_inputs']['files'])==560,root+' source path count')
 ck(campaign['engine_after_sha256']==reg['engine']['sha256'],root+' engine continuity')
 ck(campaign['runtime_after']==reg['runtime'],root+' native runtime continuity')
 ck(not summary['errors'],root+' original errors')
 ck([a['id'] for a in reg['schedule']]==[a['id'] for a in campaign['arms']],root+' complete exact order')
 bysummary={a['id']:a for a in summary['arms']}; arms={}; records=[]
 for scheduled,row in zip(reg['schedule'],campaign['arms']):
  aid=row['id']; droot=p/aid;receipt=read(droot/'receipt.json'); d=read(droot/'measurement.json')
  ck(sha((droot/'receipt.json').read_bytes())==row['receipt_sha256'],aid+' receipt hash')
  ck(receipt['arm']==scheduled,aid+' registered arm')
  ck(receipt['registration_sha256']==rh,aid+' receipt registration')
  ck(set(receipt['files'])=={'measurement.json','process.log','workload.png'},aid+' exact original file membership')
  proc=receipt['process'];ck(proc['exit_code']==0 and proc['timed_out'] is False,aid+' clean original process')
  ck(proc['log_sha256']==receipt['files']['process.log'],aid+' process log hash')
  argv=proc['argv'];ck('--headless' not in argv and 'res://tests/measure_workbench_netgraph.gd' in argv and 'opengl3_angle' in argv and '--render-thread' in argv and 'safe' in argv,aid+' actual graphical route')
  for f,h in receipt['files'].items():ck(sha((droot/f).read_bytes())==h,aid+' original file '+f)
  ck(d['source_commit']==SRC,aid+' measured source');ck(not d['failures'],aid+' measured failures')
  ck(d['world_generation_start']==d['world_generation_end'],aid+' World continuity')
  ck(d['warmup_elapsed_seconds']>=reg['warmup_seconds'],aid+' full warmup')
  ck(d['elapsed_seconds']>=reg['measurement_seconds'],aid+' full measurement')
  fr=d['frame_intervals_ms'];n=len(fr);elapsed=d['elapsed_seconds'];ck(n>0 and all(isinstance(x,(int,float)) and math.isfinite(x) and x>0 for x in fr),aid+' raw intervals')
  start=d['observer_start'];end=d['observer_end'];ks=['processing_calls','processing_cpu_usec','sampling_calls','sampling_cpu_usec','presentation_calls','presentation_cpu_usec','draw_calls','draw_submission_cpu_usec','sample_count','frame_observations'];delta={k:end[k]-start[k] for k in ks}
  ck(all(v>=0 for v in delta.values()),aid+' counter monotonicity')
  arrs={k:{'count':len(d[k]),'canonical_sha256':sha(canon(d[k]))} for k in ['frame_intervals_ms','observer_history_start_usec','observer_history_end_usec']}
  if scheduled['overlay']:
   ck(start['history_size']==end['history_size']==96,aid+' full recorded histories')
   for k in ['observer_history_start_usec','observer_history_end_usec']:
    a=d[k];ck(len(a)==96 and all(y-x>=200000 for x,y in zip(a,a[1:])),aid+' real 5Hz history '+k)
   ck(delta['processing_calls']==n,aid+' callback denominator')
  else:
   ck(all(start[k]==end[k]==0 for k in ks),aid+' absolute zero Off')
   ck(not d['observer_history_start_usec'] and not d['observer_history_end_usec'],aid+' empty Off history')
  metrics={'frame_count':n,'frame_p50_ms':pct(fr,50),'frame_p95_ms':pct(fr,95),'frame_p99_ms':pct(fr,99),'frame_max_ms':max(fr),'stalls_over_50ms':sum(x>50 for x in fr),'native_steps_per_second':(d['native_tick_end']-d['native_tick_start'])/elapsed,'material_publications_per_second':(d['material_serial_end']-d['material_serial_start'])/elapsed,'engine_process_callbacks_per_second':n/elapsed,'observer_cpu_mean_ms_per_frame':(delta['processing_cpu_usec']+delta['draw_submission_cpu_usec'])/(1000*n),'observer_cpu_percent_wall':(delta['processing_cpu_usec']+delta['draw_submission_cpu_usec'])/(elapsed*1000000)*100}
  mem=proc['memory'];lo=d['measurement_started_unix_seconds'];hi=d['measurement_ended_unix_seconds'];rss=[a['rss_bytes'] for a in mem['samples'] if lo<=a['unix_seconds']<=hi];ck(len(rss)>=2,aid+' aligned RSS samples')
  metrics.update({'process_rss_measurement_median_bytes':statistics.median(rss),'process_rss_measurement_max_bytes':max(rss),'process_rss_measurement_samples':len(rss),'process_rss_whole_process_max_bytes':mem['max_bytes'],'godot_static_bytes':int(d['godot_static_bytes']),'observer_counters_delta':{k:delta[k] for k in ['processing_cpu_usec','sampling_cpu_usec','draw_submission_cpu_usec','processing_calls','sampling_calls','draw_calls']}})
  eq(metrics,bysummary[aid]['metrics'],aid+' original summary metric')
  ck(bysummary[aid]['status']=='pass',aid+' original functional status')
  regions={}
  for label,call,time in [('processing','processing_calls','processing_cpu_usec'),('sampling','sampling_calls','sampling_cpu_usec'),('presentation','presentation_calls','presentation_cpu_usec'),('draw','draw_calls','draw_submission_cpu_usec')]:
   regions[label]={'calls':delta[call],'total_usec':delta[time],'calls_per_second':delta[call]/elapsed,'usec_per_call':delta[time]/delta[call] if delta[call] else None,'usec_per_callback':delta[time]/n}
  arms[aid]=metrics
  records.append({'arm_id':aid,'metrics':metrics,'decomposition':regions,'counter_deltas':delta,'observer_start_counters':{k:start[k] for k in ks},'observer_end_counters':{k:end[k] for k in ks},'arrays':arrs,'raw_boundaries':{k:d[k] for k in ['elapsed_seconds','warmup_elapsed_seconds','native_tick_start','native_tick_end','material_serial_start','material_serial_end','measurement_started_monotonic_usec','measurement_ended_monotonic_usec','world_generation_start','world_generation_end']},'identity':bysummary[aid]['matching_identity'],'receipt_sha256':row['receipt_sha256'],'measurement_sha256':receipt['files']['measurement.json'],'blueprint_statistics':d['blueprint_statistics'],'process_verification':{'exit_code':proc['exit_code'],'timed_out':proc['timed_out'],'seconds':proc['seconds'],'graphical_route':True,'process_log_sha256':proc['log_sha256']}})
 def comparison(off,on):
  out={f'frame_p{p}_overhead_percent':100*(on[f'frame_p{p}_ms']/off[f'frame_p{p}_ms']-1) for p in [50,95,99]}
  out['native_throughput_loss_percent']=100*(1-on['native_steps_per_second']/off['native_steps_per_second']) if off['native_steps_per_second'] else None
  out['rss_median_delta_mib']=(on['process_rss_measurement_median_bytes']-off['process_rss_measurement_median_bytes'])/1048576
  return out
 workloads={};bp={}
 if reg['blueprint_pilot']:
  bp=comparison(arms['blueprint-pilot-off'],arms['blueprint-pilot-on']);eq(bp,summary['blueprint_pilot'],root+' Blueprint effects')
 else:
  for w in ['ordinary','actors']:
   pairs=[comparison(arms[f'{w}-pair{i}-off'],arms[f'{w}-pair{i}-on']) for i in range(1,5)]
   values={k:paired([x[k] for x in pairs]) for k in pairs[0]}
   obs=[arms[f'{w}-pair{i}-on']['observer_cpu_mean_ms_per_frame'] for i in range(1,5)]
   calc=dict(values,observer_cpu_mean_ms_per_frame=stats(obs),paired_count=4)
   eq(calc,summary['workloads'][w],root+' '+w+' original paired fields')
   targets={'observer_cpu':'within_budget' if max(obs)<=reg['budgets']['observer_cpu_mean_ms_per_frame'] else 'above_budget','frame_p50':target(values['frame_p50_overhead_percent']['descriptive_bootstrap95']),'native_throughput':target(values['native_throughput_loss_percent']['descriptive_bootstrap95'])}
   eq(targets,summary['workloads'][w]['targets'],root+' '+w+' original targets')
   workloads[w]=dict(calc,targets=targets,failed_observer_arms=[f'{w}-pair{i}-on' for i in range(1,5) if obs[i-1]>reg['budgets']['observer_cpu_mean_ms_per_frame']],worst_off_ms=max(arms[f'{w}-pair{i}-off']['frame_max_ms'] for i in range(1,5)),worst_on_ms=max(arms[f'{w}-pair{i}-on']['frame_max_ms'] for i in range(1,5)))
 after={str(f.relative_to(p)):sha(f.read_bytes()) for f in p.rglob('*') if f.is_file()};ck(before==after,root+' original files unchanged')
 results.append({'root':root,'original_source':reg['source'],'registration_sha256':rh,'campaign_sha256':before['campaign.json'],'summary_sha256':before['summary.json'],'file_population':len(before),'files_sha256':before,'source_inputs_count':len(reg['source_inputs']['files']),'source_inputs_sha256':reg['source_inputs']['sha256'],'engine':reg['engine'],'runtime':reg['runtime'],'schedule':reg['schedule'],'budgets':reg['budgets'],'arms':records,'workloads':workloads,'blueprint_pilot':bp,'originals_unchanged':before==after,'original_status':summary['status'],'scope':'Independent raw numerical reduction and original member/receipt closure; no local checkout reader or engine execution. Source/runtime continuity is checked against original records; hosted producer/relay source-reader verification remains separately reported.'})
print(json.dumps({'schema':'wb002-producer2-independent-b-v2','source_commit':SRC,'source_tree':TREE,'attempt':2,'original_artifact':15326105655,'original_run':46286482159,'relay_run':46300949580,'relay_job':141465487643,'campaigns':results,'errors':errors},ensure_ascii=False,separators=(',',':')))
