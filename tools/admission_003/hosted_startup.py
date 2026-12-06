"""Standard installed Windows tracing of the immutable B evaluator only."""
from __future__ import annotations
from datetime import datetime, timezone
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import time
import uuid
import zipfile
import owned_trace

ROOT = Path(__file__).resolve().parents[2]
B = '02ce8dbbd5996c22be295660efce4f3036aa6ea0'
TREE = 'c7afb719da0641eba49e3ac394665da804ccf596'
RUN, ARTIFACT = 47703581173, 16011121522
OUTER_BYTES, INNER_BYTES = 110208588, 110206987
OUTER_SHA = 'cddbd41673fcbde2e94b1cecc1a633284ace65d485882a3d94ea459ee53f9518'
INNER_SHA = '34e510d15b4c30d50f70722f30565c26dd4fb46c085668d7b8b604109a77a493'
NAME = f'CyberSand-Cumulative-Production-Admission-Recovery-002-Windows-{B}.zip'

def require(condition, message):
    if not condition: raise ValueError(message)

def sha(path):
    result = hashlib.sha256()
    with path.open('rb') as stream:
        for block in iter(lambda: stream.read(1024**2), b''): result.update(block)
    return result.hexdigest()

def write(path, data):
    path.write_text(json.dumps(data, indent=2, sort_keys=True) + '\n', encoding='utf-8')

def utc(): return datetime.now(timezone.utc).isoformat()

def command(args, timeout=30, environment=None):
    started = time.monotonic()
    try:
        result = subprocess.run([str(a) for a in args], stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT, timeout=timeout, env=environment, check=False)
        return {'exit': result.returncode, 'seconds': time.monotonic() - started,
                'text': result.stdout.decode('utf-8', errors='replace')[:32768]}
    except subprocess.TimeoutExpired:
        return {'exit': None, 'seconds': time.monotonic() - started, 'timed_out': True, 'text': ''}

def gh(endpoint, output, timeout=300):
    help_text = subprocess.check_output(['gh', 'api', '--help'], text=True, timeout=30)
    args = ['gh', 'api', endpoint]
    if '--allow-escape-sequences' in help_text: args.append('--allow-escape-sequences')
    with output.open('wb') as stream:
        result = subprocess.run(args, stdout=stream, stderr=subprocess.PIPE, timeout=timeout)
    require(result.returncode == 0, 'Read-only GitHub artifact API request failed')

def authenticate(private, public):
    metadata_path = public / 'artifact-original-api-metadata.json'
    gh(f'repos/techrote/cybersand/actions/artifacts/{ARTIFACT}', metadata_path)
    metadata = json.loads(metadata_path.read_text(encoding='utf-8'))
    require(metadata['id'] == ARTIFACT and metadata['size_in_bytes'] == OUTER_BYTES
        and metadata['digest'] == 'sha256:' + OUTER_SHA and not metadata['expired']
        and metadata['workflow_run']['id'] == RUN and metadata['workflow_run']['head_sha'] == B,
        'Original immutable evaluator API identity differs')
    outer = private / 'original-artifact.zip'
    gh(f'repos/techrote/cybersand/actions/artifacts/{ARTIFACT}/zip', outer)
    require(outer.stat().st_size == OUTER_BYTES and sha(outer) == OUTER_SHA, 'Original artifact size/digest differs')
    archive = private / NAME
    with zipfile.ZipFile(outer) as bundle:
        require(bundle.testzip() is None, 'Outer artifact ZIP CRC failure')
        selected = [i for i in bundle.infolist() if Path(i.filename).name == NAME]
        receipts = [i for i in bundle.infolist() if Path(i.filename).name == NAME[:-4] + '.json']
        require(len(selected) == len(receipts) == 1, 'Missing/ambiguous original archive or delivery receipt')
        with bundle.open(selected[0]) as src, archive.open('wb') as dst: shutil.copyfileobj(src, dst)
        delivery_raw = bundle.read(receipts[0])
    require(archive.stat().st_size == INNER_BYTES and sha(archive) == INNER_SHA, 'Inner evaluator size/digest differs')
    sys.path[:0] = [str(ROOT / 'tools/rapier_production'), str(ROOT / 'tools/rapier_synthesis'), str(ROOT / 'tools/ci')]
    import review_evaluator
    import foundation_portable_readback
    delivery = review_evaluator.strict_payload(delivery_raw)
    (public / 'original-delivery-receipt.json').write_bytes(delivery_raw)
    manifest = review_evaluator.validate_archive(archive, delivery, B, TREE)
    write(public / 'original-package-manifest.json', manifest)
    cold = {'guard_unchanged': True, 'qualified': False, 'route_population_executed': False}
    try:
        foundation_portable_readback.verify_source_manifest(manifest, B, TREE, manifest['engine']['version'])
        cold['qualified'] = True
    except ValueError as error: cold['error'] = str(error)
    require(cold.get('error') == 'Native build must match the delivered source and tree',
            'Expected original A-to-B cold prerequisite mismatch changed')
    write(public / 'known-cold-prerequisite.json', cold)
    extracted = private / 'fresh physics ZIP with spaces'; extracted.mkdir()
    with zipfile.ZipFile(archive) as bundle: bundle.extractall(extracted)
    for name, digest in manifest['files_sha256'].items():
        require(sha(extracted / name) == digest, 'Extracted original payload changed: ' + name)
    write(public / 'artifact-custody.json', {'artifact': ARTIFACT, 'producer_run': RUN, 'source': B, 'tree': TREE,
        'outer_sha256': OUTER_SHA, 'outer_bytes': OUTER_BYTES, 'inner_sha256': INNER_SHA,
        'inner_bytes': INNER_BYTES, 'API_size_digest_verified': True, 'outer_crc_verified_before_json': True,
        'inner_crc_and_all_payload_hashes_verified': True, 'diagnostic_only': True,
        'original_run_outcome': 'failure: ordinary Workbench timeout and cold identity preflight failure'})
    return extracted, manifest

