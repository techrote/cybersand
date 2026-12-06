#!/usr/bin/env python3
"""Version one explicit presentation policy over the unchanged R2 source package.

The established producer performs every native/science/dependency/input check.
An unpublished staging archive is then superseded by the separately identified
policy candidate. No existing archive, native binary or application source changes.
"""
from __future__ import annotations
import argparse
import copy
import importlib.util
import json
from pathlib import Path
import re
import shutil
import tempfile
import zipfile

HERE=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('frozen_base_package',HERE/'megaflora_007_package.py')
base=importlib.util.module_from_spec(spec);spec.loader.exec_module(base)
SOURCE='7ce9fe403f50d1a7eab653d3e6c59ce74cf6cb11'
MAIN='godot/scripts/main.gd'
MAIN_SHA256='4152e1f04ba31907cbf41b8684009602e07961611c46f0ea78738f26a8eaa9fa'
POLICY='existing-absence-bounds-v1'
NONCE='MEGAFLORA-008-PRESENTATION-POLICY1-001'
OWNER='megaflora_policy1_008_owner.ps1'

def validate_request(request, source):
    base.need(source==SOURCE==request['source_commit'], 'Presentation audit belongs to another frozen source')
    base.need(request['presentation_policy']==POLICY and request['request_nonce']==NONCE,
              'Unregistered presentation policy or request nonce')
    base.need(request['selection_status']=='UNSELECTED-PENDING-QUALIFICATION', 'Presentation candidate was promoted before proof')

def selectors(checkout):
    text=base.git(checkout,'grep','-h','-e','OS.get_environment',SOURCE,'--','godot').decode()
    names=set(re.findall(r'OS\.get_environment\("([A-Z0-9_]+)"\)',text))
    names.update(('APPDATA','LOCALAPPDATA','GITHUB_SHA','CYBERSAND_WORKBENCH_EMPTY_EFFECTS'))
    # This fixed source population contains configuration selectors, not secrets.
    # Refuse any future unreviewed credential-like selector instead of recording it.
    base.need(not any(re.search(r'TOKEN|SECRET|PASSWORD|CREDENTIAL', name) for name in names),
              'Environment selector population requires a separate sensitive-data review')
    return sorted(names)

def apply_policy(out, request, source, apparatus, environment_selectors):
    validate_request(request,source)
    manifest=base.read(out/base.MANIFEST)
    base.need(manifest['source_commit']==source, 'Staged source identity differs')
    base.need(base.digest(out/MAIN)==MAIN_SHA256==manifest['files_sha256'][MAIN], 'Audited Main implementation differs')
    original_files=manifest['files_sha256'].copy()
    shutil.copyfile(HERE/OWNER,out/'owner.ps1')
    readme=out/'READ-ME.md'
    readme.write_text('# Existing presentation certificate candidate — unselected\n\n'
        'Draft/HOLD. This package enables the existing conservative absence/bounds check. '
        'Live effects, frozen native/application source, the rectangle cap and original deadlines remain required. '
        'Selection requires the separately registered matched graphical proof and this exact archive\'s full eight-scene consumer.\n\n'
        +readme.read_text(encoding='utf-8'),encoding='utf-8')
    manifest['schema']=3
    manifest['presentation_policy']={
        'schema':'cybersand.megaflora008.presentation-policy.v1','id':POLICY,
        'selection_status':'UNSELECTED-PENDING-QUALIFICATION','selection_scope':'Status at assembly; later selection requires separate immutable admission evidence','source_commit':source,
        'source_main_sha256':MAIN_SHA256,'request_nonce':request['request_nonce'],
        'environment':{'CYBERSAND_WORKBENCH_EMPTY_EFFECTS':'1'},
        'observed_environment_selectors':environment_selectors,'applicable_modes':['Open','Qualification'],
        'watchdogs_changed':False,'visual_effects_disabled':False,'rectangle_cap':32768,
        'required_independent_proof':['same-source same-host Valley ABBA','original material-presentation graphical equivalence','full eight-landscape fresh-extraction consumer']}
    manifest['owner_apparatus']={'source_commit':apparatus,'path':'.github/qualification/'+OWNER,'sha256':base.digest(out/'owner.ps1')}
    manifest['policy_packaging_apparatus']={'source_commit':apparatus,'path':'.github/qualification/'+Path(__file__).name,
        'sha256':base.digest(Path(__file__)),'base_packager_sha256':base.digest(HERE/'megaflora_007_package.py')}
    manifest['files_sha256']=base.inventory(out)
    changed={path for path,value in original_files.items() if manifest['files_sha256'].get(path)!=value}
    base.need(changed=={'owner.ps1','READ-ME.md'} and set(original_files)==set(manifest['files_sha256']),
              'Policy transformation changed an unregistered payload input')
    base.write(out/base.MANIFEST,manifest)
    verify_policy(out,manifest)
    return manifest

