"""Independent execution from the actual delivered focused Windows ZIP."""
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
import json
import ntpath
import os
from pathlib import Path
import time

import package as evaluator
import evaluator_update
from support import focused_driver
run_focus = focused_driver()
from support import common, digest, lab, require, write_json


def cmd(folder, name, arguments, output, environment, *, working_directory=None, expect_success=True):
    # Preserve CMD's required outer quoting in spaces/parentheses/Unicode paths.
    comspec = os.environ.get('ComSpec', r'C:\Windows\System32\cmd.exe')
    command = '"' + comspec + '" /d /s /c ""' + str(folder / name) + '" ' + arguments + '"'
    cwd = (output.parent if working_directory is None else working_directory).resolve(strict=True)
    installation = folder.resolve(strict=True)
    require(not cwd.is_relative_to(installation) and not installation.is_relative_to(cwd),
            'Shipped command must be qualified from an unrelated working directory')
    started = time.monotonic()
    with output.open('xb') as stream:
        code, timed_out = run_focus.bounded_process(command, cwd=cwd, env=environment,
                                                   stdout=stream, timeout=600)
    require(type(code) is int and not timed_out and (code == 0 if expect_success else code != 0),
            'Actual shipped CMD outcome differs: ' + name)
    raw = output.read_text(encoding='utf-8')
    if expect_success:
        require(not run_focus.ERROR.search(raw), 'Actual shipped CMD emitted failure/skip: ' + name)
    return {'name': name, 'command': command, 'exit_code': code, 'timed_out': timed_out,
            'expected_success': expect_success, 'working_directory': str(cwd),
            'wall_seconds': time.monotonic()-started, 'log_sha256': digest(output)}


def verify_external_identity(record, actual_manifest_sha256, *, source=None, tree=None, manifest=None):
    profile = evaluator.manifest_profile(record)
    if profile == 'admission-closure':
        require(all(value is not None for value in (source, tree, manifest)),
                'Closure extraction requires independent source, tree and manifest pins')
    for name, expected, actual, expression in (
            ('source', source, record.get('source_commit'), common.HEX40),
            ('tree', tree, record.get('source_tree'), common.HEX40),
            ('manifest', manifest, actual_manifest_sha256, common.HEX64)):
        if expected is not None:
            require(isinstance(expected, str) and expression.fullmatch(expected) and actual == expected,
                    'Delivered ' + name + ' differs from its independent pin')
    return {'source_commit': source, 'source_tree': tree, 'manifest_sha256': manifest,
            'complete_external_identity': all(value is not None for value in (source, tree, manifest))}


def integrity_failure_control(folder, output, environment, working_directory):
    """Execute the actual delivered verifier against one reversible changed byte."""
    target = folder / 'READ-ME.md'
    original = target.read_bytes()
    before = digest(target)
    try:
        target.write_bytes(original + b'\nIndependent integrity negative control.\n')
        receipt = cmd(folder, 'Verify Evaluator.cmd', '--hosted-smoke', output,
                      environment, working_directory=working_directory, expect_success=False)
        require('Changed focused payload: READ-ME.md' in output.read_text(encoding='utf-8'),
                'Changed payload failed for an unrelated reason')
    finally:
        target.write_bytes(original)
    require(digest(target) == before, 'Negative-control payload restoration failed')
    return {**receipt, 'control': 'changed_owner_guide', 'restored_sha256': before}


def verify_closure_startup(ready, manifest, scene, recording):
    require(ready.get('schema') == 'objectshard-resilience-owner-start-v1'
            and ready.get('ready') is True and ready.get('scene') == scene
            and ready.get('source_commit') == manifest['source_commit']
            and ready.get('native_sha256') == manifest['runtime']['cybersand_runtime']['sha256']
            and ready.get('rapier_sha256') == manifest['runtime']['rapier_runtime']['sha256']
            and ready.get('engine_sha256') == manifest['engine']['gui']['sha256'],
            'Closure startup source or runtime identity differs: ' + scene)
    require(ready.get('structural_enabled') is (scene != 'ordinary')
            and (scene == 'ordinary' or ready.get('paused') is True),
            'Closure startup Structures selection differs: ' + scene)
    require(ready.get('gameplay_recording') is recording
            and ready.get('structural_recording') is (recording and scene != 'ordinary'),
            'Closure startup optional recording differs: ' + scene)