def file_version_script(private):
    script = private / 'file-version.ps1'
    script.write_text("param([string]$LiteralPath)\n(Get-Item -LiteralPath $LiteralPath).VersionInfo | Select-Object FileVersion,ProductVersion,OriginalFilename | ConvertTo-Json -Compress\n", encoding='utf-8')
    return script

def inventory(private):
    tools = {}
    script = file_version_script(private)
    wpt = Path(os.environ.get('ProgramFiles(x86)', 'C:/Program Files (x86)')) / 'Windows Kits/10/Windows Performance Toolkit'
    for name in ('wpr.exe', 'tracerpt.exe', 'xperf.exe', 'WPAExporter.exe'):
        path = shutil.which(name)
        if not path and (wpt / name).is_file(): path = str(wpt / name)
        tools[name] = {'available': bool(path), 'path': path}
        if path:
            tools[name]['sha256'] = sha(Path(path))
            result = command(['powershell.exe', '-NoLogo', '-NoProfile', '-File', script, '-LiteralPath', path], 15)
            try: tools[name]['file_version'] = json.loads(result['text'])
            except ValueError: tools[name]['version_gap'] = 'File version metadata unavailable'
    return tools

def collect_caches(extracted, profile, public):
    roots = [extracted / 'godot/.godot/shader_cache']
    for app in (profile / 'Roaming/Godot', profile / 'Local/Godot'):
        if app.exists(): roots.extend(p for p in app.rglob('*') if p.is_dir() and p.name == 'shader_cache')
    copied, skipped, total = [], [], 0
    for index, root in enumerate(dict.fromkeys(roots)):
        if not root.is_dir(): continue
        for path in sorted(root.rglob('*')):
            if not path.is_file() or path.is_symlink(): continue
            length = path.stat().st_size
            if length > 16 * 1024**2 or total + length > 64 * 1024**2 or len(copied) >= 512:
                skipped.append({'relative': path.relative_to(root).as_posix(), 'bytes': length}); continue
            target = public / 'owned-shader-caches' / str(index) / path.relative_to(root)
            target.parent.mkdir(parents=True, exist_ok=True); shutil.copyfile(path, target)
            total += length
            copied.append({'relative': target.relative_to(public).as_posix(), 'bytes': length, 'sha256': sha(target)})
    return {'files': copied, 'bytes': total, 'skipped_by_explicit_bounds': skipped,
        'limits': {'files': 512, 'per_file_bytes': 16 * 1024**2, 'total_bytes': 64 * 1024**2},
        'scope': 'Generated shader caches only from immutable package or exclusively fresh Godot profile'}

