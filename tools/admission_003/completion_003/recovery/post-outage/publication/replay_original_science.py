from pathlib import Path
import csv,hashlib,importlib.util,io,json,re,subprocess,sys
ROOT=Path('/tmp/cybersand-completion003-publication'); REPO=ROOT/'reader-repository'; P='4ef3b80abec9ffb29186467ba11258abb538ef3b'; TREE='f22108570a1da921814793ddae503590a213b89d'
def sha(b):return hashlib.sha256(b).hexdigest()
def module(name,path):
 s=importlib.util.spec_from_file_location(name,path);m=importlib.util.module_from_spec(s);s.loader.exec_module(m);return m
suite=module('original_suite',REPO/'tools/simulation_qualification/run_suite.py')
wave=module('original_wave',REPO/'tools/wave_mt/run_matrix.py')
builder=module('original_builder',REPO/'tools/simulation_qualification/build.py')
tracked_native=set(subprocess.check_output(['git','-C',str(REPO),'ls-tree','-r','--name-only',P,'--','native/include','native/src'],text=True).splitlines())
cache={}
def gitbytes(path):
 if path not in cache:cache[path]=subprocess.check_output(['git','-C',str(REPO),'show',P+':'+path],timeout=60)
 return cache[path]
def join(inputs,windows=False):
 kinds={'canonical':0,'git_windows_checkout_projection':0};out={}
 for raw,want in inputs.items():
  path=raw.removeprefix('harness:');data=gitbytes(path);kind='canonical'
  if sha(data)!=want:
   assert windows,(raw,'canonical mismatch')
   data=subprocess.check_output(['git','-C',str(REPO),'--attr-source='+P,'-c','core.autocrlf=false','-c','core.eol=crlf','cat-file','--filters',P+':'+path],timeout=60)
   assert sha(data)==want,(raw,'Git Windows projection mismatch')
   kind='git_windows_checkout_projection'
  kinds[kind]+=1;out[raw]={'sha256':want,'representation':kind}
 return {'counts':kinds,'entries':out}
def artifact(ident,run):
 d=ROOT/f'artifact-{ident}';v=json.loads((d/'verified.json').read_text());a=v['provider_artifact'];z=(d/'original.zip').read_bytes()
 assert len(z)==v['outer_bytes']==a['size_in_bytes'] and sha(z)==v['outer_sha256']==a['digest'].removeprefix('sha256:')
 assert v['all_member_crc_pass'] and a['workflow_run']['head_sha']==P and a['workflow_run']['id']==run
 return d/'payload',v
