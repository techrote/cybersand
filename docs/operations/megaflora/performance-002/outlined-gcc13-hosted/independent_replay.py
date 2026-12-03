"""Authenticate both original forest ABBA archives and their actual executed binaries."""
import hashlib, json, pathlib, subprocess, sys
REPO=pathlib.Path('/tmp/cybersand-mrc002/cybersand')
OUT=pathlib.Path(__file__).resolve().parent
SOURCE='335d760513a4afa166c7649653bcc4d0fc2b1f57'
sys.path.insert(0,str(REPO/'tools/megaflora_performance'))
sys.path.insert(0,str(OUT/'modules'))
import outline_forest_comparison as observer
observer.ROOT=REPO
def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()
result={'schema':'cybersand.independent-outline-forest-replay.v1','source':SOURCE,'run_id':47024501484,'run_attempt':1,'observations':[]}
for variant in ['full','miss']:
 root=OUT/variant; expanded=root/'expanded'; matched=expanded/'matched'
 producer=json.loads((root/'producer.json').read_text()); artifact=producer['artifact']
 assert artifact['workflow_run']['head_sha']==SOURCE and artifact['workflow_run']['id']==47024501484
 assert artifact['name']==f'material-outline-forest-{variant}-{SOURCE}-47024501484-1'
 assert sha(root/'original.zip')==artifact['digest'].removeprefix('sha256:')
 old=json.loads((expanded/'summary.json').read_text())
 assert old['execution_source']==SOURCE and old['variant']==variant and old['compiler_version'].split('.')[0]=='13'
 assert old['workflow']['GITHUB_RUN_ID']=='47024501484' and old['workflow']['GITHUB_RUN_ATTEMPT']=='1'
 assert old['workflow']['GITHUB_SHA']==SOURCE and old['workflow']['GITHUB_JOB']=='compare'
 for p,h in old['observer_inputs_sha256'].items():
  assert hashlib.sha256(subprocess.check_output(['git','show',SOURCE+':'+p],cwd=REPO)).hexdigest()==h
 process=json.loads((expanded/'original-matched-process.json').read_text())
 assert process['status']=='natural_exit' and process['natural_exit'] is True and process['returncode']==0
 for s in ['stdout','stderr']:
  p=expanded/('original-matched.'+s);assert process[s]=={'bytes':p.stat().st_size,'sha256':sha(p)}
 fresh=observer.reread(matched,observer.OUTLINES[variant]);group=fresh['groups'][0]
 assert group['qualified_comparison'] and group['all_tick_biological_scheduling_work_equal']
 assert group['speedups']==old['speedups'] and fresh['hardware']==old['hardware']
 bundle=json.loads((matched/'portable-native/manifest.json').read_text())
 assert bundle['source_inputs']==fresh['source_inputs'] and bundle['builds']==fresh['builds']
 binaries={}
 for role,build in fresh['builds'].items():
  binary=matched/'build'/role/'megaflora-scale';assert sha(binary)==build['binary_sha256']
  assert bundle['binaries'][role]['file']==role+'-megaflora-scale'
  copy=matched/'portable-native'/bundle['binaries'][role]['file']
  assert sha(copy)==bundle['binaries'][role]['sha256']==build['binary_sha256']
  link=build['processes'][-1]['command'];assert link[-2]=='-o';original=pathlib.Path(link[-1])
  assert original.parts[-3:]==('build',role,'megaflora-scale')
  for row in group['runs']:
   if row['role']!=role:continue
   command=row['process']['command'];assert command[0]==str(original)
   assert command[1]==str(original.parents[2]/'runs'/'botanical-forest-512x512-w1'/f"{row['sequence']}-{role}")
  binaries[role]={'bytes':binary.stat().st_size,'sha256':sha(binary),'original_executed_path':str(original),'portable_copy_equal':True,'executed_path_matches_link_output':True}
 (root/'independent-reread.json').write_text(json.dumps(fresh,indent=2,sort_keys=True)+'\n')
 result['observations'].append({'variant':variant,'candidate':observer.OUTLINES[variant],'artifact':artifact,'hardware':fresh['hardware'],'compiler':fresh['builds']['candidate']['compiler'],'status':'complete-original-ABBA','speedups':group['speedups'],'native_tick_rows':131072,'all_tick_work_and_intermediate_census_equal':True,'binaries':binaries,'independent_reread_sha256':sha(root/'independent-reread.json')})
result.update(status='passed',selected_binary_equal_across_two_hosts=result['observations'][0]['binaries']['control']['sha256']==result['observations'][1]['binaries']['control']['sha256'],primary_changed=False,alternative_selected=False,initial_observer_custody_gap='335d authenticated source/build receipts and argument suffixes; this separate replay also authenticates actual executable bytes, portable copies and exact executed binary paths.',scope='Original forest512/w1/32768/600 ABBA only. Host and compiler effects are not separated. No ordinary-tail, full admission or physical acceptance claim.')
(OUT/'independent-review.json').write_text(json.dumps(result,indent=2,sort_keys=True)+'\n')
print(json.dumps({'status':result['status'],'selected_binary_equal':result['selected_binary_equal_across_two_hosts'],'observations':[{'variant':r['variant'],'host':r['hardware']['cpu_model'],'active':r['speedups']['active']['candidate_over_control'],'nonwrap':r['speedups']['rest_nonwrap']['candidate_over_control'],'wrap':r['speedups']['rest_epoch_wraps']['candidate_over_control']} for r in result['observations']]},indent=2))
