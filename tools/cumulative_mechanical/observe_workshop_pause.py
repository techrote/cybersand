#!/usr/bin/env python3
"""Exact Windows Pause fixture plus telemetry-only copy; no complete-registry admission.

The application checkout stays unchanged. Original14-second observation,
predicates,1200-second import and3940-second case watchdogs remain.
"""
from __future__ import annotations
import argparse,hashlib,json,os,runpy,shutil,subprocess,sys
from pathlib import Path

SOURCE='8e1b46056fdbf30cfc9b2b74c1791f80ab24ecc8'
TREE='60054427e7f9d228dc77caedeb188ba4bd48a420'
ORIGINAL='tests/test_workbench_running_workshop.gd'
DIAGNOSTIC='tests/probe_admission_running_workshop_pause.gd'
ORIGINAL_SHA='b80fae59f2153106b6258f28269b87d49ba007b92a7f5747579809f40d548e6e'
DIAGNOSTIC_SHA='c7396e346f19af7f9dcb2057462e45446d5052223a9b587be72c416e37067f9c'
VERSION='4.7.stable.official.5b4e0cb0f'
CONSOLE_SHA='d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c'
ENGINE_SHA='b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8'
NATIVE_SHA='caa4a06bdd7eaa6b885363cb5fcf6ca76336b937920e818156ddb8d6bf088fe4'
BACKEND_SHA='8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22'
MARKER='WORKBENCH_WORKSHOP_VISIBILITY_RESULT '

def sha(path):
    with Path(path).open('rb') as stream:return hashlib.file_digest(stream,'sha256').hexdigest()

def require(value,message):
    if not value:raise ValueError(message)

