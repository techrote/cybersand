"""Source-bound diagnostic of the preserved CC82 Mixed2048 halt; no acceptance gate."""
from __future__ import annotations
import argparse,hashlib,json,os,shutil,subprocess,sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(ROOT/'tools/pubpres_final_recovery'))
from identity import digest
from retained_runtime import make_binding,validate_runtime,BINDING
from run_campaign import source_identity
from run_comparison import prepare
from run_focus import ENGINE_SHA256,write_json
from observer_support import execute_with_resources
from run_sustained_owner import launcher_settings
sys.path.insert(0,str(ROOT/"tools/ci"))
from run_windows_godot_regressions import prepare_godot

SOURCE='cc82ceaf38d666233cd24918279dbdbd5e2af4b2'
NATIVE='0fa95cd8b99501b8f428e659d9ec679fce33e969531b50a74b3d4a58df6ba4e8'
REQUEST='.github/pubpres-mixed-pause-diagnostic-request.json'

def need(ok,message):
    if not ok:raise ValueError(message)

def git(*args):return subprocess.check_output(['git','-C',str(ROOT),*args],text=True).strip()

def committed_digest(driver,relative):
    raw=subprocess.check_output(['git','-C',str(ROOT),'show',driver+':'+relative])
    need((ROOT/relative).read_bytes()==raw,'Diagnostic source differs from committed LF bytes: '+relative)
    return hashlib.sha256(raw).hexdigest()

def request_record(driver,replicate):
    return {'schema':'pubpres-mixed-pause-diagnostic-request-v1','driver_commit':driver,'application_commit':SOURCE,
              'native_run':46132881112,'native_attempt':1,'native_artifact_id':15258800849,
              'native_artifact_sha256':'526238d54b20b6b288b314ae22543429bd11984a9c242d64b93a4ed7cca02ded',
              'native_sha256':NATIVE,'engine_sha256':ENGINE_SHA256['windows'],
              'original_workload_sha256':committed_digest(driver,'tools/pubpres_final_recovery/sustained_owner.gd'),
              'diagnostic_sha256':committed_digest(driver,'tools/pubpres_mainline/mixed_pause_diagnostic.gd'),'workers':4,'duration_usec':300000000,'replicate':replicate}