def verify_policy(out, manifest):
    value=manifest['presentation_policy']
    base.need(value['id']==POLICY and value['request_nonce']==NONCE and value['source_commit']==SOURCE,
              'Wrong presentation policy identity')
    base.need(value['environment']=={'CYBERSAND_WORKBENCH_EMPTY_EFFECTS':'1'} and value['applicable_modes']==['Open','Qualification'],
              'Unregistered environment or launcher mode')
    base.need(value['watchdogs_changed'] is False and value['visual_effects_disabled'] is False and value['rectangle_cap']==32768,
              'Original presentation contracts changed')
    base.need(base.digest(out/MAIN)==value['source_main_sha256']==MAIN_SHA256, 'Audited frozen Main source changed')
    base.need(base.digest(out/'owner.ps1')==manifest['owner_apparatus']['sha256'], 'Policy owner script differs')
    return manifest

def build(args):
    request=base.read(Path(args.request))
    validate_request(request,args.source)
    out=Path(args.output).resolve()
    # Reuse the proven strict construction and verification. This intermediate
    # archive is private staging; only the final policy identity is published.
    with tempfile.TemporaryDirectory(prefix='megaflora008-policy-staging-') as temporary:
        staged=copy.copy(args);staged.archive=str(Path(temporary)/'unpublished-base.zip')
        base.build(staged)
        apply_policy(out,request,args.source,args.apparatus_source,selectors(Path(args.checkout)))
    verify_policy(out,base.verify(out,args.source))
    archive=Path(args.archive);archive.parent.mkdir(parents=True,exist_ok=True)
    with zipfile.ZipFile(archive,'x',compression=zipfile.ZIP_DEFLATED,compresslevel=6) as zipped:
        for path in sorted(out.rglob('*')):
            if path.is_file():zipped.write(path,path.relative_to(out).as_posix())
    identity={'archive_sha256':base.digest(archive),'archive_bytes':archive.stat().st_size,
        'source_commit':args.source,'manifest_sha256':base.digest(out/base.MANIFEST),
        'presentation_policy':POLICY,'request_nonce':request['request_nonce'],'selection_status':'UNSELECTED-PENDING-QUALIFICATION'}
    base.write(archive.with_suffix('.identity.json'),identity)
    verify_policy(out,base.verify(out,args.source))
    print(json.dumps(identity))

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__);commands=parser.add_subparsers(dest='mode',required=True)
    b=commands.add_parser('build')
    for name in ('checkout','candidate','science','engine','notices','vc','output','archive','source','apparatus-source','request'):b.add_argument('--'+name,required=True)
    b.add_argument('--science-apparatus-source',default='')
    e=commands.add_parser('extract')
    for name in ('archive','output','source','sha'):e.add_argument('--'+name,required=True)
    v=commands.add_parser('verify')
    for name in ('output','source'):v.add_argument('--'+name,required=True)
    args=parser.parse_args()
    if args.mode=='build':build(args)
    elif args.mode=='extract':base.extract(args);verify_policy(Path(args.output),base.verify(Path(args.output),args.source))
    else:verify_policy(Path(args.output),base.verify(Path(args.output),args.source))
