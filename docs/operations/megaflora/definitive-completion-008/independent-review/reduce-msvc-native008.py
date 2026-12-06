"""Recheck original MSVC native-unit receipts and the full mutation oracle."""
from pathlib import Path,PureWindowsPath
import argparse,hashlib,io,json,tarfile,subprocess,sys,zipfile,importlib.util
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--repository',type=Path,required=True)
parser.add_argument('--archive',type=Path,required=True)
parser.add_argument('--output',type=Path,required=True)
parser.add_argument('--source',default='a4c76d2b780c73363845674ff4fe8f8e96f9f733')
parser.add_argument('--run-id',type=int,default=47623368733)
parser.add_argument('--job-id',type=int,default=145999533954)
parser.add_argument('--artifact-id',type=int,default=15977206637)
parser.add_argument('--exact-review',default='exact-msvc008-review.json')
args=parser.parse_args()
root=args.repository.resolve();source=args.source
sys.path.insert(0,str(root/'tools/megaflora_performance'));import compare,delivery_contract as custody,mutation_oracle
from admission_007_review import recorded_path,linked_output
sha=lambda b:hashlib.sha256(b).hexdigest()
spec=importlib.util.spec_from_file_location('_msvc_native008_population',root/'tools/megaflora002/qualify.py');qualified=importlib.util.module_from_spec(spec);spec.loader.exec_module(qualified)
for name in ('tools/megaflora/qualify.py','tools/megaflora002/qualify.py','tools/megaflora_performance/mutation_oracle.py','tools/megaflora_performance/compare.py'):
 assert (root/name).read_bytes()==subprocess.check_output(['git','show',source+':'+name],cwd=root)
tests=qualified.runner.TESTS;scopes=('native/include','native/src','native/tests','native/bench','godot/native_extension','tools/megaflora','tools/megaflora002')
with tarfile.open(fileobj=io.BytesIO(subprocess.check_output(['git','archive',source,*scopes],cwd=root))) as a:inputs={x.name:sha(a.extractfile(x).read()) for x in a.getmembers() if x.isfile() and Path(x.name).suffix in ('.hpp','.cpp','.inc','.h','.py')}
archive=args.archive.resolve()
with zipfile.ZipFile(archive) as z:
 r=json.loads(z.read('evidence/botanical-native/receipt.json'));assert r['source']==source and r['tracked_source_dirty'] is False and r['status']=='PASS'
 assert r['source_tree']==subprocess.check_output(['git','rev-parse',source+'^{tree}'],cwd=root,text=True).strip()
 assert {PureWindowsPath(n).as_posix():v for n,v in r['inputs'].items()}==inputs
 assert r['compiler']=='cl' and r['compiler_identity'].startswith('Microsoft') and r['sanitizers'] is False and r['verify_local_reads'] is False and r['scale_profile']=='none'
 expected=['build-'+n for n in qualified.runner.SOURCES]+[p+n for n in tests for p in ('link-','run-')]+['link-megaflora_gallery','link-megaflora_scale']
 assert [x['name'] for x in r['processes']]==expected and set(r['binaries'])==set(tests)|{'megaflora_gallery','megaflora_scale'}
 unit_binaries_present=[]
 for name,d in r['binaries'].items():
  member='build/botanical-native/'+name+'.exe'
  if member in z.namelist():assert sha(z.read(member))==d;unit_binaries_present.append(name)
 for x in r['processes']:
  assert x['returncode']==0 and not x.get('timeout') and sha(z.read('evidence/botanical-native/'+x['name']+'.log'))==x['log_sha256']
  if x['name'].startswith('run-'):
   name=x['name'][4:];assert x['timeout_seconds']==600 and len(x['command'])==2 and recorded_path(x['command'][0]).name==name+'.exe' and recorded_path(x['command'][1])==PureWindowsPath('evidence/botanical-native')/name
  else:assert x['timeout_seconds']==420 and x['command'][0]=='cl' and x['command'][1:8]==['/nologo','/std:c++20','/EHsc','/O2','/bigobj','/DNOMINMAX','/Inative/include']
 for name,d in r['native_capture_png_sha256'].items():assert sha(z.read('evidence/botanical-native/'+PureWindowsPath(name).as_posix()))==d
 pre='evidence/botanical-mutation-oracle/';m=json.loads(z.read(pre+'report.json'));s=m['source'];b=m['build'];e=m['execution']
 assert m['status']=='passed' and m['requested_source']==s['commit']==source and s['dirty'] is False and s['inputs']==custody.committed_inputs(root,source) and b['source']==s
 for name,d in s['inputs'].items():assert sha(z.read(pre+'sources/candidate/'+name))==d
 assert s['apparatus_sha256']==sha(z.read(pre+'sources/candidate/'+s['apparatus']))==sha(custody.git(root,'show',source+':'+s['apparatus']))
 for name,d in s['qualification_tools_sha256'].items():assert sha(custody.git(root,'show',source+':'+name))==d
 assert b['flags']==compare.compiler_flags(True,False,list(mutation_oracle.DEFINES),True) and len(b['processes'])==5 and all(custody.successful(x) for x in b['processes'])
 for x in b['processes']:assert sha(z.read(pre+'build/candidate/'+recorded_path(x['log']).name))==x['log_sha256']
 assert e['command']==[linked_output(b)] and e['returncode']==0 and e['timeout_seconds']==m['native_timeout_seconds']==1200
 assert sha(z.read(pre+'build/candidate/'+recorded_path(e['command'][0]).name))==b['binary_sha256']
 log=z.read(pre+'execution.log');assert sha(log)==e['log_sha256'];coverage=mutation_oracle.inspect_log(io.TextIOWrapper(io.BytesIO(log),encoding="utf-8").read());assert coverage==m['coverage']
 assert {r['observed'] for r in coverage['workers'] if r['configured']==6}=={4},'review output must retain actual six-requested participation'
 result={'schema':'cybersand.megaflora008.independent-msvc-native-guard-review.v1','status':'passed','source_commit':source,'workflow_run_id':args.run_id,'run_attempt':1,'job_id':args.job_id,'artifact_id':args.artifact_id,'archive_sha256':sha(archive.read_bytes()),'archive_bytes':archive.stat().st_size,'native_test_names':tests,'unit_test_executions':len(tests),'unit_compile_link_and_execution_processes':len(expected),'retained_mutation_binary_rehashed':True,'unit_binary_identities_recorded':len(r['binaries']),'unit_binary_bytes_present_in_artifact':unit_binaries_present,'all_unit_binary_bytes_independently_rehashed':len(unit_binaries_present)==len(r['binaries']),'native_input_manifest_files_authenticated_against_Git':len(inputs),'native_captures_rehashed':len(r['native_capture_png_sha256']),'all_actual_build_execution_logs_rehashed':True,'unit_test_input_hash_manifest_joined_to_frozen_Git':True,'mutation_full_retained_compiled_sources_rehashed':True,'mutation_coverage_independently_reduced_from_original_log':coverage,'actual_configured_six_worker_participation':'Four observed on this four-CPU MSVC host; configured count is not a physical six-worker execution claim.','msvc_native_exact_artifact_review':args.exact_review,'native_execution_repeated':False,'graphical_qualification_claimed':False,'performance_qualification_claimed':False,'physical_owner_acceptance':False}
 out=args.output;assert not out.exists();out.write_text(json.dumps(result,indent=2)+'\n');print(result['status'],len(tests),len(expected),len(inputs),coverage['checks'])
