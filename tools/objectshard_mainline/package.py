"""Complete Draft/HOLD M4 integration evaluator, with accepted portable tools.

Reuse accepted archive/path, source-history, dependency and payload validators.
The inherited PUBPRES publisher and its admission are never changed. This new
package has an explicit qualification-overlay policy: the shipped DLL comes
from the complete original build receipt, while original retained runtime
pointers remain recoverable in its embedded Git database.
"""
from __future__ import annotations

import argparse
import importlib.util
import json
import os
from pathlib import Path
import re
import shutil
import sys
import zipfile

import common
import qualification

ROOT = Path(__file__).resolve().parents[2]
sys.path.append(str(ROOT / 'tools/pubpres_mainline'))
_spec = importlib.util.spec_from_file_location(
    '_objectshard_accepted_windows_package', ROOT / 'tools/pubpres_mainline/package.py')
_base = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_base)

require, digest, write_json = common.require, common.digest, common.write_json
MANIFEST = 'OBJECTSHARD-MAINLINE-EVALUATOR.json'
SCHEMA = 'objectshard-mainline-windows-evaluator-v1'
M4_SCENES = ('tower', 'perforated', 'weathered', 'editing_yard', 'owner_tower', 'stress')
SCENES = (*_base.SCENES, *('m4-' + name for name in M4_SCENES))
COMMANDS = {**_base.COMMANDS,
            'Open Structural Tower.cmd': 'm4-tower',
            'Open Perforated Masonry.cmd': 'm4-perforated',
            'Open Weathered Timber.cmd': 'm4-weathered',
            'Open Mixed Editing Yard.cmd': 'm4-editing_yard',
            'Open Owner Tower.cmd': 'm4-owner_tower',
            'Open Structural Capacity Yard.cmd': 'm4-stress'}
lab, base = _base.lab, _base.base
MAX_EXPANDED, MAX_MEMBER, MAX_FILES = _base.MAX_EXPANDED, _base.MAX_MEMBER, _base.MAX_FILES
safe, omit_regenerated_imports = _base.safe, _base.omit_regenerated_imports


def command(scene=None, *, verify=False, collect=False):
    require(scene in SCENES or scene is None, 'Unknown owner scene')
    action = 'verify' if verify else 'collect' if collect else 'open'
    extra = '' if scene is None else ' --scene ' + scene
    return ('@echo off\r\nsetlocal DisableDelayedExpansion\r\n'
            'set "PYTHONHOME="\r\nset "PYTHONPATH="\r\nset "PYTHONNOUSERSITE=1"\r\n'
            '"%~dp0dependencies\\python\\python.exe" "%~dp0source\\tools\\objectshard_mainline\\launcher.py" '
            + action + ' --package "%~dp0."' + extra + ' %*\r\n'
            'set "result=%errorlevel%"\r\n'
            'if not "%result%"=="0" if /i not "%~1"=="--hosted-smoke" pause\r\n'
            'exit /b %result%\r\n').encode('ascii')


def build_identity(source: Path, runtime: Path) -> dict:
    """Read actual build custody; do not call an overlay a publication."""
    admission = common.admit_source(source)
    original, checked = common.runtime_record(source, runtime, 'windows')
    return {'schema': 'objectshard-mainline-delivery-native-build-v1',
            'application': {key: admission[key] for key in ('source_commit', 'source_tree')},
            'original_build_source': original['source_commit'],
            'original_build_tree': original['source_tree'],
            'build_receipt_sha256': digest(runtime / 'PUBPRES-RUNTIME.json'),
            'application_binding': checked['application_binding'],
            'publication_claimed': False, 'qualification_overlay': True,
            'physical_owner_acceptance': 'HOLD', 'mainline_merge_authorized': False}


# Configure a private module instance only. The complete inherited validators
# continue to inspect every source file, tool, loaded dependency and payload.
_base.MANIFEST, _base.SCHEMA = MANIFEST, SCHEMA
_base.SCENES, _base.COMMANDS = SCENES, COMMANDS
_base.command, _base.publication_identity = command, build_identity
file_map = _base.file_map
read_manifest = _base.read_manifest
verify_source = _base.verify_source
_verify_payload = _base.verify


