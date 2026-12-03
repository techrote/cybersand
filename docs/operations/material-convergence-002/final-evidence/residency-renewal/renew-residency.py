"""Renew unchanged Linux process observations, persisting receipts immediately."""
from pathlib import Path
import hashlib,json,os,platform,shutil,subprocess,sys,time
BASE=Path('/tmp/cybersand-mrc002');REPO=BASE/'cybersand'
OUT=Path('/workspace/scratch/03c50fbb00ef/material-final-evidence/residency-renewal')
TEMP=BASE/'final-residency-recovery'
SOURCE='6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b';CONTROL='ccfc0dac42e7d14ebc0644d18e1b44c5dd48ef6c'
sys.path.insert(0,str(REPO/'tools/megaflora_performance'))
import compare
import delivery_contract as custody
h=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest()
def save(n,v):compare.write(OUT/n,v)
def host():return {'oom_kill':next(int(l.split()[1]) for l in Path('/proc/vmstat').read_text().splitlines() if l.startswith('oom_kill ')),'memory':[l for l in Path('/proc/meminfo').read_text().splitlines() if l.startswith(('MemAvailable:','Shmem:'))]}
assert not OUT.exists() and not TEMP.exists();OUT.mkdir();TEMP.mkdir()
report={'schema':'cybersand.material-convergence.final-process-residency.v2','source':SOURCE,'control':CONTROL,'status':'building','platform':platform.platform(),'affinity':sorted(os.sched_getaffinity(0)),'runs':[],'host_before':host(),'scope':'Linux/glibc process residency; instrumented durations are not throughput','physical_owner_acceptance':False}
save('report.json',report)
apparatus=REPO/'tools/material_convergence/probes/botanical_process_residency.cpp'
assert h(apparatus)=='53669e5dbb38eb2229d2520aaac6b771b2aa84b6938349bba83d72cb9e3c63b6'
path=Path('native/bench/botanical_process_residency.cpp')
sources=compare.stage_sources(TEMP,CONTROL,REPO,apparatus,candidate_ref=SOURCE,apparatus_path=path)
assert sources['candidate']['native_inputs_sha256']=='4a29eeedd4c8d3cb5bc0295d5e930d333d6425eac4ef4e803cac48cafad8719c'
for role,commit in [('control',CONTROL),('candidate',SOURCE)]:assert sources[role]['inputs']==custody.committed_inputs(REPO,commit)
save('source-inputs.json',sources)
eager,receipt=compare.build(TEMP,'control','/usr/bin/g++',False,[],sources['control'],apparatus=path,binary_name='observer')
save('eager-build.json',receipt)
for f in (TEMP/'build/control').glob('*.log'):shutil.copy2(f,OUT/('eager-'+f.name))
shared_path=Path('/workspace/scratch/03c50fbb00ef/retained-evidence/material-richness/shared-build/report.json')
shared=json.loads(shared_path.read_text())['roles']['candidate']
assert shared['build']['source']['inputs']==sources['candidate']['inputs']
assert shared['build']['compiler']==receipt['compiler'] and shared['build']['flags']==receipt['flags']
objects=[BASE/'shared-native-normal/build/candidate'/(name+'.o') for name in compare.CORE]
for obj in objects:assert h(obj)==shared['object_sha256'][str(obj)]
candidate=TEMP/'candidate-observer'
command=['/usr/bin/g++',*shared['build']['flags'],str(path),*map(str,objects),'-o',str(candidate)]
result=compare.execute(command,OUT/'candidate-link.log',TEMP/'sources/candidate',timeout=120)
save('candidate-build.json',{'source':sources['candidate'],'compiler':receipt['compiler'],'flags':receipt['flags'],'shared_object_receipt':shared,'shared_receipt_sha256':h(shared_path),'link':result,'apparatus_sha256':h(apparatus),'binary_sha256':h(candidate) if result['returncode']==0 else None})
assert result['returncode']==0
report['binaries']={'eager':{'path':str(eager),'sha256':h(eager)},'candidate':{'path':str(candidate),'sha256':h(candidate)}}
report['status']='running';save('report.json',report)
for cohort,gens,chunks,workers in [('sparse',12,16,1),('full',16,512,4)]:
 for seq,role in enumerate(['eager','candidate','candidate','eager'],1):
  binary=eager if role=='eager' else candidate
  assert h(binary)==report['binaries'][role]['sha256']
  cmd=['taskset','-c','4-7',str(binary),str(gens),str(chunks),str(workers)];stem=f'{cohort}-{seq:02}-{role}'
  before=host();started=time.monotonic()
  with (OUT/(stem+'.jsonl')).open('wb') as stdout,(OUT/(stem+'.stderr')).open('wb') as stderr:
   done=subprocess.run(cmd,stdout=stdout,stderr=stderr,timeout=600)
  row={'cohort':cohort,'sequence':seq,'role':role,'command':cmd,'returncode':done.returncode,'generations':gens,'botanical_chunks':chunks,'workers':workers,'wall_seconds_observer_not_benchmark':time.monotonic()-started,'raw_file':stem+'.jsonl','raw_sha256':h(OUT/(stem+'.jsonl')),'stderr_file':stem+'.stderr','stderr_sha256':h(OUT/(stem+'.stderr')),'host_before':before,'host_after':host()}
  report['runs'].append(row)
  if done.returncode:report['status']='failed'
  save('report.json',report)
  print(json.dumps({k:row[k] for k in ['cohort','sequence','role','returncode','generations']}),flush=True)
  assert done.returncode==0
report['status']='completed';report['host_after']=host();save('report.json',report)
