#!/usr/bin/env python3
"""Isolated Windows glow comparison; no Main or owner qualification."""
from pathlib import Path
import argparse, hashlib, json, os, sys
import probe_foundation_display_split as staging
import run_godot_regressions as runner
import run_windows_godot_regressions as windows
ROOT=windows.ROOT
EXTRA=('scripts/glow_presentation_cache.gd','shaders/glow_composite.gdshader','tests/probe_foundation_glow_cache.gd')
REFERENCE='3bf74ea8efbfa90469da2885f8953f3c33d4293e33ad1b8a1ac41b844821a208'
def require(value,message):
    if not value:raise RuntimeError(message)
def validate(text,smoke,candidate,expected_driver="opengl3_angle"):
    def tagged(tag):return [json.loads(line[len(tag):]) for line in text.splitlines() if line.startswith(tag)]
    def valid(row):return row.get('valid') is True and row.get('max_rgba8_code_delta',256)<=1 and row.get('max_relative_rgb',1)<=1/512 and row.get('max_alpha',1)==0
    footer=tagged('FOUNDATION_GLOW_CACHE ');rows=tagged('FOUNDATION_GLOW_CACHE_ROW ')
    program=tagged('FOUNDATION_GLOW_CACHE_PROGRAM ');natural=tagged('FOUNDATION_GLOW_CACHE_NATURAL ')
    expected=[(kind,phase) for kind in ('quiet','sparse','dense','edge') for phase in range(1 if smoke else 4)]
    require(staging.hdr_readback_control_complete(text),'Lossless HDR self-test failed')
    require(len(footer)==1 and footer[0].get('failures')==0,'Glow assertions failed')
    require(footer[0].get('rows')==len(expected) and footer[0].get('smoke') is smoke and footer[0].get('program_rows')==3 and footer[0].get('driver')==expected_driver,'Renderer or population changed')
    require(footer[0].get('candidate_sha256')==candidate and footer[0].get('reference_sha256')==REFERENCE,'Source mismatch')
    require([(r.get('kind'),r.get('phase')) for r in rows]==expected,'Row order changed')
    require(all(valid(r) and valid(r.get('first',{})) for r in rows),'First/steady pixel bounds failed')
    require([r.get('phase') for r in program]==[0,1,2] and all(valid(r.get('first',{})) for r in program),'Live program failed')
    require(program[0]['first']['direct_sha256']==program[2]['first']['direct_sha256'] and program[0]['first']['direct_sha256']!=program[1]['first']['direct_sha256'],'Live program did not change and restore')
    require([(r.get('kind'),r.get('cached')) for r in natural]==[(k,c) for k in ('quiet','sparse','dense','edge') for c in (True,False,False,True)],'ABBA changed')
    require(all(len(r.get('frames',[]))==(3 if smoke else 60) and all(f.get('drawn_delta')==1 and f.get('usec',0)>0 for f in r['frames']) for r in natural),'Natural actual draws incomplete')
    return {'footer':footer[0],'rows':rows,'program':program,'natural':natural}
def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--godot-archive',type=Path,required=True);p.add_argument('--expected-source',required=True);p.add_argument('--output',type=Path,required=True)
    args=p.parse_args();out=args.output.resolve();out.mkdir(parents=True,exist_ok=True)
    report={'schema':'cybersand.foundation.glow-stencil-experiment.v1','status':'running','errors':[],'cases':[],
      'application_qualification':False,'scope':'Actual emission SubViewport and unchanged 13-tap glow. Same source/display resolutions. First/steady HDR, live program, separate natural ABBA. No selected Main integration or owner FPS.'}
    receipt=out/'experiment.json';inputs={};staged=None;old_root=runner.ROOT
    try:
        require(sys.platform=='win32','Actual Windows required')
        with windows.metadata_budget():
            source=windows.git(ROOT,'rev-parse','HEAD').decode().strip();require(source==args.expected_source,'Source mismatch')
            report.update(source_commit=source,source_tree=windows.git(ROOT,'rev-parse','HEAD^{tree}').decode().strip())
            godot,report['godot_identity']=windows.prepare_godot(args.godot_archive.resolve())
            staged,inputs=staging.stage_palette_project(out,cache_probe=True)
            for name in EXTRA:
                data=windows.git(ROOT,'show','HEAD:godot/'+name);require(data==(ROOT/'godot'/name).read_bytes(),'Working input drift')
                (staged/'godot'/name).write_bytes(data);inputs[name]=hashlib.sha256(data).hexdigest()
            reference=windows.git(ROOT,'show',staging.P3+':godot/shaders/glow_composite.gdshader')
            require(hashlib.sha256(reference).hexdigest()==REFERENCE,'Frozen reference drift');(out/'reference.gdshader').write_bytes(reference)
        report['inputs']=inputs;runner.ROOT=staged
        env={k:v for k,v in os.environ.items() if not k.startswith('CYBERSAND_')}
        for key,name in [('APPDATA','roaming'),('LOCALAPPDATA','local')]:
            target=out/'profile'/name;target.mkdir(parents=True);env[key]=str(target)
        env.update(CYBERSAND_SOURCE_REVISION=source,CYBERSAND_FOUNDATION_GLOW_REFERENCE=str(out/'reference.gdshader'))
        for smoke in (True,False):
            directory=out/('smoke' if smoke else 'full');directory.mkdir()
            flags=('--rendering-driver','opengl3_angle','--script','res://tests/probe_foundation_glow_cache.gd')
            if smoke:flags+=('--','--foundation-glow-smoke')
            case=runner.Case('probe_foundation_glow_cache',flags,180 if smoke else 420,30.0,True)
            record,failed=runner.run_case(str(godot),case,directory,'preflight' if smoke else 'case',env={**env,'CYBERSAND_TEST_ARTIFACT_DIR':str(directory/'frames')})
            report['cases'].append(record);runner.write_json(receipt,report);require(not failed,'Glow process failed; raw evidence retained')
            log=directory/'probe_foundation_glow_cache.log'
            report['smoke' if smoke else 'full']={'log_sha256':runner.sha256(log),'result':validate(log.read_text(encoding='utf-8',errors='replace'),smoke,inputs['shaders/glow_composite.gdshader'])}
        report['status']='passed'
    except Exception as error:
        report['status']='failed';report['errors'].append(repr(error));print(repr(error),file=sys.stderr)
    finally:
        runner.ROOT=old_root
        report['source_drift']=[n for n,h in inputs.items() if runner.sha256(staged/'godot'/n)!=h]
        if report['source_drift']:report['status']='failed'
        runner.write_json(receipt,report)
    return int(report['status']!='passed')
if __name__=='__main__':raise SystemExit(main())