def verify(package: Path, *, pristine=True, execute_tools=False):
    record = _verify_payload(package, pristine=pristine, execute_tools=execute_tools)
    require(record.get('m4_qualified_reference') == common.QUALIFIED_M4
            and record.get('objectshard_default_enabled') is False
            and record.get('structural_launchers') == list(M4_SCENES),
            'Changed structural admission or default policy')
    gate = package / 'qualification/objectshard.json'
    require(digest(gate) == record.get('m4_source_gate_sha256'), 'Changed structural source gate')
    receipt = json.loads(gate.read_bytes())
    require(receipt.get('source_commit') == record['source_commit']
            and receipt.get('source_tree') == record['source_tree']
            and receipt.get('status') == 'passed' and receipt.get('failures') == []
            and receipt.get('runtime', {}).get('native_sha256') == record['runtime']['cybersand_runtime']['sha256'],
            'Structural gate is not bound to the shipped application and DLL')
    return record


_base.verify = verify


def verify_m4_gate(folder: Path, source: Path, runtime: Path) -> dict:
    """Re-read successful process receipts and their original log bytes."""
    record = json.loads((folder / 'qualification.json').read_bytes())
    identity = common.source_identity(source)
    native, checked = common.runtime_record(source, runtime, 'windows')
    pointer = lab.LFS_POINTER.fullmatch(common.git(source, 'show', 'HEAD:' + common.RAPIER['windows']))
    require(pointer is not None, 'M4 qualification has no canonical source-pinned Rapier dependency')
    observed = record.get('runtime', {})
    require(observed.get('godot_version') == base.GODOT_VERSION
            and observed.get('godot_sha256') == base.GODOT_EXECUTABLE_SHA256[base.CONSOLE]
            and observed.get('rapier_sha256') == pointer[1].decode(),
            'M4 qualification engine/version/Rapier differs from the exact shipped pins')
    require(record.get('schema') == 'objectshard-m4-workbench-qualification-v1'
            and record.get('status') == 'passed' and record.get('failures') == []
            and record.get('source_commit') == identity['source_commit']
            and record.get('source_tree') == identity['source_tree']
            and record.get('runtime', {}).get('platform') == 'win32'
            and record['runtime'].get('native_sha256') == native['runtime_sha256']
            and record.get('native_source_inputs') == native['source_inputs_sha256'],
            'M4 qualification is incomplete or belongs to another source/runtime')
    admission = record.get('mainline_admission', {})
    require(admission.get('schema') == 'objectshard-mainline-m4-native-admission-v1'
            and all(admission.get('source', {}).get(key) == value for key, value in identity.items())
            and admission.get('original_build_source') == native['source_commit']
            and admission.get('original_build_receipt_sha256') == digest(runtime / 'PUBPRES-RUNTIME.json')
            and admission.get('native_input_binding') == checked['application_binding']
            and admission.get('selectors') == common.SELECTORS
            and admission.get('physical_acceptance') == 'HOLD',
            'Missing or foreign complete-native-build admission for M4 execution')
    cases = record.get('cases', [])
    names = [case.get('name') for case in cases]
    # The mission wrapper only adds cases to the complete original assertion
    # inventory. The original graphical route explicitly qualifies long_burn
    # in its headless partner, so retain exactly that existing exception.
    import run_m4
    required = {name for name, _ in (*run_m4.inherited.FOCUSED, *run_m4.COMPOUND, *run_m4.CONTROLLED)
                if not (record.get('render_requested') is True and name.endswith('long_burn'))}
    required.update(('m4_workbench_import', 'm4_fresh_authored_reopen',
                     'test_object_shard_m4_optional_diagnostics_cli'))
    schemas = dict((*run_m4.inherited.FOCUSED, *run_m4.COMPOUND, *run_m4.CONTROLLED))
    schemas.update(m4_fresh_authored_reopen='objectshard-m4-fresh-authored-reopen-v1',
                   test_object_shard_m4_optional_diagnostics_cli='objectshard-m4-optional-diagnostics-v1')
    require(len(names) == len(set(names)) and required <= set(names), 'Incomplete M4 case inventory')
    scripts = record.get('executed_script_inputs', {})
    required_scripts = {'godot/tests/' + name + '.gd' for name in required if name.startswith('test_')
                        and name != 'test_object_shard_m4_optional_diagnostics_cli'}
    required_scripts.update(('godot/tests/fixtures/object_shard_m4_authored_reopen.gd',
                             'tools/objectshard/qualify_workbench.py', 'tools/objectshard_mainline/run_m4.py',
                             'tools/objectshard_mainline/common.py'))
    require(isinstance(scripts, dict) and required_scripts <= set(scripts),
            'M4 execution lacks its complete required script custody')
    for name, wanted in scripts.items():
        path = source / safe(name)
        require(common.HEX64.fullmatch(str(wanted)) and path.is_file() and not path.is_symlink()
                and digest(path) == wanted, 'Changed M4 executed source: ' + name)
    for case in cases:
        log = folder / safe(case['log'])
        require(case.get('status') == 'passed' and case.get('returncode') == 0
                and case.get('natural_completion') is True and not case.get('skip_messages')
                and case.get('diagnostic_error') in (None, False, '')
                and all(case.get(key) is None for key in ('launch_error', 'capture_error', 'timeout_diagnostic_error'))
                and digest(log) == case.get('log_sha256'), 'Changed or unsuccessful M4 case: ' + case['name'])
        raw = log.read_text(encoding='utf-8', errors='strict')
        require(not run_m4.inherited.runner.case_diagnostic_error(case['name'], raw, 0)
                and not any(re.search(r'\bskipped\b|^\s*SKIP\b', line, re.IGNORECASE) for line in raw.splitlines()),
                'Original M4 process output contains a failure or skip: ' + case['name'])
        if case['name'] in schemas:
            require(case.get('receipt', {}).get('schema') == schemas[case['name']],
                    'Missing actual semantic completion: ' + case['name'])
        if 'receipt' in case:
            wanted = case['receipt']
            found = []
            for line in raw.splitlines():
                try:
                    value = json.loads(line)
                except json.JSONDecodeError:
                    continue
                if isinstance(value, dict) and value.get('schema') == wanted.get('schema'):
                    found.append(value)
            require(found == [wanted] and wanted.get('failures') in ([], 0)
                    and type(wanted.get('checks')) is int and wanted['checks'] > 0,
                    'Original native/graphical completion differs from the M4 record: ' + case['name'])
    return record


