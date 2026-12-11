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
import urllib.request
import urllib.parse
import zipfile

import package_portable as package
import read_gameplay

MAIN = '05e8049054bc3b7ef8c87a809ffd1c57fcba972e'
B = 'cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f'
FIXED_SOURCES = {'accepted-main':MAIN,'published-B':B,
                 'donor-006a':'7b787afcce87a8c0570496ccb218a2238affdd0e',
                 'donor-006b':'940f9b4e5731da2df3831e94fc73f01db6d38406',
                 'donor-006c':'97ade22179d0e3bfbed51e735a467394b6e61ba2'}
FIXTURES = {'empty','settled','water','sandwater','ocean','catalogue','camera','editing','reopen','botanical','mechanical'}

# Exact original producer/carrier members. Their bytes also match the selected
# Git LFS pointer and the unchanged original runtime provenance in make_package.
ORIGINAL_RUNTIME_ARTIFACTS = {
    'a3a14a88a5f7f2944ea420a9022d52f726463d49bd09da8df8bdf869f86e0815':
        (15904456923,'64b47ac37dcac298651d58f9aa875f73e721826386d207d33eabfb9fc23f85e4','cybersand_native.windows.x86_64.dll',47453418374),
    'de886329ced1d4728801e4c025f9f70e869a610158820ffcbf9a36e752ce4b26':
        (16206755690,'faedbcf78468eb5536a10baf5fadd440f276d0ccd8e04fcdd457ff268ae0a08c','cybersand_native.windows.x86_64.dll',48140979426),
    '8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22':
        (15663767459,'de304b4f61a867a274517311053a4ba03402eac39166a74067a7fb99fc9188d3','backend/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll',46987534903),
    '6da5e8c4f88783073dbeb3e0526b4434dc0183c056960e2c679ade03c68d484d':
        (14951152494,'fbb8b5b1e3317e6b40dc75518167d60e96e55b2b8d7ea9308a425c8d69edc230','godot/tools/gentek_reciprocal.exe',45445188802),
    '1bff45147960e6b479e30978a975c3fb8eb8f4e6acb376223a3a7ba2b04a9440':
        (15855022885,'8b510882c0a18a1bf89d661811647e3f98f78bf732a39da5b2876ad15f879399','payload/gentek_reciprocal.exe',47361202591),
    'b54e54bd1a03ae9094b788bf869212b5405b4a04793792d5a7cd81632cb10dd7':
        (14412475788,'1ffef851b8d1e3e8677d9a163589f35724fc5cb7a06c70ad8dfe180970014243','CyberSand-Waterwall-Windows-6b48184b8c8f.zip',44268470403),
}
NESTED_RUNTIME_MEMBERS = {
    'b54e54bd1a03ae9094b788bf869212b5405b4a04793792d5a7cd81632cb10dd7':
        ('50895acd5cb1dc0e1e3a681a1c54e71109db831d985cb68fa7b4344f38e7f97d',
         'godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll')
}


def run(command, cwd, log, timeout):
    began = time.monotonic()
    expired = False
    with log.open('xb') as stream:
        child_environment = {key:value for key,value in os.environ.items() if key not in ('GITHUB_TOKEN','GH_TOKEN')}
        # PowerShell 7's inherited module path can prevent Windows PowerShell 5
        # from loading its own Utility module. Reset only this child boundary.
        native_powershell = str(command[0]).replace('\\','/').rsplit('/',1)[-1].lower() == 'powershell.exe'
        if native_powershell:
            child_environment = {key:value for key,value in child_environment.items() if key.lower() != 'psmodulepath'}
        process = subprocess.Popen(command, cwd=cwd, stdout=stream, stderr=subprocess.STDOUT,
                                   env=child_environment,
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
           'native_powershell_module_path_reset':native_powershell,
           'seconds':time.monotonic()-began,'log':str(log),'log_sha256':package.sha(log)}
    package.write_json(log.with_suffix('.process.json'),row)
    if expired or process.returncode:
        raise RuntimeError('Owned command failed; retain '+str(log))
    return row


class SafeRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        redirected = super().redirect_request(req,fp,code,msg,headers,newurl)
        if redirected is not None and urllib.parse.urlsplit(req.full_url).netloc != urllib.parse.urlsplit(newurl).netloc:
            redirected.remove_header('Authorization')
        return redirected


def original_runtime(repo, source, path, output):
    pointer = package.POINTER.fullmatch(package.git(repo,'show',source+':'+path))
    if pointer is None: raise ValueError('Expected original committed runtime pointer')
    digest, size = pointer[1].decode(), int(pointer[2])
    destination = output/'original-runtime-objects'/digest/Path(path).name
    if destination.exists():
        if destination.stat().st_size!=size or package.sha(destination)!=digest:
            raise ValueError('Previously acquired original runtime changed')
        return destination
    destination.parent.mkdir(parents=True)
    if digest in ORIGINAL_RUNTIME_ARTIFACTS:
        artifact, archive_sha, member, producer_run = ORIGINAL_RUNTIME_ARTIFACTS[digest]
        archive_path = output/('original-producer-'+str(artifact)+'.zip')
        if not archive_path.exists():
            token = os.environ.get('GITHUB_TOKEN','')
            if not token: raise ValueError('Read-only Actions artifact credential unavailable')
            url = 'https://api.github.com/repos/techrote/cybersand/actions/artifacts/'+str(artifact)+'/zip'
            req = urllib.request.Request(url,headers={'Authorization':'Bearer '+token,'Accept':'application/vnd.github+json','User-Agent':'cybersand007-exact-runtime-reader'})
            with urllib.request.build_opener(SafeRedirect).open(req,timeout=120) as response, archive_path.open('xb') as stream:
                shutil.copyfileobj(response,stream)
        if package.sha(archive_path)!=archive_sha: raise ValueError('Original producer archive bytes changed')
        custody={'route':'exact-original-producer-artifact','artifact':artifact,'producer_run':producer_run,
                 'archive_sha256':archive_sha,'member':member}
        with zipfile.ZipFile(archive_path) as archive:
            if archive.namelist().count(member)!=1: raise ValueError('Original producer member unavailable or duplicated')
            if digest in NESTED_RUNTIME_MEMBERS:
                inner_sha, runtime_member = NESTED_RUNTIME_MEMBERS[digest]
                inner_path=output/('original-carrier-'+str(artifact)+'.zip')
                if not inner_path.exists():
                    with archive.open(member) as stream, inner_path.open('xb') as target:
                        shutil.copyfileobj(stream,target)
                if package.sha(inner_path)!=inner_sha:raise ValueError('Original portable carrier bytes changed')
                with zipfile.ZipFile(inner_path) as inner:
                    if inner.namelist().count(runtime_member)!=1:raise ValueError('Original carrier runtime member unavailable or duplicated')
                    data=inner.read(runtime_member)
                custody.update(route='exact-preserved-portable-carrier',carrier_run=custody.pop('producer_run'),
                               inner_archive_sha256=inner_sha,runtime_member=runtime_member,
                               scope='Transport only; unchanged accepted-main provenance retains original Rapier compiled source')
            else:data=archive.read(member)
        import hashlib
        if len(data)!=size or hashlib.sha256(data).hexdigest()!=digest: raise ValueError('Original producer runtime differs from selected Git pointer')
        destination.write_bytes(data)
    else:
        raise ValueError('No authenticated original producer/carrier is registered for this runtime')
    package.write_json(destination.parent/'acquisition.json',{'sha256':digest,'bytes':size,**custody})
    return destination


def validate_ready(ready, source):
    # The original Main receipt has no `ok` member. Its producer emits only
    # after the real mounted-world/publication/physics readiness predicates.
    if ready.get('source') != source or ready.get('workbench_installed') is not True:
        raise ValueError('Extracted ordinary-play source or mounted Workbench differs')
    for name in ('world_generation','uploaded_revision','snapshot_serial','native_tick','authored_actor_count'):
        if type(ready.get(name)) is not int or ready[name] < 0:
            raise ValueError('Invalid ordinary-play completed publication: '+name)
    if ready.get('pending_hard_chunks') != 0 or ready.get('physics_required') is not (ready['authored_actor_count'] > 0):
        raise ValueError('Ordinary-play physical installation is incomplete')
    if ready['physics_required'] and ready.get('rapier_initialized') is not True:
        raise ValueError('Required ordinary-play Rapier owner is unavailable')
    if ready.get('material_publication',{}).get('driver') != 'opengl3_angle':
        raise ValueError('Ordinary-play application did not use the requested ANGLE driver')


