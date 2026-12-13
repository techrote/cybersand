#!/usr/bin/env python3
"""Sequential advisory native scale campaign; the registered 95% gate is separate."""
from __future__ import annotations
import argparse,csv,hashlib,io,json,math,os,platform,subprocess,tarfile,time
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
PREDECESSOR='19f98ffbfe9d7c3d4678943a64269ac4a0f7d31d'
EXTENTS=('512x512','1024x512','1024x1024','2048x1024','4096x1024','8192x1024')
COMPARISONS=('isolated-2048x1024','grove-2048x1024','wide-forest-8192x1024','rested-cut-recovery-2048x1024')
BENCHMARK='native/bench/megaflora_scale.cpp'
COMPILE_FLAGS=['-std=c++20','-O2','-g0','-pthread','-Inative/include','-Wall','-Wextra']
def hardware(cpuinfo=Path('/proc/cpuinfo')):
 """Observe host identity once, outside every measured native interval."""
 model=None;origin=None
 try:
  for line in cpuinfo.read_text(encoding='utf-8').splitlines():
   key,separator,value=line.partition(':')
   if separator and key.strip()=='model name' and value.strip():
    model=value.strip();origin='/proc/cpuinfo:model name';break
 except OSError:pass
 if model is None:
  model=platform.processor().strip() or None
  origin='platform.processor' if model else None
 return dict(cpu_model=model,cpu_model_source=origin,machine=platform.machine(),
  logical_cpus=os.cpu_count(),
  affinity=sorted(os.sched_getaffinity(0)) if hasattr(os,'sched_getaffinity') else None,
  frequency_or_contention_controlled=False)
def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()
def validate_candidate(binary,source,compiler_identity,root=ROOT):
 """Bind the executed apparatus and compiler to the retained build receipt."""
 receipt=binary.with_suffix('.inputs.json')
 inputs=json.loads(receipt.read_text())
 if inputs.get('source')!=source or inputs.get('binary_sha256')!=sha(binary):
  raise ValueError('Binary/source receipt mismatch')
 if inputs.get('target')!=BENCHMARK or inputs.get('target_sha256')!=sha(root/BENCHMARK):
  raise ValueError('Candidate benchmark source differs from the compiled apparatus')
 if inputs.get('compiler')!=compiler_identity or inputs.get('flags')!=COMPILE_FLAGS:
  raise ValueError('Predecessor compiler and flags must equal the candidate build')
 for path,expected in inputs['inputs'].items():
  if sha(root/path)!=expected:raise ValueError('Native source changed: '+path)
 return inputs
def write(path,value):
 path.parent.mkdir(parents=True,exist_ok=True);path.write_text(json.dumps(value,indent=2,sort_keys=True)+'\n')
def window(rows):
 times=sorted(int(r['native_ns']) for r in rows)
 if not times:return dict(ticks=0,seconds=0,semantic_ticks_per_second=None,p50_ms=None,p95_ms=None,p99_ms=None)
 seconds=sum(times)/1e9
 return dict(ticks=len(times),seconds=seconds,semantic_ticks_per_second=len(times)/seconds,
  **{k:times[math.ceil(len(times)*f)-1]/1e6 for k,f in (('p50_ms',.5),('p95_ms',.95),('p99_ms',.99))},
  visited_cells=sum(int(r['visited_cells']) for r in rows),maximum_active_blocks=max(int(r['active_blocks_after']) for r in rows))
def summarize(directory):
 result=[]
 for path in sorted(directory.rglob('summary.json')):
  with path.with_name('ticks.csv').open() as stream:rows=list(csv.DictReader(stream))
  rest=[r for r in rows if int(r['visited_cells'])==0 and int(r['active_blocks_after'])==0]
  active=[r for r in rows if int(r['visited_cells'])!=0 or int(r['active_blocks_after'])!=0]
  result.append(dict(path=path.relative_to(directory).as_posix(),summary=json.loads(path.read_text()),
   recipe_sha256=sha(path.with_name('seed-recipe.rects')),ticks_sha256=sha(path.with_name('ticks.csv')),
   all_window=window(rows),active_window=window(active),rest_window=window(rest)))
 return result