records=[]
for mode,ident,job in [('normal',16234749726,147934331196),('verify',16234009733,147934331118),('asan',16233314297,147934331144),('tsan',16232968680,147934330652),('fallback',16232649685,147934331173)]:
 p,v=artifact(ident,48195567362);source=json.loads((p/'source.json').read_text());a=json.loads((p/'attempt.json').read_text());sel=json.loads((p/'selection.json').read_text());b=json.loads((p/'bin/build.json').read_text());summary=json.loads((p/'results/summary.json').read_text())
 assert source['source_sha']==a['source_sha']==b['source_commit']==b['harness_commit']==P
 assert source['run_id']==a['run_id']=='48195567362' and source['run_attempt']==a['run_attempt']=='1'
 assert source['event']=='workflow_dispatch' and source['ref']=='refs/heads/integration/cumulative-foundation-performance-closure-002'
 assert a['mode']==source['mode']==sel['mode']==b['mode']==summary['mode']==mode
 assert a['passed'] and a['errors']==[] and b['status']=='passed' and b['source_worktree_status']=='' and b['target_platform']=='linux'
 assert summary['complete'] and summary['passed'] and len(summary['results'])==21
 assert b['physical_hash_oracle'] is False and '13.3.0' in b['compiler']
 for path,digest in a['evidence_sha256'].items():assert sha((p/path).read_bytes())==digest,(mode,path)
 host=Path(sel['cases'][0]['command'][0]).parent
 expected=[{'label':label,'command':cmd} for label,cmd in suite.commands(host) if label not in ['test_wave_flow','test_wave_spill','test_wave_body_boundary']]
 assert sel['cases']==expected and len(expected)==21
 assert {k:sel[k] for k in ['case_timeout_seconds','build_timeout_seconds','suite_timeout_seconds','helper_timeout_seconds','preparation_capture_seconds','job_timeout_minutes']}==dict(case_timeout_seconds=600,build_timeout_seconds=3600,suite_timeout_seconds=13200,helper_timeout_seconds=1200,preparation_capture_seconds=1800,job_timeout_minutes=360)
 for e,r in zip(expected,summary['results']):
  assert r['label']==e['label'] and r['command']==e['command'] and r['returncode']==0 and r['error'] is None and r['passed'] is True and r['timeout_seconds']==suite.timeout_seconds(e['label'],mode)==600
  assert sha((p/'results'/f"{r['label']}.log").read_bytes())==r['log_sha256']
 assert {k:a['executables'][k] for k in b['executables']}==b['executables']
 harness=(p/'harness-tests.log').read_text();assert re.search(r'Ran \d+ tests',harness) and '\nOK\n' in harness
 assert set(b['source_inputs'])==tracked_native|{'harness:'+path for target in b['targets'] for path in builder.TARGETS[target]}
 flags=['-std=c++20','-pthread','-Wall','-Wextra','-I/home/runner/work/cybersand/cybersand/native/include']
 flags+=['-O1','-g1','-fno-omit-frame-pointer','-fsanitize='+('address,undefined' if mode=='asan' else 'thread')] if mode in ('asan','tsan') else ['-O2','-g1']
 flags+=['-D'+x for x in builder.verification_defines(mode)]
 if mode=='fallback':flags+=['-DCYBERSAND_WAVE_FORCE_RECTANGULAR_MASK']
 assert b['flags']==flags
 source_join=join(source['inputs']);build_join=join(b['source_inputs'])
 records.append({'mode':mode,'artifact_id':ident,'job_id':job,'outer_bytes':v['outer_bytes'],'outer_sha256':v['outer_sha256'],'artifact_name':v['provider_artifact']['name'],'cases':21,'natural_case_returns':21,'case_watchdog_seconds':600,'all_result_log_hashes_match':True,'all_attempt_evidence_hashes_match':True,'source_inputs':source_join,'compiled_inputs':build_join,'build_flags':b['flags'],'compiler':b['compiler'].splitlines()[0],'harness_terminal':re.findall(r'Ran \d+ tests in .*|^OK$',harness,re.M),'poll_outcome':a['outcomes']['poll'],'executables':a['executables'],'binary_hash_scope':'Original producer binary hashes retained; archive does not contain executable bytes, so no independent binary-byte rehash claimed.','summary_sha256':sha((p/'results/summary.json').read_bytes()),'attempt_sha256':sha((p/'attempt.json').read_bytes())})