def request(path):
    data = json.loads(path.read_text(encoding='utf-8-sig'))
    if data.get('schema') != 'cybersand.performance-purge007.request.v1' or data.get('merge_authorized') is not False:
        raise ValueError('Request identity or HOLD disposition changed')
    arms = data.get('arms',[])
    names = set()
    if not 1 <= len(arms) <= 8:
        raise ValueError('Bounded campaign requires one to eight exact arms')
    for arm in arms:
        name, source = arm['name'], arm['source']
        selected_head = name == 'selected-007' and source == 'workflow_head'
        if name not in (*FIXED_SOURCES,'selected-007','selective-union','combined-007') or name in names or (not selected_head and not re.fullmatch('[0-9a-f]{40}',source)):
            raise ValueError('Invalid arm/source identity')
        if name in FIXED_SOURCES and source != FIXED_SOURCES[name]:
            raise ValueError('Historical comparison reference changed')
        names.add(name)
        profiles = arm.get('profiles',[])
        if len(profiles) > 12 or any(not re.fullmatch('[a-z0-9-]+',p['name']) for p in profiles):
            raise ValueError('Invalid optional profile inventory')
        if arm.get('native_overlay') not in (None,'006b02ee'):
            raise ValueError('Unknown native runtime overlay')
        environments = [arm.get('literal_environment',{})]+[p['environment'] for p in profiles]
        if any('CYBERSAND_NATIVE_OWNER_POLICY' in env for env in environments) and arm.get('native_overlay') != '006b02ee':
            raise ValueError('Owner-priority profiles require the genuine 006B native producer')
    fixtures = data.get('fixtures',[])
    if not fixtures or len(set(fixtures)) != len(fixtures) or not set(fixtures) <= FIXTURES:
        raise ValueError('Invalid fixture inventory')
    if type(data.get('seconds')) is not int or not 5 <= data['seconds'] <= 60:
        raise ValueError('Hosted supplemental duration must be 5..60 seconds')
    if not set(data.get('views',['source-default'])) <= {'source-default','overview'}:
        raise ValueError('Invalid view inventory')
    count = sum(len(a.get('benchmark_profiles',[a.get('default_profile','literal')])) for a in arms)*len(fixtures)*len(data.get('views',['source-default']))
    if count > 48:
        raise ValueError('Select focused hosted cases; the physical kit contains the broader campaign')
    return data


