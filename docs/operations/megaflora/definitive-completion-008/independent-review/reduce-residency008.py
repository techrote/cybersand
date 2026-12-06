"""Independently reduce all bounded retirement evidence without native execution."""
from pathlib import Path, PurePosixPath
import argparse,ast,hashlib,json,statistics,subprocess,sys,zipfile

def require(value,message):
 if not value:raise ValueError(message)
def sha(data):return hashlib.sha256(data).hexdigest()
def main():
 p=argparse.ArgumentParser(description=__doc__)
 for name in ('repository','archive','output'):p.add_argument('--'+name,type=Path,required=True)
 for name in ('archive-digest','source'):p.add_argument('--'+name,required=True)
 for name in ('artifact-id','run-id'):p.add_argument('--'+name,type=int,required=True)
 args=p.parse_args();root=args.repository.resolve();sys.path.insert(0,str(root/'tools/material_convergence'))
 import residency_observation_008 as obs
 original=obs.original
 def git(ref,name):return subprocess.check_output(['git','show',ref+':'+name],cwd=root)
 def tree(ref):return subprocess.check_output(['git','rev-parse',ref+'^{tree}'],cwd=root).decode().strip()
 require(sha(args.archive.read_bytes())==args.archive_digest,'API archive digest differs')
 with zipfile.ZipFile(args.archive) as z:
  names=z.namelist();prefix='residency/'
  require(len(names)==len(set(names)) and all(not PurePosixPath(n).is_absolute() and '..' not in PurePosixPath(n).parts and '\\' not in n for n in names),'unsafe ZIP members')
  read=lambda name:json.loads(z.read(prefix+name))
  report=read('report.json');apparatus=report['observer_commit'];result=report['result']
  require(report['status']=='passed' and report['source_commit']==args.source and report['source_tree']==tree(args.source) and report['observer_tree']==tree(apparatus) and int(report['run_id'])==args.run_id and int(report['run_attempt'])==1,'source/apparatus/run differs')
  require(report['protocol']==obs.PROTOCOL and report['original_immediate_failure_preserved'] is True and report['observer_assumption_corrected'] is True and report['original_admission_changed'] is False,'observer scope differs')
  for name,digest in report['execution_inputs'].items():require(sha(git(apparatus,name))==digest,'controller Git input differs: '+name)
  required={obs.APPARATUS,obs.REQUEST,obs.WORKFLOW,'tools/material_convergence/residency_observation_008.py','tools/material_convergence/test_residency_observation_008.py'}
  require(required<=set(report['execution_inputs']),'observer custody incomplete')
  require((root/'tools/material_convergence/residency_observation_008.py').read_bytes()==git(apparatus,'tools/material_convergence/residency_observation_008.py'),'row reader differs from registered observer')
  def validation_ast(raw):return ast.dump(next(n for n in ast.parse(raw).body if isinstance(n,ast.FunctionDef) and n.name=='require'),include_attributes=False)
  require(validation_ast(git(apparatus,'tools/material_convergence/scientific_replay_008.py'))==validation_ast((root/'tools/material_convergence/scientific_replay_008.py').read_bytes()),'shared validation changed')
  request=json.loads(git(apparatus,obs.REQUEST))
  require(request==dict(obs.expected_request(),candidate_ref=args.source) and report['request_sha256']==sha(git(apparatus,obs.REQUEST)) and report['original_observer_request_sha256']==sha(git(apparatus,'.github/megaflora-008-supplements.json')),'registered population or bound differs')
  require(result['status']=='passed' and result['world_lifetimes']==112 and result['process_watchdog_seconds']==600 and result['observation_charged_to_process_wall_time'] is True and result['native_performance_gate_claimed'] is False and result['production_native_source_changed'] is False,'lifetimes or scope differs')
  custody=read('source-build-custody.json');sources,builds=custody['source_inputs'],custody['builds'];app='native/bench/botanical_process_residency_008.cpp';appbytes=git(apparatus,obs.APPARATUS)
  require(sources['apparatus_path']==app and sources['apparatus_sha256']==sha(appbytes),'compiled observer differs')
  binaries={}
  for role,ref in [('control',original.EAGER),('candidate',args.source)]:
   source,build=sources[role],builds[role];inputs=original.custody.committed_inputs(root,ref)
   require(source['commit']==ref and source['tree']==tree(ref) and source['dirty'] is False and source['inputs']==inputs and source['native_inputs_sha256']==sha(json.dumps(inputs,sort_keys=True).encode()),'native source identity differs')
   require(build['source']==source and build['apparatus']==app and build['apparatus_sha256']==sha(appbytes) and build['flags']==original.compare.compiler_flags(False,False,[]) and build['sanitizers'] is False and build['static_msvc_runtime'] is False and '13.' in build['compiler'].splitlines()[0],'build configuration differs')
   bp='build-inputs/build/'+role+'/'
   require(read(bp+'build.json')==build and sha(z.read(prefix+bp+'residency'))==build['binary_sha256'],'actual build/binary differs')
   for name,digest in inputs.items():require(sha(z.read(prefix+'build-inputs/sources/'+role+'/'+name))==digest,'staged native source differs')
   require(z.read(prefix+'build-inputs/sources/'+role+'/'+app)==appbytes,'staged observer differs')
   processes=build['processes'];require(len(processes)==5,'compile population differs');binary=processes[-1]['command'][-1];binaries[role]=binary;destination=str(PurePosixPath(binary).parent)
   objects=[destination+'/'+name+'.o' for name in original.compare.CORE]
   expected=[['g++-13',*build['flags'],'-c','native/src/'+name+'.cpp','-o',obj] for name,obj in zip(original.compare.CORE,objects)]
   expected += [['g++-13',*build['flags'],app,*objects,'-o',binary]]
   require([q['command'] for q in processes]==expected,'complete compile arguments differ')
   for q in processes:require(q['returncode']==0 and not q.get('timed_out') and q['timeout_seconds']==1800 and sha(z.read(prefix+bp+PurePosixPath(q['log']).name))==q['log_sha256'],'compiler receipt differs')
  require(builds['control']['compiler']==builds['candidate']['compiler'],'matched compiler differs')
  controls=result['controls'];cb=read('accounting-controls/build.json');cp=cb['process'];cmd=cp['command']
  require(sha(z.read(prefix+'accounting-controls/source-free-accounting-control'))==cb['binary_sha256'] and cb['apparatus_sha256']==sha(appbytes) and cb['native_implementation_linked'] is False,'source-free executable differs')
  require(cmd[:5]==['g++-13','-std=c++20','-O2','-pthread','-DCYBERSAND_RETIREMENT_ACCOUNTING_CONTROL'] and cmd[5].endswith('/'+obs.APPARATUS) and cmd[6:]==['-o',controls['joined']['process']['command'][0]] and cp['returncode']==0 and cp['timeout_seconds']==1800 and sha(z.read(prefix+'accounting-controls/build.log'))==cp['log_sha256'],'source-free build differs')
  def process_logs(directory,process,code,deadline):
   require(process['returncode']==code and process['exit_kind']=='natural' and process['wall_timeout_seconds']==deadline,'exit/watchdog differs')
   for name in ('stdout.log','stderr.log'):
    data=z.read(prefix+directory+'/'+name);require(len(data)==process[name]['bytes'] and sha(data)==process[name]['sha256'],'actual native log differs')
   require(z.read(prefix+directory+'/stderr.log')==b'' and read(directory+'/process.json')==process,'process receipt differs')
   return [json.loads(line) for line in z.read(prefix+directory+'/stdout.log').splitlines()]
  control_summaries={}
  for name,argument,code in [('joined','--joined-threads',0),('live','--live-thread',1)]:
   row=controls[name];process=row['process'];directory='accounting-controls/'+name
   require(process['command']==[controls['joined']['process']['command'][0],argument],'control command differs')
   rows=process_logs(directory,process,code,60)
   require(len(rows)==(4096 if name=='joined' else 1)==row['observations'] and sha(z.read(prefix+directory+'/stdout.log'))==row['raw_sha256'],'control population differs')
   for index,observed in enumerate(rows):
    require(observed['control']==('joined-threads' if name=='joined' else 'live-thread') and (name!='joined' or observed['iteration']==index),'control order differs')
    obs.validate_observation(observed['retirement_observation'],observed['initial_threads'],expect_stable=name=='joined')
   multiple=sum(r['initial_threads']>1 for r in rows);require(multiple==row['initial_multiple_thread_observations'],'initial anomalies differ')
   control_summaries[name]={'observations':len(rows),'initial_multiple_thread_observations':multiple,'maximum_observation_ns':max(r['retirement_observation']['samples'][-1]['elapsed_ns'] for r in rows),'actual_sample_rows':sum(len(r['retirement_observation']['samples']) for r in rows),'expected_natural_exit_code':code,'raw_sha256':row['raw_sha256']}
  expected=[(c,s,r,g,b,w) for c,g,b,w in original.COHORTS for s,r in enumerate(original.ORDER,1)]
  require([(r['cohort'],r['sequence'],r['role'],r['world_lifetimes']) for r in result['runs']]==[(c,s,r,g) for c,s,r,g,b,w in expected],'complete original ABBA lifetimes differ')
  affinity=result['host_affinity'];require(len(affinity)==len(set(affinity))==4,'four-CPU population differs')
  populations={};adverse=[];samples=worlds=maximum_ns=0
  for run,(cohort,sequence,role,generations,botanical,workers) in zip(result['runs'],expected):
   stem=f'{cohort}-{sequence:02d}-{role}';process=run['process']
   require(process['command']==['taskset','-c',','.join(map(str,affinity)),binaries[role],str(generations),str(botanical),str(workers)],'native process arguments differ')
   rows=process_logs(stem,process,0,600);obs.validate_rows(rows,generations,botanical,workers)
   require(sha(z.read(prefix+stem+'/stdout.log'))==run['raw_sha256'],'raw residency identity differs');populations.setdefault(cohort,[]).append((role,rows))
   for row in rows:
    if row['phase']=='world-destroyed':
     worlds+=1;o=row['retirement_observation'];samples+=len(o['samples']);maximum_ns=max(maximum_ns,o['samples'][-1]['elapsed_ns'])
     if row['process_threads']!=1:adverse.append({'process':stem,'generation':row['generation'],'initial_threads':row['process_threads'],'observation':o})
  require(worlds==112 and adverse==result['original_immediate_adverse_samples'],'retirement samples differ')
  cohorts={}
  for cohort,observations in populations.items():
   reference=[(r['phase'],r['generation'],r['physical_hash']) for r in observations[0][1]]
   require(all([(r['phase'],r['generation'],r['physical_hash']) for r in rows]==reference for _,rows in observations),'physical state trajectory differs')
   rss={}
   for phase in ('ordinary-resident','botanical-resident'):
    medians={role:statistics.median(r['rss_bytes'] for actual,rows in observations if actual==role for r in rows if r['phase']==phase) for role in ('control','candidate')}
    rss[phase]={'median_process_rss_bytes':medians,'control_minus_candidate_rss_bytes':medians['control']-medians['candidate']}
   cohorts[cohort]={'all_physical_hashes_equal':True,'rss':rss}
  require(cohorts==result['cohorts'],'memory reduction differs')
  output={'schema':'cybersand.megaflora008.independent-bounded-residency-review.v1','status':'passed','source_commit':args.source,'source_tree':tree(args.source),'apparatus_commit':apparatus,'run_id':args.run_id,'run_attempt':1,'artifact_id':args.artifact_id,'archive_sha256':args.archive_digest,'archive_bytes':args.archive.stat().st_size,'original_failure_preserved':{k:request[k] for k in ('original_failure_run_id','original_failure_artifact_id','original_failure_artifact_sha256')},'world_lifetimes':worlds,'retirement_sample_rows':samples,'maximum_world_observation_ns':maximum_ns,'original_immediate_adverse_samples':adverse,'source_free_controls':control_summaries,'cohorts':cohorts,'all_original_actual_sources_binaries_commands_and_logs_authenticated':True,'all_original_population_and_raw_thread_samples_independently_reduced':True,'observer_interval_charged_to_original_process_watchdog':True,'native_execution_repeated_by_reader':False,'native_teardown_changed_by_observer':False,'physical_owner_acceptance':False,'native_performance_admission_claimed':False}
  require(not args.output.exists(),'choose fresh immutable output');args.output.write_text(json.dumps(output,indent=2)+'\n')
  print('passed',worlds,'World lifetimes;',control_summaries['joined']['initial_multiple_thread_observations'],'source-free immediate anomalies; live control fails naturally')
if __name__=='__main__':main()
