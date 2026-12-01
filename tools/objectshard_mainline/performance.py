#!/usr/bin/env python3
"""Source-bound descriptive M4 P/C and ordinary accepted-main M/C timings.

Run on disposable detached checkouts: only native/dependency overlays and one
explicit common observation script are installed. The original M4 comparison
driver and fixture remain unchanged. Every failed/censored group is retained.
"""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
import math
import os
from pathlib import Path
import shutil
import statistics
import subprocess
import sys
import time
import zipfile

import common

ROOT = common.ROOT
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT / 'tools/pubpres_playability_build'))
from process_owner import bounded_process

WORKLOADS = ('disabled', 'empty', 'tower', 'stress', 'sleeping')
RECORDINGS = ('off', 'on')
FIXTURE = 'godot/tests/profile_object_shard_m4_throughput.gd'
HELPER = 'godot/tests/support/object_shard_m4_workbench_fixture.gd'
ORDINARY = 'godot/tests/objectshard_mainline_ordinary_profile.gd'
CODE_SUFFIXES = {'.gd', '.gdshader', '.tscn', '.tres', '.godot', '.gdextension', '.json'}


def original_baseline_identity(source: dict, record: dict, producer: str) -> None:
    """A freshly rebuilt baseline is never a retained/new-application alias."""
    common.require(source.get('source_commit') in (common.ACCEPTED_MAIN, common.QUALIFIED_M4),
                   'Original baseline is not a registered M/P source')
    common.require(all(record.get(key) == source.get(key) for key in ('source_commit', 'source_tree')),
                   'Original baseline build identifies another source HEAD/tree')
    common.require(common.HEX40.fullmatch(producer or '') is not None,
                   'Original baseline has no exact candidate build producer')
    common.require(record.get('toolchain_drift_allowed') is False
                   and record.get('production_runtime_promotion') is False,
                   'Original baseline cannot grant toolchain drift or promotion')


def original_baseline_inputs(root: Path, source: dict, record: dict, producer: str) -> dict:
    """Bind application inputs to M/P and orchestration inputs to their C producer."""
    application_inputs = dict(record['source_inputs_sha256'])
    application_inputs[record['build_script']] = record['build_script_sha256']
    producer_inputs = {'tools/pubpres_playability_build/' + name: wanted
                       for name, wanted in record['driver_inputs_sha256'].items()}
    for owner, commit, values in ((root, source['source_commit'], application_inputs),
                                  (ROOT, producer, producer_inputs)):
        for relative, wanted in values.items():
            committed = common.git(owner, 'show', commit + ':' + relative)
            current = (owner / relative).read_bytes()
            common.require(all(hashlib.sha256(raw.replace(b'\r\n', b'\n')).hexdigest() == wanted
                               for raw in (committed, current)),
                           'Original baseline application/producer input differs: ' + relative)
    return {'application_inputs_sha256': application_inputs, 'producer_inputs_sha256': producer_inputs}


