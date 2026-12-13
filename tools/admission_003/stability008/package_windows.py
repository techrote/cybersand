#!/usr/bin/env python3
"""Build mission008 from exact Git source and authenticated existing runtime bytes.

Preserves the prior sealed package and its genuine native producer identities.
No runtime is rebuilt or relabelled. Original native identity/custody guards run
against the selected application before a new package can be written.
"""
from __future__ import annotations
import argparse
import hashlib
import importlib.util
import io
import json
import os
from pathlib import Path, PurePosixPath
import shutil
import stat
import subprocess
import sys
import tarfile
import urllib.request
import zipfile

HERE = Path(__file__).resolve().parent
CARRIER = {"artifact":16485129541,"bytes":110194133,
           "sha256":"92cd61502f48f5f6cb189823044c70830b3963061b276cf5e30660de20b0fd27"}
INNER = {"file":"CYBERSAND-007-WaterLab-Candidate-002-Windows.zip","bytes":110193923,
         "sha256":"1f0d00d371152073fe69546a200044cb9ec68605de9195b06cb58cc89d89a68c"}
CARRIER_MANIFEST = "367f7393c195198e844890ee3df15c22468a6668f64aacc0f8dd203ba7f15340"
COMPILED = "7e7eb82e0294cef0bb77d38a621ee171d1de5427"
NATIVE_HASH = "275aaca6e86d6db783e089e7cc3dd9030db19fa52a0fe38aa4f6834b668ce94e"
NATIVE = "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"
NATIVE_MANIFEST = "godot/addons/cybersand_native/runtime-provenance.json"
BOOTSTRAP = {"godot/.godot/.gdignore","godot/.godot/extension_list.cfg","godot/.godot/global_script_class_cache.cfg"}


def sha(path):
    with Path(path).open('rb') as stream:
        return hashlib.file_digest(stream,'sha256').hexdigest()


def require(value,message):
    if not value: raise ValueError(message)


def write(path,value):
    Path(path).parent.mkdir(parents=True,exist_ok=True)
    Path(path).write_text(json.dumps(value,indent=2,sort_keys=True,allow_nan=False)+'\n',encoding='utf-8')


def git(repo,*args):
    return subprocess.check_output(['git','-C',str(repo),*args],env={**os.environ,'GIT_LFS_SKIP_SMUDGE':'1'},timeout=240)


def safe_members(archive):
    seen=set()
    for member in archive.infolist():
        path=PurePosixPath(member.filename)
        require(not path.is_absolute() and '..' not in path.parts and '\\' not in member.filename
                and ':' not in member.filename and not stat.S_ISLNK(member.external_attr>>16),'Unsafe ZIP member')
        folded=member.filename.casefold()
        require(folded not in seen,'Duplicate ZIP member')
        seen.add(folded)
        yield member


def extract(archive,target):
    with zipfile.ZipFile(archive) as z:
        for member in safe_members(z):
            path=target/member.filename
            if member.is_dir(): path.mkdir(parents=True,exist_ok=True)
            else:
                path.parent.mkdir(parents=True,exist_ok=True)
                with z.open(member) as src,path.open('xb') as dst: shutil.copyfileobj(src,dst)
        require(z.testzip() is None,'ZIP CRC failed')


class SafeRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self,req,fp,code,msg,headers,newurl):
        target=super().redirect_request(req,fp,code,msg,headers,newurl)
        if target is not None:
            target.remove_header('Authorization')
        return target


def fetch_carrier(path):
    token=os.environ.get('GITHUB_TOKEN','')
    require(token,'Read-only workflow artifact credential unavailable')
    request=urllib.request.Request('https://api.github.com/repos/techrote/cybersand/actions/artifacts/'+str(CARRIER['artifact'])+'/zip',
        headers={'Authorization':'Bearer '+token,'Accept':'application/vnd.github+json','User-Agent':'cybersand-stability008'})
    with urllib.request.build_opener(SafeRedirect).open(request,timeout=180) as source,path.open('xb') as dest:
        shutil.copyfileobj(source,dest)


