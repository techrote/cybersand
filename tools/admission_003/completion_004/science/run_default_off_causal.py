#!/usr/bin/env python3
"""Replay all dated default-off pairs with additive original-checkpoint capture.

The original48 processes,24 comparisons, scene setup and complete tick windows
are preserved. This never changes their failed acceptance verdicts or compiler
scope. All capture is outside the original measured tick windows; diagnostic
timings and peak memory are not production performance evidence.
"""
from __future__ import annotations
import argparse
import hashlib
import io
import json
import os
from pathlib import Path
import shutil
import subprocess
import tarfile
import time

import run_spill_policy_trajectory as common

TOOL=Path(__file__).resolve().parent
SOURCES={"baseline":"018bd09503d7f079ddac52e225c2f7daf8d678bf",
         "candidate":"4ef3b80abec9ffb29186467ba11258abb538ef3b"}
CORE=("world","material_rules","scheduler_geometry","settled_world_discovery")
HARNESS="native/bench/wave_default_off_pair.cpp"
HARNESS_SHA="99ecd73ef4c0dcfea890a8e7c094b607115863cf174463dfd4919270e56a213d"
FIELDS=("water_family","water_variant","policy_hash","visited_cells_total","moved_cells_total","scheduled_cores_total")
CHECKPOINT=("tick","completed_tick","state_hash","physical_hash_version","physical_hash","water_quantity","quantity_ledger")


def sha(data):return hashlib.sha256(data).hexdigest()
def save(path,data):
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(json.dumps(data,indent=2,sort_keys=True)+"\n")
def git(repo,*args):return subprocess.check_output(["git","-C",str(repo),*args])
def inventory(root):return {str(p.relative_to(root)):sha(p.read_bytes()) for p in sorted(root.rglob('*')) if p.is_file()}


def command(argv,out,environment=None):
    out.mkdir(parents=True,exist_ok=False)
    started=time.monotonic()
    with (out/'stdout.txt').open('wb') as stdout,(out/'stderr.txt').open('wb') as stderr:
        run=subprocess.run(argv,stdout=stdout,stderr=stderr,env=environment,timeout=3600,check=False)
    receipt={'command':argv,'returncode':run.returncode,'seconds':time.monotonic()-started,
             'stdout_sha256':sha((out/'stdout.txt').read_bytes()),'stderr_sha256':sha((out/'stderr.txt').read_bytes())}
    save(out/'process.json',receipt)
    if run.returncode:raise RuntimeError(f'failed diagnostic process: {out}')
    return receipt


def prepare(repo,out):
    if out.exists() and any(out.iterdir()):raise RuntimeError('fresh diagnostic root required')
    out.mkdir(parents=True,exist_ok=True)
    manifest={}
    original=git(repo,'show',SOURCES['candidate']+':'+HARNESS)
    if sha(original)!=HARNESS_SHA:raise RuntimeError('original harness changed')
    (out/'original-harness.cpp').write_bytes(original)
    driver=common.checked_replace(original.decode(),'#include "cybersand/world.hpp"',
                                  '#include "cybersand/world.hpp"\n#include "default_off_stream_observer.hpp"')
    driver=common.checked_replace(driver,'    point.physical_hash = world.physical_state_hash();',
                                  '    point.physical_hash = world.physical_state_hash();\n'
                                  '    completion004_default_off::capture(world,point.physical_hash,expected_tick);')
    (out/'diagnostic-harness.cpp').write_text(driver)
    for arm,source in SOURCES.items():
        root=out/'sources'/arm;root.mkdir(parents=True)
        with tarfile.open(fileobj=io.BytesIO(git(repo,'archive',source,'native/include','native/src'))) as archive:
            archive.extractall(root,filter='data')
        original_files=inventory(root)
        target=out/'instrumented'/arm;shutil.copytree(root,target)
        path=target/'native/src/world.cpp'
        text='#include "completion004_stream_observer.hpp"\n'+path.read_text()
        text=common.checked_replace(text,'void hash_byte(std::uint64_t& hash, std::uint8_t byte) noexcept {\n    hash ^= byte;',
                                    'void hash_byte(std::uint64_t& hash, std::uint8_t byte) noexcept {\n'
                                    '    completion004_observer::byte(byte);\n    hash ^= byte;')
        path.write_text(text)
        path=target/'native/src/world_pressure.inc';text=path.read_text()
        token='    for (const auto byte : policy_identity) hash_byte(hash, byte);'
        text=common.checked_replace(text,token,'    completion004_observer::mark_policy(false);\n'+token+
                                    '\n    completion004_observer::mark_policy(true);')
        path.write_text(text)
        manifest[arm]={'source':source,'tree':git(repo,'rev-parse',source+'^{tree}').decode().strip(),
                       'original_files':original_files,'instrumented_files':inventory(target)}
    save(out/'source-manifest.json',manifest)
    save(out/'observer-inputs.json',{'original_harness':HARNESS_SHA,'diagnostic_harness':sha(driver.encode()),
                                   **{name:sha((TOOL/name).read_bytes()) for name in
                                      ('completion004_stream_observer.hpp','default_off_stream_observer.hpp','run_default_off_causal.py')}})


