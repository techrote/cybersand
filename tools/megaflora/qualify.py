#!/usr/bin/env python3
"""Build source-matched native probes once; retain failures and rendered cells."""
from __future__ import annotations
import argparse,hashlib,json,platform,subprocess,time
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
SOURCES=['world','material_rules','scheduler_geometry','settled_world_discovery']
TESTS=['test_megaflora','test_megaflora_woody','test_material_renaissance_living','material_renaissance002_living_tests']
def main():
 p=argparse.ArgumentParser();p.add_argument('--compiler',default='g++');p.add_argument('--output',type=Path,default=Path('build/megaflora-qualified'));p.add_argument('--evidence',type=Path,default=Path('evidence/megaflora'));p.add_argument('--sanitizers',action='store_true');a=p.parse_args();a.output.mkdir(parents=True,exist_ok=True);a.evidence.mkdir(parents=True,exist_ok=True)
 receipt={'source':subprocess.check_output(['git','rev-parse','HEAD'],cwd=ROOT,text=True).strip(),'platform':platform.platform(),'compiler':a.compiler,'sanitizers':a.sanitizers,'inputs':{},'processes':[],'status':'RUNNING'}
 for tree in ('native/include','native/src','tools/megaflora'):
  for f in sorted((ROOT/tree).rglob('*')):
   if f.is_file() and f.suffix in ('.hpp','.cpp','.inc','.h','.py'):receipt['inputs'][str(f.relative_to(ROOT))]=hashlib.sha256(f.read_bytes()).hexdigest()
 def save(): (a.evidence/'receipt.json').write_text(json.dumps(receipt,indent=2)+'\n')
 def run(label,command,timeout=420):
  start=time.monotonic();row={'name':label,'command':list(map(str,command))};receipt['processes'].append(row);save()
  with (a.evidence/(label+'.log')).open('w') as log:
   result=subprocess.run(list(map(str,command)),cwd=ROOT,stdout=log,stderr=subprocess.STDOUT,timeout=timeout)
  row.update(returncode=result.returncode,seconds=time.monotonic()-start);save();print(label,result.returncode,flush=True)
  if result.returncode:print((a.evidence/(label+'.log')).read_text()[-16000:]);raise RuntimeError(label+' failed')
 try:
  msvc=Path(a.compiler).name.lower() in ('cl','cl.exe');objects=[]
  flags=['/nologo','/std:c++20','/EHsc','/O2','/bigobj','/DNOMINMAX','/Inative/include'] if msvc else ['-std=c++20','-O2','-g0','-pthread','-Inative/include','-Wall','-Wextra']
  if a.sanitizers:
   if msvc:raise ValueError('sanitizer lane uses GCC')
   flags=[f for f in flags if f!='-O2']+['-O1','-fsanitize=address,undefined','-fno-omit-frame-pointer']
  for name in SOURCES:
   obj=a.output/(name+('.obj' if msvc else '.o'));objects.append(obj)
   run('build-'+name,[a.compiler,*flags,'/c' if msvc else '-c','native/src/'+name+'.cpp',*(['/Fo'+str(obj)] if msvc else ['-o',obj])])
  for name in TESTS:
   exe=a.output/(name+('.exe' if msvc else ''))
   run('link-'+name,[a.compiler,*flags,'native/tests/'+name+'.cpp',*objects,*(['/Fe'+str(exe)] if msvc else ['-o',exe])])
   run('run-'+name,[exe.resolve(),a.evidence/name],timeout=300)
  receipt['status']='PASS'
 except BaseException as error:
  receipt.update(status='FAIL',error=str(error));raise
 finally:save()
if __name__=='__main__':main()
