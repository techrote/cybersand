from pathlib import Path
import hashlib,json,math,statistics,subprocess,collections
root=Path('/workspace/scratch/53dd52080383/dispatch-value-comparison-01');results=root/'results';repo='/workspace/scratch/53dd52080383/material-a'
sha=lambda b:hashlib.sha256(b).hexdigest()
def git(*args):return subprocess.check_output(['git',*args],cwd=repo)
build=json.loads((root/'build-custody.json').read_text());execution=json.loads((results/'execution.json').read_text());registration=json.loads((root/'registration.json').read_text());summary=json.loads((results/'summary.json').read_text())
assert execution['build_custody']==build and sha((root/'registration.json').read_bytes())==build['registration_sha256']
controller_path='docs/audits/material-renaissance-admission-closure-003/performance/dispatch-value/run_comparison.py'
assert execution['controller_sha256']==sha(git('show',build['source']+':'+controller_path))
assert sha((root/'material_renaissance.cpp').read_bytes())==build['apparatus_sha256']==sha(git('show',registration['apparatus_source']+':'+registration['apparatus_path']))
roles=('baseline','frozen','candidate');expected_refs={'baseline':registration['ordinary_control'],'frozen':registration['frozen_control'],'candidate':registration['native_candidate']};source_review={}
for role,b in build['roles'].items():
 assert b['source']==expected_refs[role] and b['tree']==git('rev-parse',b['source']+'^{tree}').decode().strip()
 entries={r['path']:r for r in b['inputs']};paths=git('ls-tree','-r','--name-only',b['source'],'--','native/include','native/src').decode().splitlines();assert set(paths)==set(entries)
 for name in paths:
  raw=git('show',b['source']+':'+name);assert len(raw)==entries[name]['bytes'] and sha(raw)==entries[name]['sha256']
  assert (root/(role+'-source')/name).read_bytes()==raw
 binary=root/(role+'-ordinary');assert binary.stat().st_size==b['binary']['bytes'];assert sha(binary.read_bytes())==b['binary']['sha256']==execution['binaries'][role]
 assert b['build']['returncode']==0 and b['build']['natural_exit'] and not b['build']['timed_out']
 for suffix in ('stdout','stderr'):assert sha((root/(role+'-build.'+suffix)).read_bytes())==b['build'][suffix+'_sha256']
 cmd=b['build']['command'];assert cmd[:7]==['taskset','-c','3','g++','-std=c++20','-O2','-pthread']
 source_review[role]={'source':b['source'],'tree':b['tree'],'native_inputs':len(paths),'actual_binary_sha256':b['binary']['sha256']}
