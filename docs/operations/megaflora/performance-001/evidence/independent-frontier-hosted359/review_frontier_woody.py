from pathlib import Path
import hashlib,json,sys,subprocess
sys.path.insert(0,str(Path('tools/megaflora_performance').resolve()))
import delivery_contract,preservation,compare
repository=Path('/workspace/scratch/f77d6abb986b/qualification-source-85fc')
base=Path('/workspace/scratch/f77d6abb986b/botanical/build/woody-preservation-frontier-ce75')
old=Path('/workspace/scratch/f77d6abb986b/botanical/build/woody-preservation-hosted85')
r=json.loads((base/'report.json').read_text());previous=json.loads((old/'report.json').read_text());assert r['status']=='passed' and r['ticks']==32768 and r['workers']==1
assert (base/'apparatus.cpp').read_bytes()==(old/'apparatus.cpp').read_bytes()
assert (base/'original-woody-fixture.cpp').read_bytes()==subprocess.check_output(['git','show','867b31fcb3bee9a7b092e74641e30053fe1bb27a:'+r['original_fixture']],cwd=repository)
for role,ref in [('control','867b31fcb3bee9a7b092e74641e30053fe1bb27a'),('candidate','ce75b9ca4ca5b706ddbaa75a4eeeed30a6789dff')]:
 source=r['source_inputs'][role];build=r['builds'][role]
 assert source['commit']==ref and source['dirty'] is False and source['inputs']==delivery_contract.committed_inputs(repository,ref)
 assert source['native_inputs_sha256']==hashlib.sha256(json.dumps(source['inputs'],sort_keys=True).encode()).hexdigest()
 assert build['source']==source and build['apparatus_sha256']==compare.digest(base/'apparatus.cpp')==r['observer_apparatus_sha256']
 for process in build['processes']:
  assert process['returncode']==0 and compare.digest(Path(process['log']))==process['log_sha256']
 assert build['flags']==r['builds']['control']['flags'] and build['compiler']==r['builds']['control']['compiler'] and build['sanitizers'] is False
 assert not any(x.startswith('-D') for x in build['flags'])
results=[];timing={'native_seconds','cumulative_tick_p50_ms','cumulative_tick_p95_ms','cumulative_tick_p99_ms'}
for item,prior in zip(r['specimens'],previous['specimens']):
 assert item['name']==prior['name']
 for role in ['control','candidate']:
  process=item['processes'][role]
  assert process['command'][2:]==prior['processes'][role]['command'][2:]
  assert process['returncode']==0 and compare.digest(Path(process['log']))==process['log_sha256']
  assert compare.digest(Path(process['command'][0]))==r['builds'][role]['binary_sha256']
 observed={role:[{k:v for k,v in row.items() if k not in timing} for row in item['observations'][role]] for role in ['control','candidate']}
 assert observed['control']==observed['candidate']
 exact=preservation.compare_captures(base/'runs'/item['name']/'control',base/'runs'/item['name']/'candidate');assert exact['passed'] and exact['snapshot_files']==21
 final=observed['control'][-1]
 results.append({'specimen':item['name'],'snapshot_files':21,'full_state_and_pixels_equal':True,'semantic_observations':len(observed['control']),'final_flora':final['cells'],'aerial_height':final['aerial_height']})
subprocess.run(['git','diff','--exit-code','ce75b9ca4ca5b706ddbaa75a4eeeed30a6789dff','359ef65a8f754528cda3207ade903454ec6f436c','--','native/include','native/src'],cwd=repository,check=True,stdout=subprocess.PIPE)
report={'schema':'cybersand.megaflora-performance.independent-woody-review.v1','status':'passed','original_report_sha256':compare.digest(base/'report.json'),'source_inputs':r['source_inputs'],'comparisons':results,'observer_source_delta':'Byte-identical to independently reviewed original capture-only observer from hosted85; original fixture bytes equal frozen867 Git source.','native_subtrees_equal_to_integrated_source':'359ef65a8f754528cda3207ade903454ec6f436c','execution_source_retained':'ce75b9ca4ca5b706ddbaa75a4eeeed30a6789dff','timing_claim':False,'physical_owner_acceptance':False}
Path('build/independent-frontier-woody-review.json').write_text(json.dumps(report,indent=2)+'\n')
print('Independent woody full-state review PASS',sum(x['snapshot_files'] for x in results),'file pairs',sum(x['semantic_observations'] for x in results),'semantic observations')