def inputs(out,arm):
    manifest=json.loads((out/'source-manifest.json').read_text())[arm]
    if manifest['source']!=SOURCES[arm]:raise RuntimeError('source identity differs')
    for folder,key in (('sources','original_files'),('instrumented','instrumented_files')):
        if inventory(out/folder/arm)!=manifest[key]:raise RuntimeError('exact native input set differs')
    seals=json.loads((out/'observer-inputs.json').read_text())
    for name,digest in seals.items():
        path=(out/('original-harness.cpp' if name=='original_harness' else 'diagnostic-harness.cpp')
              if name in ('original_harness','diagnostic_harness') else TOOL/name)
        if sha(path.read_bytes())!=digest:raise RuntimeError('observer input differs: '+name)
    return {'source':SOURCES[arm],'tree':manifest['tree'],'manifest_sha256':sha((out/'source-manifest.json').read_bytes()),
            'observer_inputs_sha256':sha((out/'observer-inputs.json').read_bytes())}


def build(out,arm,compiler):
    binding=inputs(out,arm);root=out/'instrumented'/arm
    target=out/'build'/arm;target.mkdir(parents=True,exist_ok=False)
    flags=['-std=c++20','-O2','-DNDEBUG','-pthread','-I'+str(root/'native/include'),'-I'+str(TOOL)]
    operations=[]
    for unit in CORE:
        operations.append(command([compiler,*flags,'-c',str(root/'native/src'/(unit+'.cpp')),
                                   '-o',str(target/(unit+'.o'))],target/('compile-'+unit)))
    define=['-DSCIENCE_CURRENT'] if arm=='candidate' else []
    operations.append(command([compiler,*flags,*define,'-c',str(out/'diagnostic-harness.cpp'),
                               '-o',str(target/'harness.o')],target/'compile-harness'))
    operations.append(command([compiler,'-pthread',*[str(target/(unit+'.o')) for unit in CORE],
                               str(target/'harness.o'),'-o',str(target/'observer')],target/'link'))
    if inputs(out,arm)!=binding:raise RuntimeError('source changed during build')
    save(target/'build.json',{'binding':binding,'compiler':subprocess.check_output([compiler,'--version'],text=True),
                              'operations':operations,'executable_sha256':sha((target/'observer').read_bytes())})


def binding(out,arm):
    current=inputs(out,arm);build=json.loads((out/'build'/arm/'build.json').read_text())
    if build['binding']!=current or len(build['operations'])!=6 or any(r['returncode'] for r in build['operations']):
        raise RuntimeError('invalid exact build')
    binary=out/'build'/arm/'observer'
    if sha(binary.read_bytes())!=build['executable_sha256']:raise RuntimeError('changed executable')
    return {**current,'build_receipt_sha256':sha((binary.parent/'build.json').read_bytes()),
            'executable_sha256':build['executable_sha256']}


def run(out,original):
    metadata=json.loads((original/'campaign/metadata.json').read_text())
    configurations=metadata['configurations']
    expected=[{'repeat':repeat,'size':size,'scene':scene,'workers':workers,
               'warm':240 if scene=='idle' else 30,'ticks':180}
              for repeat in range(3) for size,scene in ((256,'dam'),(1024,'dam'),(2048,'sparse'),(2048,'idle'))
              for workers in (1,4)]
    if configurations!=expected:raise RuntimeError('original complete registration differs')
    records=[]
    for configuration in configurations:
        for arm in (('baseline','candidate') if configuration['repeat']%2==0 else ('candidate','baseline')):
            proof=binding(out,arm)
            folder=out/'runs'/f'{len(records):03}-{arm}'
            env=dict(os.environ);env.pop('COMPLETION004_CAUSAL_RAW',None)
            if configuration['repeat']==0:
                raw=out/'raw'/folder.name;raw.mkdir(parents=True,exist_ok=False)
                env['COMPLETION004_CAUSAL_RAW']=str(raw)
            argv=[str(out/'build'/arm/'observer'),*[str(configuration[key]) for key in ('size','scene','workers','warm','ticks')]]
            process=command(argv,folder,env)
            result=json.loads((folder/'stdout.txt').read_text())
            captures=[]
            for line in (folder/'stderr.txt').read_text().splitlines():
                if not line.startswith('PHYSICAL_CAUSAL '):raise RuntimeError('unexpected diagnostic stderr')
                captures.append(json.loads(line.removeprefix('PHYSICAL_CAUSAL ')))
            if [row['tick'] for row in captures]!=[0,configuration['warm'],configuration['warm']+180]:
                raise RuntimeError('missing original checkpoint capture')
            if binding(out,arm)!=proof:raise RuntimeError('source/executable changed during run')
            record={'arm':arm,'configuration':configuration,'binding':proof,'process':process,
                    'result':result,'captures':captures,'folder':folder.name}
            records.append(record);save(out/'runs.json',records)
            print(json.dumps({'completed':len(records),'arm':arm,'configuration':configuration,'seconds':round(process['seconds'],3)}),flush=True)


