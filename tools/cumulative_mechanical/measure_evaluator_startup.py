#!/usr/bin/env python3
"""Observe a cold/warm pair of the exact cumulative Windows evaluator.

Cold means fresh extraction/profile, not cleared OS/driver caches. Warm retains
the same generated project cache/profile. Original 60-second Main readiness and
600-second process limits remain; no packaged input or acceptance rule changes.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time
import zipfile

SCHEMA = 'cybersand.cumulative-admission.evaluator-startup-request.v1'
KEYS = {'schema','source','tree','run_id','run_attempt','artifact_id','outer_sha256',
        'inner_sha256','disposition','owner_physical_acceptance'}

def validate_request(value):
    if (not isinstance(value,dict) or set(value)!=KEYS or value.get('schema')!=SCHEMA
        or value.get('disposition')!='Draft/HOLD' or value.get('owner_physical_acceptance') is not False):
        raise ValueError('Unexpected startup request or admission scope')
    for key,length in [('source',40),('tree',40),('outer_sha256',64),('inner_sha256',64)]:
        if not isinstance(value[key],str) or not re.fullmatch('[0-9a-f]{'+str(length)+'}',value[key]):
            raise ValueError('Invalid exact identity: '+key)
    for key in ('run_id','run_attempt','artifact_id'):
        if type(value[key]) is not int or value[key]<=0: raise ValueError('Invalid attempt identity: '+key)
    return value

def sha(path):
    with Path(path).open('rb') as stream: return hashlib.file_digest(stream,'sha256').hexdigest()

def write(path,value):
    path.write_text(json.dumps(value,indent=2,sort_keys=True)+'\n',encoding='utf-8')

def verify_immutable(root,baseline,metadata,observed):
    if any(observed.get(name)!=digest for name,digest in baseline.items()):
        raise ValueError('Immutable evaluator input changed')
    extra=set(observed)-set(baseline)
    if any(not name.startswith('godot/') or not name.endswith(('.uid','.import')) for name in extra):
        raise ValueError('Unexpected evaluator launch product')
    if any(sha(root/name)!=digest for name,digest in metadata.items()):
        raise ValueError('Sealed evaluator metadata changed')
    return {'unchanged':True,'immutable_files':len(baseline),'generated_import_products':len(extra)}

def cache_state(root):
    # Do not read shader/import cache contents immediately before launch.
    files=[p for p in (root/'godot/.godot').rglob('*') if p.is_file()]
    return {'files':len(files),'bytes':sum(p.stat().st_size for p in files),
            'contents_read':False,'os_file_cache_reset':False,'driver_cache_reset':False}

def profile_state(profile):
    caches,other={},{}
    for path in sorted(profile.rglob('*')):
        if not path.is_file(): continue
        relative=path.relative_to(profile).as_posix();stat=path.stat()
        target=caches if any('shader' in part.lower() and 'cache' in part.lower()
                            for part in path.relative_to(profile).parts) else other
        target[relative]={'bytes':stat.st_size,'mtime_ns':stat.st_mtime_ns}
    return {'shader_cache_files':caches,'other_profile_files':other,'contents_read':False,
            'scope':'Metadata only; profile state is retained between launches and may confound a cache-only causal interpretation.'}

def first_main_cycle(text,phase_samples,ready_samples):
    events=[];ready=None;began=False
    for line in text.splitlines():
        if line.startswith('WORKBENCH_LAUNCH_PROGRESS '):
            value=json.loads(line.split(' ',1)[1])
            if value.get('phase')=='main_ready_begin':
                if began: break
                began=True
            if began: events.append(value)
        elif began and ready is None and line.startswith('WORKBENCH_LAUNCH_READY '):
            ready={'payload':json.loads(line.split(' ',1)[1]),
                   'line_sha256':hashlib.sha256(line.encode('utf-8')).hexdigest()}
    identities={(event.get('phase'),event.get('elapsed_msec')) for event in events}
    samples=[sample for sample in phase_samples if (sample.get('phase'),sample.get('engine_elapsed_msec')) in identities]
    first_ready=next((sample for sample in ready_samples if ready is not None
                     and sample['line_sha256']==ready['line_sha256']),None)
    required={'main_ready_begin','first_render_submission','first_render_return'}
    return {'events':events,'sampled_phases':samples,'first_ready':ready,'first_ready_sample':first_ready,
            'complete':required.issubset({event.get('phase') for event in events})
                and required.issubset({sample.get('phase') for sample in samples}) and first_ready is not None,
            'scope':'First Main instance only; later replacement draws and overwritten readiness files cannot complete this observation.'}

def observed_execute(observer,qualify,label,launch,evidence,cwd):
    class FirstReadyObserver(observer.StartupObserver):
        def __init__(self,*args,**kwargs):
            super().__init__(*args,**kwargs);self.ready_samples=[];self.ready_keys=set()
        def _phases(self):
            super()._phases()
            try:
                with self.log.open('rb') as stream:
                    size=stream.seek(0,2);stream.seek(max(0,size-observer.MAX_LOG_TAIL));raw=stream.read(observer.MAX_LOG_TAIL)
                for line in raw.decode('utf-8',errors='replace').splitlines():
                    if not line.startswith('WORKBENCH_LAUNCH_READY ') or line in self.ready_keys: continue
                    if len(self.ready_samples)>=observer.MAX_PHASES: break
                    try: value=json.loads(line.split(' ',1)[1])
                    except ValueError: continue
                    if not isinstance(value,dict): continue
                    self.ready_keys.add(line);self.ready_samples.append({
                        'line_sha256':hashlib.sha256(line.encode('utf-8')).hexdigest(),
                        'observed_launch_seconds':time.monotonic()-self.started,
                        'observed_tree_cpu_seconds':self.resources.get('observed_cpu_seconds')})
            except OSError: pass
    observation=FirstReadyObserver(launch,evidence/(label+'.log'))
    try:
        return qualify.execute(label,launch,evidence,600,'CUMULATIVE_MECHANICAL_WORKBENCH',
                               cwd=cwd,process_started=observation.begin)
    finally:
        result=observation.finish()
        result['ready_samples']=observation.ready_samples if result.get('sampler_joined') else []
        result.update(process_label=label,observer_source=os.environ.get('GITHUB_SHA'),
                      original_process_timeout_seconds=600)
        for key,suffix in [('process_log_sha256','.log'),('process_receipt_sha256','.process.json')]:
            path=evidence/(label+suffix);result[key]=sha(path) if path.is_file() else None
        write(evidence/(label+'.resources.json'),result)

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root',type=Path,required=True)
    parser.add_argument('--request',type=Path,required=True)
    parser.add_argument('--output',type=Path,required=True)
    args=parser.parse_args()
    if os.name!='nt': parser.error('Actual Windows execution is required')
    root,out=args.root.resolve(strict=True),args.output.resolve()
    out.mkdir(parents=True,exist_ok=False); evidence=out/'evidence';evidence.mkdir()
    report={'schema':'cybersand.cumulative-admission.evaluator-startup-pair.v1','ok':False,
        'application_ok':False,'observation_complete':False,'disposition':'Draft/HOLD',
        'owner_physical_acceptance':False,'observer_source':os.environ.get('GITHUB_SHA'),
        'observer_sha256':sha(Path(__file__)),'rows':[],'original_main_deadline_seconds':60,
        'original_process_timeout_seconds':600,'scope':__doc__}
    def save(): write(evidence/'startup-pair.json',report)
    save()
    try:
        request=validate_request(json.loads(args.request.read_text(encoding='utf-8')))
        report['request']=request;write(evidence/'request.json',request)
        def git(*parts): return subprocess.check_output(['git','-C',str(root),*parts],text=True).strip()
        head,tree=git('rev-parse','HEAD'),git('rev-parse','HEAD^{tree}')
        if head!=request['source'] or tree!=request['tree'] or git('diff','--name-only','HEAD'):
            raise ValueError('Checkout differs from exact unchanged evaluator source/tree')
        # Load every retained qualification implementation from the actual
        # application source, independently of this later observer's source.
        sys.path[:0]=[str(root/'tools'/p) for p in ('rapier_production','rapier_production_extracted',
            'rapier_synthesis','cumulative_mechanical')]
        import pin_current
        import review_evaluator as review
        import startup_process_observer as observer
        import qualify
        import package_windows as packaging
        pin_out,acquire=evidence/'pin',out/'original acquisition'
        command=[sys.executable,str(root/'tools/rapier_production_extracted/pin_current.py'),
            '--profile','cumulative-mechanical','--source-named','--artifact-id',str(request['artifact_id']),
            '--run-id',str(request['run_id']),'--run-attempt',str(request['run_attempt']),
            '--expected-source',head,'--outer-sha256',request['outer_sha256'],
            '--inner-sha256',request['inner_sha256'],'--work',str(acquire),'--output',str(pin_out)]
        with (evidence/'acquisition.log').open('wb') as log:
            result=subprocess.run(command,cwd=root,stdout=log,stderr=subprocess.STDOUT,timeout=600)
        report['acquisition_returncode']=result.returncode
        if result.returncode: raise ValueError('Retained exact-attempt archive acquisition refused')
        spec=json.loads((pin_out/'input.json').read_text(encoding='utf-8'))
        inner_name,receipt_name,_=pin_current.delivery_names('cumulative-mechanical',head,True)
        archive,receipt=acquire/inner_name,acquire/receipt_name
        with zipfile.ZipFile(acquire/'original-artifact.zip') as outer:
            archive.write_bytes(outer.read(inner_name));receipt.write_bytes(outer.read(receipt_name))
        manifest=review.validate_archive(archive,review.strict_payload(receipt.read_bytes()),head,tree)
        if sha(archive)!=request['inner_sha256'] or spec['inner_sha256']!=request['inner_sha256']:
            raise ValueError('Original inner archive changed after acquisition')
        report['archive']={'name':inner_name,'bytes':archive.stat().st_size,'sha256':sha(archive),
                           'source':head,'tree':tree}
        extracted=out/'cumulative evaluator with spaces';extracted.mkdir()
        with zipfile.ZipFile(archive) as bundle:
            bundle.extractall(extracted) # validate_archive checked every path, inventory and CRC.
        baseline=dict(manifest['files_sha256'])
        metadata={name:sha(extracted/name) for name in review.artifact.METADATA}
        report['before']=verify_immutable(extracted,baseline,metadata,packaging.inventory(extracted))
        cwd=out/'unrelated launcher working directory';cwd.mkdir()
        profile=out/'private shared profile'
        for name in ('Roaming','Local'): (profile/name).mkdir(parents=True)
        settings={'APPDATA':str(profile/'Roaming'),'LOCALAPPDATA':str(profile/'Local'),
                  'CYBERSAND_SOURCE_REVISION':head,'CYBERSAND_LAUNCH_QUIT_AFTER_READY':'0'}
        previous={key:os.environ.get(key) for key in set(settings)|{
            'CYBERSAND_CUMULATIVE_CAPTURE','CYBERSAND_LAUNCH_READY_RECEIPT'}}
        launch=[os.environ.get('COMSPEC','cmd.exe'),'/d','/c',str(extracted/'Open Cumulative Workbench.cmd'),
                '-Smoke','-GraphicalSmoke']
        try:
            os.environ.update(settings)
            for label in ('cold-primary-graphical','warm-primary-graphical'):
                images,ready=evidence/(label+'-images'),evidence/(label+'-ready.json')
                os.environ.update(CYBERSAND_CUMULATIVE_CAPTURE=str(images),CYBERSAND_LAUNCH_READY_RECEIPT=str(ready))
                row={'label':label,'cache_before':cache_state(extracted),'profile_before':profile_state(profile),'cache_policy':
                     'fresh extraction/profile' if label.startswith('cold') else 'same extraction/profile; no cache cleanup'}
                report['rows'].append(row);save()
                process=observed_execute(observer,qualify,label,launch,evidence,cwd)
                row['process']=process
                if process['status']=='pass':
                    terminal=qualify.terminal_report((evidence/(label+'.log')).read_text(
                        encoding='utf-8',errors='replace'),'CUMULATIVE_MECHANICAL_WORKBENCH')
                    row['terminal_report']=terminal
                    row['captures']=review.verify_consumer_captures(terminal,images,'specimen',
                        '', ['cumulative-mechanical-authoring','cumulative-mechanical-fragments'])
                row['resources']=json.loads((evidence/(label+'.resources.json')).read_text(encoding='utf-8'))
                row['last_ready_receipt']=json.loads(ready.read_text(encoding='utf-8')) if ready.is_file() else None
                row['first_main_cycle']=first_main_cycle((evidence/(label+'.log')).read_text(encoding='utf-8',errors='replace'),
                    row['resources'].get('phase_observations',[]),row['resources'].get('ready_samples',[]))
                row['cache_after']=cache_state(extracted)
                row['profile_after']=profile_state(profile)
                before,after=row['profile_before']['other_profile_files'],row['profile_after']['other_profile_files']
                row['noncache_profile_metadata_changes']=[name for name in sorted(set(before)|set(after)) if before.get(name)!=after.get(name)]
                row['immutable_after']=verify_immutable(extracted,baseline,metadata,packaging.inventory(extracted));save()
        finally:
            for key,value in previous.items():
                if value is None: os.environ.pop(key,None)
                else: os.environ[key]=value
        report['archive_unchanged']=sha(archive)==request['inner_sha256']
        report['application_ok']=len(report['rows'])==2 and all(
            row.get('process',{}).get('status')=='pass' and row['process'].get('returncode')==0
            and row['process'].get('joined') is True and row.get('terminal_report',{}).get('ok') is True
            for row in report['rows'])
        report['observation_complete']=len(report['rows'])==2 and all(
            row.get('resources',{}).get('sampler_joined') is True and row['resources'].get('compiler_observer_joined') is True
            and row.get('first_main_cycle',{}).get('complete') is True for row in report['rows'])
        report['ok']=report['application_ok'] and report['observation_complete'] and report['archive_unchanged']
        report['generated_products_removed_after_pair']=packaging.clean_generated_products(extracted,baseline)
    except (OSError,ValueError,KeyError,RuntimeError,subprocess.SubprocessError) as error:
        report['error']=type(error).__name__+': '+str(error)
    finally: save()
    print(json.dumps({key:report.get(key) for key in ('ok','application_ok','observation_complete','error')}))
    return 0 if report['ok'] else 1

if __name__=='__main__': raise SystemExit(main())