def original_baseline_reader(producer: str):
    """Reuse the accepted overlay implementation with a source-exact M/P reader.

    P predates the PUBPRES build driver. Its freshly built native library belongs
    to P while its independently recorded driver/dependency producer belongs to
    C. Applying the later-application reuse binding would incorrectly attribute
    C's driver files to P. C continues to use the complete existing reuse reader.
    """
    spec = importlib.util.spec_from_file_location(
        '_objectshard_original_baseline_overlay', ROOT / 'tools/pubpres_mainline/common.py')
    reader = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(reader)
    reader.MISSION = common.MISSION
    reader.SCHEMA = 'objectshard-mainline-original-baseline-overlay-v1'

    def record_original(root, directory, platform):
        root, directory = Path(root).resolve(), Path(directory).resolve()
        source = common.source_identity(root)
        record = json.loads((directory / 'PUBPRES-RUNTIME.json').read_bytes())
        original_baseline_identity(source, record, producer)
        sys.path[:0] = [str(ROOT / 'tools/pubpres_final'), str(ROOT / 'tools/pubpres_playability_build'),
                        str(ROOT / 'tools/pubpres_playability')]
        import runtime_replay
        common.require(Path(runtime_replay.__file__).resolve() == ROOT / 'tools/pubpres_final/runtime_replay.py',
                       'Original baseline runtime reader came from another measurement source')
        checked = runtime_replay.verify_recorded_runtime(root, source, directory, target_platform=platform)
        common.require(checked['dependency_builder_commit'] == producer,
                       'Original baseline dependency/driver producer differs from candidate build')
        bound = original_baseline_inputs(root, source, record, producer)
        checked['application_binding'] = {
            'schema': 'objectshard-mainline-exact-original-baseline-build-v1',
            'application': source, 'original_build': {key: record[key] for key in ('source_commit', 'source_tree')},
            'platform': platform, 'producer_commit': producer,
            'original_manifest_sha256': common.digest(directory / 'PUBPRES-RUNTIME.json'),
            'binary_sha256': checked['binary_sha256'], **bound,
            'scope': 'Fresh original baseline build. Application native inputs and build script belong to M/P; '
                     'the authenticated driver and dependency producer belong to C. No application reuse or inherited gameplay qualification.',
            'production_runtime_promotion': False}
        return record, checked

    reader.runtime_record = record_original
    return reader


def inputs(root: Path, overlay: bool = False) -> dict:
    """Allow the declared runtime transport, never an uncommitted application."""
    allowed = {common.NATIVE['linux'], common.MANIFEST['linux'], common.RAPIER['linux']}
    changed = {name for name in common.git(root, 'diff', '--name-only', 'HEAD', '--', 'godot').decode().splitlines()
               if not name.startswith('godot/.godot/')}
    common.require(not changed - allowed, 'Uncommitted performance application: ' + ', '.join(sorted(changed - allowed)))
    tracked = {p for p in common.git(root, 'ls-files', '-z', '--', 'godot').decode().split('\0')
               if p and Path(p).suffix in CODE_SUFFIXES and p not in allowed and '/bin/' not in p}
    observed = {p.relative_to(root).as_posix() for p in (root / 'godot').rglob('*')
                if p.is_file() and p.suffix in CODE_SUFFIXES and '.godot' not in p.relative_to(root).parts
                and '/bin/' not in p.relative_to(root).as_posix() and p.relative_to(root).as_posix() not in allowed}
    common.require(observed == tracked | ({ORDINARY} if overlay else set()),
                   'Untracked or missing performance application inputs')
    return {name: common.digest(root / name) for name in sorted(observed)}


def engine_identity(engine: Path, archive: Path | None, diagnostic: bool) -> dict:
    lock = json.loads((ROOT / 'third_party/godot-runtime.lock.json').read_bytes())
    version = subprocess.check_output([str(engine), '--version'], text=True, timeout=30).strip()
    common.require(version == lock['godot_version'], 'Performance engine version differs')
    record = {'version': version, 'sha256': common.digest(engine)}
    if archive is None:
        common.require(diagnostic, 'Pinned engine archive is required for hosted timing custody')
        record['archive_verified'] = False
        return record
    common.require(archive.stat().st_size == lock['editor']['size']
                   and common.digest(archive) == lock['editor']['sha256'], 'Performance Godot archive differs')
    with zipfile.ZipFile(archive) as bundle:
        matches = [name for name in bundle.namelist() if Path(name).name == engine.name]
        common.require(len(matches) == 1, 'Ambiguous engine in exact archive')
        with bundle.open(matches[0]) as stream:
            common.require(hashlib.file_digest(stream, 'sha256').hexdigest() == record['sha256'],
                           'Executing engine differs from verified archive')
    return {**record, 'archive_verified': True, 'archive_sha256': common.digest(archive)}