def compare(out,original):
    records=json.loads((out/'runs.json').read_text())
    if len(records)!=48:raise RuntimeError('incomplete original process count')
    pairs={};raw=[];failures=[];original_matches=[]
    for record in records:
        arm=record['arm'];cfg=record['configuration'];key=tuple(cfg[k] for k in ('repeat','size','scene','workers'))
        if record['binding']!=binding(out,arm):raise RuntimeError('run identity no longer exact')
        folder=out/'runs'/record['folder']
        for name,field in (('stdout.txt','stdout_sha256'),('stderr.txt','stderr_sha256')):
            if sha((folder/name).read_bytes())!=record['process'][field]:raise RuntimeError('changed raw process output')
        pair=pairs.setdefault(key,{})
        if arm in pair:raise RuntimeError('duplicate pair arm')
        pair[arm]=record
        # Join every original protected result to the authenticated hosted run.
        prior=json.loads((original/'campaign/processes'/record['folder']/'stdout.txt').read_text())
        result=record['result']
        different=[k for k in FIELDS if prior[k]!=result[k]]
        different += [stage+'.'+k for stage in ('start','warm','final') for k in CHECKPOINT
                      if prior['checkpoints'][stage][k]!=result['checkpoints'][stage][k]]
        original_matches.append({'case':key,'arm':arm,'all_original_protected_fields_match_hosted_GCC13':not different,'differences':different})
    for key,pair in pairs.items():
        if set(pair)!=set(SOURCES):raise RuntimeError('missing pair arm')
        a,b=pair['baseline'],pair['candidate'];different=[]
        different += [k for k in FIELDS if k!='policy_hash' and a['result'][k]!=b['result'][k]]
        different += [stage+'.'+k for stage in ('start','warm','final') for k in CHECKPOINT if k!='physical_hash'
                      and a['result']['checkpoints'][stage][k]!=b['result']['checkpoints'][stage][k]]
        for x,y in zip(a['captures'],b['captures'],strict=True):
            for field in ('tick','bytes','policy_begin','policy_end','content','prefix_sha256','suffix_sha256'):
                if x[field]!=y[field]:different.append(str(x['tick'])+'.'+field)
            if x['physical']!=y['projected_physical'] or x['stream_sha256']!=y['projected_sha256']:
                different.append(str(x['tick'])+'.complete_copied_policy_stream')
            if key[0]==0:
                name='tick'+str(x['tick'])+'.physical.bin'
                left=(out/'raw'/a['folder']/name).read_bytes();right=(out/'raw'/b['folder']/name).read_bytes()
                start,end=y['policy_begin'],y['policy_end']
                exact=left[:start]==right[:start] and left[end:]==right[end:] and len(left)==len(right)
                authenticated=sha(left)==x['stream_sha256'] and sha(right)==y['stream_sha256']
                raw.append({'case':key,'tick':x['tick'],'bytes':len(left),'policy_range':[start,end],
                            'all_other_bytes_exact':exact,'raw_hashes_authenticated':authenticated})
        if different:failures.append({'case':key,'differences':different})
    result={'schema':'cybersand.completion004.default-off-causal.v1','sources':SOURCES,'pairs':len(pairs),
            'checkpoint_pairs':sum(len(pair['baseline']['captures']) for pair in pairs.values()),
            'all_original_non_policy_fields_match':not failures,'failures':failures,'raw_pairs':raw,
            'hosted_original_joins':original_matches,'all_original_protected_fields_match_hosted_GCC13':all(r['all_original_protected_fields_match_hosted_GCC13'] for r in original_matches),
            'original_pair_status':'FAIL:24 policy_hash assertions; preserved',
            'production_changed':False,'acceptance_contract_changed':False,'performance_claim':False,
            'scope':'Additive GCC14.2 exact3 original checkpoints for all24 original pairs and48 processes; not all intervening tick hash streams.'}
    save(out/'comparison.json',result)
    if not result['all_original_non_policy_fields_match'] or not result['all_original_protected_fields_match_hosted_GCC13'] or not all(r['all_other_bytes_exact'] and r['raw_hashes_authenticated'] for r in raw):
        raise RuntimeError('default-off causal comparison differs')
    print(json.dumps({k:v for k,v in result.items() if k not in ('raw_pairs','hosted_original_joins')},indent=2))


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('operation',choices=('prepare','build','run','compare'))
    parser.add_argument('--repo',type=Path,default=Path.cwd());parser.add_argument('--output',type=Path,required=True)
    parser.add_argument('--original',type=Path);parser.add_argument('--arm',choices=tuple(SOURCES));parser.add_argument('--compiler',default='g++')
    args=parser.parse_args();out=args.output.resolve()
    if args.operation=='prepare':prepare(args.repo,out)
    elif args.operation=='build':build(out,args.arm,args.compiler)
    elif args.operation=='run':run(out,args.original)
    else:compare(out,args.original)


if __name__=='__main__':main()
