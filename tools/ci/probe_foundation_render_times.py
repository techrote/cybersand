#!/usr/bin/env python3
"""Separate timestamp instrument over exact P4 application and runtime."""
from dataclasses import replace
from pathlib import Path
import json, math, os, sys
import probe_foundation_main_frames as original
ROOT = original.ROOT
SOURCE = 'dacc837fe4a6d1b6a67661764c028ad91f24fd4f'
PROBE = 'godot/tests/probe_foundation_main_render_times.gd'
LABELS = {'root_world_composite_and_ui','palette_world_sample_cache','material_emission','vapour_history_0','vapour_history_1'}
def main():
    out = Path(sys.argv[sys.argv.index('--output') + 1]).resolve()
    out.mkdir(parents=True, exist_ok=True)
    report = {'schema':'cybersand.foundation.windows-render-timestamps.v1','status':'running',
      'application_source':SOURCE,'instrument_source':os.environ['FOUNDATION_INSTRUMENT_SOURCE'],
      'instrument_inputs':{p:original.runner.sha256(ROOT/p) for p in (PROBE,'tools/ci/probe_foundation_render_times.py')},
      'scope':'Separate instrumented P4 application/runtime. Added probe has separate source. Delayed/repeated engine query milliseconds, not synchronized frame execution. GPU zero is zero-or-unavailable. Root includes world/composite/UI. Shared setup CPU counted once. No owner FPS or original population acceptance.'}
    path = out/'render-timestamps.json'
    original.runner.write_json(path, report)
    run = original.runner.run_case
    def measured(godot, case, *args, **kwargs):
        if case.name == 'probe_foundation_main_frames':
            case = replace(case,flags=tuple('res://tests/probe_foundation_main_render_times.gd' if v=='res://tests/probe_foundation_main_frames.gd' else v for v in case.flags))
        return run(godot,case,*args,**kwargs)
    try:
        original.require(original.windows.git(ROOT,'rev-parse','HEAD').decode().strip()==SOURCE,'P4 application required')
        for key,name in [('APPDATA','roaming'),('LOCALAPPDATA','local')]:
            target=out/'isolated-profile'/name;target.mkdir(parents=True,exist_ok=True);os.environ[key]=str(target)
        original.runner.run_case=measured
        original.require(original.main()==0,'Original Main validation failed')
        for phase in ('main-smoke','main-abba'):
            raw=out/phase/'foundation-main-frames.json';data=json.loads(raw.read_text())
            original.require(data['render_time_probe_sha256']==report['instrument_inputs'][PROBE],'Probe drift')
            for window in data['windows']:
                for row in window['samples']:
                    timing=row['render_timestamps'];original.require(set(timing)==LABELS,'Viewport population changed')
                    for value in timing.values():
                        original.require(value['measurement_enabled'] is True,'Measurement disabled')
                        original.require(all(math.isfinite(value[k]) and value[k]>=0 for k in ('cpu_msec','gpu_msec')),'Invalid timing')
                    original.require(math.isfinite(row['render_frame_setup_cpu_msec']) and row['render_frame_setup_cpu_msec']>=0,'Invalid shared setup')
            report[phase]={'sha256':original.runner.sha256(raw),'samples':sum(len(w['samples']) for w in data['windows'])}
        report['status']='passed'
    except Exception as error:
        report['status']='failed';report['error']=repr(error);print(repr(error),file=sys.stderr)
    finally:
        original.runner.run_case=run
        report['instrument_drift']=[p for p,h in report['instrument_inputs'].items() if original.runner.sha256(ROOT/p)!=h]
        if report['instrument_drift']:report['status']='failed'
        original.runner.write_json(path,report)
    return int(report['status']!='passed')
if __name__=='__main__':raise SystemExit(main())
