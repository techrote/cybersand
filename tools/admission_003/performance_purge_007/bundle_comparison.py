#!/usr/bin/env python3
"""Join independently authenticated portable arms with one pinned shared engine."""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import shutil
import zipfile
import package_portable as pack

SHARED = set(pack.ENGINE) | {'vcruntime140.dll','vc-runtime-provenance.json','Godot-LICENSE.txt','Godot-COPYRIGHT.txt',
                            'Microsoft-Visual-C-Runtime-LICENSE.docx','Microsoft-Visual-Studio-2022-LICENSE.docx'}


def build(args):
    spec=json.loads(args.spec.read_text())
    if args.output.exists() or args.zip.exists(): raise ValueError('Preserve prior products: outputs must be new')
    args.output.mkdir(parents=True);(args.output/'engine').mkdir();(args.output/'arms').mkdir()
    record={'schema':'cybersand007.physical-comparison-bundle.v1','arms':[],'physical_campaign':spec['physical_campaign'],
            'physical_acceptance':False,'merge_authorized':False,'disposition':'Experimental / Draft / HOLD',
            'builder_sha256':pack.sha(Path(__file__)),'shared_files_sha256':{}}
    for item in spec['arms']:
        source=Path(item['package'])
        manifest_data=(source/'PACKAGE.json').read_bytes()
        if pack.sha(source/'PACKAGE.json') != (source/'PACKAGE.sha256').read_text().strip(): raise ValueError('Original package identity changed')
        manifest=json.loads(manifest_data)
        target=args.output/'arms'/item['name']
        for name,digest in manifest['files_sha256'].items():
            original=source/name
            if not original.is_file() or pack.sha(original)!=digest: raise ValueError('Original package file changed: '+name)
            if name in SHARED:
                if name in record['shared_files_sha256'] and record['shared_files_sha256'][name]!=digest: raise ValueError('Shared engine/licensed-runtime inputs differ across arms')
                record['shared_files_sha256'][name]=digest
                shared=args.output/'engine'/name
                if not shared.exists():shutil.copyfile(original,shared)
            else:
                destination=target/name;destination.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(original,destination)
        for name in manifest['bootstrap_files']:
            if (source/name).exists():
                destination=target/name;destination.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(source/name,destination)
        # Additive launch/measurement helpers only. Every production source file
        # remains byte-identical to the individually authenticated source arm.
        for name in ('Launch.ps1','README-OWNER.md','collect_windows_metrics.ps1'):
            shutil.copyfile(pack.HERE/name,target/name);manifest['files_sha256'][name]=pack.sha(target/name)
        observer=target/'godot/mission007/gameplay_probe.gd'
        shutil.copyfile(pack.HERE/'gameplay_probe.gd',observer)
        manifest['files_sha256']['godot/mission007/gameplay_probe.gd']=pack.sha(observer)
        manifest['bundle_engine_relative']='../../engine'
        manifest['comparison_bundle_builder_sha256']=record['builder_sha256']
        manifest['source_transformations'].append('Portable launch/observer helpers refreshed; exact common engine resolved at ../../engine with unchanged per-file hashes')
        pack.write_json(target/'PACKAGE.json',manifest);(target/'PACKAGE.sha256').write_text(pack.sha(target/'PACKAGE.json')+'\n')
        record['arms'].append({'name':item['name'],'label':item['label'],'path':target.relative_to(args.output).as_posix(),
                              'source':manifest['source_commit'],'tree':manifest['source_tree'],
                              'compiled_native_source':manifest['runtime']['native']['original_compiled_source'],
                              'native_sha256':manifest['runtime']['native']['sha256'],
                              'original_package_sha256':__import__('hashlib').sha256(manifest_data).hexdigest(),
                              'package_sha256':pack.sha(target/'PACKAGE.json'),'default_profile':manifest['default_profile']})
    for entry in record['physical_campaign']:
        if entry['arm'] not in {a['name'] for a in record['arms']}:raise ValueError('Unknown campaign arm')
        profiles=json.loads((args.output/'arms'/entry['arm']/'profiles.json').read_text())
        if entry['profile'] not in {p['name'] for p in profiles}:raise ValueError('Unknown campaign profile')
    for name in ('Compare.ps1','Collect-Results.ps1','README-COMPARISON.md'):shutil.copyfile(pack.HERE/name,args.output/name)
    for name,arguments in [('000PLAY.bat',''),('001COMPARE.bat','-Choose'),('002BENCHMARK.bat','-Benchmark -All'),('003SINGLE-BENCHMARK.bat','-Benchmark -Choose')]:
        text='@echo off\r\nsetlocal\r\nset "PSModulePath="\r\npowershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Compare.ps1" '+arguments+' %*\r\nset "cybersand_exit=%errorlevel%"\r\nif not "%cybersand_exit%"=="0" pause\r\nexit /b %cybersand_exit%\r\n'
        (args.output/name).write_bytes(text.encode())
    (args.output/'004COLLECT-RESULTS.bat').write_bytes(b'@echo off\r\nsetlocal\r\nset "PSModulePath="\r\npowershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Collect-Results.ps1" %*\r\nset "cybersand_exit=%errorlevel%"\r\npause\r\nexit /b %cybersand_exit%\r\n')
    record['root_files_sha256']={p.name:pack.sha(p) for p in args.output.iterdir() if p.is_file()}
    pack.write_json(args.output/'COMPARISON.json',record);(args.output/'COMPARISON.sha256').write_text(pack.sha(args.output/'COMPARISON.json')+'\n')
    with zipfile.ZipFile(args.zip,'w',compression=zipfile.ZIP_DEFLATED,compresslevel=3) as archive:
        for path in sorted(args.output.rglob('*')):
            if path.is_file():archive.write(path,path.relative_to(args.output).as_posix())
    result={'path':str(args.zip),'sha256':pack.sha(args.zip),'bytes':args.zip.stat().st_size,'arms':record['arms']}
    pack.write_json(args.zip.with_suffix('.json'),result);print(json.dumps(result,indent=2))


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--spec',type=Path,required=True);p.add_argument('--output',type=Path,required=True);p.add_argument('--zip',type=Path,required=True)
    build(p.parse_args())


if __name__=='__main__':main()