def cadence_runtime(repo, output):
    import native_overlay
    cached = output/'006b-original-producer'
    if (output/'006b-acquisition.json').exists():
        for name,digest in {**native_overlay.FILES,'cybersand_native.windows.x86_64.dll':native_overlay.DLL}.items():
            if not (cached/name).is_file() or package.sha(cached/name)!=digest:
                raise ValueError('Previously acquired original 006B producer bytes changed')
        return cached/'cybersand_native.windows.x86_64.dll'
    if subprocess.run(['git','-C',str(repo),'cat-file','-e',native_overlay.SOURCE+'^{commit}'],capture_output=True).returncode:
        run(['git','fetch','--depth=1','origin',native_overlay.SOURCE],repo,output/'006b-compiled-source.log',300)
    token = os.environ.get('GITHUB_TOKEN','')
    if not token: raise ValueError('Read-only Actions artifact credential unavailable')
    url = 'https://api.github.com/repos/techrote/cybersand/actions/artifacts/16425640956/zip'
    req = urllib.request.Request(url,headers={'Authorization':'Bearer '+token,'Accept':'application/vnd.github+json','User-Agent':'cybersand007-exact-runtime-reader'})
    archive_path = output/'006b-original-producer.zip'
    with urllib.request.build_opener(SafeRedirect).open(req,timeout=180) as response, archive_path.open('xb') as stream:
        shutil.copyfileobj(response,stream)
    with zipfile.ZipFile(archive_path) as archive:
        required = {**native_overlay.FILES,'cybersand_native.windows.x86_64.dll':native_overlay.DLL}
        target = output/'006b-original-producer'
        target.mkdir()
        for name,digest in required.items():
            found=[entry for entry in archive.namelist() if Path(entry).name==name]
            if len(found)!=1:raise ValueError('Original 006B artifact member unavailable or ambiguous')
            data=archive.read(found[0])
            import hashlib
            if hashlib.sha256(data).hexdigest()!=digest:raise ValueError('Original 006B producer bytes differ')
            (target/name).write_bytes(data)
    package.write_json(output/'006b-acquisition.json',{'producer_run':48586115226,'artifact':16425640956,
                       'compiled_source':native_overlay.SOURCE,'archive_sha256':package.sha(archive_path),
                       'authenticated_member_hashes':required})
    return target/'cybersand_native.windows.x86_64.dll'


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
        for arm in config['arms']:
            name, source = arm['name'],arm['source']
            base = args.output/'receipts'/name
            base.mkdir()
            arm_result = {'name':name,'source':source,'ok':False,'cases':[]}
            receipt['arms'].append(arm_result)
            try:
                if subprocess.run(['git','-C',str(args.repo),'cat-file','-e',source+'^{commit}'],capture_output=True).returncode:
                    run(['git','fetch','--depth=1','origin',source],args.repo,args.output/'acquisition'/(name+'-source.log'),300)
                overlay = arm.get('native_overlay')
                paths = [package.RAPIER,package.CLI] if overlay else [package.NATIVE,package.RAPIER,package.CLI]
                binaries = [cadence_runtime(args.repo,args.output/'acquisition')] if overlay else []
                for path in paths:
                    binaries.append(original_runtime(args.repo,source,path,args.output/'acquisition'))
                profiles = base/'profiles.json'
                spec = {'profiles':[{'name':'literal','description':'Literal reference paths', 'environment':arm.get('literal_environment',{})}]+arm.get('profiles',[]), 'default_profile':arm.get('default_profile','literal')}
                package.write_json(profiles,spec)
                staged = args.output/'staged'/name
                archive = args.output/'packages'/('CYBERSAND-007-'+name+'-Windows.zip')
                manifest = package.make_package(argparse.Namespace(repo=args.repo,source=source,arm=name,
                    native=binaries[0],native_overlay=overlay,rapier=binaries[1],cli=binaries[2],engine_package=args.engine_archive,
                    engine_notices=args.dependencies/'notices',vc_runtime=args.dependencies/'vc',
                    hydrate_root=[],profiles=profiles,output=staged,zip=archive))
                arm_result['archive'] = {'file':archive.name,'sha256':package.sha(archive),'bytes':archive.stat().st_size}
                extracted = args.output/'extracted'/name
                with zipfile.ZipFile(archive) as stream: stream.extractall(extracted)
                prefix = [powershell,'-NoLogo','-NoProfile','-ExecutionPolicy','Bypass','-File',str(extracted/'Launch.ps1')]
                arm_result['verify'] = run(prefix+['-VerifyOnly'],extracted,base/'verify.log',90)
                arm_result['ordinary_play'] = run(prefix+['-Smoke'],extracted,base/'ordinary-play.log',300)
                ready = json.loads((extracted/'logs/ordinary-play-ready.json').read_text(encoding='utf-8-sig'))
                validate_ready(ready,source)
                arm_result['ordinary_ready'] = ready
                for profile in arm.get('benchmark_profiles',[arm.get('default_profile','literal')]):
                    for view in config.get('views',['source-default']):
                        for fixture in config['fixtures']:
                            label = profile+'-'+view+'-'+fixture
                            item = {'fixture':fixture,'profile':profile,'view':view,'ok':False}
                            arm_result['cases'].append(item)
                            try:
                                item['process'] = run(prefix+['-Benchmark','-Profile',profile,'-View',view,'-Fixture',fixture,'-Seconds',str(config['seconds']),'-Repetitions','1','-Workers','1'],
                                                      extracted,base/(label+'.log'),600)
                                populations = sorted((extracted/'results').glob('*-'+profile+'-'+view+'-w1/01-'+fixture+'/gameplay.json'))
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