def preflight():
    request=json.loads((ROOT/REQUEST).read_bytes())
    parent=git('rev-parse','HEAD^')
    need(git('diff','--name-only',parent,'HEAD').splitlines()==[REQUEST], 'Request must be a separate sealed child of reviewed diagnostic code')
    expected=request_record(parent,request.get('replicate'))
    need(request==expected and type(request['replicate']) is int and 1<=request['replicate']<=3,'Unregistered diagnostic scope or sealed bytes')
    need(git('status','--porcelain','--untracked-files=no')=='','Diagnostic driver changed after sealing')
    return request

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source',type=Path,required=True)
    parser.add_argument('--runtime',type=Path,required=True)
    parser.add_argument('--godot-archive',type=Path,required=True)
    parser.add_argument('--output',type=Path,required=True)
    args=parser.parse_args()
    request=preflight()
    source=source_identity(args.source.resolve())
    need(source['source_commit']==SOURCE,'Diagnostic application differs from preserved CC82')
    output=args.output.resolve();output.mkdir(parents=True,exist_ok=False)
    bound=output/'bound-runtime';shutil.copytree(args.runtime,bound)
    write_json(bound/BINDING,make_binding(args.source,source,args.runtime,target_platform='windows'))
    source['native_runtime']=validate_runtime(args.source,source,bound,False)
    need(source['native_runtime']['binary_sha256']==NATIVE,'Original Mixed2048 binary differs')
    wrapper,engine_record=prepare_godot(args.godot_archive.resolve())
    engine=wrapper.parent/'Godot_v4.7-stable_win64.exe'
    need(digest(engine)==ENGINE_SHA256['windows'],'Official engine differs')
    selected={'architecture':'stock_safe','engine':'stock','render_thread':'safe','actual_submission':0,'render_lookahead':0}
    launcher=launcher_settings('mixed2048',selected)
    config=launcher['config'].replace('[cybersand]','[cybersand]\nnative_worker_threads=4')
    override=output/'override.cfg';override.write_text(config,encoding='utf8')
    overlays={'tests/pubpres_playability_owner_start.gd':ROOT/'tools/pubpres_recovery_windows/owner_start.gd',
              'tests/pubpres_sustained_original.gd':ROOT/'tools/pubpres_final_recovery/sustained_owner.gd',
              'tests/pubpres_sustained_owner.gd':HERE/'mixed_pause_diagnostic.gd','override.cfg':override}
    campaign={'overlay_sha256':{key:digest(path) for key,path in overlays.items()}}
    project=prepare(args.source,source,output/'template',campaign,engine,None,overlay_sources=overlays)
    folder=output/'mixed2048'
    settings={**launcher['settings'],**{key:'1' for key in ('CYBERSAND_WORKBENCH_FLIGHT_PACING','CYBERSAND_WORKBENCH_COUPLING_CLOCK','CYBERSAND_WORKBENCH_EMPTY_EFFECTS')},
              'CYBERSAND_PLAYABILITY_OWNER_RECEIPT':str(folder/'startup.json')}
    arguments=['--path',str(project),'--rendering-method','gl_compatibility','--rendering-driver','opengl3_angle','--render-thread','safe','--audio-driver','Dummy','--script','res://tests/pubpres_sustained_owner.gd']
    report={'schema':'pubpres-mixed-pause-diagnostic-result-v1','request':request,'application':source,'engine':engine_record,
            'driver_commit':git('rev-parse','HEAD'),'overlay_sha256':campaign['overlay_sha256'],
            'scope':'Original inherited300s actions and production simulation. Supplemental main-owned/copy-only pause observations; no gameplay acceptance or timing attribution.',
            'complete':False,'gameplay_acceptance':'NOT_EVALUATED','original_failure_preserved':{'run':46194007106,'job':141141074475,'artifact':15283894026},'failures':[]}
    write_json(output/'SUMMARY.json',report)
    try:
        try:
            process=execute_with_resources(engine,arguments,folder,SOURCE,settings,660)
        except ValueError as error:
            process=json.loads((folder/'process.json').read_bytes())
            report['original_process_refusal']=str(error)
        report['process']=process
        logs=(folder/'stdout.log').read_text()+(folder/'stderr.log').read_text()
        need(process['exit_code'] in (0,1) and not process['timed_out'] and not process['surviving_children_at_exit']
             and not any(text in logs for text in ('SCRIPT ERROR:','Parse Error:','Failed to load script','Failed loading resource:')), 'Diagnostic process failed beyond original action refusal')
        ready=json.loads((folder/'startup.json').read_bytes())
        session=json.loads((folder/'session.json').read_bytes())
        rows=[json.loads(line) for line in (folder/'pause-diagnostic.jsonl').read_text().splitlines()]
        need(ready['native_sha256']==NATIVE and ready['source_commit']==session['source']==SOURCE
             and ready['wave_flow']['workers_requested']==4 and ready['engine_sha256']==ENGINE_SHA256['windows']
             and ready['render_driver']=='opengl3_angle' and ready['render_thread_inline'] is True,'Actual diagnostic population differs')
        need(rows and rows[0]['event']=='identity' and len(rows)<=1024 and rows[0]['process_id']==ready['process_id']==session['process_id']==process['observed_application_pid'], 'Diagnostic observer identity or bounded rows differ')
        report.update(complete=True,original_workload_failures=session['failures'],original_workload_duration_usec=session['ended_usec']-session['began_usec'],
                      pause_states=[row for row in rows[1:] if row['paused'] or row['native_refusal'] or row['frame_error'] or row['snapshot_failed']],
                      startup_sha256=digest(folder/'startup.json'),session_sha256=digest(folder/'session.json'),diagnostic_sha256=digest(folder/'pause-diagnostic.jsonl'))
    except Exception as error:report['failures'].append(str(error))
    write_json(output/'SUMMARY.json',report)
    print(json.dumps({'diagnostic_complete':report['complete'],'original_workload_failures':report.get('original_workload_failures'),'failures':report['failures']}))
    return int(not report['complete'])
if __name__=='__main__':raise SystemExit(main())
