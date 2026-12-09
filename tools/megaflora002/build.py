#!/usr/bin/env python3
"""Source-keyed development builds; qualification remains a separate clean gate.

Cache only locally compiled objects for exact source bytes and compiler flags.
A source change during compilation refuses publication. Every binary gets a
source manifest, including dirty-state status, rather than claiming HEAD alone.
"""
from __future__ import annotations
import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
from pathlib import Path
import subprocess
import time
ROOT=Path(__file__).resolve().parents[2]
SOURCES=('world','material_rules','scheduler_geometry','settled_world_discovery')
def hashes():
    return {str(p.relative_to(ROOT)): hashlib.sha256(p.read_bytes()).hexdigest()
            for base in ('native/include','native/src')
            for p in sorted((ROOT/base).rglob('*'))
            if p.is_file() and p.suffix in ('.hpp','.h','.cpp','.inc')}
def main():
    ap=argparse.ArgumentParser();ap.add_argument('--compiler',default='g++')
    ap.add_argument('--target',action='append',default=[])
    ap.add_argument('--output',type=Path,default=ROOT/'build/megaflora002-objects')
    args=ap.parse_args(); out=args.output.resolve();out.mkdir(parents=True,exist_ok=True)
    inputs=hashes(); identity=subprocess.check_output([args.compiler,'--version'],text=True)
    flags=['-std=c++20','-O2','-g0','-pthread','-Inative/include','-Wall','-Wextra']
    key=hashlib.sha256(json.dumps([inputs,identity,flags],sort_keys=True).encode()).hexdigest()
    core=out/key[:16];core.mkdir(exist_ok=True)
    def build(name):
        obj=core/(name+'.o')
        if obj.is_file():return obj
        temporary=core/(name+'.partial.o'); start=time.monotonic()
        with (core/(name+'.log')).open('w') as log:
            result=subprocess.run([args.compiler,*flags,'-c','native/src/'+name+'.cpp','-o',str(temporary)],cwd=ROOT,stdout=log,stderr=subprocess.STDOUT)
        if result.returncode:raise RuntimeError('compile failed: '+name+' (see '+str(core/(name+'.log'))+')')
        if inputs!=hashes():
            temporary.unlink(missing_ok=True)
            raise RuntimeError('source changed during build; retry after the active edit')
        temporary.replace(obj);print('compiled',name,round(time.monotonic()-start,2),flush=True);return obj
    with ThreadPoolExecutor(max_workers=2) as pool: objects=list(pool.map(build,SOURCES))
    manifest={'input_key':key,'compiler':identity,'flags':flags,'inputs':inputs,
              'source':subprocess.check_output(['git','rev-parse','HEAD'],cwd=ROOT,text=True).strip(),
              'dirty':bool(subprocess.check_output(['git','status','--porcelain','--untracked-files=no'],cwd=ROOT,text=True).strip()),
              'scope':'development execution; not clean-source release qualification'}
    (core/'inputs.json').write_text(json.dumps(manifest,indent=2)+'\n')
    for target in args.target:
        source=(ROOT/target).resolve();exe=out/source.stem; source_hash=hashlib.sha256(source.read_bytes()).hexdigest()
        with (out/(source.stem+'.build.log')).open('w') as log:
            result=subprocess.run([args.compiler,*flags,str(source),*map(str,objects),'-o',str(exe)],cwd=ROOT,stdout=log,stderr=subprocess.STDOUT)
        if result.returncode:raise RuntimeError('link failed: '+target)
        if inputs!=hashes() or source_hash!=hashlib.sha256(source.read_bytes()).hexdigest():raise RuntimeError('source changed while linking; retry')
        (out/(source.stem+'.inputs.json')).write_text(json.dumps({**manifest,'target':target,'target_sha256':source_hash,'binary_sha256':hashlib.sha256(exe.read_bytes()).hexdigest()},indent=2)+'\n')
        print(exe,flush=True)
    print('objects',core,flush=True)
if __name__=='__main__':main()