def execute(command, folder: Path, *, cwd: Path, env: dict, timeout: int) -> dict:
    folder.mkdir(parents=True, exist_ok=False)
    record = {'command': [str(v) for v in command], 'cwd': str(cwd), 'timeout_seconds': timeout,
              'status': 'running', 'returncode': None, 'timed_out': False}
    common.write_json(folder / 'process.json', record)
    started = time.monotonic()
    try:
        with (folder / 'process.log').open('w', encoding='utf-8') as log:
            code, timed_out = bounded_process(record['command'], cwd=cwd, env=env, stdout=log, timeout=timeout)
        record.update(returncode=code, timed_out=timed_out,
                      status='passed' if code == 0 and not timed_out else 'censored' if timed_out else 'failed')
    except Exception as error:
        record.update(status='failed', error=f'{type(error).__name__}: {error}')
    finally:
        record['elapsed_seconds'] = time.monotonic()-started
        if (folder / 'process.log').is_file(): record['log_sha256'] = common.digest(folder / 'process.log')
        common.write_json(folder / 'process.json', record)
    return record


def assert_ordinary(value: dict, source: str, workload: str, rendered: bool) -> None:
    common.require(workload in ('playing','paused'), 'Unknown ordinary workload')
    common.require(value.get('schema') == 'objectshard-mainline-ordinary-throughput-v1'
                   and value.get('source_commit') == source and value.get('workload') == workload
                   and value.get('failures') == [] and type(value.get('checks')) is int and value['checks'] > 0,
                   'Ordinary timing witness is failed, missing or foreign')
    lock = json.loads((ROOT / 'third_party/godot-runtime.lock.json').read_bytes())
    version = lock['godot_version'].split('.')
    common.require(value.get('engine_version') == f'{version[0]}.{version[1]}-{version[2]} ({version[3]})',
                   'Observed ordinary engine differs')
    common.require(value.get('process_fps_cap') == 60 and value.get('canvas_extent') == [512,512]
                   and value.get('actor_members', 0) > 0 and value.get('elapsed_usec', 0) >= 3_000_000,
                   'Ordinary timing did not perform the registered workload')
    common.require(value.get('observer_sha256') == common.digest(HERE / 'profile_ordinary.gd'),
                   'Ordinary observation script differs')
    common.require(rendered == (value.get('display_driver') != 'headless'), 'Ordinary display mode differs')
    for clock in ('native_ticks', 'actor_steps', 'solver_steps'):
        common.require(type(value.get(clock)) is int and
                       (value[clock] > 0 if workload == 'playing' else value[clock] == 0),
                       'Ordinary actual clock disagrees with pause/play: ' + clock)
    rate = value.get('native_ticks_per_second')
    common.require(type(rate) in (int, float) and math.isfinite(rate)
                   and math.isclose(rate, value['native_ticks']*1_000_000/value['elapsed_usec'], rel_tol=1e-8),
                   'Ordinary native rate does not follow the authentic clock')
    common.require((value.get('renderer_callbacks', 0) > 0) == rendered,
                   'Ordinary renderer callbacks disagree with display scope')


def m4_participants(folder: Path, workload: str, recording: str, repetitions: int) -> list:
    """A stopped original driver must leave every unscheduled arm visible."""
    summary_path = folder/'summary.json'
    unreadable = None
    try:
        summary = json.loads(summary_path.read_bytes()) if summary_path.is_file() else {}
    except (OSError, json.JSONDecodeError) as error:
        # The original driver's non-atomic summary may be interrupted. Retain
        # those exact bytes and visibly censor the scheduled population; the
        # strict reader below still refuses comparative qualification.
        summary = {}
        unreadable = f'Original summary unreadable: {type(error).__name__}: {error}'
    rows = {row.get('name'):row for row in summary.get('runs',[])}
    planned = []
    for repetition in range(repetitions):
        for label in (('baseline','candidate') if repetition%2==0 else ('candidate','baseline')):
            name = f'{workload}-{recording}-{repetition+1}-{label}'
            observed = rows.get(name)
            planned.append({'name':name,'label':label,'repetition':repetition+1,
                            'status':('passed' if observed.get('passed') else 'failed') if observed else 'censored',
                            'reason':None if observed else unreadable or 'Original bounded driver ended before this scheduled arm completed',
                            'observed':observed})
    return planned