def main():
 parser=argparse.ArgumentParser(description=__doc__)
 parser.add_argument('--binary',type=Path,required=True);parser.add_argument('--compiler',default='g++')
 parser.add_argument('--evidence',type=Path,required=True)
 parser.add_argument('--development-cases',nargs='*',help='Explicit partial subset; never full campaign')
 args=parser.parse_args();output=args.evidence.resolve()
 if output.exists():raise ValueError('Evidence is immutable; choose another directory')
 output.mkdir(parents=True)
 source=subprocess.check_output(['git','rev-parse','HEAD'],cwd=ROOT,text=True).strip()
 binary=args.binary.resolve(strict=True);receipt=binary.with_suffix('.inputs.json')
 compiler_identity=subprocess.check_output([args.compiler,'--version'],text=True)
 inputs=validate_candidate(binary,source,compiler_identity)
 (output/'candidate-build-inputs.json').write_bytes(receipt.read_bytes())
 report=dict(schema='cybersand.megaflora002.performance.v1',status='running',source_commit=source,
  predecessor_commit=PREDECESSOR,candidate_binary_sha256=sha(binary),platform=platform.platform(),
  compiler=compiler_identity,compile_flags=COMPILE_FLAGS,hardware=hardware(),
  cpu_affinity=sorted(os.sched_getaffinity(0)) if hasattr(os,'sched_getaffinity') else None,
  classification='Advisory native timing; registered95% acceptance gate remains separate',
  host_note='Sequential workloads; OS and host scheduling are not controlled.',
  storage_note='Owned-storage and resident-cell estimates are not measured process RSS.',
  full_campaign=args.development_cases is None,processes=[])
 def run(name,command,cwd=ROOT,timeout=1200):
  row=dict(name=name,command=list(map(str,command)),timeout_seconds=timeout)
  report['processes'].append(row);write(output/'execution.json',report)
  begin=time.monotonic();log=output/(name+'.log')
  try:
   with log.open('w') as stream:r=subprocess.run(list(map(str,command)),cwd=cwd,stdout=stream,stderr=subprocess.STDOUT,timeout=timeout)
   row['returncode']=r.returncode
  except subprocess.TimeoutExpired:row.update(returncode=124,timed_out=True)
  row.update(seconds=time.monotonic()-begin,log_sha256=sha(log));write(output/'execution.json',report)
  print(name,row['returncode'],flush=True);return row['returncode']==0
 passed=True
 try:
  if args.development_cases is None:
   retained=output/'predecessor-source';retained.mkdir()
   archive=subprocess.check_output(['git','archive',PREDECESSOR,'native/include','native/src','native/bench/megaflora_scale.cpp'],cwd=ROOT)
   with tarfile.open(fileobj=io.BytesIO(archive)) as tar:tar.extractall(retained,filter='data')
   flags=COMPILE_FLAGS;objects=[]
   for name in ('world','material_rules','scheduler_geometry','settled_world_discovery'):
    obj=output/('predecessor-'+name+'.o')
    if not run('build-predecessor-'+name,[args.compiler,*flags,'-c','native/src/'+name+'.cpp','-o',obj],retained):raise RuntimeError('Predecessor compilation failed')
    objects.append(obj)
   baseline=output/'predecessor-scale'
   if not run('link-predecessor',[args.compiler,*flags,'native/bench/megaflora_scale.cpp',*objects,'-o',baseline],retained):raise RuntimeError('Predecessor link failed')
   report['predecessor_binary_sha256']=sha(baseline)
   report['apparatus']=dict(predecessor_sha256=sha(retained/BENCHMARK),candidate_sha256=inputs['target_sha256'],comparison_contract='Exact authored recipes and requested tick windows checked after both versions run; compiler and flags are identical.')
   for index,case in enumerate(COMPARISONS):
    for workers in (1,4):
     pair=(('predecessor',baseline,PREDECESSOR),('candidate',binary,source))
     for label,exe,checkpoint in (pair if index%2==0 else tuple(reversed(pair))):
      passed=run(f'compare-{case}-{label}-w{workers}',[exe,output/'comparisons'/label/f'w{workers}','--case',case,'--workers',workers,'--seconds',600,'--no-captures','--source-label',checkpoint]) and passed
   selected=[f'botanical-{kind}-{extent}' for extent in EXTENTS for kind in ('monument','forest','fungal')]+['botanical-rested-cut-recovery-2048x1024']
  else:selected=args.development_cases
  for case in selected:
   passed=run(case+'-w1',[binary,output/'scale/w1','--profile','botanical','--case',case,'--workers',1,'--seconds',600,'--source-label',source]) and passed
  if args.development_cases is None:
   for case in ('botanical-forest-2048x1024','botanical-forest-8192x1024','botanical-fungal-8192x1024'):
    for workers in (2,4):
     passed=run(case+f'-w{workers}',[binary,output/'scale'/f'w{workers}','--profile','botanical','--case',case,'--workers',workers,'--seconds',600,'--no-captures','--source-label',source]) and passed
   case='botanical-rested-cut-recovery-2048x1024'
   passed=run('wake-observer',[binary,output/'wake-observer','--profile','botanical','--case',case,'--workers',1,'--seconds',600,'--no-captures','--observe-wakes','--source-label',source]) and passed
  results=summarize(output);report['results']=results;equivalence=[]
  for case in COMPARISONS:
   for workers in (1,4):
    rows=[r for r in results if r['summary']['case']==case and r['summary']['configured_workers']==workers]
    if len(rows)!=2:continue
    a,b=rows;equal=a['recipe_sha256']==b['recipe_sha256'] and a['summary']['planned_ticks']==b['summary']['planned_ticks']
    equivalence.append(dict(case=case,workers=workers,equal_authored_recipe_and_window=equal,complete_both=all(r['summary']['completed_window'] for r in rows)));passed=passed and equal
  report['predecessor_recipe_equivalence']=equivalence;parities=[]
  for case in {r['summary']['case'] for r in results if r['path'].startswith('scale/')}:
   rows=[r for r in results if r['summary']['case']==case and r['path'].startswith('scale/')]
   if len(rows)>1:
    equal=all(r['summary']['completed_window'] for r in rows) and len({r['summary']['content_hash'] for r in rows})==1
    parities.append(dict(case=case,workers=[r['summary']['configured_workers'] for r in rows],equal_complete_content=equal));passed=passed and equal
  report['worker_parity']=parities
  rows=[r for r in results if r['summary']['case']=='botanical-rested-cut-recovery-2048x1024']
  if len(rows)==2:
   equal=all(r['summary']['completed_window'] for r in rows) and len({r['summary']['content_hash'] for r in rows})==1
   report['wake_observer_content_equal']=equal;passed=passed and equal
  report['status']='passed' if passed else 'failed'
 except BaseException as error:report.update(status='failed',error=str(error));raise
 finally:
  report.update(runtime_publication_eligible=False,physical_owner_acceptance=False);write(output/'execution.json',report)
 raise SystemExit(0 if passed else 1)
if __name__=='__main__':main()
