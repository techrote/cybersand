#!/usr/bin/env python3
"""Calibrate external observations against the original whole-Q API helper."""
from __future__ import annotations
import argparse,hashlib,json,os,sys
from pathlib import Path
from types import SimpleNamespace


def require(v,m):
    if not v:raise ValueError(m)


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--root',type=Path,required=True);p.add_argument('--observer-exe',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();root=a.root.resolve();out=a.output.resolve();out.mkdir(parents=True,exist_ok=False)
    sys.path[:0]=[str(root/'tools/admission_003/completion_005'),str(root/'tools/admission_003/material_domain'),str(root/'tools/ci')]
    import compiler_common_terms as source
    import angle_program_probe as probe
    from read_compiler_events import read_events
    from observer_custody import verify
    from download_godot_custody import extract
    from performance_history import GitHub
    report={'schema':'cybersand.completion005.compiler-observer-calibration.v1','status':'FAIL','application_admission':False,'original_api_watchdog_seconds':180,'errors':[]}
    try:
        report['observer_custody']=verify(root);report['observer_executable']=probe.identity(a.observer_exe.resolve(strict=True))
        client=GitHub(os.environ['GITHUB_TOKEN'],timeout=300);metadata=client.json(f'/repos/techrote/cybersand/actions/artifacts/{source.ARTIFACT}')
        require(metadata['id']==source.ARTIFACT and metadata['digest']=='sha256:'+source.ARCHIVE_SHA256 and metadata['workflow_run']['id']==source.RUN and metadata['workflow_run']['head_sha']==source.APPLICATION,'Original provider identity differs')
        raw=client.request(f'/repos/techrote/cybersand/actions/artifacts/{source.ARTIFACT}/zip',limit=2*1024*1024)
        require(len(raw)==source.ARCHIVE_BYTES and source.sha(raw)==source.ARCHIVE_SHA256,'Original archive differs');(out/'original.zip').write_bytes(raw);extract(raw,out/'original');report['original_provider']=metadata
        original=out/'original/completion-002-program-off';input_file=original/'extracted/program-000/input.hlsl';expected=original/'extracted/program-000/pixels-0.dxbc'
        require(source.sha(input_file.read_bytes())==source.INPUT_SHA256 and source.sha(expected.read_bytes())==source.DXBC_SHA256,'Original complete control inputs differ')
        compiler=Path(os.environ['SystemRoot'])/'System32/D3DCompiler_47.dll';report['compiler']=probe.identity(compiler);require(report['compiler']['sha256']==source.COMPILER_SHA256,'Actual system compiler differs')
        require(probe.build(SimpleNamespace(expected_source='325afcd413bd47b105d587008f2564b53578319e',output=out/'build'))==0,'Original API helper build failed')
        build=json.loads((out/'build/build.json').read_text());helper=Path(build['executable']['path']);environment=os.environ|{'_NO_DEBUG_HEAP':'1','C005_OBSERVED_EXECUTABLE':str(helper),'C005_COMPILER_EVENT_OUTPUT':str(out/'events'),'C005_SYSTEM_COMPILER':str(compiler),'C005_OBSERVER_WATCHDOG_SECONDS':'180'}
        command=[str(a.observer_exe.resolve()),str(input_file),str(expected),str(out/'compiled.dxbc'),str(compiler),'WARP'];log=out/'original-helper.jsonl'
        with log.open('wb') as stream:code,timed_out=probe.bounded_process(command,cwd=out,env=environment,stdout=stream,timeout=180)
        require(not timed_out and code==0 and source.sha((out/'compiled.dxbc').read_bytes())==source.DXBC_SHA256,'Original helper did not reproduce entire Q DXBC naturally')
        events=[json.loads(line) for line in log.read_text().splitlines()];phases=[r for r in events if r.get('event')=='phase_end' and r.get('phase')=='D3DCompile'];require(len(phases)==1 and phases[0]['hresult']==0,'Original compiler timer marker differs')
        trace=read_events(out/'events');observed=[c for c in trace['calls'] if c['input_sha256']==source.INPUT_SHA256]
        require(len(observed)==1 and observed[0]['return']['hresult']==0 and trace['termination']['exit_code']==0,'Control compiler call absent/duplicated/failed')
        require(observed[0]['flags']==49152 and observed[0]['flags2']==0 and observed[0]['macros']==[{'name':'ANGLE_ENABLE_LOOP_FLATTEN','definition':'1'}] and observed[0]['profile']=='ps_5_0','Original x64 compiler argument boundary differs')
        difference=phases[0]['wall_seconds']-observed[0]['return']['wall_seconds'];require(-0.01<=difference<=0.5,'External entry/return duration differs from original API boundary by over0.5 seconds')
        require(probe.identity(compiler)==report['compiler'] and probe.identity(helper)==build['executable'] and probe.identity(a.observer_exe.resolve(strict=True))==report['observer_executable'],'Actual control binaries changed')
        require(verify(root)==report['observer_custody'],'External observer source changed')
        report.update(status='PASS whole-Q compiler call and original timer calibration',trace=trace,original_api_seconds=phases[0]['wall_seconds'],external_seconds=observed[0]['return']['wall_seconds'],boundary_difference_seconds=difference,complete_Q_dxbc_sha256=source.DXBC_SHA256)
    except Exception as error:
        report['errors'].append(type(error).__name__+': '+str(error) if isinstance(error,(ValueError,KeyError)) else type(error).__name__+' external operation failed; retained logs available')
    (out/'calibration.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps({'status':report['status'],'errors':report['errors']}));return 0 if report['status'].startswith('PASS') else 1
if __name__=='__main__':raise SystemExit(main())
