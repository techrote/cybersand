from pathlib import Path
import json,sys
sys.path.insert(0,str(Path('tools/megaflora_performance').resolve()))
import compare,delivery_contract
repo=Path('/workspace/scratch/f77d6abb986b/qualification-source-359');source='359ef65a8f754528cda3207ade903454ec6f436c'
portable=Path('build/hosted-46850251237/artifact-15590146492/extracted');raw=Path('build/hosted-46850251237/artifact-15589396940/extracted/evidence/exact')
report=json.loads((portable/'exact/report.json').read_text());assert (portable/'exact/report.json').read_bytes()==(raw/'report.json').read_bytes()
delivery_contract.validate_exact_report(report,repo,source)
manifest=json.loads((portable/'portable-native/manifest.json').read_text());delivery_contract.validate_native_bundle(manifest,{role:portable/'portable-native'/(role+'-megaflora-scale.exe') for role in ['control','candidate']},repo,source)
comparisons=[];workers=[]
for item in report['comparisons']:
 case=item['case'];result=compare.compare_directories(raw/'runs/control'/case,raw/'runs/candidate'/case);assert result['passed']
 comparisons.append({'case':case,**result})
for item in report['worker_parity']:
 prefix=item['scenario']+'-c'+str(item['chunk_size'])+'-w';a,b=item['workers'];result=compare.compare_directories(raw/'runs'/item['role']/(prefix+str(a)),raw/'runs'/item['role']/(prefix+str(b)),allow_worker_difference=True);assert result['passed']
 workers.append({'case':prefix,'role':item['role'],'workers':item['workers'],**result})
# Build and process log identities are independent of the summary's successful
# boolean and are checked against the original downloaded payload.
for role,build in report['builds'].items():
 for process in build['processes']:
  name=Path(process['log'].replace('\\','/')).name
  path=raw/'build'/role/name
  assert path.is_file(),path
  assert compare.digest(path)==process['log_sha256']
for process in report['processes']:
 path=raw/(process['role']+'-'+process['case']+'.log');assert compare.digest(path)==process['log_sha256']
result={'schema':'cybersand.megaflora-performance.independent-msvc-review.v1','status':'passed','execution_source':source,'source_build_custody_validated':True,'exact_report_sha256':compare.digest(raw/'report.json'),'portable_manifest_sha256':compare.digest(portable/'portable-native/manifest.json'),'binaries':manifest['binaries'],'comparisons':comparisons,'worker_parity':workers,'physical_owner_acceptance':False,'new_native_execution':False}
Path('build/hosted-46850251237/independent-msvc-review.json').write_text(json.dumps(result,indent=2)+'\n');print('MSVC independent original byte readback PASS',len(comparisons),'source',len(workers),'worker comparisons')
