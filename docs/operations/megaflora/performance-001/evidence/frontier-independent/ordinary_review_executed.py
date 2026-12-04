import json,pathlib,shutil,statistics,subprocess,sys,time
sys.path.insert(0,str(pathlib.Path(__file__).parents[1]/'tools/megaflora_performance'))
import compare,timing
ROOT=pathlib.Path(__file__).parents[1]
OUTPUT=ROOT/'build/frontier-v3-ordinary-independent'
CONTROL='85fcad8363c90688d9049eb90000575bf8e6ecbc'
CANDIDATE='ab9dd37d955fdf3fd2b5eff61655ad5e54823ac7'
APP=pathlib.Path('native/bench/material_renaissance.cpp')
if sys.argv[1]=='build':
 OUTPUT.mkdir()
 original=subprocess.check_output(['git','show',CONTROL+':'+APP.as_posix()],cwd=ROOT)
 assert original==subprocess.check_output(['git','show',CANDIDATE+':'+APP.as_posix()],cwd=ROOT)
 apparatus=OUTPUT/'apparatus.cpp';apparatus.write_bytes(original)
 sources=compare.stage_sources(OUTPUT,CONTROL,ROOT,apparatus,candidate_ref=CANDIDATE,apparatus_path=APP)
 report={'schema':'cybersand.megaflora-performance.experimental-ordinary.v1','status':'built','source_inputs':sources,'builds':{},'binaries':{},'hardware':timing.cpu(),'concurrent_development':True,'registered_95_percent_gate_replacement':False,'physical_owner_acceptance':False,'groups':[]}
 for role in ('control','candidate'):
  binary,receipt=compare.build(OUTPUT,role,shutil.which('g++'),False,['CYBERSAND_BOTANICAL_NOOP_CACHE'],sources[role],apparatus=APP,binary_name='ordinary')
  report['builds'][role]=receipt;report['binaries'][role]=str(binary)
  compare.write(OUTPUT/'report.json',report)
  print('built',role,receipt['binary_sha256'],flush=True)
elif sys.argv[1]=='run':
 report=json.loads((OUTPUT/'report.json').read_text());assert report['status']=='built'
 report['native_affinity_cpus']=[4,5,6,7];report['status']='running';report['started_utc']=time.strftime('%Y-%m-%dT%H:%M:%SZ',time.gmtime())
 for scene in ('sparse_rest','active_liquids','heavy_growth'):
  for workers in (1,4):
   group={'scene':scene,'workers':workers,'runs':[]};report['groups'].append(group)
   for block in range(2):
    order=('control','candidate','candidate','control') if block==0 else ('candidate','control','control','candidate')
    for n,role in enumerate(order):
     sequence=4*block+n;binary=pathlib.Path(report['binaries'][role]);assert compare.digest(binary)==report['builds'][role]['binary_sha256']
     command=['taskset','-c','4-7',str(binary),'--scene',scene,'--size','512','--workers',str(workers),'--warmup','32','--ticks','4096' if scene=='sparse_rest' else '128']
     log=OUTPUT/f'{scene}-w{workers}-{sequence}-{role}.log'
     process=compare.execute(command,log,OUTPUT,timeout=600,measure_memory=True)
     summary=json.loads(log.read_text()) if process['returncode']==0 else None
     group['runs'].append({'role':role,'sequence':sequence,'process':process,'summary':summary})
     compare.write(OUTPUT/'report.json',report)
   semantic=('scene','side','workers','seed','warmup_ticks','semantic_ticks','first_tick','last_tick','visited_cells','moved_cells','mean_active_blocks','maximum_active_blocks','scheduled_cores','zero_work_ticks','water_quantity','nano_cells','living_cells','setup_tuple_digest','final_tuple_digest')
   baseline=group['runs'][0]['summary']
   equal=baseline is not None and all(row['summary'] is not None and all(row['summary'][key]==baseline[key] for key in semantic) for row in group['runs'])
   group['equal_work_and_state']=equal
   if equal:
    values={role:[row['summary']['ticks_per_second'] for row in group['runs'] if row['role']==role] for role in ('control','candidate')}
    group['throughput_candidate_over_control']=statistics.median(values['candidate'])/statistics.median(values['control'])
    group['numeric_95_percent_sensitivity']=group['throughput_candidate_over_control']>=.95
   compare.write(OUTPUT/'report.json',report)
   print(scene,workers,'equal',equal,'retention',group.get('throughput_candidate_over_control'),flush=True)
 report['status']='completed';report['completed_utc']=time.strftime('%Y-%m-%dT%H:%M:%SZ',time.gmtime());compare.write(OUTPUT/'report.json',report)
else:raise ValueError('mode')
