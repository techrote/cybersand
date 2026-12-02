"""Offline owner entry point for the distinct focused resilience package."""
from __future__ import annotations

# Admit source caches before importing any repository helper. -B prevents new
# bytecode but does not prevent Python from executing an existing stale cache.
import os as _bootstrap_os
import sys as _bootstrap_sys
_bootstrap_sys.dont_write_bytecode = True
_bootstrap_sys.pycache_prefix = None
_bootstrap_os.environ.pop('PYTHONPYCACHEPREFIX', None)
_bootstrap_os.environ['PYTHONDONTWRITEBYTECODE'] = '1'
_bootstrap_source = _bootstrap_os.path.abspath(_bootstrap_os.path.join(_bootstrap_os.path.dirname(__file__), '../..'))
for _bootstrap_part in ('tools', 'godot'):
    for _bootstrap_directory, _bootstrap_dirs, _bootstrap_files in _bootstrap_os.walk(
            _bootstrap_os.path.join(_bootstrap_source, _bootstrap_part)):
        if any(_bootstrap_os.path.islink(_bootstrap_os.path.join(_bootstrap_directory, name))
               or getattr(_bootstrap_os.path, 'isjunction', lambda _path: False)(
                   _bootstrap_os.path.join(_bootstrap_directory, name))
               for name in (*_bootstrap_dirs, *_bootstrap_files)):
            raise RuntimeError('Linked source entry before helper imports: ' + _bootstrap_directory)
        if any(name.lower().endswith('.pyc') for name in _bootstrap_files):
            raise RuntimeError('Untracked executable Python cache before helper imports: ' + _bootstrap_directory)

import argparse
from datetime import datetime, timezone
import importlib.util
import json
import os
from pathlib import Path
import sys
import uuid

import package as evaluator
import source_custody
from support import ROOT, common, digest, lab, require, write_json

# Reuse the proven bounded process-log and diagnostics collector. Their selected
# evaluator is this explicitly scoped package; the legacy admission is unchanged.
_spec = importlib.util.spec_from_file_location('_resilience_owner_process', ROOT / 'tools/objectshard_mainline/launcher.py')
owner = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(owner)
owner.evaluator = evaluator


def recording_mode(profile, requested=None):
    require(requested in (None, 'on', 'off'), 'Unknown owner recording selection')
    return requested if requested is not None else ('off' if profile == 'admission-closure' else 'on')


def open_workbench(args):
    require(os.name == 'nt', 'The portable owner evaluator runs on Windows')
    folder = args.package.resolve(strict=True)
    print('Verifying exact resilience source, native runtime and portable tools...', flush=True)
    record = evaluator.verify(folder, pristine=False, execute_tools=True)
    profile = evaluator.manifest_profile(record)
    recording = recording_mode(profile, args.recording)
    stamp = datetime.now(timezone.utc).strftime('%Y%m%dT%H%M%SZ') + '-' + uuid.uuid4().hex[:8]
    location = folder / 'diagnostics' / stamp
    location.mkdir(parents=True)
    receipt = location / 'owner-ready.json'
    environment = owner.environment(folder, record, receipt, args.scene)
    environment['CYBERSAND_PLAYABILITY_OWNER_RECORDING'] = '1' if recording == 'on' else '0'
    if args.hosted_smoke: environment['CYBERSAND_PLAYABILITY_OWNER_QUIT_AFTER_READY'] = '1'
    engine = folder / evaluator.base.CONSOLE
    flags = [str(engine), '--path', str(folder / 'source/godot'), '--render-thread', 'safe']
    source_custody.prepare_imports(folder / 'source')
    imported = owner.run_child([*flags, '--headless', '--audio-driver', 'Dummy', '--editor', '--quit'],
        cwd=folder, env=environment, log=location / 'import.log', timeout=180)
    launch = {'schema': 'objectshard-m4-resilience-owner-launch-v1', 'source_commit': record['source_commit'],
              'source_tree': record['source_tree'], 'scene': args.scene, 'import': imported,
              'recording': recording,
              'manifest_sha256': digest(folder / evaluator.MANIFEST), 'physical_owner_evaluated': False}
    write_json(location / 'launch.json', launch)
    require(imported['exit_code'] == 0 and not imported['timed_out'], 'Engine import failed; see diagnostics')
    qualified = json.loads((folder / 'qualification/focused/FOCUSED-QUALIFICATION.json').read_bytes())
    source_custody.verify_import_settings(folder / 'source', qualified.get('generated_imports', {}), complete=True)
    evaluator.verify(folder, pristine=False)
    for name in ('audio_driver', 'rendering_method', 'rendering_driver'):
        value = getattr(args, name)
        if value is not None: flags += ['--' + name.replace('_', '-'), value]
    if args.scene == 'ordinary' and profile != 'admission-closure':
        observer = folder / 'source/tools/pubpres_recovery_windows/owner_start.gd'
        argv = [*flags, '--script', str(observer), '--', '--workbench']
    else:
        observer = folder / 'source/tools/objectshard_resilience/owner_start.gd'
        selection = ['--workbench'] if args.scene == 'ordinary' else [
            '--shared-workbench', '--objectshard-m4-workbench', '--object-shard-scene=' + args.scene]
        argv = [*flags, '--script', str(observer), '--', *selection]
        if recording == 'on' and args.scene != 'ordinary': argv.append('--objectshard-diagnostics')
    application = owner.run_child(argv, cwd=folder, env=environment, log=location / 'workbench.log',
                                  timeout=300 if args.hosted_smoke else None)
    launch['application'] = application
    if receipt.is_file(): launch['owner_ready_sha256'] = digest(receipt)
    launch['status'] = 'clean-exit' if application['exit_code'] == 0 and not application['timed_out'] else 'failed'
    write_json(location / 'launch.json', launch)
    print('OBJECTSHARD_RESILIENCE_LAUNCH_RESULT ' + json.dumps({'path': str(location), 'status': launch['status']}), flush=True)
    return int(launch['status'] != 'clean-exit')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('command', choices=('open', 'verify', 'collect'))
    parser.add_argument('--package', type=Path, required=True)
    parser.add_argument('--scene', choices=evaluator.SCENES, default='ordinary')
    parser.add_argument('--recording', choices=('on', 'off'),
                        help='Opt into detailed owner recording; closure evaluator defaults to off')
    parser.add_argument('--hosted-smoke', action='store_true')
    parser.add_argument('--output', type=Path)
    parser.add_argument('--audio-driver', choices=('Dummy',))
    parser.add_argument('--rendering-method', choices=('gl_compatibility',))
    parser.add_argument('--rendering-driver', choices=('opengl3', 'opengl3_angle'))
    args = parser.parse_args()
    environment = lab.dependency_environment(args.package.resolve(strict=True))
    os.environ.clear(); os.environ.update(environment)
    if args.command == 'open': return open_workbench(args)
    if args.command == 'collect': return owner.collect(args.package, args.output)
    record = evaluator.verify(args.package, pristine=False, execute_tools=os.name == 'nt')
    print(json.dumps({'status': 'passed', 'source_commit': record['source_commit'], 'source_tree': record['source_tree']}))
    return 0


if __name__ == '__main__': raise SystemExit(main())
