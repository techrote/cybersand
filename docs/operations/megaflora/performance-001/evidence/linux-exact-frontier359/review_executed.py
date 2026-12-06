from pathlib import Path
import hashlib,json,sys
sys.path.insert(0,str(Path('tools/megaflora_performance').resolve()))
import compare,delivery_contract as custody
ROOT=Path('/workspace/scratch/f77d6abb986b/qualification')
INPUT=Path('/dev/shm/megaflora-performance-001-downloads/artifact-15590527470/extracted')
SOURCE='359ef65a8f754528cda3207ade903454ec6f436c'
inventories={role:custody.committed_inputs(ROOT,ref) for role,ref in [('control',custody.BASE),('candidate',SOURCE)]}
reports=[]
for name,sanitized in [('exact',False),('sanitized',True)]:
 directory=INPUT/name;report=json.loads((directory/'report.json').read_text());assert report['status']=='passed' and report['sanitizers'] is sanitized
 assert report['development_subset'] is False and report['physical_owner_acceptance'] is False
 assert report['full_matrix'] is (not sanitized)
 defines=['CYBERSAND_VERIFY_EPOCH_CLEAR_CERTIFICATE','CYBERSAND_VERIFY_BOTANICAL_NOOP_CACHE'] if sanitized else []
 apparatus='native/bench/megaflora_performance_compare.cpp';apparatus_hash=hashlib.sha256(custody.git(ROOT,'show',SOURCE+':'+apparatus)).hexdigest()
 assert report['source_inputs']['apparatus_path']==apparatus and report['source_inputs']['apparatus_sha256']==apparatus_hash
 for role,ref in [('control',custody.BASE),('candidate',SOURCE)]:
  source=report['source_inputs'][role];build=report['builds'][role]
  assert source['commit']==ref and source['dirty'] is False and source['inputs']==inventories[role]
  assert source['tree']==custody.git(ROOT,'rev-parse',ref+'^{tree}').decode().strip()
  assert source['native_inputs_sha256']==hashlib.sha256(json.dumps(inventories[role],sort_keys=True).encode()).hexdigest()
  for file,digest in inventories[role].items():assert compare.digest(directory/'sources'/role/file)==digest
  assert build['source']==source and build['flags']==compare.compiler_flags(False,sanitized,defines,False)
  assert build['sanitizers'] is sanitized and build['apparatus_sha256']==apparatus_hash
  assert compare.digest(directory/'build'/role/'trajectory')==build['binary_sha256']
  for process in build['processes']:
   assert custody.successful(process)
   assert compare.digest(directory/'build'/role/Path(process['log']).name)==process['log_sha256']
 assert report['builds']['control']['compiler']==report['builds']['candidate']['compiler']
 cases=compare.matrix(not sanitized,None,None);case_map={f'{scene}-c{chunk}-w{worker}':(scene,worker,chunk) for scene,worker,chunk in cases}
 assert len(report['comparisons'])==len(case_map) and {x['case'] for x in report['comparisons']}==set(case_map)
 comparisons=[]
 for row in report['comparisons']:
  case=row['case'];result=compare.compare_directories(directory/'runs/control'/case,directory/'runs/candidate'/case)
  assert result['passed'] and result['equal_observed_work'];comparisons.append({'case':case,**result})
 expected={(role,scene,chunk,1,worker) for role in ['control','candidate'] for scene,worker,chunk in cases if worker!=1};seen=set();workers=[]
 for row in report['worker_parity']:
  a,b=row['workers'];key=(row['role'],row['scenario'],row['chunk_size'],a,b);assert key not in seen;seen.add(key)
  prefix=row['scenario']+'-c'+str(row['chunk_size'])+'-w'
  result=compare.compare_directories(directory/'runs'/row['role']/(prefix+str(a)),directory/'runs'/row['role']/(prefix+str(b)),allow_worker_difference=True)
  assert result['passed'] and result['equal_observed_work'];workers.append({'role':row['role'],'case':prefix,'workers':[a,b],**result})
 assert seen==expected
 expected_processes={(role,case) for role in ['control','candidate'] for case in case_map};observed=set()
 for process in report['processes']:
  role,case=process['role'],process['case'];assert (role,case) not in observed;observed.add((role,case));assert custody.successful(process)
  assert compare.digest(directory/(role+'-'+case+'.log'))==process['log_sha256']
  scene,worker,chunk=case_map[case]
  assert process['command'][2:]==['--scenario',scene,'--workers',str(worker),'--chunk-size',str(chunk),'--ticks','1024','--trace-every','16' if sanitized else '4']
 assert observed==expected_processes
 reports.append({'kind':name,'report_sha256':compare.digest(directory/'report.json'),'source_inputs':report['source_inputs'],'builds':report['builds'],'comparisons':comparisons,'worker_parity':workers,'process_logs_checked':len(observed)})
workflow=custody.git(ROOT,'show',SOURCE+':.github/workflows/megaflora-performance-001.yml')
assert b'ASAN_OPTIONS: detect_leaks=1:halt_on_error=1' in workflow and b'UBSAN_OPTIONS: halt_on_error=1:print_stacktrace=1' in workflow
result={'schema':'cybersand.megaflora-performance.independent-linux-exact-review.v1','status':'passed','execution_source':SOURCE,'reports':reports,'asan_leak_detection_enabled_in_source_bound_workflow':True,'workflow_sha256':hashlib.sha256(workflow).hexdigest(),'oracle_scope':['CYBERSAND_VERIFY_EPOCH_CLEAR_CERTIFICATE','CYBERSAND_VERIFY_BOTANICAL_NOOP_CACHE'],'new_native_execution':False,'physical_owner_acceptance':False}
Path('build/hosted-46850251237/independent-linux-exact-review.json').write_text(json.dumps(result,indent=2)+'\n')
print('Fresh Linux original full-byte review PASS',[(r['kind'],len(r['comparisons']),len(r['worker_parity'])) for r in reports])
