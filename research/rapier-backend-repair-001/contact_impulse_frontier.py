#!/usr/bin/env python3
"""Reduce public aggregate-contact reporting against authoritative momentum change.

This reports failures of the completed-step aggregate contract separately from
fixture validity. It neither changes a runtime nor reclassifies a missing impulse
as correct. There is no force, gravity, friction, joint or authored velocity change
inside a measured physical step.
"""
import argparse
from datetime import datetime, timezone
import hashlib
import importlib.util
import json
import math
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]

def sha(path):return hashlib.sha256(Path(path).read_bytes()).hexdigest()
def require(ok,message):
    if not ok:raise ValueError(message)
def near(a,b):return all(math.isclose(x,y,abs_tol=.02,rel_tol=.0001) for x,y in zip(a,b))

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--godot',type=Path,required=True)
    p.add_argument('--manifest',type=Path,required=True)
    p.add_argument('--expected-source',required=True)
    p.add_argument('--experimental-build-workspace',type=Path,help='Explicit distinct contact-ledger experiment; never ordinary production admission')
    p.add_argument('--output',type=Path,required=True)
    a=p.parse_args();out=a.output.resolve();out.mkdir(parents=True,exist_ok=False)
    report={'schema':'rapier-contact-impulse-frontier-evidence/v1','fixture_valid':False,
            'created_utc':datetime.now(timezone.utc).isoformat(),'cases':[]}
    try:
        source=subprocess.check_output(['git','rev-parse','HEAD'],cwd=ROOT,text=True).strip()
        inputs=['contact_impulse_frontier.py','contact_impulse_frontier.gd','probe.gd','project.godot','backend.gdextension']
        if a.experimental_build_workspace:inputs.append('contact_impulse_experiment_admission.py')
        for n in inputs:
            require((HERE/n).read_bytes()==subprocess.check_output(['git','show',source+':'+(HERE/n).relative_to(ROOT).as_posix()],cwd=ROOT),'Uncommitted fixture '+n)
            shutil.copy2(HERE/n,out/n)
        m=json.loads(a.manifest.read_text());engine=a.godot.resolve()
        if a.experimental_build_workspace:
            spec=importlib.util.spec_from_file_location('contact_impulse_experimental_admission',HERE/'contact_impulse_experiment_admission.py')
            admission=importlib.util.module_from_spec(spec);spec.loader.exec_module(admission)
            m=admission.verify(a.manifest,a.expected_source,a.experimental_build_workspace,engine)
        else:require(m['source_sha']==a.expected_source and m['variant']=='production-repair','Wrong production build identity')
        require(m['source_tree']==subprocess.check_output(['git','rev-parse',a.expected_source+'^{tree}'],cwd=ROOT,text=True).strip(),'Wrong build tree')
        require(type(m['core_probe_exit']) is int and m['core_probe_exit']==0 and type(m['join_regression_exit']) is int and m['join_regression_exit']==0,'Incomplete backend gates')
        require(sha(engine)==m['godot_sha256'],'Engine mismatch')
        binary='libgodot_rapier.'+('windows.x86_64-pc-windows-msvc.dll' if os.name=='nt' else 'linux.x86_64-unknown-linux-gnu.so')
        if a.experimental_build_workspace:binary='godot_rapier.dll' if os.name=='nt' else 'libgodot_rapier.so'
        library=a.manifest.resolve().parent/binary
        require(m['artifacts'][binary]==sha(library),'Runtime differs from manifest')
        report.update(apparatus_source=source,apparatus_tree=subprocess.check_output(['git','rev-parse','HEAD^{tree}'],cwd=ROOT,text=True).strip(),
                      source_sha256={n:sha(HERE/n) for n in inputs},runtime_source=a.expected_source,runtime_tree=m['source_tree'],
                      runtime_sha256=sha(library),runtime_variant=m['variant'],manifest_sha256=sha(a.manifest),engine_sha256=sha(engine))
        if a.experimental_build_workspace:
            report['diagnostic_no_debuginfo']=m['diagnostic_no_debuginfo']
            report['actual_release_overrides']=m['actual_release_overrides']
            report['production_adoption']=False
        shutil.copy2(a.manifest,out/'rapier-build.json')
        with tempfile.TemporaryDirectory(prefix='rapier-impulse-frontier-') as temporary:
            stage=Path(temporary)
            for n in ('project.godot','backend.gdextension','contact_impulse_frontier.gd'):shutil.copy2(HERE/n,stage/n)
            shutil.copy2(HERE/'probe.gd',stage/'backend_probe_base.gd')
            shutil.copy2(library,stage/('godot_rapier.dll' if os.name=='nt' else 'libgodot_rapier.so'))
            (stage/'.godot').mkdir();(stage/'.godot/extension_list.cfg').write_text('res://backend.gdextension\n')
            with (out/'runtime.log').open('wb') as log:
                done=subprocess.run([str(engine),'--headless','--audio-driver','Dummy','--path',str(stage),'--script','res://contact_impulse_frontier.gd','--',str(out/'raw.json')],stdout=log,stderr=subprocess.STDOUT,timeout=60)
        text=(out/'runtime.log').read_text(errors='replace')
        require(done.returncode==0 and not any(x in text for x in ('SCRIPT ERROR:','Parse Error:','ERROR:','FATAL:','panicked at')),'Runtime error')
        raw=json.loads((out/'raw.json').read_text())
        require(not raw['failures'] and len(raw['cases'])==10 and raw['engine_sha256']==sha(engine) and raw['fixture_sha256']==sha(HERE/'contact_impulse_frontier.gd'),'Fixture identity/census failure')
        for case in raw['cases']:
            require(len(case['rows'])==6 and case['retired_resources']==0 and case['retired_space'] is True,'Incomplete lifetime')
            require(case['manual_steps']==(0 if case['treatment']=='omit_step' else 6),'Wrong physical time')
            impacts=[];mismatches=[];published_magnitudes=[]
            for tick,r in enumerate(case['rows']):
                require(r['tick']==tick and r['completed']==r['after_reads'] and r['before_flush']==r['after_flush']==r['repeat'],'Read/flush changed state or aggregate observation')
                require(r['snapshot_unchanged'] and (r['snapshot_bytes']>0 or case['treatment']=='omit_step'),'Query changed authoritative snapshot')
                expected=[case['mass']*(r['completed'][i]-r['before'][i]) for i in (3,4)]
                require(near(expected,r['delta_momentum']),'Malformed momentum witness')
                if not near(expected,[0,0]):impacts.append(tick)
                if not near(expected,r['after_flush']['total']) or not near(expected,r['after_flush']['pair']):mismatches.append(tick)
                require(all(c['other_matches_wall'] for c in r['contacts']),'Wrong body contact')
                published_magnitudes.append(sum(math.hypot(*c['impulse']) for c in r['contacts']))
            control=case['treatment']!='normal'
            require(not impacts if control else bool(impacts),'Mechanical positive/negative witness failed')
            if case['reported_contacts']==0:require(not any(r['contacts'] for r in case['rows']),'No-reporting control produced contacts')
            report['cases'].append({k:case[k] for k in ('speed','mass','reported_contacts','treatment')} | {
                'physical_impact_ticks':impacts,'aggregate_mismatch_ticks':mismatches,'per_step_published_impulse_magnitudes':published_magnitudes,
                'completed_step_aggregate_status':'FAIL' if mismatches else 'PASS','control_status':'CONTROL_DETECTED' if control else None})
        # Contact reporting must not be needed to observe the physical impulse.
        for speed in (120,12000):
            for mass in (1,2):
                pair=[x for x in raw['cases'] if x['speed']==speed and x['mass']==mass and x['treatment']=='normal']
                require([[r['before'],r['completed'],r['after_flush']] for r in pair[0]['rows']]==[[r['before'],r['completed'],r['after_flush']] for r in pair[1]['rows']],'Reporting changed physical/aggregate traces')
        report.update(fixture_valid=True,raw_sha256=sha(out/'raw.json'),log_sha256=sha(out/'runtime.log'),
                      aggregate_contract_failures=sum(x['completed_step_aggregate_status']=='FAIL' for x in report['cases']),
                      status='Completed-step aggregate contract evaluated; failures are retained separately from fixture validity')
    except Exception as e:report['error']=f'{type(e).__name__}: {e}'
    (out/'evidence.json').write_text(json.dumps(report,indent=2)+'\n')
    print(json.dumps(report,indent=2));return 0 if report['fixture_valid'] else 1

if __name__=='__main__':raise SystemExit(main())
