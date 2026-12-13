#!/usr/bin/env python3
"""Preregistered legacy dense comparison with separate tick and child-CPU observers."""
import csv,gzip,hashlib,io,json,math,resource,statistics,subprocess,sys,tarfile,time
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'tools/megaflora_performance'))
import compare,timing
APP=Path('native/bench/ordinary_breadth_profile.cpp')
def main():
 out=Path(sys.argv[1]).resolve();base=out.parent
 report=json.loads((out/'registration.json').read_text())
 if (out/'report.json').exists():raise ValueError('each population must be new')
 report.update(builds={},runs=[],groups={},hardware=timing.cpu())
 prior=base/'base-dispatch-exact';previous=json.loads((prior/'report.json').read_text())
 breadth=base/'fenced-dispatch-breadth';old_breadth=json.loads((breadth/'report.json').read_text())
 compiler=previous['builds']['candidate']['processes'][0]['command'][0];flags=previous['builds']['candidate']['flags']
 fixture=(ROOT/'native/bench/benchmark.cpp').read_bytes();observer=(ROOT/APP).read_bytes()
 report['apparatus_sha256']={'original':hashlib.sha256(fixture).hexdigest(),'observer':hashlib.sha256(observer).hexdigest()}
 objects={};plain={};observed={}
 try:
  for role,ref in report['refs'].items():
   stage=out/'sources'/role;stage.mkdir(parents=True)
   archive=subprocess.check_output(['git','archive',ref,'native/include','native/src','native/bench/benchmark.cpp'],cwd=ROOT)
   with tarfile.open(fileobj=io.BytesIO(archive)) as bundle:bundle.extractall(stage,filter='data')
   if (stage/'native/bench/benchmark.cpp').read_bytes()!=fixture:raise ValueError('original fixture differs')
   (stage/APP).write_bytes(observer);inputs=compare.native_inputs(stage)
   source={'commit':ref,'tree':compare.git('rev-parse',ref+'^{tree}'),'inputs':inputs,'dirty':False,'native_inputs_sha256':hashlib.sha256(json.dumps(inputs,sort_keys=True).encode()).hexdigest()}
   if role=='combined':
    observed[role],build=compare.build(out,role,compiler,False,[],source,apparatus=APP,binary_name='dense-observer')
    objects[role]=[out/'build'/role/(name+'.o') for name in compare.CORE]
    plain[role]=out/'combined-original'
    linked=compare.execute([compiler,*flags,'native/bench/benchmark.cpp',*map(str,objects[role]),'-o',str(plain[role])],out/'combined-original-link.log',stage)
    if linked['returncode']:raise ValueError('original benchmark link failed')
    build['plain_link']=linked;build['plain_sha256']=compare.digest(plain[role]);report['builds'][role]=build
   else:
    oldrole='control' if role=='frozen' else 'candidate';oldstage=prior/'sources/control' if role=='frozen' else breadth/'sources/candidate'
    if inputs!=compare.native_inputs(oldstage):raise ValueError('reused native input bytes differ')
    objects[role]=[(breadth/'candidate-world.o' if role=='ordinary' and name=='world' else prior/'build'/oldrole/(name+'.o')) for name in compare.CORE]
    plain[role]=breadth/(oldrole+'-ordinary-breadth')
    if compare.digest(plain[role])!=old_breadth['builds'][oldrole]['binary_sha256']:raise ValueError('original binary changed')
    observed[role]=out/(role+'-observer')
    linked=compare.execute([compiler,*flags,str(APP),*map(str,objects[role]),'-o',str(observed[role])],out/(role+'-observer-link.log'),stage)
    if linked['returncode']:raise ValueError('observer link failed')
    report['builds'][role]={'source':source,'compiler':previous['builds'][oldrole]['compiler'],'flags':flags,'reused_objects':{str(p):compare.digest(p) for p in objects[role]},'original_build_receipt_sha256':compare.digest(breadth/'report.json'),'observer_link':linked,'plain_sha256':compare.digest(plain[role]),'observer_sha256':compare.digest(observed[role])}
   compare.write(out/'report.json',report)
  roles=tuple(report['refs'])
  for population,protocol in report['populations'].items():
   for repeat in range(protocol['repeats_per_role']):
    shift=repeat%3;order=roles[shift:]+roles[:shift]
    if (repeat//3)%2:order=order[::-1]
    for position,role in enumerate(order):
     stem=f'{population}-r{repeat:02d}-{position}-{role}';directory=out/'runs'/stem;directory.parent.mkdir(exist_ok=True)
     command=[str(plain[role] if population=='unchanged' else observed[role]),'512','512','128','128','dense','phased','4','preallocated']
     if population!='unchanged':command.append(str(directory))
     usage=resource.getrusage(resource.RUSAGE_CHILDREN);start=time.monotonic();result=compare.execute(command,out/(stem+'.log'),out,timeout=600);final=resource.getrusage(resource.RUSAGE_CHILDREN)
     row={'population':population,'role':role,'repeat':repeat,'position':position,'process':result,'child_user_seconds':final.ru_utime-usage.ru_utime,'child_system_seconds':final.ru_stime-usage.ru_stime,'observation_wall_seconds':time.monotonic()-start,'voluntary_context_switches':final.ru_nvcsw-usage.ru_nvcsw,'involuntary_context_switches':final.ru_nivcsw-usage.ru_nivcsw}
     if result['returncode']:report['runs'].append(row);raise ValueError('native child failed: '+stem)
     row['original_values']=dict(line.split(': ',1) for line in Path(result['log']).read_text().splitlines() if ': ' in line)
     row['native_seconds']=float(row['original_values']['elapsed'].removesuffix(' ms'))/1000
     if population!='unchanged':
      with (directory/'trace.csv').open() as stream:trace=list(csv.DictReader(stream))
      if len(trace)!=128 or [int(t['tick']) for t in trace]!=list(range(1,129)):raise ValueError('original128 updates incomplete')
      row['trace']=trace;row['literal_sha256']=compare.digest(directory/'final.cyps')
      for name,part in [('cold',trace[:32]),('settled',trace[32:])]:
       values=sorted(int(t['native_ns']) for t in part);row[name]={'native_ns':sum(values),'p50_ns':statistics.median(values),'p99_ns':values[math.ceil(.99*len(values))-1],'observed_workers':max(int(t['observed_workers']) for t in part)}
      compare.seal(directory)
     report['runs'].append(row);compare.write(out/'report.json',report)
   rows=[r for r in report['runs'] if r['population']==population]
   summary={role:{'native_seconds':statistics.median(r['native_seconds'] for r in rows if r['role']==role),'child_cpu_seconds':statistics.median(r['child_user_seconds']+r['child_system_seconds'] for r in rows if r['role']==role),'native_seconds_all':[r['native_seconds'] for r in rows if r['role']==role]} for role in roles}
   for role in roles:
    summary[role]['native_retention_vs_frozen']=summary['frozen']['native_seconds']/summary[role]['native_seconds'];summary[role]['whole_child_cpu_retention_vs_frozen']=summary['frozen']['child_cpu_seconds']/summary[role]['child_cpu_seconds']
    if population!='unchanged':summary[role]['cold_settled']={name:{key:statistics.median(r[name][key] for r in rows if r['role']==role) for key in ('native_ns','p50_ns','p99_ns','observed_workers')} for name in ('cold','settled')}
   keys=('state hash','content hash','visited cells/tick','moves/tick','scheduling cores/tick','phase jobs/tick','tick-time chunk allocations','tick-time temperature allocations','committed deferred events')
   group={'summary':summary,'state_and_reported_work_equal':all(len({r['original_values'][key] for r in rows})==1 for key in keys)}
   if population!='unchanged':
    def literal(row):
     return gzip.decompress((Path(row['process']['command'][-1])/'final.cyps.gz').read_bytes())
    reference=literal(rows[0])
    group.update(literal_equal=all(literal(row)==reference for row in rows),
                 literal_sha256_equal=len({r['literal_sha256'] for r in rows})==1,
                 tick_work_equal=len({tuple(tuple(sorted((k,v) for k,v in tick.items() if k not in ('native_ns','observed_workers'))) for tick in r['trace']) for r in rows})==1)
   report['groups'][population]=group;compare.write(out/'report.json',report);print(population,json.dumps(group),flush=True)
  report['status']='completed'
 except BaseException as error:report.update(status='failed',error=str(error));raise
 finally:compare.write(out/'report.json',report)
if __name__=='__main__':main()
