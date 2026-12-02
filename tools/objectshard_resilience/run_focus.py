"""Run a small, explicit real-engine regression inventory at exact source/runtime.

No full CI, owner acceptance or runtime-publication claim is made. Every selected
case must naturally exit zero with its own nonempty semantic assertion receipt.
"""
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
import os
from pathlib import Path
import re
import sys
import time

from support import CASES, ENGINE_SHA256, ROOT, common, digest, require, write_json
import source_custody

sys.path.insert(0, str(ROOT / 'tools/pubpres_playability_build'))
from process_owner import bounded_process
sys.path.insert(0, str(ROOT / 'tools/ci'))
from execution_policy import watchdog_seconds, complex_process_seconds, identity as watchdog_identity

RECORD = 'FOCUSED-QUALIFICATION.json'
ADMISSION_CASES = {**CASES, 'test_object_shard_m4_workbench_completion': 'objectshard-m4-workbench-completion-v1'}
CLOSURE_CASES = {
    **ADMISSION_CASES,
    'test_object_shard_m4_acid_severance': 'objectshard-m4-acid-severance-investigation-v1',
    'test_object_shard_m4_dynamics': 'objectshard-m4-dynamics-investigation-v1',
    'test_object_shard_m4_obstruction_release': 'objectshard-m4-obstruction-release-v1',
    'test_object_shard_m4_lava_continuity': 'objectshard-m4-lava-continuity-v1',
    'test_object_shard_m4_admission_scenes': 'objectshard-m4-admission-scenes-v1',
    'test_object_shard_m4_reconstruction_refusal': 'objectshard-m4-reconstruction-refusal-v1',
    'test_object_shard_m4_repeated_corrosion': 'objectshard-m4-repeated-corrosion-v1',
    'test_object_shard_m4_optional_diagnostics': 'objectshard-m4-optional-diagnostics-v1',
    'test_object_shard_m4_oil_contact': 'objectshard-m4-oil-contact-v1',
    'test_object_shard_m4_large_world_water': 'objectshard-m4-large-world-water-v1',
    'test_object_shard_m4_large_world_sand': 'objectshard-m4-large-world-sand-v1',
    'test_object_shard_m4_fragment_reabsorption': 'objectshard-m4-fragment-reabsorption-v1',
    'test_object_shard_m4_capacity_recovery': 'objectshard-m4-capacity-recovery-v1',
}
PROFILES = {'resilience': CASES, 'admission-save': ADMISSION_CASES,
            'admission-closure': CLOSURE_CASES}
ERROR = re.compile(r'(?mi)^\s*(?:SCRIPT ERROR:|ERROR:|SKIP\b)|\bskipped\b')


def qualification_profile(selection):
    """Only complete registered inventories can name a qualification profile."""
    matches = [name for name, cases in PROFILES.items() if selection == cases]
    require(len(matches) == 1, 'Unknown qualification selection')
    return matches[0]


def admission_scope(selection):
    return ('separate current-source gates required; physical owner acceptance pending'
            if qualification_profile(selection) == 'admission-closure'
            else 'deferred until owner physical retest')


def case_overrides(selection, name):
    require(name in selection, 'Unknown focused inventory owner')
    if qualification_profile(selection) == 'admission-closure' and name == 'test_object_shard_m4_acid_severance':
        return {'CYBERSAND_EXPECT_ACID_OWNERSHIP_CONTINUITY': '1'}
    return {}


def execute(argv, directory, environment, log, timeout):
    started = time.monotonic()
    with log.open('x', encoding='utf-8') as stream:
        code, timed_out = bounded_process(argv, cwd=directory, env=environment, stdout=stream, timeout=timeout)
    raw = log.read_text(encoding='utf-8', errors='strict')
    return {'argv': argv, 'returncode': code, 'timed_out': timed_out,
            'wall_seconds': time.monotonic() - started, 'log': log.name, 'log_sha256': digest(log),
            'natural_completion': code == 0 and not timed_out,
            'error_or_skip': bool(ERROR.search(raw))}, raw


