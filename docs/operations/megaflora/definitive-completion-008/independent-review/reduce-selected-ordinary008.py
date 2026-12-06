"""Independent raw interval and custody reduction of the frozen008 causal cohort."""
from pathlib import Path
import argparse,hashlib,json,math,re,sys,zipfile
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--repository',type=Path,required=True)
parser.add_argument('--archive',type=Path,required=True)
parser.add_argument('--output',type=Path,required=True)
parser.add_argument('--source',required=True)
parser.add_argument('--run-id',type=int,required=True)
parser.add_argument('--job-id',type=int,required=True)
parser.add_argument('--artifact-id',type=int,required=True)
args=parser.parse_args()
root=args.repository.resolve();sys.path.insert(0,str(root/'tools/material_convergence'));import ordinary_selected_008 as selected
assert re.fullmatch('[0-9a-f]{40}',args.source)
selected.replay.FINAL=args.source
p=args.archive.resolve();prefix='selected-ordinary/'
sha=lambda b:hashlib.sha256(b).hexdigest()
with zipfile.ZipFile(p) as z:
 assert len(z.namelist())==len(set(z.namelist()))
 report=json.loads(z.read(prefix+'performance.json'));raw=[json.loads(s) for s in z.read(prefix+'performance.runs.jsonl').decode().splitlines()]
 for row in raw:
  ticks=4096 if row['scene']=='sparse_rest' else 128;warmup=1024 if row['scene']=='mature_ecology' else 32
  values=row['tick_ms'];assert len(values)==ticks==row['semantic_ticks'];assert row['first_tick']==warmup and row['last_tick']==warmup+ticks and row['warmup_ticks']==warmup and row['seed']==807
  assert all(type(x) in (int,float) and math.isfinite(x) and x>=0 for x in values)
  total=sum(values);assert total>0 and math.isclose(total,row['elapsed_ms'],rel_tol=1e-9,abs_tol=1e-9)
  assert math.isclose(row['ticks_per_second'],1000*ticks/total,rel_tol=1e-9)
  ordered=sorted(values)
  for key,fraction in (('median_tick_ms',.5),('p95_tick_ms',.95),('p99_tick_ms',.99)):
   assert math.isclose(row[key],ordered[math.ceil(fraction*ticks)-1],rel_tol=1e-9,abs_tol=1e-9)
  assert math.isclose(row['maximum_tick_ms'],ordered[-1],rel_tol=1e-9,abs_tol=1e-9)
  assert all(re.fullmatch('[0-9a-f]{64}',row[k]) for k in ('setup_tuple_digest','final_tuple_digest'))
  assert row['command']==[report['executables'][row['role']]['path'],'--scene',row['scene'],'--size',str(row['side']),'--workers',str(row['workers']),'--ticks',str(ticks),'--warmup',str(warmup),'--seed','807'] and row['stderr']==''
 reduced=selected.reduce(raw,report);producer=json.loads(z.read(prefix+'summary.json'))
 assert all(producer[k]==v for k,v in reduced.items())
 builds=json.loads(z.read(prefix+'native-builds.json'));controller=json.loads(z.read(prefix+'controller-custody.json'))
 assert (root/'tools/material_convergence/ordinary_selected_008.py').read_bytes()==selected.replay.git_bytes(controller['observer_commit'],'tools/material_convergence/ordinary_selected_008.py')
 for role,ref in [('control',selected.CONTROL),('candidate',selected.replay.FINAL)]:
  build=builds[role];source=build['source'];assert source['commit']==ref and source['dirty'] is False
  assert source['inputs']==selected.replay.custody.committed_inputs(root,ref)
  for name,expected in source['inputs'].items():assert sha(z.read(prefix+'sources/'+role+'/'+name))==expected
  assert build['process']['returncode']==0 and build['process']['command']==build['command']
  assert sha(z.read(prefix+role+'-build.log'))==build['process']['log_sha256']
  assert sha(z.read(prefix+'compiler-version.log'))==build['compiler_process']['log_sha256'] and '13.' in build['compiler'].splitlines()[0]
  binary='material-'+role;digest=sha(z.read(prefix+binary));assert digest==build['binary_sha256']==report['executables']['baseline' if role=='control' else 'candidate']['sha256']
  assert build['command'][1:4]==['-std=c++20','-O2','-pthread']
  for n in (selected.APPARATUS.as_posix(),):assert z.read(prefix+'sources/'+role+'/'+n)==selected.replay.git_bytes(ref,n)
 for name,digest in controller['execution_inputs'].items():assert sha(selected.replay.git_bytes(controller['observer_commit'],name))==digest
 assert controller['source_commit']==selected.replay.FINAL
 process=json.loads(z.read(prefix+'execution.json'));assert process['returncode']==0 and sha(z.read(prefix+'execution.log'))==process['log_sha256']
 assert producer['report_sha256']==sha(z.read(prefix+'performance.json')) and producer['raw_runs_sha256']==sha(z.read(prefix+'performance.runs.jsonl')) and producer['controller_custody_sha256']==sha(z.read(prefix+'controller-custody.json'))
 unchanged=[g for g in reduced['groups'] if g['unchanged_default_workload']]
 failed={(g['scene'],g['side'],g['workers']) for g in unchanged if not g['median_throughput_gate_pass'] or not g['tuple_identity_pass'] or g['tail_review_required']}
 result={'schema':'cybersand.megaflora008.independent-selected-ordinary-review.v1','status':reduced['status'],'source_commit':selected.replay.FINAL,'control_source':selected.CONTROL,'run_id':args.run_id,'run_attempt':1,'job_id':args.job_id,'artifact_id':args.artifact_id,'archive_sha256':sha(p.read_bytes()),'archive_bytes':p.stat().st_size,'hardware':report['hardware'],'original_configuration':report['configuration'],'native_processes':len(raw),'original_intervals':sum(len(r['tick_ms']) for r in raw),'all_actual_sources_binaries_build_and_execution_logs_rehashed':True,'all_original_raw_intervals_and_percentiles_reduced':True,'producer_summary_reproduced':True,'groups':reduced['groups'],'worker_parity':reduced['worker_parity'],'minimum_observed_ordinary_retention':min(g['throughput_retention'] for g in unchanged),'maximum_observed_ordinary_p99_ratio':max(g['p99_tail_ratio'] for g in unchanged),'adverse_population_raw_runs':[{k:r[k] for k in ('scene','side','workers','role','repeat','elapsed_ms','median_tick_ms','p95_tick_ms','p99_tick_ms','zero_work_ticks','visited_cells','moved_cells','scheduled_cores','observed_workers','wall_seconds_including_setup')} for r in raw if (r['scene'],r['side'],r['workers']) in failed],'adverse_observation':'Every measured process in each failed original ordinary group is retained above. These observations neither erase a numeric failure nor establish its causal explanation.','original_legacy_gate_replaced':False,'unsupported_AMD_screening_credited':False,'physical_owner_acceptance':False}
 out=args.output;assert not out.exists();out.write_text(json.dumps(result,indent=2)+'\n')
 print(result['status'],result['native_processes'],result['original_intervals'],flush=True)
