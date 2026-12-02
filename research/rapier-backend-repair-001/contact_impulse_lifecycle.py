#!/usr/bin/env python3
"""Analytical gravity/friction and retirement checks for contact impulse observations."""
import argparse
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
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def require(ok,message):
    if not ok:raise ValueError(message)
def near(a,b):return len(a)==len(b) and all(math.isclose(x,y,rel_tol=.0002,abs_tol=.025) for x,y in zip(a,b))

def main():
    p=argparse.ArgumentParser(description=__doc__)
    for name in ('godot','manifest','output'):p.add_argument('--'+name,type=Path,required=True)
    p.add_argument('--expected-source',required=True);p.add_argument('--experimental-build-workspace',type=Path)
    a=p.parse_args();out=a.output.resolve();out.mkdir(parents=True,exist_ok=False)
    report={'schema':'contact-impulse-lifetime-evidence/v1','fixture_valid':False,'cases':[]}
    try:
        source=subprocess.check_output(['git','rev-parse','HEAD'],cwd=ROOT,text=True).strip()
        names=['contact_impulse_lifecycle.py','contact_impulse_lifecycle.gd','probe.gd','project.godot','backend.gdextension']
        m=json.loads(a.manifest.read_text());engine=a.godot.resolve()
        if a.experimental_build_workspace:
            names.append('contact_impulse_experiment_admission.py')
            spec=importlib.util.spec_from_file_location('lifetime_impulse_admission',HERE/'contact_impulse_experiment_admission.py');adapter=importlib.util.module_from_spec(spec);spec.loader.exec_module(adapter)
            m=adapter.verify(a.manifest,a.expected_source,a.experimental_build_workspace,engine)
            binary='godot_rapier.dll' if os.name=='nt' else 'libgodot_rapier.so'
        else:
            require(m['source_sha']==a.expected_source and m['variant']=='production-repair','Wrong baseline')
            require(m['source_tree']==subprocess.check_output(['git','rev-parse',a.expected_source+'^{tree}'],cwd=ROOT,text=True).strip(),'Wrong baseline tree')
            binary='libgodot_rapier.'+('windows.x86_64-pc-windows-msvc.dll' if os.name=='nt' else 'linux.x86_64-unknown-linux-gnu.so')
        library=a.manifest.parent/binary
        require(sha(library)==m['artifacts'][binary] and sha(engine)==m['godot_sha256'],'Runtime identity mismatch')
        for name in names:
            file=HERE/name;require(file.read_bytes()==subprocess.check_output(['git','show',source+':'+file.relative_to(ROOT).as_posix()],cwd=ROOT),'Uncommitted fixture input');shutil.copy2(file,out/name)
        report.update(apparatus_source=source,source_sha256={n:sha(HERE/n) for n in names},runtime_source=a.expected_source,runtime_variant=m['variant'],runtime_sha256=sha(library),manifest_sha256=sha(a.manifest),engine_sha256=sha(engine),diagnostic_no_debuginfo=m.get('diagnostic_no_debuginfo',False))
        with tempfile.TemporaryDirectory(prefix='contact-impulse-life-') as td:
            stage=Path(td)
            for n in ('project.godot','backend.gdextension','contact_impulse_lifecycle.gd'):shutil.copy2(HERE/n,stage/n)
            shutil.copy2(HERE/'probe.gd',stage/'backend_probe_base.gd');shutil.copy2(library,stage/('godot_rapier.dll' if os.name=='nt' else 'libgodot_rapier.so'))
            (stage/'.godot').mkdir();(stage/'.godot/extension_list.cfg').write_text('res://backend.gdextension\n')
            with (out/'runtime.log').open('wb') as log:
                done=subprocess.run([str(engine),'--headless','--audio-driver','Dummy','--path',str(stage),'--script','res://contact_impulse_lifecycle.gd','--',str(out/'raw.json')],stdout=log,stderr=subprocess.STDOUT,timeout=60)
        text=(out/'runtime.log').read_text(errors='replace');require(done.returncode==0 and not any(v in text for v in ('ERROR:','SCRIPT ERROR:','Parse Error:','panicked at')),'Runtime diagnostics')
        raw=json.loads((out/'raw.json').read_text());require(not raw['failures'] and len(raw['cases'])==9 and raw['fixture_sha256']==sha(HERE/'contact_impulse_lifecycle.gd') and raw['engine_sha256']==sha(engine),'Incomplete/foreign fixture')
        for case in raw['cases']:
            require(case['retired_resources']==0 and case['retired_space'] is True,'Incomplete retirement')
            checks=[]
            if case['kind']=='gravity_friction':
                require(len(case['rows'])==18,'Incomplete gravity trace')
                for tick,row in enumerate(case['rows']):
                    require(row['tick']==tick,'Wrong tick identity');s=row['completed'];before=row['before']
                    normal=[0.0,case['mass']*(s['state'][4]-before[4]-case['gravity']*case['dt'])]
                    tangent=abs(case['mass']*(s['state'][3]-before[3]))
                    checks.append({'tick':tick,'normal_ok':near(s['total'],normal) and near(s['pair'],normal),
                        'friction_bound_ok':s['friction']+.025>=tangent and s['friction']<=case['friction']*abs(normal[1])+.025,
                        'expected_normal':normal,'net_tangent_magnitude':tangent})
                status=all(c['normal_ok'] and c['friction_bound_ok'] for c in checks)
                if case['missing_floor']:require(all(near(r['completed']['total'],[0,0]) for r in case['rows']),'Missing-floor control failed')
                key=f"gravity-friction-{case['friction']}-reports-{case['reporting']}-missing-{case['missing_floor']}"
            else:
                impact=case['impact'];next_row=case['next'];checks=[{'impact':near(impact['total'],[-12000,0]) and near(impact['pair'],[-12000,0]),
                    'next_step_cleared':near(next_row['total'],[0,0]) and near(next_row['pair'],[0,0]),
                    'new_body_clean':not case['new_body'] or (near(case['after_mutation']['total'],[0,0]) and near(case['after_mutation']['pair'],[0,0]))}]
                status=all(checks[0].values());key=case['treatment']
            report['cases'].append({'id':key,'status':'PASS' if status else 'FAIL','checks':checks})
        report.update(fixture_valid=True,all_cases_correct=all(r['status']=='PASS' for r in report['cases']),raw_sha256=sha(out/'raw.json'),log_sha256=sha(out/'runtime.log'))
    except Exception as e:report['error']=f'{type(e).__name__}: {e}'
    (out/'evidence.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2));return 0 if report['fixture_valid'] else 1

if __name__=='__main__':raise SystemExit(main())
