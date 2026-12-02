#!/usr/bin/env python3
"""Hosted default-profile baseline and independent contact-ledger experiment.

Original aggregate failures remain required baseline observations. A diagnostic
no-debuginfo library cannot satisfy this hosted gate. No runtime is published.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
from datetime import datetime,timezone

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
def sha(path):return hashlib.sha256(Path(path).read_bytes()).hexdigest()
def require(ok,message):
    if not ok:raise ValueError(message)

def physical_projection(raw):
    result=[]
    for case in raw['cases']:
        rows=[]
        for row in case['rows']:
            rows.append({k:row[k] for k in ('tick','before','completed','after_reads','delta_momentum','contacts','snapshot_unchanged','snapshot_bytes')})
        result.append({k:v for k,v in case.items() if k!='rows'}|{'rows':rows})
    return result

def main():
    p=argparse.ArgumentParser(description=__doc__)
    for n in ('godot','workspace','output'):p.add_argument('--'+n,type=Path,required=True)
    a=p.parse_args();out=a.output.resolve();out.mkdir(parents=True,exist_ok=False);work=a.workspace.resolve();work.mkdir(parents=True,exist_ok=False)
    source=subprocess.check_output(['git','rev-parse','HEAD'],cwd=ROOT,text=True).strip()
    report={'schema':'hosted-completed-contact-impulse-experiment/v1','source':source,'source_tree':subprocess.check_output(['git','rev-parse','HEAD^{tree}'],cwd=ROOT,text=True).strip(),
            'platform':'windows' if os.name=='nt' else 'linux','production_adoption':False,'owner_physical_acceptance':False,'ok':False,'steps':[],
            'started_utc':datetime.now(timezone.utc).isoformat()}
    protected=['research/rapier-backend-repair-001/build.py','tools/rapier_production/runtime-selection.json']
    report['protected_production_inputs']={n:sha(ROOT/n) for n in protected}
    def step(name,script,arguments):
        command=[sys.executable,str(HERE/script)]+[str(v) for v in arguments]
        with (out/(name+'.log')).open('wb') as log:
            try:code=subprocess.run(command,cwd=ROOT,stdout=log,stderr=subprocess.STDOUT,timeout=3600).returncode
            except subprocess.TimeoutExpired:code=124
        report['steps'].append({'id':name,'command':command,'returncode':code,'log_sha256':sha(out/(name+'.log'))})
        (out/'hosted-experiment.json').write_text(json.dumps(report,indent=2)+'\n');require(code==0,name+' failed')
    try:
        step('baseline-build','build.py',['--variant','production-repair','--workspace',work/'baseline','--output',out/'baseline','--godot',a.godot,'--target-cache',work/'cargo-target'])
        step('experimental-build','build_contact_impulse_experimental.py',['--baseline-manifest',out/'baseline/rapier-build.json','--addon-repository',work/'baseline/addon','--core-crate',work/'baseline/rapier.crate','--workspace',work/'experiment','--output',out/'experiment','--godot',a.godot,'--target-cache',work/'cargo-target','--jobs','1'])
        experiment=json.loads((out/'experiment/rapier-build.json').read_text());require(experiment['ok'] is True and experiment['diagnostic_no_debuginfo'] is False and experiment['actual_release_overrides']==experiment['build_inputs']['release_overrides'],'Nonselected release profile')
        baseline_binary='libgodot_rapier.'+('windows.x86_64-pc-windows-msvc.dll' if os.name=='nt' else 'linux.x86_64-unknown-linux-gnu.so')
        experiment_binary='godot_rapier.dll' if os.name=='nt' else 'libgodot_rapier.so'
        for arm,binary in [('baseline',baseline_binary),('experiment',experiment_binary)]:
            library=out/arm/binary;manifest=out/arm/'rapier-build.json'
            step(arm+'-original-162','run.py',['--godot',a.godot,'--library',library,'--output',out/(arm+'-original-162'),'--repeat','3','--workers','1,4','--label',arm+'-completed-contact','--library-origin','source-build','--expect','boundary-repair'])
            step(arm+'-supplement','production_run.py',['--godot',a.godot,'--library',library,'--output',out/(arm+'-supplement'),'--repeat','2','--workers','1,4','--variant','production-repair' if arm=='baseline' else 'experimental-completed-contact-impulses'])
            extra=['--experimental-build-workspace',work/'experiment'] if arm=='experiment' else []
            common=['--godot',a.godot,'--manifest',manifest,'--expected-source',source]+extra
            step(arm+'-frontier','contact_impulse_frontier.py',common+['--output',out/(arm+'-frontier')])
            step(arm+'-lifetime','contact_impulse_lifecycle.py',common+['--output',out/(arm+'-lifetime')])
        base=json.loads((out/'baseline-frontier/evidence.json').read_text());new=json.loads((out/'experiment-frontier/evidence.json').read_text())
        require(base['fixture_valid'] is True and base['aggregate_contract_failures']==4,'Original four failures not reproduced')
        require(new['fixture_valid'] is True and new['aggregate_contract_failures']==0,'Completed aggregate repair failed')
        br=json.loads((out/'baseline-frontier/raw.json').read_text());nr=json.loads((out/'experiment-frontier/raw.json').read_text())
        require(physical_projection(br)==physical_projection(nr),'Physical/per-contact trace changed')
        life=json.loads((out/'experiment-lifetime/evidence.json').read_text());require(life['fixture_valid'] is True and life['all_cases_correct'] is True,'Analytical/lifetime ledger gate failed')
        step('admission-controls','check_contact_impulse_experiment_admission.py',['--manifest',out/'experiment/rapier-build.json','--workspace',work/'experiment','--godot',a.godot,'--expected-source',source,'--output',out/'admission-controls'])
        report['physical_frontier_projection_equal']=True
        report['retained_baseline_aggregate_failures']=4;report['experimental_aggregate_failures']=0
        report['protected_production_inputs_unchanged']=all(sha(ROOT/n)==v for n,v in report['protected_production_inputs'].items())
        require(report['protected_production_inputs_unchanged'],'Production input changed');report['ok']=True
    except Exception as e:report['error']=f'{type(e).__name__}: {e}'
    report['finished_utc']=datetime.now(timezone.utc).isoformat()
    report['artifacts']={p.relative_to(out).as_posix():sha(p) for p in sorted(out.rglob('*')) if p.is_file() and p.name!='hosted-experiment.json'}
    (out/'hosted-experiment.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps({k:v for k,v in report.items() if k!='artifacts'},indent=2));return 0 if report['ok'] else 1

if __name__=='__main__':raise SystemExit(main())