def matched_m4(folder: Path, sources: dict, workload: str, recording: str, repetitions: int) -> list:
    sys.path.insert(0, str(ROOT / 'tools/objectshard'))
    from qualify_workbench import validate_throughput
    summary = json.loads((folder / 'summary.json').read_bytes())
    rows = summary.get('runs', [])
    expected = [label for i in range(repetitions)
                for label in (('baseline', 'candidate') if i % 2 == 0 else ('candidate', 'baseline'))]
    common.require([row.get('label') for row in rows] == expected, 'Incomplete or reordered original M4 timing group')
    participants = m4_participants(folder,workload,recording,repetitions)
    common.require([row.get('name') for row in rows] == [row['name'] for row in participants]
                   and all(row['status']=='passed' for row in participants),
                   'Missing, duplicate, failed or censored M4 timing participant')
    fixture_match = None
    rates = {'baseline':[],'candidate':[]}
    for row in rows:
        role = 'P' if row['label'] == 'baseline' else 'C'
        path = folder / (row['name'] + '.json')
        common.require(row.get('passed') is True and row.get('returncode') == 0
                       and row.get('result_sha256') == common.digest(path), 'Failed or changed original M4 timing receipt')
        value = json.loads(path.read_bytes())
        validate_throughput(value, sources[role]['source_commit'], False)
        common.require(value['workload'] == workload and value['recording_enabled'] == (recording == 'on'),
                       'M4 workload or recording arm differs')
        match = {name: value[name] for name in ('authored_rectangles_sha256','canvas_extent',
                  'camera_origin','view_size','engine_version','process_fps_cap','requested_seconds')}
        if fixture_match is None: fixture_match = match
        common.require(match == fixture_match, 'M4 authored fixture, camera or observation window differs')
        rates[row['label']].append(value['semantic_ticks_per_second'])
    baseline,candidate = statistics.median(rates['baseline']),statistics.median(rates['candidate'])
    comparison = {'workload':workload,'recording':recording,'baseline_rates':rates['baseline'],
                  'candidate_rates':rates['candidate'],'baseline_median':baseline,'candidate_median':candidate,
                  'candidate_over_baseline':candidate/baseline}
    common.require(summary.get('comparisons') == [comparison],
                   'Original M4 summary differs from independently reduced authentic receipts')
    return [comparison]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ('main','predecessor','candidate','runtime-root','godot','rapier','output'):
        parser.add_argument('--'+name, required=True, type=Path)
    parser.add_argument('--godot-archive', type=Path)
    parser.add_argument('--seconds', type=int, default=6, choices=range(3,31))
    parser.add_argument('--replicates', type=int, default=2, choices=(1,2,3,4))
    parser.add_argument('--render-ordinary', action='store_true')
    parser.add_argument('--lane', choices=('all','m4','ordinary'), default='all')
    parser.add_argument('--diagnostic', action='store_true',
                        help='Local driver validation only; direct runtimes get no pinned build or qualified comparison credit')
    args = parser.parse_args()
    common.require(sys.platform.startswith('linux'), 'Original matched M4 driver has Linux runtime paths')
    roots = {'M': args.main.resolve(), 'P': args.predecessor.resolve(), 'C': args.candidate.resolve()}
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    sources = {role: common.source_identity(root) for role,root in roots.items()}
    common.require(sources['M']['source_commit'] == common.ACCEPTED_MAIN
                   and sources['P']['source_commit'] == common.QUALIFIED_M4, 'Frozen baseline source changed')
    common.admit_source(roots['C'])
    engine = engine_identity(args.godot.resolve(), args.godot_archive.resolve() if args.godot_archive else None, args.diagnostic)
    env = common.selected_environment(os.environ)
    env.update(GODOT_SILENCE_ROOT_WARNING='1', LIBGL_ALWAYS_SOFTWARE='1', LP_NUM_THREADS='2')
    report = {'schema':'objectshard-mainline-matched-performance-v1','sources':sources,'engine':engine,
              'selectors':common.SELECTORS,'diagnostic':args.diagnostic,'seconds':args.seconds,'replicates':args.replicates,
              'lane':args.lane,'groups':[],'comparisons':[],'failures':[],'complete':False,
              'performance_acceptance':'DESCRIPTIVE_ONLY','physical_acceptance':'HOLD',
              'scope':'Interleaved source-bound hosted native/Rapier timing. No owner GPU or physical display extrapolation. Local diagnostic mode gives no pinned runtime or qualified comparative credit.'}
    def save(): common.write_json(output/'SUMMARY.json',report)
    save()
    runtime_readers = {role: common for role in roots}
    if not args.diagnostic:
        # Authenticate the candidate through its unchanged complete reader
        # before accepting that build's producer identity for either baseline.
        candidate_record, _ = common.runtime_record(roots['C'], args.runtime_root.resolve()/'C', 'linux')
        baselines = original_baseline_reader(candidate_record['source_commit'])
        runtime_readers.update(M=baselines, P=baselines)
    original_inputs = {}
    for role,root in roots.items():
        existing_observer = role != 'P' and (root/ORDINARY).is_file()
        if existing_observer:
            common.require(common.digest(root/ORDINARY)==common.digest(HERE/'profile_ordinary.gd'),
                           'Existing observation overlay is different from this declared driver')
        original_inputs[role] = inputs(root,overlay=existing_observer)
        original_inputs[role].pop(ORDINARY,None)
        common.write_json(output/(role+'-application-inputs.json'),original_inputs[role])
        runtime = args.runtime_root.resolve()/role
        binary = runtime/Path(common.NATIVE['linux']).name
        if args.diagnostic:
            common.require(binary.read_bytes()[:4] == b'\x7fELF','Diagnostic runtime is not a real ELF library')
            shutil.copyfile(binary,root/common.NATIVE['linux'])
            sources[role]['runtime'] = {'sha256':common.digest(binary),'pin_verified':False,
                                      'qualification':'local diagnostic runtime only'}
            (root/'godot/override.cfg').write_text(common.OVERRIDE,encoding='utf-8')
        else:
            reader = runtime_readers[role]
            record,checked = reader.runtime_record(root,runtime,'linux')
            reader.install_runtime(root,runtime,root/'godot','linux')
            sources[role]['runtime'] = {'build_source':record['source_commit'],'sha256':record['runtime_sha256'],
                                      'receipt_sha256':common.digest(runtime/'PUBPRES-RUNTIME.json'),
                                      'binding':checked['application_binding'],'toolchain':checked['toolchain']}
        if args.rapier.resolve() != (root/common.RAPIER['linux']).resolve():
            shutil.copyfile(args.rapier.resolve(),root/common.RAPIER['linux'])
        if not args.diagnostic: runtime_readers[role].observed_runtime(root,runtime,root/'godot','linux')
        for relative in (FIXTURE,HELPER):
            if role != 'M':
                common.require(common.digest(root/relative) == common.digest(roots['P']/relative),
                               'Original M4 measurement fixture differs across P/C')
        if role != 'P': shutil.copyfile(HERE/'profile_ordinary.gd',root/ORDINARY)
        result = execute([args.godot.resolve(),'--headless','--path',root/'godot','--editor','--import','--quit'],
                         output/('import-'+role),cwd=root,env=env,timeout=180)
        common.require(result['status']=='passed','Source project import failed: '+role)
    if not args.diagnostic:
        common.require(all(s['runtime']['toolchain'] == sources['C']['runtime']['toolchain'] for s in sources.values()),
                       'Source roles were built with different pinned compilers/dependencies')
    save()
    if args.lane in ('all','m4'):
        for recording in RECORDINGS:
            for workload in WORKLOADS:
                name = 'm4-'+workload+'-'+recording
                folder = output/name
                command = [sys.executable,ROOT/'tools/objectshard/compare_throughput.py','--godot',args.godot.resolve(),
                           '--baseline',roots['P'],'--candidate',roots['C'],
                           '--baseline-native-source',sources['P']['source_commit'],
                           '--candidate-native-source',sources['C']['source_commit'],'--output',folder,
                           '--seconds',str(args.seconds),'--replicates',str(args.replicates),
                           '--workloads',workload,'--recordings',recording]
                row = {'name':name,'kind':'original_m4','status':'running'}
                report['groups'].append(row);save()
                process = execute(command,output/(name+'-process'),cwd=ROOT,env=env,timeout=180*2*args.replicates+60)
                row['process'] = process
                row['participants'] = m4_participants(folder,workload,recording,args.replicates)
                try:
                    common.require(process['status']=='passed','Original M4 group failed or was censored')
                    row['comparisons'] = matched_m4(folder,sources,workload,recording,args.replicates)
                    row['status'] = 'passed'
                    if not args.diagnostic: report['comparisons'].extend(row['comparisons'])
                except Exception as error:
                    row.update(status='failed',error=str(error));report['failures'].append(name+': '+str(error))
                save();print(json.dumps({'group':name,'status':row['status']}),flush=True)
    if args.lane in ('all','ordinary'):
        for workload in ('paused','playing'):
            row = {'name':'ordinary-'+workload,'kind':'common_ordinary','arms':[],'status':'running'}
            report['groups'].append(row);save()
            fixture_match = None
            rates = {'M':[],'C':[]}
            for repetition in range(args.replicates):
                for role in (('M','C') if repetition%2==0 else ('C','M')):
                    name = row['name']+'-'+str(repetition+1)+'-'+role
                    folder = output/name
                    receipt = folder/'receipt.json'
                    command = [args.godot.resolve(),'--max-fps','60','--path',roots[role]/'godot',
                               '--rendering-method','gl_compatibility','--render-thread','safe','--audio-driver','Dummy']
                    if not args.render_ordinary: command.append('--headless')
                    command += ['--script','res://'+ORDINARY.removeprefix('godot/'),'--','--workload='+workload,
                                '--seconds='+str(args.seconds),'--output='+str(receipt)]
                    process = execute(command,folder,cwd=roots[role],env={**env,'CYBERSAND_SOURCE_REVISION':sources[role]['source_commit']},timeout=180)
                    arm = {'role':role,'repetition':repetition+1,'process':process,'passed':False}
                    row['arms'].append(arm)
                    try:
                        common.require(process['status']=='passed' and receipt.is_file(),'Ordinary timing arm failed or was censored')
                        value = json.loads(receipt.read_bytes())
                        assert_ordinary(value,sources[role]['source_commit'],workload,args.render_ordinary)
                        match = {k:value[k] for k in ('authored_rectangles_sha256','authored_actor_sha256','canvas_extent',
                                 'actor_members','engine_version','process_fps_cap','observer_sha256',
                                 'camera_origin','view_size','window_extent','requested_seconds')}
                        if fixture_match is None: fixture_match = match
                        common.require(match==fixture_match,'Ordinary M/C authored fixture or actor population differs')
                        arm.update(passed=True,receipt_sha256=common.digest(receipt),metrics=value)
                        rates[role].append(value['native_ticks_per_second'])
                    except Exception as error:
                        arm['error'] = str(error);report['failures'].append(name+': '+str(error))
                    save()
            row['status'] = 'passed' if all(arm['passed'] for arm in row['arms']) else 'failed'
            if row['status']=='passed' and not args.diagnostic:
                m,c = statistics.median(rates['M']),statistics.median(rates['C'])
                report['comparisons'].append({'workload':row['name'],'main_rates':rates['M'],'candidate_rates':rates['C'],
                                             'main_median':m,'candidate_median':c,'candidate_over_main':c/m if m>0 else None})
            save();print(json.dumps({'group':row['name'],'status':row['status']}),flush=True)
    for role,root in roots.items():
        observed = inputs(root,overlay=role!='P')
        observed.pop(ORDINARY,None)
        common.require(observed==original_inputs[role],'Application changed during matched timing: '+role)
        if not args.diagnostic: runtime_readers[role].observed_runtime(root,args.runtime_root.resolve()/role,root/'godot','linux')
    report['complete'] = True
    report['status'] = 'passed' if not report['failures'] else 'failed'
    save()
    return 0 if not report['failures'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
