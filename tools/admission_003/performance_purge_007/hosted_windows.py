#!/usr/bin/env python3
"""Build exact comparison arms, then run their extracted ordinary Windows apps.

One GitHub-hosted Windows machine executes every requested arm sequentially.
This supplemental campaign has no physical GPU or original gate acceptance.
"""
from __future__ import annotations
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import time
import zipfile

import package_portable as package
import read_gameplay

MAIN = '05e8049054bc3b7ef8c87a809ffd1c57fcba972e'
B = 'cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f'
FIXTURES = {'empty','settled','water','sandwater','ocean','catalogue','camera','editing','reopen','botanical','mechanical'}


def run(command, cwd, log, timeout):
    began = time.monotonic()
    expired = False
    with log.open('xb') as stream:
        process = subprocess.Popen(command, cwd=cwd, stdout=stream, stderr=subprocess.STDOUT,
                                   creationflags=subprocess.CREATE_NEW_PROCESS_GROUP if sys.platform == 'win32' else 0)
        try:
            process.wait(timeout=timeout)
        except subprocess.TimeoutExpired:
            expired = True
            if sys.platform == 'win32':
                subprocess.run(['taskkill','/PID',str(process.pid),'/T','/F'], stdout=stream, stderr=stream, timeout=15)
            else:
                process.kill()
            process.wait(timeout=15)
    row = {'command':command,'returncode':process.returncode,'timed_out':expired,
           'seconds':time.monotonic()-began,'log':str(log),'log_sha256':package.sha(log)}
    package.write_json(log.with_suffix('.process.json'),row)
    if expired or process.returncode:
        raise RuntimeError('Owned command failed; retain '+str(log))
    return row


def request(path):
    data = json.loads(path.read_text(encoding='utf-8-sig'))
    if data.get('schema') != 'cybersand.performance-purge007.request.v1' or data.get('merge_authorized') is not False:
        raise ValueError('Request identity or HOLD disposition changed')
    arms = data.get('arms',[])
    names = set()
    if not 1 <= len(arms) <= 3:
        raise ValueError('Bounded campaign requires one to three exact arms')
    for arm in arms:
        name, source = arm['name'], arm['source']
        selected_head = name == 'selected-007' and source == 'workflow_head'
        if name not in ('accepted-main','published-B','selected-007') or name in names or (not selected_head and not re.fullmatch('[0-9a-f]{40}',source)):
            raise ValueError('Invalid arm/source identity')
        if name == 'accepted-main' and source != MAIN or name == 'published-B' and source != B:
            raise ValueError('Historical comparison reference changed')
        names.add(name)
        profiles = arm.get('profiles',[])
        if len(profiles) > 6 or any(not re.fullmatch('[a-z0-9-]+',p['name']) for p in profiles):
            raise ValueError('Invalid optional profile inventory')
    fixtures = data.get('fixtures',[])
    if not fixtures or len(set(fixtures)) != len(fixtures) or not set(fixtures) <= FIXTURES:
        raise ValueError('Invalid fixture inventory')
    if type(data.get('seconds')) is not int or not 5 <= data['seconds'] <= 60:
        raise ValueError('Hosted supplemental duration must be 5..60 seconds')
    if not set(data.get('views',['source-default'])) <= {'source-default','overview'}:
        raise ValueError('Invalid view inventory')
    return data