def receipt(raw, schema):
    values = []
    for line in raw.splitlines():
        try:
            value = json.loads(line)
        except json.JSONDecodeError:
            continue
        if isinstance(value, dict) and value.get('schema') == schema:
            values.append(value)
    require(len(values) == 1, 'Missing or ambiguous actual completion receipt: ' + schema)
    value = values[0]
    failures = value.get('failures')
    require(type(value.get('checks')) is int and value['checks'] > 0
            and (failures == [] or type(failures) is int and failures == 0), 'Semantic assertions failed: ' + schema)
    return value


def inventory_environment(environment, folder: Path, name: str, *, selection):
    """Reserve one fresh artifact namespace without naming a focus profile."""
    require(name in selection, 'Unknown focused inventory owner')
    require(isinstance(name, str) and re.fullmatch(r'[A-Za-z0-9_-]+', name), 'Invalid inventory owner name')
    inventory = folder.resolve() / 'inventory' / name
    require(not inventory.parent.is_symlink() and not getattr(inventory.parent, 'is_junction', lambda: False)(),
            'Linked inventory namespace refused')
    require(not inventory.exists() and not inventory.is_symlink(), 'Preserve previous case inventory: ' + name)
    inventory.mkdir(parents=True)
    return {**environment, 'CYBERSAND_TEST_ARTIFACT_DIR': str(inventory)}


def case_environment(environment, folder: Path, name: str, *, selection=CASES):
    return inventory_environment({**environment, **case_overrides(selection, name)}, folder,
                                 name, selection=selection)


def inventory_files(value, folder: Path, name: str, *, selection=CASES):
    """Rebind retained bytes by case, never by a former host's absolute path."""
    require(name in selection, 'Unknown focused inventory owner')
    expected = {}

    def visit(item):
        if isinstance(item, dict):
            if item.get('retained') is True and 'path' in item:
                path = item.get('path')
                match = re.search(r'(?:^|/)inventory/' + re.escape(name) + r'/([^/]+)$',
                                  path.replace('\\', '/') if isinstance(path, str) else '')
                require(match is not None, 'Retained raw evidence names another case or namespace')
                basename = match[1]
                require(re.fullmatch(r'inventory-[0-9]{3,}-[A-Za-z0-9_.-]+', basename)
                        and type(item.get('bytes')) is int and item['bytes'] >= 0
                        and isinstance(item.get('sha256'), str) and common.HEX64.fullmatch(item['sha256']),
                        'Invalid retained raw evidence identity')
                key = 'inventory/' + name + '/' + basename
                identity = {'bytes': item['bytes'], 'sha256': item['sha256']}
                require(key not in expected or expected[key] == identity, 'Conflicting retained raw evidence')
                expected[key] = identity
            for child in item.values():
                visit(child)
        elif isinstance(item, list):
            for child in item:
                visit(child)

    visit(value)
    directory = folder / 'inventory' / name
    actual = {}
    require(not directory.parent.is_symlink() and not getattr(directory.parent, 'is_junction', lambda: False)(),
            'Linked inventory namespace refused')
    if directory.exists():
        require(directory.is_dir() and not directory.is_symlink()
                and not getattr(directory, 'is_junction', lambda: False)(), 'Linked case inventory refused')
        for path in directory.iterdir():
            require(path.is_file() and not path.is_symlink()
                    and not getattr(path, 'is_junction', lambda: False)()
                    and re.fullmatch(r'inventory-[0-9]{3,}-[A-Za-z0-9_.-]+', path.name)
                    and path.name == path.name.rstrip(' .'), 'Unexpected case inventory entry')
            actual['inventory/' + name + '/' + path.name] = {'bytes': path.stat().st_size, 'sha256': digest(path)}
    require(all(actual.get(path) == identity for path, identity in expected.items()),
            'Retained raw inventory differs: ' + name)
    # The final paint census also writes raw bytes even where its parent case
    # retains only the completed assertion. Bind those extra raw files as well.
    return dict(sorted(actual.items()))


