#!/usr/bin/env python3
"""Replay frozen #885 research assertions on the cumulative implementation.

The original runner retains its correct donor-isolation assertion. This separate
successor verifies the original registry bytes and both independently built
runtimes. Expected gaps and synthetic acknowledgements retain their old scope.
"""
from __future__ import annotations
import argparse
import importlib.util
import json
import math
import os
from pathlib import Path
import platform
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'tools/rapier_production'))
import native_runtime
import qualify_application as application
import run_candidate_adversarial as admission
SPEC = importlib.util.spec_from_file_location('frozen_consumer_registry',ROOT/'tools/rapier_consumer_contracts/qualify.py')
donor = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(donor)
ORIGIN = '1ac591e5ec40742d4d6806df577b0ce13d3726f9'
REGISTRY = 'tools/rapier_consumer_contracts/registry.json'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot',type=Path,required=True)
    parser.add_argument('--rapier-build',type=Path,required=True)
    parser.add_argument('--native-build',type=Path,required=True)
    parser.add_argument('--expected-source',required=True)
    parser.add_argument('--expected-build-source',required=True)
    parser.add_argument('--output',type=Path,required=True)
    parser.add_argument('--wall-budget',type=float,default=1800)
    args = parser.parse_args()
    admission.require(math.isfinite(args.wall_budget) and args.wall_budget>0,'Finite positive wall budget required')
    out = args.output.resolve()
    out.mkdir(parents=True,exist_ok=False)
    deadline = time.monotonic()+args.wall_budget
    report = {'schema':'cybersand.mechanical-005.frozen-donor-replay.v1','source':args.expected_source,
              'host':platform.platform(),'ok':False,'complete':False,'rows':[],'preparation':[],
              'donor_source':ORIGIN,'disposition':'Draft/HOLD','physical_owner_acceptance':False,
              'scope':'Unchanged research assertions on cumulative source; expected gaps and synthetic ACKs retain original scope.'}
    project,initial = None,None
    def save(): donor.write(out/'donor-replay.json',report)
    def timeout(maximum):
        remaining = deadline-time.monotonic()
        if remaining<=1: raise TimeoutError('Frozen donor replay exhausted wall budget')
        return min(maximum,remaining)
    try:
        save()
        admission.require(admission.SHA1.fullmatch(args.expected_source) and admission.git(ROOT,'rev-parse','HEAD')==args.expected_source,
                          'Exact cumulative application source required')
        raw = (ROOT/REGISTRY).read_bytes()
        admission.require(raw==admission.blob(ROOT,ORIGIN,REGISTRY),'Frozen donor registry changed')
        registry = donor.validate_registry(admission.strict_json(ROOT/REGISTRY))
        frozen_paths = admission.git(ROOT,'ls-tree','-r','--name-only',ORIGIN,'--',
            'godot/qualification/consumer_contracts','tools/rapier_consumer_contracts').splitlines()
        admission.require(frozen_paths,'Original donor source inventory missing')
        report['frozen_source_sha256'] = {}
        for relative in frozen_paths:
            original = admission.blob(ROOT,ORIGIN,relative)
            admission.require((ROOT/relative).read_bytes()==original,'Frozen donor source changed: '+relative)
            report['frozen_source_sha256'][relative] = admission.sha(original)
        report['registry'],report['registry_sha256'] = registry,admission.sha(raw)
        report['custody_before'] = application.source_custody()
        engine = args.godot.resolve(strict=True)
        version = subprocess.check_output([str(engine),'--version'],text=True,timeout=timeout(30)).strip()
        admission.require(version=='4.7.stable.official.5b4e0cb0f','Selected Godot version required')
        report['engine'] = {'version':version,'sha256':admission.digest(engine)}
        backend = admission.verify_build(ROOT,args.rapier_build.resolve(),args.expected_build_source,engine)
        admission.require(backend['variant']=='production-repair','Selected production backend required')
        native = native_runtime.verify(ROOT,args.native_build.resolve(),'windows' if os.name=='nt' else 'linux')
        report['backend'],report['native'] = backend,native
        project,report['staged_runtimes'] = application.stage_project(out,backend,native)
        initial = application.inventory(project)
        report['initial_project_files'] = initial
        unrelated = out/'unrelated working directory'
        unrelated.mkdir()
        base = [str(engine),'--headless','--audio-driver','Dummy','--path',str(project)]
        imported = donor.processes.execute('import',base+['--editor','--quit'],out,timeout(300),cwd=unrelated)
        imported['diagnostics'] = donor.diagnostics((out/'import.log').read_text(errors='replace'))
        if imported['diagnostics']: imported['status']='fail'
        donor.write(out/'import.process.json',imported)
        report['preparation'].append(imported)
        admission.require(imported['status']=='pass','Ordinary cumulative project import failed')
        for case in registry['cases']:
            fixture = project/case['script']
            admission.require(fixture.is_file(),'Frozen fixture missing')
            command = base+['--script','res://'+case['script']]
            if case['arguments']: command += ['--',*case['arguments']]
            row = donor.execute_case(case,command,out,timeout(case['timeout_seconds']),unrelated)
            row['fixture_sha256'] = admission.digest(fixture)
            report['rows'].append(row)
            save()
        report['complete'] = [row['label'] for row in report['rows']]==[case['id'] for case in registry['cases']]
    except (OSError,ValueError,RuntimeError,subprocess.SubprocessError) as error:
        report['error'] = type(error).__name__+': '+str(error)
    finally:
        try:
            if project is not None and initial is not None:
                final = application.inventory(project)
                report['changed_payload'] = [name for name,digest in initial.items() if final.get(name)!=digest]
                report['new_payload'] = sorted(set(final)-set(initial))
                admission.require(not report['changed_payload'] and all(name.endswith(('.uid','.import')) for name in report['new_payload']),
                                  'Original staged payload changed')
            if 'custody_before' in report:
                report['custody_after'] = application.source_custody()
                admission.require(report['custody_after']==report['custody_before'],'Source changed during replay')
        except (OSError,ValueError,RuntimeError,subprocess.SubprocessError) as error:
            report['final_custody_error'] = type(error).__name__+': '+str(error)
        report['ok'] = (report['complete'] and not report.get('error') and not report.get('final_custody_error')
                        and all(row['status']=='pass' for row in report['preparation']+report['rows']))
        save()
    print(json.dumps({key:report.get(key) for key in ['ok','complete','error','final_custody_error']}))
    return 0 if report['ok'] else 1


if __name__=='__main__': raise SystemExit(main())