def owner_guide(identity):
    return f'''# CyberSand structural destruction evaluator

Application: `{identity['source_commit']}`
Tree: `{identity['source_tree']}`

Extract the downloaded Actions archive and the evaluator ZIP inside it into a
writable folder. Keep all files together. Godot 4.7, native simulation, Rapier,
Python, Git and the Materials Lab compiler are included.

Open **Open Structural Tower.cmd**. The ordinary Workbench opens with Structures
explicitly enabled for this session. **Open Workbench.cmd** retains the accepted
ordinary default with Structures off. Perforated Masonry, Weathered Timber,
Mixed Editing Yard, Owner Tower and Structural Capacity Yard have separate
shortcuts. These are authored starts, not saved live simulation checkpoints.

## Short owner route

1. Click Play once to start Structures. Cut the tower supports with Eraser while
   running, or pause after starting to place a precise cut. Watch falling and
   settling bodies after resuming.
2. Continue dragging through terrain and falling material. Release, change tool,
   move the camera and pause; no old stroke should restart by itself.
3. Cut settled fragments repeatedly. Geometry, visible material and picking
   should agree; hidden terrain stays protected by foreground owned material.
4. Try Perforated Masonry, Weathered Timber and Mixed Editing Yard. Compare
   ordinary terrain painting beside structural cuts and active physical actors.
5. Try the capacity yard. The M4 cap stays 16 rigid bodies. Deferred fragments
   remain owned; a capacity refusal must not delete or duplicate material.
6. Save start and reopen it. This restores authored construction, not live
   detached poses, damage, inventory or combustion. Layered Strata and persistent
   areas retain their explicit incompatibility boundaries with live structures.
7. Close normally, reopen an ordinary Workbench and try Actors, Strata, Art,
   Architecture and Materials Lab. **Open Persistent Areas.cmd** retains the
   separate RAMCACHE route and its durable close/reopen behavior.

**Collect Results.cmd** creates a local diagnostic ZIP after closing the game.
It does not upload anything or collect private Art conversations or authored
worlds. **Verify Evaluator.cmd** verifies all shipped files and portable source.
Use the in-Workbench structural diagnostic export for detailed edit outcomes;
include its path, scenario, renderer and this application SHA in feedback.

This is a Draft/HOLD evaluator. Hosted execution does not establish physical
Windows/NVIDIA performance, appearance or owner acceptance. The separate M5
debris-demotion programme is not implemented here.
'''


