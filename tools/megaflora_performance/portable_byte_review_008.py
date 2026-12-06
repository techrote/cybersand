#!/usr/bin/env python3
"""Independent byte review; this does not execute or grant graphical admission."""
import argparse
import fnmatch
import hashlib
import importlib.util
import io
import json
from pathlib import Path, PurePosixPath
import re
import stat
import subprocess
import zipfile

ROOT=Path(__file__).resolve().parents[2]
MANIFEST='candidate-manifest.json'
ENGINE={'Godot_v4.7-stable_win64.exe':'b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8',
        'Godot_v4.7-stable_win64_console.exe':'d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c'}
def digest(data):return hashlib.sha256(data).hexdigest()
def need(test,message):
    if not test:raise ValueError(message)
def git(*args):return subprocess.check_output(['git','-C',str(ROOT),*args])
def blobs(source,paths):
    paths=list(paths)
    result=subprocess.run(['git','-C',str(ROOT),'cat-file','--batch'],input=''.join(source+':'+p+'\n' for p in paths).encode(),stdout=subprocess.PIPE,check=True)
    stream=io.BytesIO(result.stdout);out={}
    for path in paths:
        header=stream.readline().decode().rstrip().split(' ')
        need(len(header)==3 and header[1]=='blob','Missing frozen source blob: '+path)
        content=stream.read(int(header[2]));need(stream.read(1)==b'\n','Malformed Git batch')
        out[path]=content
    need(not stream.read(),'Unexpected Git batch tail');return out
def lfs(pointer,payload,path):
    m=re.fullmatch(rb'version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize (\d+)\n',pointer)
    need(m is not None,'Missing immutable LFS pointer: '+path)
    need(digest(payload)==m[1].decode() and len(payload)==int(m[2]),'Materialized LFS identity differs: '+path)
    return {'pointer_sha256':digest(pointer),'payload_sha256':digest(payload),'payload_bytes':len(payload)}
def regular_zip(z):
    names=z.namelist();need(len(names)==len({n.casefold() for n in names}),'Duplicate or case-aliased ZIP member')
    for info in z.infolist():
        path=PurePosixPath(info.filename)
        need(not path.is_absolute() and '..' not in path.parts and '\\' not in info.filename and ':' not in info.filename,'Unsafe ZIP member')
        need(not info.is_dir() and not stat.S_ISLNK(info.external_attr>>16),'Nonregular ZIP member')
    return set(names)
