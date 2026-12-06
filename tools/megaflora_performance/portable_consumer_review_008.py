#!/usr/bin/env python3
"""Reread actual extracted Workbench evidence without rerunning the application."""
import argparse
import hashlib
import io
import json
from pathlib import Path, PureWindowsPath
import re
import struct
import subprocess
import zipfile

SCENES=['wetland-succession','alpine-conifers','fungal-underworld','mangrove-delta','redwood-valley','riparian-woodland','redwood-ravine','epiphyte-canyon']
SCENES=['megaflora006-'+s for s in SCENES]
def sha(data):return hashlib.sha256(data).hexdigest()
def main(a):
    report={'schema':'cybersand.megaflora008.extracted-owner-review.v1','status':'PENDING','workflow_run':a.run,'consumer_artifact_id':a.artifact_id,
            'consumer_artifact_sha256':a.sha,'physical_owner_acceptance':False,'runtime_publication_eligible':False,
            'scope':'Actual compiler-free extracted owner consumer; source/payload custody remains a separately required complete byte review'}
    problems=[]
    def check(test,label):
        if not test:problems.append(label)
    try:
        raw=Path(a.consumer).read_bytes()
        if sha(raw)!=a.sha:raise ValueError('Consumer outer artifact identity differs')
        producer=Path(a.producer).read_bytes()
        if sha(producer)!=a.producer_sha:raise ValueError('Producer outer artifact identity differs')
        with zipfile.ZipFile(io.BytesIO(producer)) as outer:
            identity=json.loads(outer.read('CyberSand-Living-Landscapes-008-Windows.identity.json'))
            package=outer.read('CyberSand-Living-Landscapes-008-Windows.zip')
            if sha(package)!=identity['archive_sha256']:raise ValueError('Producer owner archive identity differs')
        with zipfile.ZipFile(io.BytesIO(package)) as p:
            m=json.loads(p.read('candidate-manifest.json'))
            if sha(p.read('candidate-manifest.json'))!=identity['manifest_sha256']:raise ValueError('Producer manifest identity differs')
            source=m['source_commit'];report.update(source_commit=source,native_sha256=m['native_sha256'],package_identity=identity,packaging_apparatus=m['packaging_apparatus'])
            with zipfile.ZipFile(io.BytesIO(raw)) as z:
                execution=json.loads(z.read('execution.json'));report['execution']=execution
                workflow=('.github/workflows/megaflora-008-portable-policy1.yml' if 'presentation_policy' in m
                          else '.github/workflows/megaflora-008-portable.yml')
                workflow_bytes=subprocess.check_output(['git','show',m['packaging_apparatus']+':'+workflow],cwd=Path(__file__).resolve().parents[2])
                workflow_text=workflow_bytes.decode()
                check('Payload verified; Draft/HOLD' in z.read('shipped-launcher.log').decode('utf-8-sig'),'Actual shipped verification launcher did not report payload verification')
                check('application-error.txt' not in z.namelist(),'Actual qualification launcher reported an execution failure')
                if 'evidence/telemetry-exit.json' in workflow_text:
                    check(all(name in z.namelist() for name in ('telemetry-entry.json','telemetry-exit.json')),'Actual after-execution integrity control-flow receipt is missing')
                    report['immutable_integrity_control_flow']={
                        'workflow_path':workflow,'workflow_sha256':sha(workflow_bytes),
                        'apparatus_commit':m['packaging_apparatus'],
                        'entry_telemetry_sha256':sha(z.read('telemetry-entry.json')) if 'telemetry-entry.json' in z.namelist() else None,
                        'exit_telemetry_sha256':sha(z.read('telemetry-exit.json')) if 'telemetry-exit.json' in z.namelist() else None,
                        'scope':'The authenticated workflow emits exit telemetry only after independent full extracted-payload verification and the original ZIP SHA256 check. Its actual final job conclusion remains a separately required API join.'}
                if 'presentation_policy' in m:
                    policy=m['presentation_policy'];effective=json.loads(z.read('effective-environment.json'));observed=effective['effective_environment']
                    check(effective['mode']=='Qualification' and effective['source_commit']==source and effective['native_sha256']==m['native_sha256'],'Effective presentation source/mode differs')
                    check(effective['policy']==policy and execution.get('presentation_policy')==policy['id'],'Effective presentation policy differs')
                    check(set(observed)==set(policy['observed_environment_selectors']),'Effective environment selector population differs')
                    check(observed==execution.get('effective_environment'),'Effective environment receipts disagree')
                    check(observed.get('CYBERSAND_WORKBENCH_EMPTY_EFFECTS')=='1' and observed.get('CYBERSAND_SOURCE_REVISION')==source and observed.get('MEGAFLORA_SOURCE_SHA')==source,'Effective presentation policy was not applied')
                    check(observed.get('MEGAFLORA_007_SCENE') in (None,''),'Extracted population was narrowed')
                    check(all(value in (None,'') for key,value in observed.items() if key.startswith('CYBERSAND_') and key not in ('CYBERSAND_WORKBENCH_EMPTY_EFFECTS','CYBERSAND_SOURCE_REVISION')),'An unregistered CYBERSAND option was inherited')
                    check(effective['profile']==observed['APPDATA']==observed['LOCALAPPDATA'],'Fresh qualification profile differs')
                    profile=PureWindowsPath(effective['profile']);project=PureWindowsPath(effective['private_project'])
                    working=PureWindowsPath(effective['working_directory'])
                    path_entries=[PureWindowsPath(value) for value in effective['application_process_path'].split(';')]
                    package_root=path_entries[0]
                    check(profile.name=='profile' and project.name=='godot' and profile.parent==project.parent and
                          re.fullmatch(r'[0-9a-f]{32}',profile.parent.name) is not None,'Fresh private-project/profile generation differs')
                    check(not profile.is_relative_to(package_root) and not project.is_relative_to(package_root),
                          'Execution mutated or reused the immutable extraction as its private project/profile')
                    check(re.fullmatch(r'unrelated-cwd-[0-9a-f]{32}',working.name) is not None and
                          not working.is_relative_to(package_root) and not project.is_relative_to(working),
                          'Actual invocation was not from the separately generated unrelated working directory')
                    check(len(path_entries)==5 and path_entries[1]==path_entries[2]/'System32' and
                          path_entries[3]==path_entries[2]/'System32/Wbem' and
                          path_entries[4]==path_entries[2]/'System32/WindowsPowerShell/v1.0',
                          'Actual application inherited development tools outside its registered owner PATH')
                    report['effective_presentation_environment']=effective
                    report['fresh_extraction_context']={'private_project':str(project),'fresh_profile':str(profile),
                        'unrelated_working_directory':str(working),'immutable_extraction':str(package_root),
                        'application_path_entries':[str(value) for value in path_entries],
                        'actual_profile_and_unrelated_cwd_receipts_authenticated':True}
                else:
                    # Policy0 records PATH, but not the generated profile/cwd.
                    # Keep observed data distinct from source control flow.
                    owner_bytes=p.read('owner.ps1');owner_text=owner_bytes.decode('utf-8-sig')
                    path_entries=[PureWindowsPath(value) for value in execution.get('application_process_path','').split(';')]
                    actual_path_ok=(len(path_entries)==5 and path_entries[1]==path_entries[2]/'System32' and
                        path_entries[3]==path_entries[2]/'System32/Wbem' and
                        path_entries[4]==path_entries[2]/'System32/WindowsPowerShell/v1.0')
                    check(actual_path_ok,'Actual policy0 application inherited development tools outside its registered owner PATH')
                    owner_markers=("$run=Join-Path $runRoot ([Guid]::NewGuid().ToString('N'))",
                        "$profile=if ($Mode -eq 'Qualification') {Join-Path $run 'profile'}",
                        '$env:APPDATA=$profile','$env:LOCALAPPDATA=$profile')
                    workflow_markers=('Push-Location $unrelated','-Mode Qualification',
                        "('unrelated-cwd-'+[Guid]::NewGuid().ToString('N'))")
                    check(all(marker in owner_text for marker in owner_markers) and
                          all(marker in workflow_text for marker in workflow_markers),
                          'Policy0 authenticated fresh-profile or unrelated-cwd source control flow differs')
                    report['fresh_extraction_context']={
                        'actual_profile_and_unrelated_cwd_receipts_authenticated':False,
                        'actual_profile_and_cwd_pathnames_recorded':False,
                        'application_path_entries':[str(value) for value in path_entries],
                        'actual_application_path_authenticated':actual_path_ok,
                        'owner_apparatus_sha256':sha(owner_bytes),'workflow_sha256':sha(workflow_bytes),
                        'scope':'The actual application PATH is recorded in execution.json. Fresh GUID profile and unrelated working directory follow the authenticated executed owner/workflow control flow; their generated pathnames were not emitted by this original policy0 apparatus. The actual successful final job conclusion remains a separately required API join.'}
                test='008' if m.get('graphical_apparatus') else '007'
                for gate in ('recipes','recipes_original_10','recipes_original_13','app_'+test,'original_deadlines'):
                    check(execution.get(gate)==0,'Executable/reduction gate '+gate+' did not pass')
                check(z.read('native-exit.txt').decode('utf-8-sig').strip()=='native_exit=0','Extracted native process did not exit zero')
                native=json.loads(z.read('fixed-time-candidate-w1/recovery.json'));report['native_recovery']=native
                check(native['source_label']==source and native['configured_workers']==1 and native['protocol']=='fixed-time-disturbance','Extracted native identity differs')
                check(native['completed_ticks']==16384,'Extracted fixed-A process did not complete its original tick window')
                d=json.loads(z.read('frames-'+test+'/megaflora-app-readback.json'));ident=d['source_identity']
                check(d['ok'] and d['native_backend'] and not d['failures'] and d['display']!='headless','Displayed native Workbench failed')
                check(ident['source_sha']==source and ident['native_sha256']==ident['expected_native_sha256']==m['native_sha256'],'Displayed source/native identity differs')
                check(ident['living_landscapes_007_app_sha256']==m['files_sha256']['godot/tests/test_living_landscapes_007_app.gd'],'Retained cut/Undo source differs')
                if test=='008':
                    check(ident['living_landscapes_008_app_sha256']==m['graphical_apparatus']['sha256'],'008 graphical apparatus differs')
                    check(ident['living_landscapes_008_witnesses_sha256']==m['graphical_apparatus']['witness_helper_sha256'],'008 witness apparatus differs')
                for field in ('landscapes','frames','comparison_frames','workbench_frame_observations'):check(len(d[field])==8,'Incomplete graphical population '+field)
                scenes={row['scene']:row for row in d['landscapes']};times={row['scene']:row for row in d['workbench_frame_observations']}
                check(set(scenes)==set(times)==set(SCENES),'Registered landscape identities differ')
                frames=[]
                for f in d['frames']+d['comparison_frames']:
                    content=z.read('frames-'+test+'/'+f['file']);check(sha(content)==f['sha256'],'PNG hash differs '+f['file'])
                    check(content[:8]==b'\x89PNG\r\n\x1a\n','Non-PNG capture '+f['file']);width,height=struct.unpack('>II',content[16:24]);check([width,height]==[f['width'],f['height']],'PNG dimensions differ')
                    w=f['publication_witness'];check(w['native_revision']==w['uploaded_revision'] and w['world_generation']==w['uploaded_world_generation'],'Displayed native publication identity differs '+f['file'])
                    frames.append({**f,'independent_hash_and_dimensions_verified':sha(content)==f['sha256'] and [width,height]==[f['width'],f['height']]})
                rows=[]
                for sid in SCENES:
                    if sid not in scenes or sid not in times:continue
                    scene=scenes[sid];t=times[sid];large=sid.endswith(('redwood-valley','redwood-ravine'));target=4096 if large else 2048;deadline=1200 if large else 600
                    passed=t['completed_window'] and t['target_semantic_ticks']==target and t['semantic_ticks']>=target and t['historical_deadline_seconds']==deadline and t['elapsed_seconds']<=deadline and t['historical_deadline_passed']
                    check(passed,'Original graphical deadline failed: '+sid)
                    check(scene['ordinary_workbench'] and scene['native_backend']=='CyberNativeCellWorld' and scene['last_tick']-scene['first_tick']>=target,'Displayed native growth window differs: '+sid)
                    check(scene['counts_after']['megaflora_cells']>scene['counts_before']['megaflora_cells']>0,'Landscape did not grow beyond actual seeds: '+sid)
                    reopens=[r for r in d['authored_transitions'] if r['scene']==sid+'-authored-reopen']
                    check(len(reopens)==1,'Native reopen transition is missing/ambiguous: '+sid)
                    if len(reopens)!=1:continue
                    reopened=reopens[0];check(reopened['request_applied'] and reopened['request_serial']==reopened['applied_request_serial']>0 and reopened['world_generation']>scene['world_generation'] and reopened['native_tick']==0,'Generation-qualified authored reopen differs: '+sid)
                    row={'scene':sid,'timing':t,'original_deadline_passed':bool(passed),'original_deadline_seconds':deadline,'authored_reopen':reopened}
                    if test=='008':
                        cut=scene.get('ordinary_eraser_cut',{});after=scene.get('post_reopen_evolution',{})
                        check(scene.get('authored_save_reopen') and scene.get('exact_live_state_continuation_claimed') is False,'Authored reopen is missing or falsely called live state: '+sid)
                        check(cut.get('undo_restored_material') and cut.get('after_material')==0 and 167<=cut.get('before_material',-1)<=197,'Meaningful native cut/Undo differs: '+sid)
                        if 'coordinate' in cut:check(all(0<=cut['coordinate'][i]<scene['extent'][i] for i in range(2)),'Native cut outside actual world: '+sid)
                        if not after:check(False,'Missing post-reopen evolution: '+sid)
                        else:
                            changed=any(after['counts_before']['counts'][i]!=after['counts_after']['counts'][i] for i in range(167,198))
                            check(after['native_backend']=='CyberNativeCellWorld' and after['world_generation']==reopened['world_generation'],'Post-reopen native owner differs: '+sid)
                            check(after['requested_ticks']==128 and after['last_tick']-after['first_tick']>=128 and after['elapsed_seconds']<=120 and after['watchdog_seconds']==120,'Post-reopen actual evolution window differs: '+sid)
                            check(0<after['counts_before']['megaflora_cells']<=scene['seed_edits'] and changed and after['biological_population_changed'] and after['exact_live_state_continuation_claimed'] is False,'Post-reopen biological evidence differs: '+sid)
                            for census in (after['counts_before'],after['counts_after']):check(len(census['counts'])==198 and sum(census['counts'])==scene['extent'][0]*scene['extent'][1] and sum(census['counts'][167:198])==census['megaflora_cells'],'Post-reopen complete census differs: '+sid)
                        row.update(cut=cut,post_reopen_evolution=after)
                    else:row['cut_scope']='Original007 source assertions only; missing per-scene metadata is retained'
                    rows.append(row)
                log=z.read('app-'+test+'.log').decode('utf-8-sig');assertions=[line for line in log.splitlines() if line.startswith('ART_UNDO_CHECK ')]
                check('Godot Engine v4.7.stable.official.5b4e0cb0f' in log and ident['godot']=='4.7-stable (official)',
                      'Actual engine version differs from the registered Godot4.7 Compatibility runtime')
                check(len(assertions)==d['checks'] and all(line.endswith(' true') for line in assertions),'Actual source assertion log differs')
                check(not re.search(r'SCRIPT ERROR:|Parse Error:|Failed to load script|Failed loading resource:',log),'Actual graphical log contains source errors')
                report.update(functional_checks=d['checks'],functional_failures=d['failures'],native_backend=d['native_backend'],display=d['display'],source_identity=ident,verified_frames=frames,scenes=rows,original_deadline_failures=[r['scene'] for r in rows if not r['original_deadline_passed']],renderer=next((line for line in log.splitlines() if line.startswith('OpenGL API')),'missing'),natural_shutdown_scope='Source-bound mounted Workbench queues/frees its host and calls quit after its checks; the actual observed process exit is retained in execution')
                report['engine_payload_binding']={
                    'console_executable':'Godot_v4.7-stable_win64_console.exe',
                    'console_sha256':m['files_sha256']['Godot_v4.7-stable_win64_console.exe'],
                    'gui_sha256':m['files_sha256']['Godot_v4.7-stable_win64.exe'],
                    'console_role':'Absolute-path shipped launcher invoked by the authenticated owner script',
                    'gui_role':'Separately hash-verified engine payload; this consumer does not emit a separate OS.get_executable_path binary hash',
                    'actual_engine_version':ident['godot'],'renderer':report['renderer'],
                    'basis':'The authenticated shipped owner script executes the absolute console path within the fully verified immutable extraction; actual engine version, displayed renderer, source and native readbacks corroborate it. Complete producer byte custody remains a required separate join.'}
                for receipt in ('telemetry-entry.json','telemetry-exit.json'):
                    if receipt in z.namelist():report[receipt.removesuffix('.json')]=json.loads(z.read(receipt))
                for receipt in ('graphical-reduction-error.txt','application-error.txt','shipped-launcher.log'):
                    if receipt in z.namelist():report[receipt]=z.read(receipt).decode('utf-8-sig')
                report.update(status='PASS-EXTRACTED-GRAPHICAL-SCOPE' if not problems else 'FAIL-EXTRACTED-GRAPHICAL-SCOPE',failures=problems)
    except BaseException as error:
        report.update(status='FAIL-REVIEW',failures=problems,error=str(error));raise
    finally:Path(a.output).write_text(json.dumps(report,sort_keys=True,indent=2)+'\n')
    print(json.dumps({key:report[key] for key in ('status','source_commit','functional_checks','original_deadline_failures','failures')},indent=2))
    return report['status']=='PASS-EXTRACTED-GRAPHICAL-SCOPE'

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    for name in ('consumer','sha','producer','producer-sha','run','artifact-id','output'):p.add_argument('--'+name,required=True)
    raise SystemExit(0 if main(p.parse_args()) else 1)