def build(args):
    require(os.name == 'nt', 'Build the complete evaluator on Windows')
    source = args.source.resolve()
    require(source == ROOT.resolve(), 'Use the packager from the exact source')
    admission = common.admit_source(source)
    identity = {key: admission[key] for key in ('source_commit', 'source_tree')}
    common.runtime_record(source, args.runtime, 'windows')
    native_build = build_identity(source, args.runtime)
    m4_gate = verify_m4_gate(args.m4_qualification.resolve(), source, args.runtime.resolve())
    output, archive = args.output.resolve(), args.archive.resolve()
    require(not output.exists() and not archive.exists() and not output.is_relative_to(source)
            and not archive.is_relative_to(output), 'Choose fresh external package/archive destinations')
    modes = {}
    for folder in args.qualification:
        value = qualification.verify(source, args.runtime.resolve(), args.project.resolve(), folder.resolve(), 'windows')
        require(value['mode'] in ('ramcache', 'strata', 'shared') and value['mode'] not in modes,
                'Unexpected or duplicate source gate')
        modes[value['mode']] = {'record': value, 'record_sha256': digest(folder / qualification.MANIFEST)}
    require(set(modes) == {'ramcache', 'strata', 'shared'}, 'Three actual resulting-source Windows feature gates are required')
    output.mkdir(parents=True)
    repository = lab.stage_source(source, identity['source_commit'], output / 'source')
    runtime = output / 'provenance/windows'
    runtime.parent.mkdir()
    shutil.copytree(args.runtime, runtime)
    common.install_runtime(output / 'source', runtime, output / 'source/godot', 'windows')
    materialized = {}
    for name in (common.RAPIER['windows'], 'godot/tools/gentek_reciprocal.exe'):
        pointer = lab.LFS_POINTER.fullmatch(common.git(source, 'show', 'HEAD:' + name))
        require(pointer is not None, 'Dependency is not a canonical LFS pointer')
        expected = {'sha256': pointer[1].decode(), 'size': int(pointer[2])}
        require(digest(source / name) == expected['sha256'] and (source / name).stat().st_size == expected['size'],
                'Source dependency is not materialized from its exact pointer')
        shutil.copyfile(source / name, output / 'source' / name)
        materialized[name] = expected
    omitted = omit_regenerated_imports(output / 'source')
    tools = lab.stage_dependencies(output / 'dependencies', python_root=args.python_root, git_root=args.git_root,
                                  compiler_root=args.compiler_root)
    engine = base.stage_dependencies(output, args.godot_zip, args.vc_runtime, args.notices)
    shutil.copyfile(output / 'vcruntime140.dll', output / 'source/godot/addons/cybersand_native/bin/vcruntime140.dll')
    for name, scene in COMMANDS.items():
        (output / name).write_bytes(command(scene))
    (output / 'Verify Evaluator.cmd').write_bytes(command(verify=True))
    (output / 'Collect Results.cmd').write_bytes(command(collect=True))
    (output / 'READ-ME.md').write_text(owner_guide(identity), encoding='utf-8')
    gates = output / 'qualification'
    gates.mkdir()
    for mode, entry in modes.items():
        write_json(gates / (mode + '.json'), entry)
    write_json(gates / 'objectshard.json', m4_gate)
    record = {'schema': SCHEMA, 'mission': common.MISSION, **identity,
              'accepted_main': common.ACCEPTED_MAIN, 'owner_reference': common.OWNER_REFERENCE,
              'm4_qualified_reference': common.QUALIFIED_M4,
              'runtime': common.observed_runtime(output / 'source', runtime, output / 'source/godot', 'windows'),
              'engine': engine, 'source_repository': repository, 'materialized_dependencies': materialized,
              'omitted_regenerated_imports': omitted, 'offline_authoring': tools,
              'selectors': common.SELECTORS, 'render_thread': 'safe', 'source_gate_modes': sorted(modes),
              'source_gate_records_sha256': {mode: digest(gates / (mode + '.json')) for mode in modes},
              'm4_source_gate_sha256': digest(gates / 'objectshard.json'),
              'objectshard_default_enabled': False, 'structural_launchers': list(M4_SCENES),
              'extracted_package_qualification': 'pending independent execution',
              'physical_owner_evaluated': False, 'merge_authorized': False,
              'native_publication': native_build}
    record['files_sha256'] = file_map(output)
    record['file_count'] = len(record['files_sha256'])
    record['expanded_bytes'] = sum((output / name).stat().st_size for name in record['files_sha256'])
    require(record['expanded_bytes'] <= MAX_EXPANDED, 'Complete evaluator exceeds accepted 4GiB expanded bound')
    write_json(output / MANIFEST, record)
    (output / (MANIFEST + '.sha256')).write_text(digest(output / MANIFEST) + '  ' + MANIFEST + '\n', encoding='ascii')
    verify(output, execute_tools=True)
    archive.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(archive, 'x', zipfile.ZIP_DEFLATED, compresslevel=6, allowZip64=True) as bundle:
        for name in sorted([*record['files_sha256'], MANIFEST, MANIFEST + '.sha256']):
            bundle.write(output / name, name)
    with zipfile.ZipFile(archive) as bundle:
        require(bundle.testzip() is None, 'Final archive CRC failed')
    receipt = {'schema': SCHEMA, **identity, 'archive_sha256': digest(archive), 'archive_bytes': archive.stat().st_size,
               'expanded_bytes': record['expanded_bytes'], 'manifest_sha256': digest(output / MANIFEST),
               'physical_owner_evaluated': False, 'extracted_package_qualification': 'pending independent execution'}
    write_json(Path(str(archive) + '.json'), receipt)
    Path(str(archive) + '.sha256').write_text(receipt['archive_sha256'] + '  ' + archive.name + '\n', encoding='ascii')
    print(json.dumps(receipt), flush=True)
    return receipt