def write(path,value):
    path.write_text(json.dumps(value,indent=2,sort_keys=True,allow_nan=False)+'\n',encoding='utf-8')

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root',type=Path,required=True)
    parser.add_argument('--godot',type=Path,required=True)
    parser.add_argument('--diagnostic',type=Path,required=True)
    parser.add_argument('--output',type=Path,required=True)
    args=parser.parse_args()
    if os.name!='nt':parser.error('Actual Windows execution is required')
    root=args.root.resolve(strict=True);godot=args.godot.resolve(strict=True)
    out=args.output.resolve();out.mkdir(parents=True,exist_ok=False)
    evidence=out/'evidence';evidence.mkdir()
    report={'schema':'cybersand.cumulative-admission.windows-pause-observation.v1',
        'source':SOURCE,'tree':TREE,'application_source':'9c80df0d4db2a2ce9b74885b5ee097030e82531f',
        'ok':False,'complete':False,'rows':[],'disposition':'Draft/HOLD','owner_physical_acceptance':False,
        'complete_case_registry':False,'observer_source':os.environ.get('GITHUB_SHA'),
        'observer_sha256':sha(__file__),'scope':__doc__,'original_running_observation_msec':14000,
        'original_case_watchdog_seconds':3940,'original_import_watchdog_seconds':1200}
    def save():write(evidence/'pause-observation.json',report)
    save();previous={}
    try:
        def git(*parts):return subprocess.check_output(['git','-C',str(root),*parts],text=True).strip()
        require(git('rev-parse','HEAD')==SOURCE and git('rev-parse','HEAD^{tree}')==TREE,'Checkout is not exact published R')
        sys.path[:0]=[str(root/'tools'/name) for name in ('rapier_production','rapier_synthesis')]
        import qualify_application as application
        import run_candidate_adversarial as admission
        import qualify
        require(application.ROOT.resolve()==root and qualify.ROOT.resolve()==root,'Validators are not from the exact application checkout')
        report['custody_before']=application.source_custody()
        report['native_source']=qualify.native_sources();report['selected_backend']=qualify.selected_rapier()
        require(sha(godot)==CONSOLE_SHA,'Console differs from authenticated Godot4.7 bytes')
        engine=godot.parent/'Godot_v4.7-stable_win64.exe'
        require(sha(engine)==ENGINE_SHA,'Actual engine differs from authenticated Godot4.7 bytes')
        version=subprocess.check_output([str(godot),'--version'],text=True,timeout=30).strip()
        require(version==VERSION,'Engine version differs')
        report['engine']={'version':version,'console_sha256':sha(godot),'runtime_sha256':sha(engine)}
        backend_path='addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll'
        backend=admission.committed_runtime(root,root/'godot',SOURCE,backend_path)
        require(backend['sha256']==BACKEND_SHA,'Published selected backend differs')
        build={'runtime_path':backend_path,'runtime_sha256':backend['sha256'],
            'runtime_size':backend['size'],'library':str(root/'godot'/backend_path)}
        project,runtime=application.stage_project(out/'staged',build);report['runtime']=runtime
        require(runtime['native']['sha256']==NATIVE_SHA,'Published cumulative native runtime differs')
        require(sha(project/ORIGINAL)==ORIGINAL_SHA,'Original fixture changed')
        require(sha(args.diagnostic)==DIAGNOSTIC_SHA,'Telemetry-only diagnostic changed')
        require(b'const OBSERVATION_MSEC := 14000' in args.diagnostic.read_bytes(),'Observation horizon changed')
        shutil.copyfile(args.diagnostic,project/DIAGNOSTIC)
        shutil.copyfile(project/ORIGINAL,evidence/'original-fixture.gd')
        shutil.copyfile(project/DIAGNOSTIC,evidence/'diagnostic-fixture.gd')
        baseline=application.inventory(project);report['project_before']=baseline;save()
        selectors=runpy.run_path(str(root/'tools/pubpres_mainline/common.py'))['SELECTORS']
        keys=set(selectors)|{'APPDATA','LOCALAPPDATA','XDG_DATA_HOME','XDG_CONFIG_HOME',
            'CYBERSAND_SOURCE_REVISION','CYBERSAND_WORKSHOP_VISIBILITY_OUTPUT'}
        previous={key:os.environ.get(key) for key in keys}
        os.environ.update(selectors);os.environ['CYBERSAND_SOURCE_REVISION']=SOURCE
        report['registered_selectors']=selectors
        imported=qualify.execute('import',[str(godot),'--headless','--path',str(project),'--editor','--quit'],
            evidence,1200,cwd=root)
        report['import']=imported;save();require(imported['status']=='pass','Exact project import failed')
        for label,script in [('original',ORIGINAL),('pause-telemetry',DIAGNOSTIC)]:
            profile=out/(label+'-private-profile');profile.mkdir()
            os.environ.update({key:str(profile) for key in ('APPDATA','LOCALAPPDATA','XDG_DATA_HOME','XDG_CONFIG_HOME')})
            os.environ['CYBERSAND_WORKSHOP_VISIBILITY_OUTPUT']=str(evidence/(label+'-visibility.json'))
            process=qualify.execute(label,[str(godot),'--headless','--path',str(project),'--script','res://'+script],
                evidence,3940,'WORKBENCH_WORKSHOP_VISIBILITY_RESULT',cwd=root)
            row={'label':label,'process':process,'fixture_sha256':sha(project/script),
                'original_fixture_unchanged':sha(project/ORIGINAL)==ORIGINAL_SHA,
                'scope':'Unchanged original' if label=='original' else 'Read-only Pause guard state; original predicates and14-second window retained'}
            report['rows'].append(row)
            raw=(evidence/(label+'.log')).read_text(encoding='utf-8',errors='replace')
            try:
                terminal=[json.loads(line[len(MARKER):]) for line in raw.splitlines() if line.startswith(MARKER)]
                require(len(terminal)==1,'Expected one original terminal report')
                row['terminal_report']=terminal[0]
                row['pause_transitions']=[json.loads(line.split(' ',1)[1]) for line in raw.splitlines()
                    if line.startswith('ADMISSION_PAUSE_DIAGNOSTIC ')]
            except (ValueError,KeyError) as error:row['readback_error']=str(error)
            save()
        final=application.inventory(project)
        require(all(final.get(name)==digest for name,digest in baseline.items()),'Immutable staged source/runtime changed')
        require(all(name.endswith(('.uid','.import')) for name in set(final)-set(baseline)),'Unexpected execution product')
        report['immutable_project_unchanged']=True
        report['custody_after']=application.source_custody()
        require(report['custody_before']['sha256']==report['custody_after']['sha256'],'Application checkout changed')
        report['complete']=len(report['rows'])==2
        report['ok']=report['complete'] and all(row['process']['status']=='pass' and row['process']['returncode']==0
            and row['process']['joined'] is True and row.get('terminal_report',{}).get('passed') is True
            and not row.get('readback_error') for row in report['rows'])
        report['pause_telemetry_complete']=len(report['rows'][1].get('pause_transitions',[]))==1
        report['ok']=report['ok'] and report['pause_telemetry_complete']
    except (OSError,ValueError,KeyError,RuntimeError,subprocess.SubprocessError) as error:
        report['error']=type(error).__name__+': '+str(error)
    finally:
        for key,value in previous.items():
            if value is None:os.environ.pop(key,None)
            else:os.environ[key]=value
        save()
    print(json.dumps({key:report.get(key) for key in ('ok','complete','pause_telemetry_complete','error')}))
    return 0 if report['ok'] else 1

if __name__=='__main__':raise SystemExit(main())