def verify_tree(root):
    manifest_path=root/'PACKAGE.json'
    manifest=json.loads(manifest_path.read_text(encoding='utf-8-sig'))
    require(sha(manifest_path)==(root/'PACKAGE.sha256').read_text().strip(),'Manifest identity mismatch')
    for name,digest in manifest['files_sha256'].items():
        path=root/name
        require(path.is_file() and sha(path)==digest,'Immutable packaged file mismatch: '+name)
    return manifest


def build(repo,output,carrier_archive=None):
    repo=repo.resolve();output=output.resolve()
    require(not output.exists(),'Preserve previous products; choose a fresh output')
    output.mkdir(parents=True)
    receipts=output/'receipts';receipts.mkdir()
    source=git(repo,'rev-parse','HEAD').decode().strip()
    tree=git(repo,'rev-parse','HEAD^{tree}').decode().strip()
    report={'schema':'cybersand008.portable-construction.v1','status':'FAIL','source':source,'tree':tree,
            'native_compiled_source':COMPILED,'native_sha256':NATIVE_HASH,'new_native_build':False,
            'windows_execution':False,'physical_acceptance':False,'merge_authorized':False}
    try:
        outer=output/'carrier-artifact.zip'
        if carrier_archive: shutil.copyfile(carrier_archive,outer)
        else: fetch_carrier(outer)
        require(outer.stat().st_size==CARRIER['bytes'] and sha(outer)==CARRIER['sha256'],'Original carrier artifact differs')
        wrapper=output/'wrapper';extract(outer,wrapper)
        require([p.name for p in wrapper.iterdir()]==[INNER['file']],'Original carrier member differs')
        inner=wrapper/INNER['file']
        require(inner.stat().st_size==INNER['bytes'] and sha(inner)==INNER['sha256'],'Original inner package differs')
        carrier=output/'carrier';extract(inner,carrier)
        previous=verify_tree(carrier)
        require(sha(carrier/'PACKAGE.json')==CARRIER_MANIFEST,'Original package manifest differs')
        require(previous['source_commit']=='311da0ce40a1f18a0913cead9e554f1f259e0502' and
                previous['runtime']['native']['original_compiled_source']==COMPILED and
                sha(carrier/NATIVE)==NATIVE_HASH,'Original application/native identity differs')
        # Fetch the actual native producer commit; guards inspect the current tree,
        # not only the inventory of an older runtime record.
        if subprocess.run(['git','-C',str(repo),'cat-file','-e',COMPILED+'^{commit}'],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL).returncode:
            subprocess.run(['git','-C',str(repo),'fetch','--no-tags','--depth=1','origin',COMPILED],check=True,timeout=240)
        producer=carrier/'provenance/native-runtime-producer'
        guard_results={}
        for script,args,name in [
            ('tools/rapier_production/native_runtime.py',['--manifest',str(producer/'native-candidate.json'),'--platform','windows'],'native-runtime'),
            ('tools/cumulative_runtime_preflight/custody.py',['verify','--record',str(producer/'native-input-custody.json'),
             '--manifest',str(producer/'native-candidate.json'),'--platform','windows'],'native-custody')]:
            require(git(repo,'show',source+':'+script)==git(repo,'show',COMPILED+':'+script),'Original native guard changed: '+script)
            run=subprocess.run([sys.executable,str(repo/script),*args],cwd=repo,capture_output=True,timeout=300)
            (receipts/(name+'.stdout.log')).write_bytes(run.stdout)
            (receipts/(name+'.stderr.log')).write_bytes(run.stderr)
            require(run.returncode==0,'Original native source guard failed: '+name)
            guard_results[name]=json.loads(run.stdout)
        require(guard_results['native-custody']['ok'] and guard_results['native-custody']['inputs']==163
                and guard_results['native-custody']['build_source']==COMPILED
                and guard_results['native-custody']['candidate_source']==source,'Complete native source custody differs')
        require(guard_results['native-runtime']['runtime_sha256']==NATIVE_HASH,'Runtime guard binary differs')
        # Reuse the established payload, LFS and non-native runtime verification.
        helper_path=repo/'tools/admission_003/performance_purge_007/package_portable.py'
        spec=importlib.util.spec_from_file_location('stability008_original_payload',helper_path)
        helper=importlib.util.module_from_spec(spec);spec.loader.exec_module(helper)
        target=output/'staged';target.mkdir()
        source_files={};hydrated={}
        for name,data in helper.source_payload(repo,source):
            pointer=helper.POINTER.fullmatch(data)
            if pointer:
                path=carrier/name
                if name==NATIVE:
                    require(sha(path)==NATIVE_HASH,'Native producer bytes differ')
                    hydrated[name]={'sha256':NATIVE_HASH,'bytes':path.stat().st_size,'explicit_retained_producer':True,
                                    'original_source_pointer_sha256':pointer[1].decode()}
                else:
                    require(path.is_file() and sha(path)==pointer[1].decode() and path.stat().st_size==int(pointer[2]),
                            'Required committed LFS object absent in authenticated carrier: '+name)
                    hydrated[name]={'sha256':pointer[1].decode(),'bytes':int(pointer[2]),'committed_pointer':True}
                data=path.read_bytes()
            path=target/name;path.parent.mkdir(parents=True,exist_ok=True);path.write_bytes(data)
            source_files[name]=hashlib.sha256(data).hexdigest()
        for path in (target/'examples/worldgen').glob('*.json'):
            dest=target/'godot/authoring/worldgen'/path.name;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(path,dest)
        # Keep predecessor producer/archive/guards intact, plus a separately named
        # join proving current application source equivalence to its compiled DLL.
        shutil.copytree(carrier/'provenance',target/'provenance')
        (target/'provenance/008-original-native-source-manifest.json').write_bytes(git(repo,'show',source+':'+NATIVE_MANIFEST))
        shutil.copyfile(carrier/NATIVE_MANIFEST,target/NATIVE_MANIFEST)
        source_files[NATIVE_MANIFEST]=sha(target/NATIVE_MANIFEST)
        write(target/'provenance/008-application-native-join.json',{
            'application_source':source,'application_tree':tree,'compiled_source':COMPILED,'native_sha256':NATIVE_HASH,
            'original_guards':guard_results,'carrier':CARRIER,'carrier_package':INNER,'native_relabelled':False})
        shutil.copyfile(carrier/'PACKAGE.json',target/'provenance/007-sealed-PACKAGE.json')
        shutil.copyfile(carrier/'PACKAGE.sha256',target/'provenance/007-sealed-PACKAGE.sha256')
        engine=helper.stage_engine(inner,target)
        runtime=dict(previous['runtime'])
        runtime['native']=dict(runtime['native'])
        runtime['native']['application_source']=source
        runtime['native']['current_source_equivalence']=guard_results
        for kind,binary,manifest in [('rapier',helper.RAPIER,'godot/addons/godot-rapier2d/runtime-provenance.windows.json'),
                                     ('gentek',helper.CLI,'godot/tools/swarm004-runtime.windows.json')]:
            record=json.loads((target/manifest).read_text())
            require(sha(target/binary)==record['sha256'],'Runtime bytes differ: '+kind)
            runtime[kind]=dict(runtime[kind])
            runtime[kind]['relevant_input_equivalence']=helper.source_input_equivalence(repo,source,record,kind)
        for name in ('Launch.ps1','README-OWNER.md'):
            shutil.copyfile(HERE/name,target/name)
        shutil.copyfile(repo/'tools/admission_003/performance_purge_007/collect_windows_metrics.ps1',target/'collect_windows_metrics.ps1')
        probe=target/'godot/mission008';probe.mkdir()
        shutil.copyfile(HERE/'gameplay_probe.gd',probe/'gameplay_probe.gd')
        for name,switches in [('000PLAY.bat',''),('001CONFIGURE.bat','-SelectProfile'),('002BENCHMARK.bat','-Benchmark'),('003VERIFY.bat','-VerifyOnly'),
                             ('004WATER-STRESS.bat','-Benchmark -Profile candidate -Fixture water -MinimumTicks 180'),
                             ('005ALL-STRESS.bat','-Benchmark -Profile candidate -Fixture stress'),
                             ('006CAPACITY-CONTROL.bat','-Benchmark -Profile capacity-c1024 -Fixture capacity -MinimumTicks 120')]:
            (target/name).write_bytes(('@echo off\r\nsetlocal\r\nset "PSModulePath="\r\n'
                'powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Launch.ps1" '+switches+' %*\r\n'
                'set "cybersand_exit=%errorlevel%"\r\nif not "%cybersand_exit%"=="0" pause\r\nexit /b %cybersand_exit%\r\n').encode())
        old_profiles=json.loads((carrier/'profiles.json').read_text())
        inherited={p['name']:p['environment'] for p in old_profiles}
        profiles=[{'name':'candidate','gas_capacity':2048,'description':'Corrected cumulative candidate; explicit C2048 construction','environment':inherited['candidate']},
                  {'name':'literal','gas_capacity':2048,'description':'Literal optimisation control, same supported C2048 construction','environment':inherited['literal']},
                  {'name':'capacity-c1024','gas_capacity':1024,'description':'Historical capacity boundary control; stress failure is retained','environment':inherited['candidate']},
                  {'name':'graphics-006a','gas_capacity':2048,'description':'Optional 006A Water neighbour reuse','environment':{**inherited['candidate'],'CYBERSAND_WATER_NEIGHBOUR_REUSE_006A':'1'}},
                  {'name':'graphics-rgba','gas_capacity':2048,'description':'Optional RGBA material cache','environment':{**inherited['candidate'],'CYBERSAND_PALETTE_RGBA_CACHE':'1'}},
                  {'name':'graphics-006c','gas_capacity':2048,'description':'Optional exact material upload and emission presentation reuse','environment':{**inherited['candidate'],'CYBERSAND_EXACT_MATERIAL_UPLOAD':'1','CYBERSAND_EXPERIMENTAL_EMISSION_REUSE':'1'}}]
        write(target/'profiles.json',profiles)
        manifest={'schema':'cybersand008.portable.v1','arm':'stability008','source_commit':source,'source_tree':tree,
            'source_files':source_files,'runtime':runtime,'engine':engine,'hydrated_lfs':hydrated,
            'default_profile':'candidate','disposition':'Draft / HOLD','windows_execution':False,
            'physical_gpu_acceptance':False,'merge_authorized':False,'bootstrap_files':sorted(BOOTSTRAP),
            'packager_sha256':sha(Path(__file__)),
            'source_transformations':['Established portable payload filters and canonical recipe copies',
                'Source-equivalent genuine7e native producer overlay with original custody preserved',
                'Mission008 launchers and supplemental observation apparatus outside production paths'],
            'files_sha256':{p.relative_to(target).as_posix():sha(p) for p in sorted(target.rglob('*'))
                            if p.is_file() and p.relative_to(target).as_posix() not in BOOTSTRAP}}
        write(target/'PACKAGE.json',manifest)
        (target/'PACKAGE.sha256').write_text(sha(target/'PACKAGE.json')+'\n',encoding='ascii')
        product=output/'product';product.mkdir()
        archive=product/'CYBERSAND-008-Cumulative-Stability-Windows.zip'
        with zipfile.ZipFile(archive,'x',compression=zipfile.ZIP_DEFLATED,compresslevel=3) as z:
            for path in sorted(target.rglob('*')):
                if path.is_file(): z.write(path,path.relative_to(target).as_posix())
        (product/'SHA256SUMS.txt').write_text(sha(archive)+'  '+archive.name+'\n',encoding='ascii')
        fresh=output/'fresh-extracted';extract(archive,fresh)
        verify_tree(fresh)
        report.update(status='PASS',archive={'file':archive.name,'bytes':archive.stat().st_size,'sha256':sha(archive)},
                      manifest_sha256=sha(target/'PACKAGE.json'),native_guard_results=guard_results,
                      immutable_files=len(manifest['files_sha256']),runtime=runtime,profiles=[p['name'] for p in profiles])
    except Exception as error:
        report['error']=type(error).__name__+': '+str(error)
    write(receipts/'CONSTRUCTION.json',report)
    print(json.dumps({k:report.get(k) for k in ('status','error','source','tree','archive','native_compiled_source')}),flush=True)
    return report


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--repo',type=Path,required=True)
    parser.add_argument('--output',type=Path,required=True)
    parser.add_argument('--carrier-archive',type=Path)
    args=parser.parse_args()
    return int(build(args.repo,args.output,args.carrier_archive)['status']!='PASS')


if __name__=='__main__': raise SystemExit(main())