extract = _base.extract


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest='command', required=True)
    build_parser = sub.add_parser('build')
    for name in ('source', 'runtime', 'godot-zip', 'vc-runtime', 'notices', 'output', 'archive', 'm4-qualification'):
        build_parser.add_argument('--' + name, type=Path, required=True)
    build_parser.add_argument('--project', type=Path)
    build_parser.add_argument('--qualification', type=Path, action='append', required=True)
    build_parser.add_argument('--python-root', type=Path, default=Path(sys.base_prefix))
    build_parser.add_argument('--git-root', type=Path, default=Path(r'C:\Program Files\Git'))
    build_parser.add_argument('--compiler-root', type=Path, default=Path(r'C:\mingw64'))
    check = sub.add_parser('verify')
    check.add_argument('--package', type=Path, required=True)
    check.add_argument('--after-launch', action='store_true')
    unpack = sub.add_parser('extract')
    unpack.add_argument('--archive', type=Path, required=True)
    unpack.add_argument('--destination', type=Path, required=True)
    unpack.add_argument('--sha256', required=True)
    args = parser.parse_args()
    if args.command == 'build':
        if args.project is None:
            args.project = args.source / 'godot'
        build(args)
    elif args.command == 'extract':
        result = extract(args.archive, args.destination, args.sha256)
        print(json.dumps({'status': 'passed', 'source': result['source_commit']}))
    else:
        result = verify(args.package, pristine=not args.after_launch, execute_tools=os.name == 'nt')
        print(json.dumps({'status': 'passed', 'source': result['source_commit'], 'files': result['file_count']}))
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