orders=[]
for repeat in range(12):
 rotated=roles[repeat%3:]+roles[:repeat%3];orders.append(list(rotated if (repeat//3)%2==0 else rotated[::-1]))
assert execution['orders']==orders and execution['cases']==[[512,4],[1024,4],[512,1]] and execution['affinity']==[3,4,5,6]
assert all(collections.Counter(order[position] for order in orders)=={r:4 for r in roles} for position in range(3))
rows=[json.loads(s) for s in (results/'runs.jsonl').read_text().splitlines()];assert len(rows)==108
expected_order=[(side,workers,repeat,role) for side,workers in execution['cases'] for repeat,order in enumerate(orders) for role in order]
assert [(r['side'],r['workers'],r['repeat'],r['role']) for r in rows]==expected_order
files={};intervals=0
for row in rows:
 side,workers,repeat,role=row['side'],row['workers'],row['repeat'],row['role'];name=f'{side}-w{workers}-r{repeat:02d}-{role}'
 stdout=(results/(name+'.stdout')).read_bytes();stderr=(results/(name+'.stderr')).read_bytes();raw=json.loads(stdout);receipt=json.loads((results/(name+'-process.json')).read_text())
 command=['taskset','-c','3-6',str(root/(role+'-ordinary')),'--scene','active_liquids','--size',str(side),'--workers',str(workers),'--ticks','128','--warmup','32','--seed','807']
 assert receipt['command']==command and receipt['returncode']==0 and receipt['natural_exit']
 assert row=={**raw,'role':role,'repeat':repeat,'command':command,'wall_seconds':receipt['wall_seconds']}
 assert raw['workers']==raw['observed_workers']==workers and raw['side']==side
 assert raw['first_tick']==32 and raw['last_tick']==160 and len(raw['tick_ms'])==128
 assert raw['living_cells']==0 and raw['nano_cells']==0 and all(math.isfinite(v) and v>=0 for v in raw['tick_ms'])
 ticks=sorted(raw['tick_ms']);intervals+=len(ticks)
 assert math.isclose(sum(ticks),raw['elapsed_ms'],rel_tol=1e-9,abs_tol=1e-9)
 assert math.isclose(128000/sum(ticks),raw['ticks_per_second'],rel_tol=1e-9)
 for key,q in [('median_tick_ms',.5),('p95_tick_ms',.95),('p99_tick_ms',.99)]:assert math.isclose(raw[key],ticks[math.ceil(128*q)-1],rel_tol=1e-9)
 assert raw['maximum_tick_ms']==max(ticks)
 files[name]={'stdout_sha256':sha(stdout),'stderr_sha256':sha(stderr),'process_receipt_sha256':sha((results/(name+'-process.json')).read_bytes())}
assert intervals==13824
groups=[]
for (side,workers),original in zip(execution['cases'],summary['groups'],strict=True):
 case=[r for r in rows if r['side']==side and r['workers']==workers];assert len(case)==36
 keys=('setup_tuple_digest','final_tuple_digest','visited_cells','moved_cells','scheduled_cores','water_quantity','mean_active_blocks','maximum_active_blocks')
 assert all(len({r[k] for r in case})==1 for k in keys)
 role_summaries={r:{k:statistics.median(x[k] for x in case if x['role']==r) for k in ('ticks_per_second','median_tick_ms','p95_tick_ms','p99_tick_ms')} for r in roles}
 for r in roles:
  role_summaries[r]['per_repeat_p99_ms']=[x['p99_tick_ms'] for x in case if x['role']==r]
  role_summaries[r]['worst_tick_ms']=max(x['maximum_tick_ms'] for x in case if x['role']==r)
 ratios={r:{reference:{'throughput':role_summaries[r]['ticks_per_second']/role_summaries[reference]['ticks_per_second'],'p99':role_summaries[r]['p99_tick_ms']/role_summaries[reference]['p99_tick_ms'],'p95':role_summaries[r]['p95_tick_ms']/role_summaries[reference]['p95_tick_ms'],'p50':role_summaries[r]['median_tick_ms']/role_summaries[reference]['median_tick_ms']} for reference in ('baseline','frozen')} for r in ('frozen','candidate')}
 recomputed={'size':side,'workers':workers,'roles':role_summaries,'ratios':ratios,'identical_work':{k:case[0][k] for k in keys},'epoch_wraps':[]}
 assert recomputed==original
 recomputed['per_repeat']=[{k:r[k] for k in ('role','repeat','ticks_per_second','median_tick_ms','p95_tick_ms','p99_tick_ms','maximum_tick_ms','peak_process_rss_bytes','observed_workers')} for r in case]
 groups.append(recomputed)
assert summary['disposition']=='DEVELOPMENT_ONLY_NOT_AMD_ADMISSION' and summary['all_original_samples_retained']
prior={}
for label,path in [('full','outlined-cache-experiment'),('miss','outlined-cache-miss-experiment')]:
 prefix='docs/operations/megaflora/performance-002/'+path+'/'
 patch=git('show','f61556f05881d45bf77b1080b2c68396f1ff3510:'+prefix+'change.patch');d=json.loads(git('show','f61556f05881d45bf77b1080b2c68396f1ff3510:'+prefix+'disposition.json'))
 assert b'World::update_botanical_cell' in patch and b'schedule_pending_reaction_wake' in patch
 prior[label]={'evidence_source':'f61556f05881d45bf77b1080b2c68396f1ff3510','patch_path':prefix+'change.patch','patch_sha256':sha(patch),'disposition_path':prefix+'disposition.json','disposition':d['disposition'],'forest_active_retention':d['forest_speedups']['active']['candidate_over_control'],'scope':'Historical executed evidence authenticated; not rerun by this review.'}
selection_path='docs/operations/megaflora/performance-002/outlined-gcc13-hosted/selection-disposition.json'
selection=git('show','f61556f05881d45bf77b1080b2c68396f1ff3510:'+selection_path)
out={'schema':'cybersand.material-closure-003.independent-dispatch-timing.v1','review_status':'passed','native_candidate':expected_refs['candidate'],'apparatus_source':registration['apparatus_source'],'execution_source':build['source'],'sources':source_review,'processor':execution['cpu_model'],'affinity':execution['affinity'],'other_host_work':execution['other_host_work'],'processes':108,'original_intervals':intervals,'repeat_orders':orders,'all_source_positions_occur_four_times':True,'source_and_binary_bytes_verified':True,'original_output_member_identities':files,'groups':groups,'source_report_sha256':sha((results/'summary.json').read_bytes()),'raw_rows_sha256':sha((results/'runs.jsonl').read_bytes()),'execution_receipt_sha256':sha((results/'execution.json').read_bytes()),'registration_sha256':build['registration_sha256'],'build_custody_sha256':sha((root/'build-custody.json').read_bytes()),'reviewer_sha256':sha(Path(__file__).read_bytes()),'prior_outline_experiments':prior,'prior_hosted_selection':{'evidence_source':'f61556f05881d45bf77b1080b2c68396f1ff3510','path':selection_path,'sha256':sha(selection),'record':json.loads(selection)},'selected_for_principal':False,'adverse_amd_failure_closed':False,'recommendation':'Keep dispatch-value experiment unselected. Its local512/four-worker and512/one-worker p99 worsen against frozen source; one condition improves without a cross-condition average. No adverse-AMD causal result or full candidate qualification is supplied. Complete botanical update_cell path outlining was already tested separately and should not be repeated as a new mechanism.','scope':'Independent read of complete original local development evidence. No new simulation/timing and no transfer to principal581865 admission.'}
p=Path('/workspace/scratch/53dd52080383/performance-a/dispatch-value-independent-timing.json');p.write_text(json.dumps(out,indent=2,sort_keys=True)+'\n')
print(json.dumps({'processes':108,'intervals':intervals,'source_inputs':source_review,'groups':[{'side':g['size'],'workers':g['workers'],'candidate_ratios':g['ratios']['candidate']} for g in groups],'selected':False},indent=2))