def capture(args):
    if sys.platform != 'win32':
        raise RuntimeError('Actual extracted application execution requires Windows')
    config = request(args.request)
    tooling_source = package.git(args.repo,'rev-parse','HEAD').decode().strip()
    for arm in config['arms']:
        if arm['source'] == 'workflow_head':
            arm['source'] = tooling_source
    if args.output.exists():
        raise ValueError('Preserve prior campaign evidence: output must be new')
    args.output.mkdir(parents=True)
    for name in ('packages','receipts','extracted','staged','acquisition'):
        (args.output/name).mkdir()
    shutil.copyfile(args.request,args.output/'request.json')
    package.write_json(args.output/'resolved-request.json',config)
    receipt = {'schema':'cybersand.performance-purge007.windows-execution.v1','same_host':True,
               'tooling_source':tooling_source,
               'physical_acceptance':False,'original_gate_acceptance':False,'merge_authorized':False,'arms':[],'ok':False}
    powershell = shutil.which('powershell.exe')
    if not powershell:
        raise RuntimeError('Windows PowerShell unavailable')
    try:
        run(['git','lfs','install','--local'],args.repo,args.output/'acquisition/lfs-setup.log',90)
        for arm in config['arms']:
            name, source = arm['name'],arm['source']
            base = args.output/'receipts'/name
            base.mkdir()
            arm_result = {'name':name,'source':source,'ok':False,'cases':[]}
            receipt['arms'].append(arm_result)
            try:
                if subprocess.run(['git','-C',str(args.repo),'cat-file','-e',source+'^{commit}'],capture_output=True).returncode:
                    run(['git','fetch','--depth=1','origin',source],args.repo,args.output/'acquisition'/(name+'-source.log'),300)
                paths = [package.NATIVE,package.RAPIER,package.CLI]
                run(['git','lfs','fetch','origin',source,'--include='+','.join(paths),'--exclude='],args.repo,
                    args.output/'acquisition'/(name+'-runtime.log'),300)
                gitdir = Path(package.git(args.repo,'rev-parse','--git-common-dir').decode().strip())
                if not gitdir.is_absolute(): gitdir = args.repo/gitdir
                binaries = []
                for path in paths:
                    pointer = package.POINTER.fullmatch(package.git(args.repo,'show',source+':'+path))
                    if pointer is None: raise ValueError('Expected original committed runtime pointer')
                    digest = pointer[1].decode()
                    binaries.append(gitdir/'lfs/objects'/digest[:2]/digest[2:4]/digest)
                profiles = base/'profiles.json'
                spec = {'profiles':[{'name':'literal','description':'Literal reference paths', 'environment':arm.get('literal_environment',{})}]+arm.get('profiles',[]), 'default_profile':arm.get('default_profile','literal')}
                package.write_json(profiles,spec)
                staged = args.output/'staged'/name
                archive = args.output/'packages'/('CYBERSAND-007-'+name+'-Windows.zip')
                manifest = package.make_package(argparse.Namespace(repo=args.repo,source=source,arm=name,
                    native=binaries[0],rapier=binaries[1],cli=binaries[2],engine_package=args.engine_archive,
                    engine_notices=args.dependencies/'notices',vc_runtime=args.dependencies/'vc',
                    hydrate_root=[],profiles=profiles,output=staged,zip=archive))
                arm_result['archive'] = {'file':archive.name,'sha256':package.sha(archive),'bytes':archive.stat().st_size}
                extracted = args.output/'extracted'/name
                with zipfile.ZipFile(archive) as stream: stream.extractall(extracted)
                prefix = [powershell,'-NoLogo','-NoProfile','-ExecutionPolicy','Bypass','-File',str(extracted/'Launch.ps1')]
                arm_result['verify'] = run(prefix+['-VerifyOnly'],extracted,base/'verify.log',90)
                arm_result['ordinary_play'] = run(prefix+['-Smoke'],extracted,base/'ordinary-play.log',300)
                ready = json.loads((extracted/'logs/ordinary-play-ready.json').read_text(encoding='utf-8-sig'))
                if ready.get('ok') is not True or ready.get('source') != source or not ready.get('workbench_installed'):
                    raise ValueError('Extracted ordinary-play readiness differs')
                arm_result['ordinary_ready'] = ready
                for profile in arm.get('benchmark_profiles',[arm.get('default_profile','literal')]):
                    for view in config.get('views',['source-default']):
                        for fixture in config['fixtures']:
                            label = profile+'-'+view+'-'+fixture
                            item = {'fixture':fixture,'profile':profile,'view':view,'ok':False}
                            arm_result['cases'].append(item)
                            try:
                                item['process'] = run(prefix+['-Benchmark','-Profile',profile,'-View',view,'-Fixture',fixture,'-Seconds',str(config['seconds']),'-Repetitions','1'],
                                                      extracted,base/(label+'.log'),600)
                                populations = sorted((extracted/'results').glob('*-'+profile+'-'+view+'/01-'+fixture+'/gameplay.json'))
                                if len(populations)!=1: raise ValueError('Expected exactly one original complete population')
                                data = json.loads(populations[0].read_text(encoding='utf-8-sig'))
                                item['summary'] = read_gameplay.reduce(data,manifest)
                                if item['summary']['status'] != 'observed': raise ValueError('Required common source case unavailable')
                                item['ok'] = True
                            except Exception as error:
                                item['error'] = type(error).__name__+': '+str(error)
                            finally:
                                package.write_json(base/(label+'.receipt.json'),item)
                arm_result['ok'] = all(item['ok'] for item in arm_result['cases'])
            except Exception as error:
                arm_result['error'] = type(error).__name__+': '+str(error)
            finally:
                extracted = args.output/'extracted'/name
                if extracted.exists():
                    for folder in ('logs','results'):
                        if (extracted/folder).exists(): shutil.copytree(extracted/folder,base/folder)
                package.write_json(base/'arm.json',arm_result)
                package.write_json(args.output/'windows-execution.json',receipt)
        receipt['ok'] = all(arm['ok'] for arm in receipt['arms'])
    finally:
        package.write_json(args.output/'windows-execution.json',receipt)
    return 0 if receipt['ok'] else 1


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--repo',type=Path,required=True)
    parser.add_argument('--request',type=Path,required=True)
    parser.add_argument('--engine-archive',type=Path,required=True)
    parser.add_argument('--dependencies',type=Path,required=True)
    parser.add_argument('--output',type=Path,required=True)
    args=parser.parse_args()
    for key in ('repo','request','engine_archive','dependencies','output'): setattr(args,key,getattr(args,key).resolve())
    return capture(args)


if __name__=='__main__': raise SystemExit(main())