def review(args):
    global ROOT
    ROOT=Path(args.checkout).resolve()
    report={'schema':'cybersand.megaflora008.compact-byte-review.v1','source_commit':args.source,
            'artifact_id':args.artifact_id,'workflow_run':args.run,'physical_owner_acceptance':False,
            'runtime_publication_eligible':False,'scope':'Independent source/runtime/dependency/payload byte custody; graphical execution requires its own separate consumer review'}
    try:
        outer=Path(args.outer);need(digest(outer.read_bytes())==args.sha,'Producer artifact outer digest differs')
        report['artifact_sha256']=args.sha
        with zipfile.ZipFile(outer) as z:
            regular_zip(z)
            archive='CyberSand-Living-Landscapes-008-Windows.zip'
            identity=json.loads(z.read('CyberSand-Living-Landscapes-008-Windows.identity.json'))
            inner=z.read(archive);need(digest(inner)==identity['archive_sha256'] and len(inner)==identity['archive_bytes'],'Owner archive differs')
            if args.save_archive:
                destination=Path(args.save_archive)
                if destination.exists():need(destination.read_bytes()==inner,'Owner download destination already differs')
                else:destination.write_bytes(inner)
            report['archive']=identity
        with zipfile.ZipFile(io.BytesIO(inner)) as z:
            names=regular_zip(z);raw=z.read(MANIFEST);need(digest(raw)==identity['manifest_sha256'],'Manifest identity differs');m=json.loads(raw)
            need(m['source_commit']==identity['source_commit']==args.source,'Archive source differs')
            need(m['source_tree']==git('rev-parse',args.source+'^{tree}').decode().strip(),'Frozen tree differs')
            need(m['disposition']=='Draft/HOLD' and not m['physical_owner_acceptance'] and not m['runtime_publication_eligible'],'Archive promotion differs')
            need(set(m['files_sha256'])|{MANIFEST}==names,'Archive inventory differs')
            for path,expected in m['files_sha256'].items():need(digest(z.read(path))==expected,'Payload differs: '+path)
            report.update(manifest_sha256=digest(raw),source_tree=m['source_tree'],payload_files=len(m['files_sha256']))
            c=json.loads(z.read('qualification/candidate/material-audition-candidate.json'))
            need(all(c[key]==m[key] for key in ('source_commit','source_tree','native_sha256')),'Build receipt source differs')
            native=z.read(c['artifact']);need(native[:2]==b'MZ' and digest(native)==c['native_sha256'] and len(native)==c['native_bytes'],'Native payload differs')
            need(z.read('qualification/candidate/'+PurePosixPath(c['artifact']).name)==native,'Candidate native copy differs')
            need(digest(z.read('qualification/candidate/toolchain.txt'))==c['toolchain_sha256'] and not c['toolchain_drift'],'Native toolchain identity differs')
            report.update(native_sha256=c['native_sha256'],native_bytes=c['native_bytes'],native_toolchain_sha256=c['toolchain_sha256'])
            policy='tools/ci/run_material_audition_qualification.py';policy_raw=git('show',args.source+':'+policy)
            need(policy_raw==(ROOT/policy).read_bytes(),'Review source policy is not the frozen source')
            spec=importlib.util.spec_from_file_location('frozen_custody_policy',ROOT/policy);p=importlib.util.module_from_spec(spec);spec.loader.exec_module(p)
            normalize=lambda path,data:data.replace(b'\r\n',b'\n') if PurePosixPath(path).suffix in p.TEXT_SUFFIXES or PurePosixPath(path).name in p.TEXT_FILENAMES else data
            tracked=git('ls-tree','-r','--name-only',args.source).decode().splitlines()
            expected={path for path in tracked if any(path.startswith(directory+'/') for directory in (*p.SOURCE_DIRS,'materials'))
                      and not path.endswith('.uid') and not fnmatch.fnmatch(path,'godot/addons/**/bin/*')
                      and path not in ('godot/addons/cybersand_native/runtime-provenance.json','godot/addons/cybersand_native/retained-runtime-provenance.reference.json')}
            need(expected==set(c['execution_inputs']),'Execution input population differs from frozen source policy')
            native_expected={path for path in expected if path.startswith(('native/include/','native/src/','godot/native_extension/')) and PurePosixPath(path).suffix in p.NATIVE_SUFFIXES}
            need(native_expected==set(c['native_inputs']),'Native input population differs')
            source=blobs(args.source,expected|set(names).intersection(tracked)|{'godot/addons/cybersand_native/runtime-provenance.json'})
            normalized=[]
            for path,expected_hash in c['execution_inputs'].items():
                data=normalize(path,source[path]);need(digest(data)==expected_hash,'Frozen build input differs: '+path)
                if data!=source[path]:normalized.append(path)
            need(all(c['native_inputs'][path]==c['execution_inputs'][path] for path in native_expected),'Native receipt subset differs')
            project={path:value for path,value in c['execution_inputs'].items() if path.startswith('godot/')};materialized={}
            for path,expected_hash in project.items():
                need(path in names,'Missing complete application input: '+path);actual=z.read(path)
                if digest(normalize(path,actual))!=expected_hash:
                    need(path=='godot/tools/gentek_reciprocal.exe','Complete application input differs: '+path)
                    materialized[path]=lfs(source[path],actual,path)
            input_receipt=json.loads(z.read('qualification/application-inputs.json'))
            need(input_receipt['source_commit']==args.source and input_receipt['registered_input_count']==len(project) and input_receipt['inputs_sha256']==project and input_receipt['materialized_lfs']==materialized,'Packaged complete input receipt differs')
            rapier=m['rapier_dependency'];materialized[rapier['path']]=lfs(source[rapier['path']],z.read(rapier['path']),rapier['path'])
            need(materialized[rapier['path']]['payload_sha256']==rapier['sha256'] and materialized[rapier['path']]['payload_bytes']==rapier['bytes'],'Selected Rapier identity differs')
            for path,expected_hash in rapier['source_inputs_sha256'].items():need(digest(git('show',args.source+':'+path))==expected_hash,'Rapier dependency input differs: '+path)
            need(z.read('godot/addons/cybersand_native/retained-runtime-provenance.reference.json')==source['godot/addons/cybersand_native/runtime-provenance.json'],'Historical runtime reference was relabelled')
            raw_source=0
            for path in set(names).intersection(tracked):
                if path==c['artifact'] or path in materialized:continue
                need(normalize(path,z.read(path))==normalize(path,source[path]),'Delivered tracked source differs: '+path);raw_source+=1
            for path,expected_hash in ENGINE.items():need(digest(z.read(path))==expected_hash,'Godot engine bytes differ')
            apparatus=m['packaging_apparatus'];apparatus_records={}
            owner_source=m.get('owner_apparatus',{}).get('path','.github/qualification/megaflora_007_owner.ps1')
            need(owner_source in ('.github/qualification/megaflora_007_owner.ps1','.github/qualification/megaflora_policy1_008_owner.ps1'),'Unregistered owner apparatus')
            for path,source_path in [('owner.ps1',owner_source),(m['graphical_apparatus']['path'],'.github/qualification/megaflora_008_app.gd'),(m['graphical_apparatus']['witness_helper_path'],'.github/qualification/megaflora_008_witnesses.gd')]:
                original=git('show',apparatus+':'+source_path);actual=z.read(path);need(normalize(path,actual)==normalize(source_path,original),'Separate packaging apparatus differs: '+path)
                apparatus_records[path]={'source_path':source_path,'git_sha256':digest(original),'payload_sha256':digest(actual),'declared_text_normalization':actual!=original}
            if 'presentation_policy' in m:
                presentation=m['presentation_policy']
                need(presentation['id']=='existing-absence-bounds-v1' and presentation['request_nonce']=='MEGAFLORA-008-PRESENTATION-POLICY1-001','Unknown presentation policy or nonce')
                need(presentation['environment']=={'CYBERSAND_WORKBENCH_EMPTY_EFFECTS':'1'} and presentation['applicable_modes']==['Open','Qualification'],'Unregistered presentation selector')
                need(presentation['source_commit']==args.source and presentation['source_main_sha256']==digest(z.read('godot/scripts/main.gd')),'Presentation policy belongs to another source')
                need(not presentation['watchdogs_changed'] and not presentation['visual_effects_disabled'] and presentation['rectangle_cap']==32768,'Presentation contracts changed')
                need(presentation['selection_status']=='UNSELECTED-PENDING-QUALIFICATION','Archive made a premature admission claim')
                owner=m['owner_apparatus'];need(owner['source_commit']==apparatus and owner['sha256']==digest(z.read('owner.ps1')),'Presentation owner source differs')
                for field in ('path','sha256','source_commit'):need(field in m['policy_packaging_apparatus'],'Policy construction provenance is absent')
                wrapper=m['policy_packaging_apparatus'];need(wrapper['source_commit']==apparatus,'Policy construction source differs')
                need(digest(git('show',apparatus+':'+wrapper['path']))==wrapper['sha256'],'Policy construction script identity differs')
                need(digest(git('show',apparatus+':.github/qualification/megaflora_007_package.py'))==wrapper['base_packager_sha256'],'Base construction script identity differs')
                report['presentation_policy']=presentation
            science=json.loads(z.read('native-comparison/report.json'));summary=json.loads(z.read('native-comparison/summary.json'));labels=json.loads(z.read('native-comparison/source-labels.json'))
            need(science['candidate']==summary['candidate_source']==labels['candidate']==args.source,'Scientific source differs')
            need(science['apparatus_ref']==summary['apparatus_ref']==m['windows_science_apparatus'],'Scientific apparatus differs')
            need(summary['status']=='PASS-SUCCESSORS-HISTORICAL-FAILURE-RETAINED' and summary['historical_refusals']==4,'Historical science refusal lost')
            need(summary['original_requirement_outcomes']=={'botanical-original-costs':'FAIL','original-early-cut-rest-precondition':'FAIL'},'Historical failure was relabelled')
            need(summary['successor_requirements']=={'fixed-time-disturbance':'PASS','matched-post-damage':'PASS'},'Successor science differs')
            for role in ('control','candidate'):need(digest(z.read('native-comparison/'+role+'-recovery.exe'))==science['builds'][role]['binary_sha256'],'Scientific executable differs: '+role)
            report.update(status='PASS-BYTE-CUSTODY-ONLY',execution_inputs_verified=len(expected),native_inputs_verified=len(native_expected),registered_application_inputs_verified=len(project),declared_source_normalizations=normalized,delivered_tracked_source_files_verified=raw_source,materialized_lfs=materialized,engine_sha256=ENGINE,packaging_apparatus=apparatus,apparatus_inputs=apparatus_records,scientific_summary=summary)
    except BaseException as error:
        report.update(status='FAIL-BYTE-CUSTODY',error=str(error));raise
    finally:
        Path(args.output).write_text(json.dumps(report,sort_keys=True,indent=2)+'\n')
    print(json.dumps({key:report[key] for key in ('status','source_commit','archive','payload_files','native_sha256','execution_inputs_verified','native_inputs_verified','registered_application_inputs_verified')},indent=2))

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    for name in ('outer','sha','source','artifact-id','run','output'):p.add_argument('--'+name,required=True)
    p.add_argument('--save-archive')
    p.add_argument('--checkout',default=str(ROOT))
    review(p.parse_args())