def module_metadata(images, private):
    targets = {'d3dcompiler_47.dll', 'd3d10warp.dll', 'd3d11.dll', 'libglesv2.dll', 'libegl.dll'}
    rows = []
    script = file_version_script(private)
    for image in images:
        name = image['module'].lower()
        if name not in targets: continue
        raw = image['path'].replace('\\??\\', '')
        if raw.lower().startswith('\\systemroot\\'): raw = os.environ['SystemRoot'] + raw[11:]
        if raw.lower().startswith('\\device\\') and '\\windows\\' in raw.lower():
            raw = os.environ['SystemRoot'] + raw[raw.lower().index('\\windows\\') + 8:]
        path = Path(raw)
        if any(row['module'] == name and row.get('path') == str(path) for row in rows): continue
        row = {'module': name, 'path': str(path), 'observed_loaded_in_owned_pid': image['pid']}
        if path.is_file() and path.stat().st_size <= 64 * 1024**2:
            row.update(bytes=path.stat().st_size, sha256=sha(path))
            result = command(['powershell.exe', '-NoLogo', '-NoProfile', '-File', script, '-LiteralPath', path], 15)
            try: row['version'] = json.loads(result['text'])
            except ValueError: row['version_gap'] = 'Installed file version metadata unavailable'
        else: row['metadata_gap'] = 'Observed loader path unresolved or exceeds file bounds'
        rows.append(row)
    return rows

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--private', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    require(os.name == 'nt', 'Hosted Windows observation only')
    private, public = args.private.resolve(), args.output.resolve()
    require(private != public and private not in public.parents and public not in private.parents, 'Trace privacy boundary overlaps')
    private.mkdir(parents=True, exist_ok=False); public.mkdir(parents=True, exist_ok=False)
    record = {'schema': 'cybersand.admission-003.immutable-B-startup-diagnostic.v1', 'source': B,
        'diagnostic_source': subprocess.check_output(['git', 'rev-parse', 'HEAD'], text=True).strip(),
        'started_utc': utc(), 'ok': False, 'diagnostic_only': True, 'original_qualification_modified': False,
        'raw_system_trace_uploaded': False, 'dependencies_downloaded': False, 'symbol_downloads': False,
        'original_package_modified': False, 'gaps': []}
    def save(): write(public / 'diagnostic.json', record)
    save()
    try:
        extracted, manifest = authenticate(private, public)
        original = ROOT / 'tools/rapier_synthesis/package_window_close.py'
        expected = subprocess.check_output(['git', 'show', B + ':tools/rapier_synthesis/package_window_close.py'])
        require(original.read_bytes() == expected, 'Original window-close runner was altered')
        record['unchanged_window_close_runner_sha256'] = sha(original)
        import package_window_close
        profile = private / 'fresh profile'
        (profile / 'Roaming').mkdir(parents=True); (profile / 'Local').mkdir()
        cwd = private / 'unrelated physics working directory'; cwd.mkdir()
        evidence = public / 'execution'; evidence.mkdir()
        environment = {k: v for k, v in os.environ.items() if not k.upper().startswith('CYBERSAND_') and k not in ('GH_TOKEN', 'GITHUB_TOKEN')}
        environment.update(APPDATA=str(profile / 'Roaming'), LOCALAPPDATA=str(profile / 'Local'),
            CYBERSAND_LAUNCH_READY_RECEIPT=str(evidence / 'ordinary_workbench-ready.json'),
            CYBERSAND_LAUNCH_QUIT_AFTER_READY='0', CYBERSAND_SOURCE_REVISION=B)
        tools = inventory(private); record['installed_tools'] = tools
        wpr, tracerpt = tools['wpr.exe']['path'], tools['tracerpt.exe']['path']
        wpr_profile = Path(__file__).with_name('startup_cpu.wprp')
        record['profile_sha256'] = sha(wpr_profile)
        started = False
        instance = 'CyberSand-' + uuid.uuid4().hex
        record['owned_wpr_instance'] = instance
        if wpr:
            record['wpr_profiles'] = command([wpr, '-profiles'])
            record['wpr_version'] = command([wpr, '-version'])
            record['wpr_start'] = command([wpr, '-start', str(wpr_profile) + '!CyberSandCPU', '-filemode', '-instancename', instance], 30)
            started = record['wpr_start']['exit'] == 0
        else: record['gaps'].append('Installed WPR unavailable; original launcher still observed')
        if not started: record['gaps'].append('CPU trace not active; no substitute timing/stack claim')
        record['observer_pid'] = os.getpid()
        begin = time.time(); record['launcher_begin_utc'] = utc()
        try:
            save()
            # EXACT original no-argument call/requirements: B review_evaluator
            # lines260-264. package_window_close default remains90 seconds.
            process = package_window_close.run(extracted, cwd,
                'Godot_v4.7-stable_win64.exe', 'res://main.tscn', evidence,
                launcher='Open Ordinary Workbench.cmd', ready_marker='WORKBENCH_LAUNCH_READY',
                label='fresh-zip-ordinary-workbench-graphical', environment=environment,
                required_ready={'workbench_installed': True, 'production_owned_requested': True})
            record['original_launcher_process'] = process
        finally:
            end = time.time(); record['launcher_end_utc'] = utc()
            # Separate finalization bound never extends original launch90s.
            if wpr:
                record['wpr_stop'] = command([wpr, '-stop', private / 'startup.etl', '-skipPdbGen', '-instancename', instance], 90)
                if record['wpr_stop']['exit'] != 0:
                    record['wpr_cancel_after_failed_owned_stop'] = command([wpr, '-cancel', '-instancename', instance], 20)
            save()
        record['payload_post_run'] = {'files': len(manifest['files_sha256']),
            'all_original_payload_hashes_unchanged': all(sha(extracted / n) == h for n, h in manifest['files_sha256'].items())}
        record['shader_caches'] = collect_caches(extracted, profile, public)
        trace = private / 'startup.etl'
        if trace.is_file() and tracerpt and 'original_launcher_process' in record:
            xml = private / 'events.xml'
            record['tracerpt'] = command([tracerpt, trace, '-o', xml, '-of', 'XML', '-summary', private / 'summary.txt', '-lr', '-y'], 240)
            summary = private / 'summary.txt'
            raw = summary.read_bytes() if summary.exists() else b''
            text = raw.decode('utf-16' if raw.startswith((b'\xff\xfe', b'\xfe\xff')) else 'utf-8', errors='replace')
            record['trace_loss'] = owned_trace.loss_counters(text)
            if record['tracerpt']['exit'] == 0 and xml.is_file() and xml.stat().st_size <= 2 * 1024**3:
                try:
                    observation = owned_trace.project(xml, public / 'owned-events.jsonl.gz', process['pid'], os.getpid(), begin, end, record['trace_loss'])
                    record['owned_modules'] = module_metadata(observation.pop('owned_images'), private)
                    record['owned_observation'] = observation
                    write(public / 'owned-summary.json', observation)
                except (ValueError, KeyError) as error:
                    record['gaps'].append('Owned trace export failed closed: ' + str(error))
            else: record['gaps'].append('Installed tracerpt export unavailable/failed/oversize; raw trace remains private')
            xperf = tools['xperf.exe']['path']
            if xperf and record.get('owned_observation'):
                pids = sorted({p['pid'] for p in record['owned_observation']['owned_processes']})
                symbol_environment = dict(os.environ, _NT_SYMBOL_PATH='', _NT_ALT_SYMBOL_PATH='')
                result = command([xperf, '-i', trace, '-o', private / 'owned-stacks.txt', '-a', 'stack', '-pid', *map(str, pids)], 120, symbol_environment)
                record['xperf_owned_stack_export'] = {'exit': result['exit'], 'seconds': result['seconds'], 'symbols_downloaded': False}
                stack_file = private / 'owned-stacks.txt'
                if stack_file.exists() and stack_file.stat().st_size <= 128 * 1024**2:
                    record['xperf_owned_stack_export']['privacy_limit'] = 'Numeric PID export kept entirely private; incarnation-safe projection comes only from XML filter'
        else: record['gaps'].append('No completed CPU ETL/export tool; no CPU causal conclusion')
        log = (evidence / 'fresh-zip-ordinary-workbench-graphical.log').read_text(encoding='utf-8', errors='replace')
        record['progress'] = [json.loads(line.split(' ', 1)[1]) for line in log.splitlines() if line.startswith('WORKBENCH_LAUNCH_PROGRESS ')]
        record['overhead_limit'] = 'Instrumented diagnostic only; cannot replace original untraced90s gate or physical owner proof'
        counts = record.get('owned_observation', {}).get('event_counts', {})
        record['ok'] = counts.get('sample', 0) > 0 and counts.get('stack', 0) > 0 and record['payload_post_run']['all_original_payload_hashes_unchanged']
    except Exception as error:
        record['error'] = type(error).__name__ + ': ' + str(error)
    finally:
        record['finished_utc'] = utc(); save()
    print(json.dumps({'diagnostic_ok': record['ok'], 'original_launcher_ok': record.get('original_launcher_process', {}).get('ok'), 'gaps': record['gaps'], 'error': record.get('error')}))
    return 0 if record['ok'] else 1

if __name__ == '__main__': raise SystemExit(main())