result={'schema':'cybersand.p-derived-original-independent-readback.v1','source':P,'tree':TREE,'run_id':48195567362,'attempt':1,'all_five_original_modes_pass':True,'original_cases_per_mode':21,'total_case_processes':105,'original_run_suite_sha256':sha((REPO/'tools/simulation_qualification/run_suite.py').read_bytes()),'unchanged_original_commands_and_timeout_functions_replayed':True,'no_test_process_executed_during_readback':True,'records':records,'historical_47_spill_and_dated_policy_failures':'Separate, unchanged failures; no waiver or credit from this derived-state suite.'}
(ROOT/'p-derived-five-independent-readback.json').write_text(json.dumps(result,indent=2,sort_keys=True)+'\n')
print('derived PASS',len(records),'modes',105,'processes',flush=True)
records=[]
for role,ident,job in [('linux-normal',16233909995,147939192457),('linux-asan',16236040305,147939191859),('linux-tsan',16235445861,147939192551),('windows-idle',16235780073,147939192664),('windows-wave',16236982481,147939192467),('windows-dam',16235059351,147939192589),('windows-sparse',16237001996,147939192604)]:
 p,v=artifact(ident,48196970945);native=(p/'native.log').read_text();source=(p/'source.txt').read_text()
 assert P in source and TREE in source
 terminal=re.findall(r'WAVE_FLOW:\s*34 tests;\s*0 failures\s*\(34 registered\)',native);assert len(terminal)==1,(role,'native terminal')
 row={'role':role,'job_id':job,'artifact_id':ident,'outer_bytes':v['outer_bytes'],'outer_sha256':v['outer_sha256'],'artifact_name':v['provider_artifact']['name'],'native_original_checks':34,'native_original_failures':0,'native_log_sha256':sha((p/'native.log').read_bytes()),'source_txt_sha256':sha((p/'source.txt').read_bytes())}
 if role.startswith('windows'):
  m=json.loads((p/'matrix.metadata.json').read_text());args=m['arguments'];a=m['source'];b=m['source_after'];assert a==b and a['head']==P and a['tree']==TREE and a['working_tree_status']==''
  assert m['source_changed_during_run'] is False and m['executable_changed_during_run'] is False and m['executable_sha256']==m['executable_sha256_after']
  scene=role.split('-')[1];assert args['sizes']==[256,1024,2048] and args['scenes']==[scene] and args['solvers']==['1:0','4:0','3:2','5:0','5:0:3'] and args['workers']==[1,2,4,6] and args['repeats']==2 and args['warm']==30 and args['ticks']==180 and args['idle_warm']==240 and args['timeout']==900
  assert m['planned_rows']==m['completed_rows']==120 and m['failed_rows']==0
  runs=[json.loads(x) for x in (p/'matrix.runs.jsonl').read_text().splitlines()];reader=csv.DictReader(io.StringIO((p/'matrix.csv').read_text()));fields=[x for x in reader.fieldnames if x not in ['repeat','status','error']];csvrows=list(reader);assert len(runs)==len(csvrows)==120
  expected=[]
  for repeat in range(2):
   for size in args['sizes']:
    for solver in args['solvers']:
     parts=solver.split(':');family,variant=parts[:2];substeps=parts[2] if len(parts)==3 else '1'
     for workers in args['workers']:
      warm=240 if scene=='idle' else 30;command=[m['executable'],str(size),scene,family,variant,str(workers),str(warm),'180',substeps]
      wanted=dict(size=str(size),scene=scene,family=family,variant=variant,workers_requested=str(workers),warm_ticks=str(warm),measured_ticks='180',wave_substeps=substeps)
      expected.append((repeat,command,wanted))
  for r,c,e in zip(runs,csvrows,expected):
   repeat,command,wanted=e
   assert r['repeat']==repeat and r['command']==command and r['returncode']==0 and r['status']=='PASS' and r['error']=='' and 0<=r['wall_seconds']<=900
   raw=list(csv.reader(io.StringIO(r['stdout'])));assert len(raw)==1
   values=wave.validate_row(fields,raw[0],wanted);assert c=={'repeat':str(repeat),**values,'status':'PASS','error':''}
  expected_paths=tracked_native|{'Makefile','native/bench/wave_mt_matrix.cpp','tools/wave_mt/run_matrix.py'}
  expected_paths={x for x in expected_paths if Path(x).name=='Makefile' or Path(x).suffix in {'.cpp','.inc','.hpp','.h','.py'}}
  assert set(a['source_files'])==expected_paths
  assert a['source_sha256']==sha(json.dumps(a['source_files'],sort_keys=True,separators=(',',':')).encode())
  joined=join(a['source_files'],windows=True)
  row.update(matrix_original_rows=120,matrix_original_watchdog_seconds=900,matrix_all_returncodes_zero=True,matrix_original_validate_row_replayed=True,matrix_exact_original_population=True,source_join=joined,matrix_raw_sha256=sha((p/'matrix.runs.jsonl').read_bytes()),matrix_csv_sha256=sha((p/'matrix.csv').read_bytes()),matrix_metadata_sha256=sha((p/'matrix.metadata.json').read_bytes()),executable_sha256=m['executable_sha256'],executable_hash_scope='Original producer before/after hashes retained; archive does not contain executable bytes, so no independent binary-byte rehash claimed.')
 records.append(row)
result={'schema':'cybersand.p-wave-original-independent-readback.v1','source':P,'tree':TREE,'run_id':48196970945,'attempt':1,'successful_native_jobs':7,'native_checks_each':34,'successful_windows_matrix_jobs':4,'matrix_rows_each':120,'matrix_total_original_rows':480,'original_run_matrix_sha256':sha((REPO/'tools/wave_mt/run_matrix.py').read_bytes()),'no_native_or_benchmark_process_executed_during_readback':True,'records':records,'workflow_conclusion':'failure','failed_eighth_job':'dated default-off pair, all24 policy/physical identity comparisons remain failed; separate retained original reducer receipt7712010ccb8fd702427ed397a6b03dac87c29586.','windows_checkout_projection':'Only canonical mismatches are reproduced by actual Git --attr-source=P -c core.autocrlf=false -c core.eol=crlf cat-file --filters; no generic text normalization.'}
(ROOT/'p-wave-seven-native-four-matrix-independent-readback.json').write_text(json.dumps(result,indent=2,sort_keys=True)+'\n')
print('wave PASS',7,'native34',480,'matrix rows; dated pair remains FAIL',flush=True)
