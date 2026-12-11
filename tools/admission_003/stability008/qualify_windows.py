#!/usr/bin/env python3
"""Execute a freshly extracted mission008 package under Windows PowerShell5.1."""
from __future__ import annotations
import argparse
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import sys
import time

HERE=Path(__file__).resolve().parent


def load_module(name,path):
    spec=importlib.util.spec_from_file_location(name,path)
    module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
    return module


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--construction',type=Path,required=True)
    args=parser.parse_args()
    construction=args.construction.resolve()
    package=construction/'fresh-extracted'
    receipts=construction/'qualification';receipts.mkdir(exist_ok=False)
    pack=load_module('stability008_package',HERE/'package_windows.py')
    reader=load_module('stability008_reader',HERE/'read_campaign.py')
    manifest=pack.verify_tree(package)
    report={'schema':'cybersand008.windows-portable-qualification.v1','status':'FAIL',
            'source':manifest['source_commit'],'tree':manifest['source_tree'],
            'native':manifest['runtime']['native'],'processes':[],'campaigns':[],
            'physical_acceptance':False,'merge_authorized':False,
            'scope':'Fresh extracted delivered bytes, PowerShell5.1, hosted Windows functional qualification'}
    errors=[]
    def save(): pack.write(receipts/'PORTABLE-QUALIFICATION.json',report)
    def run(name,command,expected=0,input_text=None,timeout=1800):
        start=time.monotonic()
        try:
            result=subprocess.run(command,cwd=package,input=input_text,text=True,capture_output=True,
                                  timeout=timeout,encoding='utf-8',errors='replace')
            record={'name':name,'command':command,'returncode':result.returncode,'timed_out':False,
                    'elapsed_seconds':time.monotonic()-start,'expected_exit':expected}
            (receipts/(name+'.stdout.log')).write_text(result.stdout,encoding='utf-8')
            (receipts/(name+'.stderr.log')).write_text(result.stderr,encoding='utf-8')
            if result.returncode!=expected: errors.append(name+': unexpected exit '+str(result.returncode))
        except subprocess.TimeoutExpired as error:
            record={'name':name,'command':command,'returncode':None,'timed_out':True,
                    'elapsed_seconds':time.monotonic()-start,'expected_exit':expected}
            errors.append(name+': timeout')
            for stream in ('stdout','stderr'):
                content=getattr(error,stream) or b''
                if isinstance(content,bytes): content=content.decode('utf-8','replace')
                (receipts/(name+'.'+stream+'.log')).write_text(content,encoding='utf-8')
        report['processes'].append(record);save()
        return record
    ps=['powershell.exe','-NoLogo','-NoProfile','-ExecutionPolicy','Bypass','-File',str(package/'Launch.ps1')]
    try:
        version=run('powershell-version',['powershell.exe','-NoProfile','-Command','$PSVersionTable.PSVersion.ToString()'])
        actual=(receipts/'powershell-version.stdout.log').read_text().strip()
        pack.require(actual.startswith('5.1.'),'Qualification requires Windows PowerShell5.1, found '+actual)
        run('initial-003VERIFY',['cmd.exe','/d','/c','003VERIFY.bat'],timeout=120)
        for profile,capacity in [('candidate',2048),('literal',2048),('capacity-c1024',1024)]:
            ready=package/'logs/ordinary-play-ready.json'
            if ready.exists(): ready.unlink()
            run('ordinary-'+profile,['cmd.exe','/d','/c','000PLAY.bat','-Profile',profile,'-Smoke'],timeout=600)
            pack.require(ready.is_file(),'Ordinary readiness receipt absent: '+profile)
            observed=json.loads(ready.read_text(encoding='utf-8-sig'))
            pack.write(receipts/('ordinary-'+profile+'.ready.json'),observed)
            pack.require(observed.get('source')==manifest['source_commit'],'Ordinary launch source differs')
            pack.require(observed.get('workbench_installed') is True and observed.get('first_requested_world_drawn') is True,
                         'Ordinary Workbench not fully installed/drawn')
            options=observed.get('native_water_options',{})
            pack.require(options.get('pressure_gas_compartment_capacity')==capacity,'Actual ordinary native capacity differs: '+profile)
            pack.require(options.get('pressure_gas_cadence')==1,'Ordinary exact gas cadence differs')
            pack.require(observed.get('rendering_driver')=='opengl3_angle' and observed.get('video_adapter'),
                         'Ordinary rendered Windows adapter missing')
        # Actual numeric selection under PS5 exercises flat profile decoding and
        # mutable settings persistence without editing the packaged profiles.
        run('configure-profile',ps+['-SelectProfile','-Smoke'],input_text='1\n',timeout=600)
        selection=json.loads((package/'user-data/selection.json').read_text(encoding='utf-8-sig'))
        pack.require(selection.get('profile')=='candidate','Numeric configuration menu did not select candidate')
        campaigns=[('ordinary',['-Fixture','ordinary','-Seconds','5','-Workers','6'],set(),set()),
                   ('water-c2048',['-Fixture','water','-Seconds','15','-MinimumTicks','180','-Workers','6'],set(),set()),
                   ('capacity-control',['-Fixture','capacity','-Seconds','15','-MinimumTicks','120','-Workers','6'],{'capacity-control'},set()),
                   ('runner-control',['-Fixture','controlled-failure,empty','-Seconds','5','-Workers','1'],set(),{'controlled-failure'})]
        for name,arguments,native_failures,application_failures in campaigns:
            before=set((package/'results').iterdir()) if (package/'results').exists() else set()
            run('benchmark-'+name,ps+['-Benchmark','-Profile','candidate',*arguments],
                expected=1 if native_failures or application_failures else 0,timeout=1800)
            after=set((package/'results').iterdir()) if (package/'results').exists() else set()
            fresh=after-before
            if len(fresh)!=1:
                errors.append(name+': campaign directory absent or ambiguous');continue
            campaign=fresh.pop()
            try:
                verified=reader.validate(campaign,manifest,native_failures,application_failures)
            except Exception as error:
                verified={'evidence_qualified':False,'campaign_pass':False,'errors':[str(error)]}
            pack.write(receipts/('campaign-'+name+'.json'),verified)
            report['campaigns'].append({'name':name,'directory':str(campaign.relative_to(construction)),
                'evidence_qualified':verified['evidence_qualified'],'campaign_pass':verified['campaign_pass'],
                'errors':verified.get('errors',[])})
            if not verified['evidence_qualified']: errors.append(name+': independent reader rejected evidence')
            save()
        run('final-003VERIFY',['cmd.exe','/d','/c','003VERIFY.bat'],timeout=120)
        pack.verify_tree(package)
        report['immutable_package_unchanged']=True
    except Exception as error:
        errors.append(type(error).__name__+': '+str(error))
    report['errors']=errors
    report['status']='PASS' if not errors else 'FAIL'
    save()
    pack.write(construction/'product/PORTABLE-QUALIFICATION.json',report)
    print(json.dumps({k:report[k] for k in ('status','source','errors','campaigns')}),flush=True)
    return int(bool(errors))


if __name__=='__main__': raise SystemExit(main())
