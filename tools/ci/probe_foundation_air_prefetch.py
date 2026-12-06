#!/usr/bin/env python3
"""Isolated source-frozen Air prefetch proof and subsequent same-process ABBA."""
from pathlib import Path
from dataclasses import replace
import argparse, hashlib, json, os, shutil, sys
import run_windows_godot_regressions as windows
import run_godot_regressions as runner
import execution_policy
Q = '72cbe312f2dbb7b979719e94571031677084a03c'
Q_SHADER = '03a49d5316f232281b479da516aba544826e03e5cc2d5f8176229984e6f7500f'
ROOT = windows.ROOT
FILES = ('scripts/material_appearance_lut.gd','scripts/palette_shader_selector.gd',
         'scripts/palette_presentation_cache.gd','shaders/material_palette.gdshader',
         'tests/probe_foundation_palette_prepass.gd','tests/probe_foundation_air_prefetch.gd',
         'tests/hdr_framebuffer_readback.gd')
def records(text, marker):
    return [json.loads(line[len(marker):]) for line in text.splitlines() if line.startswith(marker)]
def validate(directory, mode, candidate_sha):
    text = (directory/'probe_foundation_air_prefetch.log').read_text(encoding='utf-8',errors='replace')
    control=records(text,'FOUNDATION_AIR_HDR_CONTROL ')
    if len(control)!=1 or control[0].get('ok') is not True or control[0].get('differences')!=[]: return False
    if mode=='benchmark':
        rows=records(text,'FOUNDATION_AIR_BENCHMARK_ROW '); footers=records(text,'FOUNDATION_AIR_BENCHMARK ')
        return (len(rows)==8 and len(footers)==1 and footers[0].get('failures')==0 and footers[0].get('rows')==8
            and footers[0].get('driver')=='opengl3_angle' and footers[0].get('baseline_shader_sha256')==Q_SHADER
            and footers[0].get('candidate_shader_sha256')==candidate_sha
            and [(r.get('kind'),r.get('arm')) for r in rows]==[(k,a) for k in ('neighbours','catalogue') for a in ('Q','Candidate','Candidate','Q')]
            and all(r.get('bounded') is True and r.get('cached') is False and len(r.get('natural_frame_intervals_usec',[]))==144
                and r.get('drawn_deltas')==[1]*144 and all(t>0 for t in r['natural_frame_intervals_usec']) for r in rows))
    rows=records(text,'FOUNDATION_AIR_PREFETCH_ROW '); footers=records(text,'FOUNDATION_AIR_PREFETCH ')
    expected=4 if mode=='smoke' else 40
    def exact(m):
        return (m.get('valid') is True and m.get('exact') is True and m.get('format')==11
                and m.get('direct_sha256')==m.get('cached_sha256') and len(m.get('direct_sha256',''))==64)
    return (len(footers)==1 and footers[0].get('failures')==0 and footers[0].get('rows')==len(rows)==expected
            and footers[0].get('driver')=='opengl3_angle' and footers[0].get('baseline_source')==Q
            and footers[0].get('baseline_shader_sha256')==Q_SHADER and footers[0].get('candidate_shader_sha256')==candidate_sha
            and len({(r.get('name'),r.get('cached')) for r in rows})==expected
            and all(r.get('bounded') is True and exact(r.get('first',{})) and exact(r.get('steady',{}))
                and r.get('cache_reference',{}).get('active') is r.get('cached')
                and r.get('cache_candidate',{}).get('active') is r.get('cached') for r in rows))
def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--godot-archive',type=Path,required=True)
    p.add_argument('--expected-source',required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args()
    out=a.output.resolve();out.mkdir(parents=True,exist_ok=True);receipt=out/'diagnostics.json'
    report={'status':'running','scope':'Isolated shader proof and direct-shader ABBA; not cumulative population or Main qualification','cases':[]}
    def save(): runner.write_json(receipt,report)
    old_root=runner.ROOT;save()
    try:
        if sys.platform!='win32': raise RuntimeError('Windows host required')
        with windows.metadata_budget():
            source=windows.git(ROOT,'rev-parse','HEAD').decode().strip()
            if source!=a.expected_source: raise RuntimeError('Source mismatch')
            report.update(source_commit=source,source_tree=windows.git(ROOT,'rev-parse','HEAD^{tree}').decode().strip())
            godot,report['godot_identity']=windows.prepare_godot(a.godot_archive.resolve())
            staged=out/'standalone';report['source_inputs']={}
            for rel in FILES:
                src=ROOT/'godot'/rel;raw=windows.git(ROOT,'show','HEAD:godot/'+rel)
                if src.read_bytes()!=raw: raise RuntimeError('Source input drift: '+rel)
                dst=staged/'godot'/rel;dst.parent.mkdir(parents=True,exist_ok=True);dst.write_bytes(raw)
                report['source_inputs'][rel]=hashlib.sha256(raw).hexdigest()
            (staged/'godot/project.godot').write_text('config_version=5\n[application]\nconfig/name="Air prefetch diagnostic"\n[display]\nwindow/size/viewport_width=960\nwindow/size/viewport_height=540\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n',encoding='utf-8')
            baseline=out/'q-palette.gdshader';baseline.write_bytes(windows.git(ROOT,'show',Q+':godot/shaders/material_palette.gdshader'))
            if runner.sha256(baseline)!=Q_SHADER: raise RuntimeError('Q baseline identity mismatch')
            report['baseline']={'source':Q,'sha256':Q_SHADER};runner.ROOT=staged
        os.environ['CYBERSAND_AIR_PREFETCH_BASELINE']=baseline.as_posix()
        os.environ['CYBERSAND_AIR_PREFETCH_BASELINE_SHA256']=Q_SHADER
        os.environ['CYBERSAND_SOURCE_REVISION']=source
        def execute(case,directory,role):
            directory.mkdir(parents=True,exist_ok=True);r,bad=runner.run_case(str(godot),case,directory,role)
            report['cases'].append({'directory':str(directory.relative_to(out)),'receipt':r});save()
            if bad: raise RuntimeError('Case failed: '+str(directory))
        execute(runner.Case('import',('--editor','--quit'),execution_policy.watchdog_seconds('godot_import_seconds'),3.0),out/'import','preflight')
        flags=('--rendering-driver','opengl3_angle','--script','res://tests/probe_foundation_air_prefetch.gd','--','--foundation-air-production-backend')
        for mode,extra,timeout in [('smoke',('--foundation-air-smoke',),180),('full',(),600),('benchmark',('--foundation-air-benchmark',),900)]:
            directory=out/mode;case=runner.Case('probe_foundation_air_prefetch',flags+extra,timeout,30.0,True)
            execute(case,directory,'preflight' if mode=='smoke' else 'case')
            if not validate(directory,mode,report['source_inputs']['shaders/material_palette.gdshader']): raise RuntimeError('Incomplete/invalid '+mode+' receipt')
        report['source_drift']=[rel for rel,h in report['source_inputs'].items() if runner.sha256(ROOT/'godot'/rel)!=h or runner.sha256(staged/'godot'/rel)!=h]
        if report['source_drift']: raise RuntimeError('Post-run input drift')
        report['status']='completed';save();return 0
    except Exception as exc:
        report['status']='incomplete';report['error']=repr(exc);save();print(repr(exc),file=sys.stderr);return 1
    finally: runner.ROOT=old_root
if __name__=='__main__': raise SystemExit(main())