def verify(folder: Path, source: Path, runtime: Path, platform: str, *, selection=CASES):
    profile = qualification_profile(selection)
    record = json.loads((folder / RECORD).read_bytes())
    require(record.get('schema') == 'objectshard-m4-resilience-focused-qualification-v1'
            and record.get('status') == 'passed' and record.get('failures') == [], 'Focused qualification failed or absent')
    require(record.get('physical_owner_accepted') is False
            and record.get('full_integrated_qualification') == admission_scope(selection),
            'Focused evidence cannot grant full CI or owner acceptance')
    require(record.get('source') == common.source_identity(source), 'Focused source differs')
    observed = common.observed_runtime(source, runtime, source / 'godot', platform)
    require(record.get('runtime') == observed, 'Focused DLL or Rapier differs')
    require(record.get('executed_source') == source_custody.verify(source, observed),
            'Production source differs from the actual focused execution')
    source_custody.verify_import_settings(source, record.get('generated_imports', {}))
    require(record.get('platform') == platform and record.get('cases_selected') == selection,
            'Wrong platform or incomplete focused selection')
    require(record.get('qualification_profile', profile if profile != 'admission-closure' else None) == profile,
            'Qualification profile does not match its complete registered inventory')
    require(record.get('engine_sha256') in ENGINE_SHA256[platform], 'Focused engine is not official pinned Godot 4.7')
    cases = record.get('cases', [])
    require([case.get('name') for case in cases] == ['import', *selection], 'Changed focused execution inventory')
    for case in cases:
        log = folder / case['log']
        require(log.parent == folder and log.is_file() and not log.is_symlink()
                and digest(log) == case.get('log_sha256'), 'Changed focused original log')
        raw = log.read_text(encoding='utf-8', errors='strict')
        require(case.get('returncode') == 0 and case.get('natural_completion') is True
                and case.get('timed_out') is False and not ERROR.search(raw), 'Original focused process failed or skipped')
        if case['name'] in selection:
            expected_overrides = case_overrides(selection, case['name'])
            require(case.get('environment_overrides', {} if profile != 'admission-closure' else None) == expected_overrides,
                    'Case execution overrides differ from its qualification profile')
            require(receipt(raw, selection[case['name']]) == case.get('receipt'), 'Original semantic receipt differs')
            require(inventory_files(case['receipt'], folder, case['name'], selection=selection) == case.get('inventory_files'),
                    'Original case inventory identity differs')
    for name, expected in record.get('script_inputs_sha256', {}).items():
        require(digest(source / name) == expected, 'Executed source changed: ' + name)
    require(set(record.get('script_inputs_sha256', {})) >= {'godot/tests/' + name + '.gd' for name in selection},
            'Missing executed script custody')
    return record


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', type=Path, required=True)
    parser.add_argument('--runtime', type=Path, required=True)
    parser.add_argument('--engine', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--render', action='store_true')
    profile_flags = parser.add_mutually_exclusive_group()
    profile_flags.add_argument('--admission-save', action='store_true', help='Extend the frozen focus inventory with existing authored save/reopen assertions')
    profile_flags.add_argument('--admission-closure', action='store_true', help='Run the complete registered chemistry, dynamics and admission closure inventory')
    args = parser.parse_args()
    selection = CLOSURE_CASES if args.admission_closure else ADMISSION_CASES if args.admission_save else CASES
    profile = qualification_profile(selection)
    source, runtime = args.source.resolve(), args.runtime.resolve()
    require(source == ROOT, 'Execute the qualification driver from its own exact source checkout')
    platform = 'windows' if os.name == 'nt' else 'linux'
    require(digest(args.engine) in ENGINE_SHA256[platform], 'Use the exact official pinned Godot 4.7 executable')
    require(not args.output.exists(), 'Preserve previous focused evidence; choose a new output')
    args.output.mkdir(parents=True)
    common.admit_source(source)
    source_custody.canonicalize_checkout(source)
    common.install_runtime(source, runtime, source / 'godot', platform)
    observed = common.observed_runtime(source, runtime, source / 'godot', platform)
    executed_source = source_custody.verify(source, observed)
    source_custody.prepare_imports(source)
    identity = common.source_identity(source)
    environment = common.selected_environment(os.environ)
    environment.update(PYTHONDONTWRITEBYTECODE='1', GODOT_SILENCE_ROOT_WARNING='1',
                       CYBERSAND_SOURCE_REVISION=identity['source_commit'],
                       APPDATA=str(args.output.resolve() / 'userdata'),
                       XDG_DATA_HOME=str(args.output.resolve() / 'userdata'))
    record = {'schema': 'objectshard-m4-resilience-focused-qualification-v1',
              'source': identity, 'platform': platform, 'status': 'running', 'failures': [],
              'runtime': observed, 'executed_source': executed_source,
              'runtime_observation_scope': 'exact committed extension mappings and source-bound native API execution; extracted Windows additionally inspects actual process modules',
              'engine_sha256': digest(args.engine), 'cases_selected': selection, 'cases': [],
              'qualification_profile': profile,
              'rendered': args.render, 'watchdog_policy': watchdog_identity(),
              'full_integrated_qualification': admission_scope(selection),
              'physical_owner_accepted': False,
              'script_inputs_sha256': {name: digest(source / name) for name in
                  [*('godot/tests/' + name + '.gd' for name in selection),
                   'godot/tests/support/object_shard_m4_workbench_fixture.gd',
                   'tools/objectshard_resilience/run_focus.py', 'tools/objectshard_resilience/support.py',
                   'tools/objectshard_resilience/source_custody.py']}}
    flags = [str(args.engine.resolve()), '--path', str(source / 'godot'), '--render-thread', 'safe', '--audio-driver', 'Dummy']
    if platform == 'windows':
        flags += ['--rendering-method', 'gl_compatibility', '--rendering-driver', 'opengl3_angle']
    started = time.monotonic()
    try:
        case, _ = execute([*flags, '--headless', '--editor', '--quit'], source, environment,
                          args.output / 'import.log', watchdog_seconds('godot_import_seconds'))
        case['name'] = 'import'; record['cases'].append(case)
        require(case['natural_completion'] and not case['error_or_skip'], 'Engine import failed')
        record['generated_imports'] = source_custody.import_settings(source)
        for name, schema in selection.items():
            argv = [*flags, *([] if args.render else ['--headless']), '--script', 'res://tests/' + name + '.gd']
            selected_environment = case_environment(environment, args.output, name, selection=selection)
            case, raw = execute(argv, source, selected_environment, args.output / (name + '.log'), complex_process_seconds())
            case['name'] = name
            case['environment_overrides'] = case_overrides(selection, name)
            record['cases'].append(case)
            try:
                require(case['natural_completion'] and not case['error_or_skip'], 'Engine case failed: ' + name)
                case['receipt'] = receipt(raw, schema)
                case['inventory_files'] = inventory_files(case['receipt'], args.output, name, selection=selection)
            except Exception as error:
                record['failures'].append(str(error))
            print(json.dumps({'name': name, 'returncode': case['returncode'], 'wall_seconds': case['wall_seconds'],
                              'receipt_present': 'receipt' in case}), flush=True)
    except BaseException as error:
        record['failures'].append(type(error).__name__ + ': ' + str(error))
        if not isinstance(error, Exception):
            raise
    finally:
        try:
            require(source_custody.verify(source, common.observed_runtime(source, runtime, source / 'godot', platform))
                    == executed_source, 'Production source changed during focused execution')
            source_custody.verify_import_settings(source, record.get('generated_imports', {}), complete=True)
        except Exception as error:
            record['failures'].append(str(error))
        record['wall_seconds'] = time.monotonic() - started
        record['status'] = 'failed' if record['failures'] else 'passed'
        write_json(args.output / RECORD, record)
    if record['status'] == 'passed': verify(args.output, source, runtime, platform, selection=selection)
    print(json.dumps({'status': record['status'], 'source': identity, 'failures': record['failures']}), flush=True)
    return int(record['status'] != 'passed')


if __name__ == '__main__':
    raise SystemExit(main())