def actual_modules(folder, output, environment, manifest):
    """Reuse the strict existing owned-GUI-PID module inspector unchanged."""
    target = output / 'runtime-modules.json'
    argv = ['powershell.exe', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File',
            str(folder / 'source/tools/ci/check_windows_package_modules.ps1'),
            '-Package', str(folder), '-Evidence', str(target),
            '-ManifestFile', evaluator.MANIFEST, '-ProjectRelative', 'source/godot']
    with (output / 'runtime-modules.log').open('xb') as stream:
        code, timed_out = run_focus.bounded_process(argv, cwd=folder, env=environment, stdout=stream, timeout=120)
    require(code == 0 and not timed_out, 'Actual extracted Windows module inspection failed')
    record = json.loads(target.read_text(encoding='utf-8-sig'))
    require(record.get('status') == 'passed' and record.get('source_commit') == manifest['source_commit']
            and record.get('source_tree') == manifest['source_tree'] and not record.get('error')
            and record.get('cleanup', {}).get('terminated_owned_process') is True
            and record.get('cleanup', {}).get('environment_restored') is True
            and not record.get('cleanup', {}).get('error'), 'Incomplete actual module or owned-process teardown evidence')
    expected = {'vcruntime140.dll', 'source/' + common.NATIVE['windows'], 'source/' + common.RAPIER['windows']}
    modules = record.get('modules', [])
    require(len(modules) == 3 and {item.get('relative_path') for item in modules} == expected,
            'Missing actual native, Rapier or app-local VC module')
    require(record.get('executable', {}).get('relative_path') == evaluator.base.GUI,
            'Actual GUI process executable identity missing')
    for item in [*modules, record['executable']]:
        name = item['relative_path']; wanted = manifest['files_sha256'][name]
        expected_path = ntpath.normcase(ntpath.normpath(str(folder / name)))
        require(item.get('status') == 'verified'
                and all(item.get(key) == wanted for key in ('expected_sha256', 'packaged_sha256', 'observed_sha256'))
                and all(ntpath.normcase(ntpath.normpath(item.get(key, ''))) == expected_path
                        for key in ('expected_path', 'observed_path')), 'Windows loaded a mismatched runtime: ' + name)
    return {'report': record, 'sha256': digest(target),
            'scope': 'actual live GUI process module paths and hashes, then owned process teardown; no owner acceptance'}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--archive', type=Path, required=True)
    parser.add_argument('--sha256', required=True)
    parser.add_argument('--base-archive', type=Path)
    parser.add_argument('--target-manifest-sha256')
    parser.add_argument('--expected-source')
    parser.add_argument('--expected-tree')
    parser.add_argument('--installation', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    require(os.name == 'nt' and not args.output.exists(), 'Use a fresh independent Windows extraction/evidence directory')
    args.output.mkdir(parents=True)
    args.output = args.output.resolve()
    args.installation = args.installation.resolve()
    working_directory = args.output / 'Unrelated command working directory'
    working_directory.mkdir()
    result = {'schema': 'objectshard-m4-resilience-extracted-v1', 'status': 'running', 'failures': [],
              'archive_sha256': args.sha256, 'physical_owner_evaluated': False, 'commands': []}
    try:
        if args.base_archive is None:
            record = evaluator.extract(args.archive, args.installation, args.sha256)
            result['delivery_kind'] = 'complete_archive'
        else:
            require(common.HEX64.fullmatch(args.target_manifest_sha256 or ''), 'Missing exact complete target manifest pin')
            update_folder = args.installation.parent / (args.installation.name + ' Update Ω')
            evaluator_update.unpack(args.archive, update_folder, args.sha256)
            initial_update, _ = evaluator_update.read_update(update_folder)
            require(initial_update['target_manifest_sha256'] == args.target_manifest_sha256,
                    'Update does not reconstruct the independently pinned complete evaluator')
            update_environment = common.selected_environment(os.environ)
            update_environment.update(PYTHONDONTWRITEBYTECODE='1', PYTHONUTF8='1')
            result['commands'].append(cmd(update_folder, 'Apply Update.cmd',
                '"' + str(args.base_archive.resolve()) + '" "' + str(args.installation.resolve()) + '" --no-pause',
                args.output / 'update-materialization.log', update_environment, working_directory=working_directory))
            updater_receipts = []
            for line in (args.output / 'update-materialization.log').read_text(encoding='utf-8').splitlines():
                try:
                    item = json.loads(line)
                except json.JSONDecodeError:
                    continue
                if isinstance(item, dict) and item.get('schema') == evaluator_update.SCHEMA:
                    updater_receipts.append(item)
            require(len(updater_receipts) == 1, 'Missing actual shipped updater receipt')
            updated = updater_receipts[0]
            require(updated.get('status') == 'passed' and updated.get('actual_complete_verifier_executed') is True
                    and updated.get('original_archive_unchanged') is True
                    and updated.get('physical_owner_accepted') is False
                    and updated.get('source_commit') == initial_update['source_commit']
                    and updated.get('source_tree') == initial_update['source_tree']
                    and updated.get('target_manifest_sha256') == args.target_manifest_sha256,
                    'Actual updater did not authenticate original/result/complete verifier')
            record = evaluator.verify(args.installation, execute_tools=True)
            require(digest(args.installation / evaluator.MANIFEST) == args.target_manifest_sha256
                    and digest(args.base_archive) == evaluator_update.BASE_ARCHIVE_SHA256,
                    'Result manifest or unchanged original ZIP differs after actual CMD')
            result.update(delivery_kind='authenticated_sibling_update', actual_updater=updated,
                          base_archive_sha256=evaluator_update.BASE_ARCHIVE_SHA256)
        result.update(source_commit=record['source_commit'], source_tree=record['source_tree'],
                      manifest_sha256=digest(args.installation / evaluator.MANIFEST))
        profile = evaluator.manifest_profile(record)
        _, _, selection = evaluator.qualification_settings(profile)
        result['qualification_profile'] = profile
        result['external_identity'] = verify_external_identity(record, result['manifest_sha256'],
            source=args.expected_source, tree=args.expected_tree, manifest=args.target_manifest_sha256)
        if profile == 'admission-closure':
            require(' ' in str(args.installation), 'Closure extraction must exercise an installation path containing spaces')
        result['installation_path'] = str(args.installation)
        result['command_working_directory'] = str(working_directory)
        environment = common.selected_environment(lab.dependency_environment(args.installation))
        environment.update(PYTHONDONTWRITEBYTECODE='1', PYTHONUTF8='1')
        result['commands'].append(cmd(args.installation, 'Verify Evaluator.cmd', '--hosted-smoke',
            args.output / 'verify.log', environment, working_directory=working_directory))
        if profile == 'admission-closure':
            result['integrity_negative_control'] = integrity_failure_control(args.installation,
                args.output / 'changed-guide-verifier.log', environment, working_directory)
        shortcuts = [(name, scene, None) for name, scene in evaluator.commands_for_profile(profile).items()]
        if profile == 'admission-closure':
            shortcuts.append(('Open Structural Cut.cmd', 'structural_cut', 'on'))
        for name, scene, recording in shortcuts:
            if profile == 'resilience' and scene not in ('ordinary', 'resilience_lava', 'resilience_water', 'tower', 'owner_tower'): continue
            before = set((args.installation / 'diagnostics').glob('*/owner-ready.json'))
            result['commands'].append(cmd(args.installation, name,
                '--hosted-smoke --audio-driver Dummy --rendering-method gl_compatibility --rendering-driver opengl3_angle'
                + (' --recording ' + recording if recording else ''),
                args.output / (scene + ('-recording-' + recording if recording else '') + '.log'),
                environment, working_directory=working_directory))
            after = set((args.installation / 'diagnostics').glob('*/owner-ready.json'))
            added = after - before
            require(len(added) == 1, 'Missing/ambiguous real startup receipt: ' + scene)
            ready_path = added.pop(); ready = json.loads(ready_path.read_bytes())
            require(ready.get('ready') is True and ready.get('source_commit') == record['source_commit'],
                    'Startup source/ready identity differs: ' + scene)
            if profile == 'admission-closure':
                verify_closure_startup(ready, record, scene, recording == 'on')
            elif scene != 'ordinary':
                require(ready.get('schema') == 'objectshard-resilience-owner-start-v1'
                        and ready.get('scene') == scene and ready.get('paused') is True
                        and ready.get('native_sha256') == record['runtime']['cybersand_runtime']['sha256']
                        and ready.get('rapier_sha256') == record['runtime']['rapier_runtime']['sha256']
                        and ready.get('engine_sha256') == record['engine']['gui']['sha256']
                        and ready.get('structural_enabled') is True, 'Actual source/runtime structural startup differs')
            result['commands'][-1]['ready'] = ready
        result['actual_windows_modules'] = actual_modules(args.installation, args.output, environment, record)
        # Re-execute all semantic assertions from ONLY the shipped source/tools,
        # shipped runtime, shipped Python and shipped engine in this fresh tree.
        python = args.installation / 'dependencies/python/python.exe'
        runner = args.installation / 'source/tools/objectshard_resilience/run_focus.py'
        profile_flags = ['--admission-closure'] if profile == 'admission-closure' else []
        with (args.output / 'independent-focus.log').open('xb') as stream:
            code, timed_out = run_focus.bounded_process([str(python), str(runner), '--source', str(args.installation / 'source'),
                '--runtime', str(args.installation / 'provenance/windows'), '--engine', str(args.installation / evaluator.base.CONSOLE),
                '--output', str(args.output / 'independent-focus'), '--render', *profile_flags], cwd=working_directory,
                env=environment, stdout=stream, timeout=3600)
        require(code == 0 and not timed_out, 'Actual extracted focused assertions failed')
        result['independent_focused'] = run_focus.verify(args.output / 'independent-focus', args.installation / 'source',
                                                       args.installation / 'provenance/windows', 'windows', selection=selection)
        result['commands'].append(cmd(args.installation, 'Collect Results.cmd', '--hosted-smoke',
            args.output / 'collect.log', environment, working_directory=working_directory))
        result['collected_archives'] = [{'name': p.name, 'sha256': digest(p), 'bytes': p.stat().st_size}
                                       for p in args.installation.glob('ObjectShard-results-*.zip')]
        require(len(result['collected_archives']) == 1, 'Actual delivered diagnostics collector did not create one result')
        evaluator.verify(args.installation, pristine=False, execute_tools=True)
        result['payload_after_execution'] = 'all original authenticated bytes unchanged'
    except BaseException as error:
        result['failures'].append(type(error).__name__ + ': ' + str(error))
        if not isinstance(error, Exception):
            raise
    finally:
        result['status'] = 'failed' if result['failures'] else 'passed'
        write_json(args.output / 'EXTRACTED-QUALIFICATION.json', result)
    print(json.dumps({'status': result['status'], 'failures': result['failures']}), flush=True)
    return int(result['status'] != 'passed')


if __name__ == '__main__': raise SystemExit(main())
