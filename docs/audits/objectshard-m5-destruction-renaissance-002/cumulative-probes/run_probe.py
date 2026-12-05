#!/usr/bin/env python3
"""Read-only frozen-header overlays; never install them into either checkout."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import time

parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--root',type=Path,required=True)
parser.add_argument('--output',type=Path,required=True)
args=parser.parse_args()
ROOT=args.root.resolve()
WORK=Path(__file__).resolve().parent
OUT=args.output.resolve()
DONOR='2268eb67ec2f0fff4c37d43e351a9c1c841c7e03'
OUT.mkdir(exist_ok=False)
def sha(path):
    with Path(path).open('rb') as stream:return hashlib.file_digest(stream,'sha256').hexdigest()
def blob(path):
    return subprocess.check_output(['git','show',DONOR+':'+path],cwd=ROOT)
def identity(path):
    p=Path(path);return {'path':str(p),'bytes':p.stat().st_size,'sha256':sha(p)}
report={'schema':'cybersand.m5.frozen-catalogue-overlay.v1','ok':False,
    'source':subprocess.check_output(['git','rev-parse','HEAD'],cwd=ROOT,text=True).strip(),
    'source_tree':subprocess.check_output(['git','rev-parse','HEAD^{tree}'],cwd=ROOT,text=True).strip(),
    'donor':DONOR,'donor_tree':subprocess.check_output(['git','rev-parse',DONOR+'^{tree}'],cwd=ROOT,text=True).strip(),
    'compiler':subprocess.check_output(['/usr/bin/g++','--version'],text=True).splitlines()[0],
    'scope':'Exploratory GCC14.2 header/data/Registry execution only. No complete World material laws, native engine, Godot, Megaflora simulation, save roundtrip, or production adoption.',
    'disposition':'EXPERIMENTAL_DRAFT_HOLD','commands':[],'variants':{},'inputs':{}}
def run(name,command):
    log=OUT/(name+'.log');start=time.monotonic()
    with log.open('wb') as stream:
        process=subprocess.run(command,cwd=ROOT,stdout=stream,stderr=subprocess.STDOUT,timeout=120)
    row={'name':name,'command':[str(x) for x in command],'exit':process.returncode,
        'seconds':time.monotonic()-start,'log':identity(log)}
    report['commands'].append(row)
    if process.returncode:raise RuntimeError(name+' failed; actual log preserved')
    return log
try:
    for path in ['native/src/object_shard.cpp','native/include/cybersand/object_shard.hpp',
        'native/include/cybersand/object_shard_microfragment.hpp','native/include/cybersand/precision_storage.hpp',
        'native/include/cybersand/material.hpp','native/include/cybersand/material_capabilities.hpp',
        'native/include/cybersand/material_audition.hpp','native/include/cybersand/quantity_ledger.hpp',
        'native/include/cybersand/interaction_rules.hpp','native/include/cybersand/paint_fill_planner.hpp',
        'native/include/cybersand/liquid_policy_catalogue.hpp',
        'native/tests/test_object_shard_storage.cpp','native/tests/test_object_shard_digest_cache.cpp']:
        report['inputs'][path]=identity(ROOT/path)
    report['apparatus']={'probe':identity(WORK/'catalogue_probe.cpp'),'runner':identity(__file__)}
    for name,paths in [('current',[]),('catalogue_only',['material.hpp']),
                      ('catalogue_and_capabilities',['material.hpp','material_capabilities.hpp'])]:
        directory=OUT/name;include=directory/'include';(include/'cybersand').mkdir(parents=True)
        overlays={}
        for filename in paths:
            target=include/'cybersand'/filename
            target.write_bytes(blob('native/include/cybersand/'+filename))
            overlays[filename]=identity(target)
        common=['/usr/bin/g++','-std=c++20','-O2','-DNDEBUG','-Wall','-Wextra',
            '-I'+str(include),'-I'+str(ROOT/'native/include')]
        obj=directory/'registry.o'
        run(name+'-compile-registry',common+['-MMD','-MF',str(directory/'registry.d'),'-c',
            str(ROOT/'native/src/object_shard.cpp'),'-o',str(obj)])
        rows={}
        for target,source in [('interface',WORK/'catalogue_probe.cpp'),
            ('original-storage',ROOT/'native/tests/test_object_shard_storage.cpp'),
            ('original-digest-cache',ROOT/'native/tests/test_object_shard_digest_cache.cpp')]:
            binary=directory/target
            dependency=directory/(target+'.d')
            run(name+'-compile-'+target,common+['-MMD','-MF',str(dependency),str(source),str(obj),'-o',str(binary)])
            log=run(name+'-run-'+target,[str(binary)])
            rows[target]={'binary':identity(binary),'log':identity(log),'dependencies':identity(dependency)}
            if target=='interface':rows[target]['result']=json.loads(log.read_text())
        dependencies=set()
        for dep in directory.glob('*.d'):
            text=dep.read_text().replace('\\\n',' ')
            dependencies.update(text.split(':',1)[1].split())
        report['variants'][name]={'overlay_inputs':overlays,'executions':rows,
            'registry_dependencies':identity(directory/'registry.d'),
            'actual_compiled_dependencies':{path:identity(path) for path in sorted(dependencies)}}
    a=report['variants']['current']['executions']['interface']['result']
    b=report['variants']['catalogue_only']['executions']['interface']['result']
    c=report['variants']['catalogue_and_capabilities']['executions']['interface']['result']
    assert a['definitions']==132 and b['definitions']==c['definitions']==198
    assert a['descriptors']==b['descriptors'][:132] and b['descriptors']==c['descriptors']
    assert b['new_structural_ids_conservatively_refused']==c['new_structural_ids_conservatively_refused']==66
    assert b['census_slots']==c['census_slots']==256 and b['audition_density_slots']==198
    assert b['cell_bytes']==c['cell_bytes']==8 and b['material_bytes']==c['material_bytes']==1
    assert b['paint_fill_max_id']==131 and b['last_id_fill_accepted'] is False
    assert b['liquid_catalogue_descriptors']==132
    report['findings']={'prior_132_descriptors_exact':'PASS','all_66_new_ids_storage_and_refusal':'PASS',
        'current_final_material':a['descriptors'][-1][:2],'donor_final_material':b['descriptors'][-1][:2],
        'current_valid_ids':a['valid_ids'],'donor_valid_ids':b['valid_ids'],
        'byte_and_cell_storage':'PASS','fixed256_material_census':'PASS','dynamic_audition_array198':'PASS',
        'old_capabilities_hard_count':b['hard_capability_count'],'donor_capabilities_hard_count':c['hard_capability_count'],
        'header_only_connected_fill':'FAIL_UNSUPPORTED_HIGH_IDS','header_only_liquid_receipt_catalogue':'MISMATCH_132_VS_198',
        'native_material_laws':'NOT_RUN','godot_application':'NOT_RUN','megaflora':'NOT_RUN','save_roundtrip':'NOT_RUN'}
    report['ok']=True
finally:
    (OUT/'report.json').write_text(json.dumps(report,indent=2,sort_keys=True)+'\n')
    print(json.dumps({'ok':report['ok'],'report':str(OUT/'report.json'),
        'findings':report.get('findings',{}),'completed_commands':len(report['commands'])},sort_keys=True))
