"""Opt-in, exact-K Mature cadence diagnostic. Default/--plan starts no engine.

Original K discovery, command policy, watchdogs and process cleanup remain
authoritative. This apparatus grants no original-case or admission credit.
"""
from __future__ import annotations
import argparse
import base64
from dataclasses import fields, replace
import datetime as dt
import hashlib
import importlib
import json
import math
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import stat
import subprocess
import sys
import time
from types import SimpleNamespace
from unittest.mock import patch
import zipfile
from isolated_processes import IsolatedPopen

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
APPARATUS = HERE.parents[2]
SOURCE = 'f48f890ed729fc280094c6e318bb9cda239e2142'
TREE = 'c0bf426660a3f42c82275b1ccc7f4233bdc58888'
CASE = 'test_megaflora_performance_app'
SCRIPT = 'godot/tests/' + CASE + '.gd'
URI = 'res://admission_003_mature_cadence/wrapper.gd'
NATIVE = 'godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll'
RAPIER = 'godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll'
PINS = {NATIVE: '659b414a156a330d450c6f32235cb8c8e45afc90fd31ea37c4ff600c1e958b66',
        RAPIER: '8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22'}
FIXTURE = '329a9b224f91ff1766d2c7718e39c759e8d30b8731e627d1eca6e04021173c40'
RECIPE = 'godot/tests/fixtures/megaflora_performance_rest_cut.json'
RECIPE_SHA = '3547eabc6909ea466d3d1274fcf2746927525cab93d8ae8112443b6ec9867864'
PRODUCER_RUN = '47784002135'
ARTIFACTS = {
    'native': (16043687772, 2903141, 'aebf3aa7e9618e35ed8ccbf1344a77334d223656396318cbee72535d061278b8'),
    'rapier': (16042859362, 3204418, '14751be2ef45fb26c58b820d93f18d970a978c3945fdaf7dc1c370a3a6aac236')}
REQUIRED_APPARATUS = {'run_diagnostic.py', 'isolated_processes.py', 'make_wrapper.py', 'wrapper_template.gd.in', 'readback.py'}
WINDOW_IDS = {'growth-early', 'growth-middle', 'rest-before-cut', 'damage-early', 'damage-later'}
MAX_TRACE = 64 * 1024 * 1024
MAX_UPLOAD = 384 * 1024 * 1024

def require(ok, message):
    if not ok:
        raise ValueError(message)

def sha(path):
    with Path(path).open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()

def pairs(items):
    result = {}
    for key, value in items:
        require(key not in result, 'Duplicate JSON key: ' + key)
        result[key] = value
    return result

def read(path, limit=2 * 1024 * 1024):
    path = Path(path)
    require(path.is_file() and not path.is_symlink() and path.stat().st_size <= limit, 'Missing/aliased/oversized JSON')
    def bad(value):
        raise ValueError('Nonfinite JSON: ' + value)
    value = json.loads(path.read_text(encoding='utf-8'), object_pairs_hook=pairs, parse_constant=bad)
    require(isinstance(value, dict), 'Expected JSON object')
    return value

def save(path, value):
    Path(path).write_text(json.dumps(value, indent=2, allow_nan=False) + '\n', encoding='utf-8')

def inside(root, relative):
    relative = PurePosixPath(relative)
    require(not relative.is_absolute() and '..' not in relative.parts and str(relative) not in ('', '.'), 'Unsafe relative path')
    require(not any(c in str(relative) for c in '\\:\r\n'), 'Unsafe relative path')
    target = (Path(root) / str(relative)).resolve()
    require(target.is_relative_to(Path(root).resolve()), 'Path escaped owned root')
    return target

def git(root, *arguments):
    env = git_safe_env(os.environ)
    return subprocess.check_output(['git', '-C', str(root), *arguments], env=env, timeout=120)

def git_safe_env(environment):
    """Do not let inherited Git index/common/object/config paths redirect work."""
    return {k: v for k, v in environment.items() if not k.upper().startswith('GIT_')}


def clean_child_env():
    env = {k: v for k, v in os.environ.items()
           if not k.upper().startswith(('CYBERSAND_', 'ARCHITECTURE_', 'MEGAFLORA_', 'GODOT_', 'GIT_'))}
    env.update(PYTHONDONTWRITEBYTECODE='1', PYTHONUTF8='1', PYTHONIOENCODING='utf-8',
               CYBERSAND_CI_WATCHDOG_SCALE='1', CYBERSAND_SOURCE_REVISION=SOURCE)
    return env

def validate_request(data):
    require(data.get('schema') == 'cybersand.mature-cadence.controller-input.v1', 'Actual controller input required')
    require(data.get('source_commit') == SOURCE and data.get('source_tree') == TREE, 'Measured source is not immutable K')
    require(data.get('producer_run') == PRODUCER_RUN and type(data.get('producer_attempt')) is int and data['producer_attempt'] == 1, 'Original K producer identity differs')
    for key in ('actual_run_id', 'actual_run_attempt'):
        require(type(data.get(key)) is str and re.fullmatch('[1-9][0-9]*', data[key]), 'Actual run/attempt required')
    for key in ('apparatus_commit', 'apparatus_tree'):
        require(type(data.get(key)) is str and re.fullmatch('[0-9a-f]{40}', data[key]), 'Actual apparatus commit/tree required')
    require(data['apparatus_commit'] != SOURCE, 'Diagnostic apparatus must be separately committed/reviewed')
    require(isinstance(data.get('apparatus_files'), dict) and REQUIRED_APPARATUS <= set(data['apparatus_files']), 'Apparatus pins missing')
    require(isinstance(data.get('source_inputs'), dict) and data['source_inputs'].get(SCRIPT) == FIXTURE
            and data['source_inputs'].get(RECIPE) == RECIPE_SHA, 'Original fixture/recipe pins missing or changed')
    require(isinstance(data.get('artifacts'), dict) and set(data['artifacts']) == set(ARTIFACTS), 'Both original artifacts required')
    for item in data['artifacts'].values():
        require(isinstance(item, dict) and all(type(item.get(k)) is str and item[k] for k in ('path', 'metadata', 'metadata_sha256')), 'Artifact paths/metadata pins missing')
    require(isinstance(data.get('godot_archive'), dict) and type(data['godot_archive'].get('path')) is str, 'Official engine archive required')
    require(type(data.get('execution_seconds')) in (int, float) and math.isfinite(data['execution_seconds'])
            and 0 < data['execution_seconds'] <= 3300, 'Execution budget exceeds enclosing job')
    deadline = dt.datetime.fromisoformat(data.get('enclosing_deadline_utc', '').replace('Z', '+00:00'))
    require(deadline.tzinfo is not None, 'Timezone-bound enclosing deadline required')
    return deadline

def source_snapshot(root, dirty_receipt=None):
    require(git(root, 'rev-parse', 'HEAD').decode().strip() == SOURCE
            and git(root, 'rev-parse', 'HEAD^{tree}').decode().strip() == TREE, 'Measured checkout advanced')
    dirty = git(root, 'status', '--porcelain=v1', '-z')
    if dirty.strip() and dirty_receipt is not None:
        try:
            root = Path(root).absolute();target = Path(dirty_receipt).absolute()
            require(root.name == 'measured-K' and root.resolve() == root and target == root.parent / 'source-dirty.json'
                    and target.resolve() == target and not target.exists(), 'Dirty receipt must be new inside owned setup')
            limit = 256 * 1024;observed = dirty[:limit]
            receipt = {'schema': 'cybersand.mature-cadence.source-dirty.v1', 'source_commit': SOURCE, 'source_tree': TREE,
                       'format': 'git status --porcelain=v1 -z', 'bytes': len(dirty), 'sha256': hashlib.sha256(dirty).hexdigest(),
                       'limit_bytes': limit, 'truncated': len(dirty) > limit, 'status_base64': base64.b64encode(observed).decode('ascii'),
                       'porcelain_entries': [row.decode('utf-8', errors='backslashreplace') for row in observed.split(b'\0')[:-1]],
                       'file_contents_exported': False}
            with target.open('x', encoding='utf-8') as stream:stream.write(json.dumps(receipt, indent=2) + '\n')
        except Exception:
            pass  # Observation failure must never replace or weaken the original rejection.
    require(not dirty.strip(), 'Measured checkout is not clean')
    result = {}
    for row in git(root, 'ls-files', '--stage', '-z').split(b'\0'):
        if not row:
            continue
        left, name = row.split(b'\t', 1);mode, oid, stage = left.decode().split();relative = name.decode('utf-8')
        require(stage == '0', 'Unmerged tracked input')
        if mode == '160000':
            result[relative] = {'gitlink': oid};continue
        require(mode in ('100644', '100755'), 'Aliased tracked source refused')
        path = inside(root, relative)
        require(path.is_file() and not path.is_symlink(), 'Tracked input absent/aliased: ' + relative)
        result[relative] = {'sha256': sha(path), 'bytes': path.stat().st_size}
    require(result, 'Empty tracked input inventory')
    for relative, expected in PINS.items():
        require(result.get(relative, {}).get('sha256') == expected, 'Selected runtime not materialized: ' + relative)
    return result

def apparatus_snapshot(data):
    """Observe reviewed code separately from immutable measured K inputs."""
    result = {'expected_commit': data['apparatus_commit'], 'expected_tree': data['apparatus_tree'],
              'commit': None, 'tree': None, 'files': {}, 'errors': [], 'matched': False}
    try:
        result['commit'] = git(APPARATUS, 'rev-parse', 'HEAD').decode().strip()
        result['tree'] = git(APPARATUS, 'rev-parse', 'HEAD^{tree}').decode().strip()
        require(result['commit'] == data['apparatus_commit'] and result['tree'] == data['apparatus_tree'],
                'Apparatus commit/tree differs')
    except Exception as error:
        result['errors'].append(type(error).__name__ + ': ' + str(error))
    for relative, expected in data['apparatus_files'].items():
        entry = {'expected_sha256': expected, 'sha256': None, 'committed_bytes_match': False, 'matched': False}
        result['files'][relative] = entry
        try:
            path = inside(HERE, relative)
            literal = HERE / relative
            require(literal.is_file() and not literal.is_symlink() and literal.absolute() == path,
                    'Apparatus input absent/unreadable/aliased: ' + relative)
            raw = literal.read_bytes();entry['sha256'] = hashlib.sha256(raw).hexdigest()
            require(entry['sha256'] == expected, 'Reviewed apparatus drift: ' + relative)
            entry['committed_bytes_match'] = raw == git(APPARATUS, 'show', data['apparatus_commit'] + ':' + path.relative_to(APPARATUS).as_posix())
            require(entry['committed_bytes_match'], 'Apparatus code is not committed reviewed bytes: ' + relative)
            entry['matched'] = True
        except Exception as error:
            entry['error'] = type(error).__name__ + ': ' + str(error)
            result['errors'].append(entry['error'])
    result['matched'] = not result['errors'] and all(item['matched'] for item in result['files'].values())
    return result


def extract_zip(archive, destination, maximum=64 * 1024 * 1024):
    require(not destination.exists(), 'Artifact extraction must be new')
    with zipfile.ZipFile(archive) as bundle:
        entries = bundle.infolist();names = [x.filename.casefold() for x in entries]
        require(len(entries) < 10000 and sum(x.file_size for x in entries) <= maximum, 'ZIP extraction bound exceeded')
        require(len(names) == len(set(names)), 'Duplicate/colliding ZIP names')
        for item in entries:
            inside(destination, item.filename)
            require(stat.S_IFMT(item.external_attr >> 16) != stat.S_IFLNK, 'ZIP symlink refused')
        require(bundle.testzip() is None, 'Original ZIP CRC failed')
        destination.mkdir(parents=True);bundle.extractall(destination)

def verify_artifact(kind, item, destination):
    aid, size, digest = ARTIFACTS[kind]
    require(sha(item['metadata']) == item['metadata_sha256'], 'API metadata pin differs')
    metadata = read(item['metadata']);run = metadata.get('workflow_run', {})
    require(metadata.get('id') == aid and metadata.get('size_in_bytes') == size and metadata.get('digest') == 'sha256:' + digest, 'Original artifact API identity differs')
    require(run.get('id') == int(PRODUCER_RUN) and run.get('head_sha') == SOURCE
            and metadata.get('name', '').endswith('-' + PRODUCER_RUN + '-1'), 'Artifact run/source/attempt differs')
    archive = Path(item['path'])
    require(archive.stat().st_size == size and sha(archive) == digest, 'Original artifact bytes differ')
    extract_zip(archive, destination)
    return metadata

def derive_case(original):
    require(original.name == CASE and original.timeout == 1200.0 and original.requires_display is True
            and original.flags == ('--script', 'res://tests/' + CASE + '.gd'), 'Original Mature case changed')
    derived = replace(original, flags=('--script', URI))
    require(all(getattr(original, field.name) == getattr(derived, field.name) for field in fields(original) if field.name != 'flags'), 'Derivative changed more than script URI')
    return derived

def load_original_modules(root):
    sys.path.insert(0, str(root / 'tools/ci'));modules = {}
    for name in ('run_godot_regressions', 'run_windows_godot_regressions', 'run_foundation_regressions', 'lfs_runtime_artifact'):
        module = importlib.import_module(name)
        require(Path(module.__file__).resolve() == (root / 'tools/ci' / (name + '.py')).resolve(), 'Original module imported from wrong checkout')
        modules[name] = module
    return SimpleNamespace(runner=modules['run_godot_regressions'], windows=modules['run_windows_godot_regressions'],
                           foundation=modules['run_foundation_regressions'], lfs=modules['lfs_runtime_artifact'])

def verify_runtime_original(api, source, native, rapier):
    result = api.windows.verify_retained_runtime(source, native_candidate=native)
    budget = api.lfs.Budget(300);manifest = api.lfs.read(rapier / 'manifest.json')
    expected = api.lfs.source_inventory(source, [RAPIER], SOURCE, budget)
    require(manifest.get('schema') == api.lfs.SCHEMA and manifest.get('status') == 'passed' and manifest.get('source_commit') == SOURCE
            and manifest.get('run_id') == PRODUCER_RUN and manifest.get('attempt') == 1 and manifest.get('objects') == expected, 'Original LFS producer manifest differs')
    actual = {p.relative_to(rapier).as_posix(): sha(p) for p in rapier.rglob('*') if p.is_file() and p.name != 'manifest.json'}
    require(actual == manifest['files_sha256'], 'Original LFS inventory differs')
    for item in expected:
        api.lfs.verify_object(inside(rapier / 'payload', item['path']), item, budget)
        require(sha(source / item['path']) == item['sha256'], 'Measured runtime differs from producer')
    return result

def prepare_project(source, output, tracked, builder):
    project = output / 'project';project.mkdir();copied = {}
    for relative, record in tracked.items():
        if not relative.startswith('godot/') or 'sha256' not in record:
            continue
        target = inside(project, relative);target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source / relative, target);require(sha(target) == record['sha256'], 'Staged copy differs')
        copied[relative] = record['sha256']
    require(copied.get(SCRIPT) == FIXTURE and copied.get(RECIPE) == RECIPE_SHA, 'Staged fixture/recipe differs')
    proof = builder.write_wrapper(project, project / 'godot/admission_003_mature_cadence/wrapper.gd')
    require(proof.get('stripped_method_is_original') is True and proof.get('inserted_line_count') == 3 and proof.get('actual_script_uri') == URI, 'Exact three-insertion proof missing')
    require(all(sha(project / p) == h for p, h in copied.items()), 'Builder changed original staged inputs')
    require(sha(project / 'godot/admission_003_mature_cadence/wrapper.gd') == proof['wrapper_sha256'], 'Wrapper write differs from proof')
    return project, copied, proof

def curate_traces(index_path, profile_roots, expected, destination, reader):
    result = {'windows': [], 'issues': [], 'diagnostic_complete': False}
    if not index_path.is_file():
        result['issues'].append('No index retained; observation incomplete');return result
    index = read(index_path, 4 * 1024 * 1024)
    require(index.get('schema') == 'cybersand.mature-cadence.index.v1' and index.get('input') == expected, 'Trace index input identity differs')
    windows = index.get('windows');require(isinstance(windows, list) and len(windows) <= 5, 'Trace registry differs')
    seen = set();total = 0;destination.mkdir(parents=True, exist_ok=False)
    for window in windows:
        require(isinstance(window, dict) and window.get('id') in WINDOW_IDS and window['id'] not in seen, 'Window identity duplicated/malformed')
        label = window['id'];seen.add(label);capture = window.get('capture', {})
        require(isinstance(capture, dict), 'Capture receipt malformed')
        item = {'id': label, 'status': window.get('status'), 'capture_status': capture.get('status')}
        result['windows'].append(item)
        if window.get('status') != 'closed' or capture.get('status') != 'saved':
            item['incomplete'] = True;result['issues'].append('Open/refused/missing capture: ' + label);continue
        path = Path(capture.get('path', ''))
        require(path.is_absolute() and path.is_file() and not path.is_symlink(), 'Trace path absent/aliased')
        path = path.resolve()
        require(any(path.is_relative_to(p.resolve()) for p in profile_roots), 'Trace outside owned engine profile')
        require(re.fullmatch(r'engine-lab-pose-[^/\\:]+\.jsonl', path.name), 'Not an original pose trace filename')
        require(path.stat().st_size <= MAX_TRACE, 'Trace file bound exceeded')
        total += path.stat().st_size;require(total <= 5 * MAX_TRACE, 'Trace aggregate bound exceeded')
        with path.open('rb') as stream:first = stream.readline(1024 * 1024 + 1)
        require(len(first) <= 1024 * 1024, 'Trace header bound exceeded')
        header = json.loads(first, object_pairs_hook=pairs)
        require(header.get('type') == 'header' and header.get('schema') == 'cybersand-pose-trace-v1', 'Original trace header missing')
        settings = header.get('settings', {})
        require(isinstance(settings, dict) and all(settings.get(k) == v for k, v in expected.items())
                and settings.get('window_id') == label, 'Trace header source/run/fixture/wrapper identity differs')
        target = destination / (label + '.jsonl');shutil.copyfile(path, target)
        require(sha(target) == sha(path), 'Curated trace copy differs')
        item.update(path=str(target), sha256=sha(target), bytes=target.stat().st_size, readback=reader.read_trace(target))
    result['diagnostic_complete'] = len(windows) == 5 and not result['issues'] and all(
        x.get('readback', {}).get('diagnostic_complete') is True for x in result['windows'])
    shutil.copyfile(index_path, destination / 'index.json')
    result['index'] = {'path': str(destination / 'index.json'), 'sha256': sha(index_path)}
    return result

def curate_original_artifacts(case_dir, upload):
    total = 0
    for path in case_dir.rglob('*'):
        if not path.is_file() or path.is_symlink():continue
        relative = path.relative_to(case_dir)
        admitted = (len(relative.parts) == 1 and path.suffix in ('.log', '.json', '.txt')
                    or relative.parts[0] == CASE + '-artifacts' and path.suffix in ('.json', '.png', '.txt'))
        if not admitted:continue
        total += path.stat().st_size;require(total <= MAX_UPLOAD, 'Original-case upload bound exceeded')
        target = inside(upload / 'original-case', relative.as_posix());target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(path, target)

def outcome(results, observations):
    process_status = 'passed' if len(results) == 2 and all(r.get('status') == 'passed' for r in results) else 'failed'
    status = 'passed' if process_status == 'passed' and observations.get('diagnostic_complete') is True else 'failed'
    return process_status, status

def overlay_postcheck(project, expected):
    """A generated diagnostic is separately owned input, never original K data."""
    path = project / 'godot/admission_003_mature_cadence/wrapper.gd'
    result = {'path': str(path), 'before_sha256': expected, 'after_sha256': None, 'matched': False}
    try:
        require(path.is_file() and not path.is_symlink() and path.resolve() == path.absolute(), 'Diagnostic overlay absent/unreadable/aliased')
        result['after_sha256'] = sha(path)
        result['matched'] = result['after_sha256'] == expected
        if not result['matched']:result['error'] = 'Diagnostic overlay changed after derivation'
    except Exception as error:
        result['error'] = type(error).__name__ + ': ' + str(error)
    return result

def staged_postcheck(report, project, copied, source, windows):
    """Unreadable staged custody must not prevent saving the original outcome."""
    report['staged_inputs_before'] = copied
    report['staged_inputs_after'] = {}
    report['staged_raw_input_drift'] = []
    report['staged_custody_errors'] = []
    unexpected = []
    allowed = set(getattr(windows, 'RAPIER_IMPORT_DESCRIPTORS', ()))
    for relative, expected in copied.items():
        try:
            path = project / relative
            after = sha(path) if path.is_file() else None
            report['staged_inputs_after'][relative] = after
        except Exception as error:
            report['staged_inputs_after'][relative] = None
            report['staged_raw_input_drift'].append(relative);unexpected.append(relative)
            report['staged_custody_errors'].append(relative + ': ' + type(error).__name__ + ': ' + str(error))
            continue
        if after == expected:continue
        report['staged_raw_input_drift'].append(relative)
        if relative.startswith('godot/.godot/'):continue
        try:
            normalized = relative in allowed and windows.content_digest(project, relative) == windows.content_digest(source, relative)
        except Exception as error:
            normalized = False
            report['staged_custody_errors'].append(relative + ': ' + type(error).__name__ + ': ' + str(error))
        if not normalized:unexpected.append(relative)
    if unexpected:
        report['status'] = 'failed';report['errors'].append('Staged original drift/unreadable: ' + ','.join(unexpected))
    if report['staged_custody_errors']:
        report['status'] = 'failed';report['errors'].extend('Staged custody: ' + error for error in report['staged_custody_errors'])


def execute(args, data, deadline):
    require(sys.platform == 'win32', 'Actual Windows execution required')
    require(os.environ.get('GITHUB_RUN_ID') == data['actual_run_id'] and os.environ.get('GITHUB_RUN_ATTEMPT') == data['actual_run_attempt'], 'Actual dispatch identity differs')
    require(os.environ.get('CYBERSAND_CI_WATCHDOG_SCALE', '1') == '1', 'Original watchdog scale must remain one')
    source = args.source_root.resolve();output = args.output.absolute()
    require(source != APPARATUS and output.resolve() == output and not output.exists()
            and not output.is_relative_to(source) and not output.is_relative_to(APPARATUS), 'Output must be new and outside both checkouts')
    output.mkdir(parents=True);adapter = IsolatedPopen(output, subprocess.Popen)
    started = time.monotonic();started_utc = dt.datetime.now(dt.timezone.utc)
    report = {'schema': 'cybersand.mature-cadence.controller-result.v1', 'status': 'preparing',
        'source_commit': SOURCE, 'source_tree': TREE, 'results': [], 'errors': [], 'input_sha256': args.input_sha256,
        'full_regression_qualification': False, 'application_admission_credit': False, 'physical_owner_acceptance': False,
        'mainline_promotion': False, 'disposition': 'Experimental / Draft / HOLD'}
    tracked = copied = project = api = None
    def forward(*positional, **keywords):
        # Explicit case environments already contain the original context plus
        # reviewed diagnostic selectors; metadata/version children get a clean base.
        provided = keywords.get('env')
        keywords['env'] = git_safe_env(clean_child_env() if provided is None else provided)
        return adapter(*positional, **keywords)
    try:
        with patch.object(subprocess, 'Popen', new=forward):
            report['apparatus_before'] = apparatus_snapshot(data)
            require(report['apparatus_before']['matched'], 'Reviewed apparatus before-check failed: ' + '; '.join(report['apparatus_before']['errors']))
            tracked = source_snapshot(source);report['tracked_before'] = tracked
            for relative, digest in data['source_inputs'].items():require(sha(inside(source, relative)) == digest, 'Pinned source differs: ' + relative)
            api = load_original_modules(source);artifacts = output / 'producer-artifacts'
            for kind in ARTIFACTS:verify_artifact(kind, data['artifacts'][kind], artifacts / kind)
            report['runtime_identity'] = verify_runtime_original(api, source, artifacts / 'native', artifacts / 'rapier')
            import make_wrapper as builder
            import readback as reader
            project, copied, proof = prepare_project(source, output, tracked, builder);report['wrapper_derivation'] = proof
            original = api.foundation.select_cases(api.runner.discover_cases(root=source), 'megaflora')[0]
            derived = derive_case(original);api.runner.ROOT = project
            report['original_case'] = api.runner.case_dict(original);report['diagnostic_case'] = api.runner.case_dict(derived)
            envelope = (deadline - started_utc).total_seconds()
            require(0 < envelope <= 3600, 'Enclosing sixty-minute deadline expired/invalid')
            budget = api.runner.scheduling.ExecutionBudget(min(data['execution_seconds'], envelope), started=started)
            report['execution_budget'] = budget.metadata()
            require(budget.admission(derived.timeout)['admitted'], 'Full original case plus cleanup/retention does not fit')
            archive = Path(data['godot_archive']['path'])
            require(archive.stat().st_size == 83764371 and hashlib.sha512(archive.read_bytes()).hexdigest() == api.windows.GODOT_SHA512, 'Official pinned Windows engine ZIP differs')
            with zipfile.ZipFile(archive) as bundle:require(bundle.testzip() is None, 'Official engine ZIP CRC failed')
            owned_archive = output / 'engine-input' / archive.name;owned_archive.parent.mkdir();shutil.copyfile(archive, owned_archive)
            require(sha(owned_archive) == sha(archive), 'Owned engine ZIP copy differs')
            with api.windows.metadata_budget():godot, report['engine_identity'] = api.windows.prepare_godot(owned_archive)
            report['original_command'] = api.runner.case_command(str(godot), original)
            report['diagnostic_command'] = api.runner.case_command(str(godot), derived)
            diffs = [(a, b) for a, b in zip(report['original_command'], report['diagnostic_command']) if a != b]
            require(diffs == [('res://tests/' + CASE + '.gd', URI)] and len(report['original_command']) == len(report['diagnostic_command']), 'Command changed beyond declared script URI')
            case_dir = output / 'case';case_dir.mkdir();cadence = case_dir / 'cadence';cadence.mkdir()
            cadence_input = {'schema': 'cybersand.mature-cadence.input.v1', 'source_commit': SOURCE, 'source_tree': TREE,
                'fixture_sha256': FIXTURE, 'recipe_sha256': RECIPE_SHA, 'wrapper_sha256': proof['wrapper_sha256'],
                'native_sha256': PINS[NATIVE], 'producer_run': PRODUCER_RUN, 'producer_attempt': 1,
                'actual_run_id': data['actual_run_id'], 'actual_run_attempt': data['actual_run_attempt'],
                'apparatus_commit': data['apparatus_commit'], 'apparatus_tree': data['apparatus_tree'], 'apparatus_files': data['apparatus_files']}
            input_path = output / 'cadence-input.json';save(input_path, cadence_input)
            contexts = api.runner.architecture_context.prepare_contexts([original], case_dir)
            native_env = api.runner.native_qualification_environment(PINS[NATIVE], SOURCE)
            import_case = api.runner.Case('import', ('--editor', '--quit'), api.runner.execution_policy.watchdog_seconds('godot_import_seconds'), 3.0)
            for case, role in [(import_case, 'preflight'), (derived, 'case')]:
                require(api.runner.admit_case(budget, case, report, [derived], output / 'execution.json', readback=role == 'case'), 'Original remaining-budget admission refused')
                kwargs = api.runner.context_case_kwargs(original, contexts, report['results']) if role == 'case' else {}
                kwargs.pop('env', None)
                env = clean_child_env();env.update(contexts.get(original.name, {}) if role == 'case' else {});env.update(native_env)
                if role == 'case':env.update(CYBERSAND_MATURE_CADENCE_DIR=str(cadence), CYBERSAND_MATURE_CADENCE_INPUT=str(input_path))
                row, failed = api.runner.run_case(str(godot), case, case_dir, role, env=env, **kwargs)
                report['results'].append(row);save(output / 'execution.json', report)
                if failed:break
            report['original_case_result'] = next((row for row in report['results'] if row.get('role') == 'case'), None)
            report['process_status'] = outcome(report['results'], {})[0]
            profiles = [Path(r['profiles']['APPDATA']) for r in adapter.rows if r['command'] == report['diagnostic_command']]
            upload = output / 'upload';upload.mkdir()
            report['observations'] = curate_traces(cadence / 'index.json', profiles, cadence_input, upload / 'cadence', reader)
            report['process_status'], report['status'] = outcome(report['results'], report['observations'])
    except Exception as error:
        report['status'] = 'failed';report['errors'].append(type(error).__name__ + ': ' + str(error))
    finally:
        with patch.object(subprocess, 'Popen', new=forward):
            report['apparatus_after'] = apparatus_snapshot(data)
            if not report['apparatus_after']['matched']:
                report['status'] = 'failed';report['errors'].append('Reviewed apparatus after-check failed: ' + '; '.join(report['apparatus_after']['errors']))
            if tracked is not None:
                try:
                    report['tracked_after'] = source_snapshot(source)
                    require(report['tracked_after'] == tracked, 'Immutable tracked source/runtime drift')
                except Exception as error:report['status'] = 'failed';report['errors'].append(str(error))
        if project is not None:
            report['added_overlay_postcheck'] = overlay_postcheck(project, report['wrapper_derivation']['wrapper_sha256'])
            if not report['added_overlay_postcheck']['matched']:
                report['status'] = 'failed';report['errors'].append(report['added_overlay_postcheck']['error'])
            staged_postcheck(report, project, copied, source, api.windows)
        report['process_environment_observer_errors'] = adapter.diagnostic_errors
        if adapter.diagnostic_errors:report['status'] = 'failed'
        log = output / 'case' / (CASE + '.log')
        if log.is_file():
            with log.open('rb') as stream:header = stream.read(65536).decode('utf-8', errors='replace')
            report['actual_renderer_lines'] = [line for line in header.splitlines() if line.startswith('OpenGL API ')]
            report['actual_angle_reported'] = len(report['actual_renderer_lines']) == 1 and 'ANGLE' in report['actual_renderer_lines'][0]
        else:
            report['actual_renderer_lines'] = [];report['actual_angle_reported'] = False
        if report.get('process_status') == 'passed' and not report['actual_angle_reported']:report['status'] = 'failed'
        report['driver_cache_cold'] = 'unverified; no driver-wide cache change'
        report['elapsed_seconds'] = time.monotonic() - started
        save(output / 'execution.json', report);upload = output / 'upload';upload.mkdir(exist_ok=True)
        try:
            if (output / 'case').exists():curate_original_artifacts(output / 'case', upload)
        except Exception as error:
            report['status'] = 'failed';report['errors'].append('Artifact curation: ' + str(error));save(output / 'execution.json', report)
        for name in ('execution.json', 'cadence-input.json', 'process-environments.json'):
            if (output / name).exists():shutil.copyfile(output / name, upload / name)
    return int(report['status'] != 'passed')

def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--plan', action='store_true');parser.add_argument('--execute', action='store_true')
    parser.add_argument('--source-root', type=Path);parser.add_argument('--input', type=Path)
    parser.add_argument('--input-sha256');parser.add_argument('--output', type=Path)
    args = parser.parse_args(argv)
    if not args.execute:
        print(json.dumps({'status': 'source-plan-only', 'measured_source': SOURCE, 'case': CASE,
            'case_watchdog_seconds': 1200, 'engine_calls': 0, 'full_regression_qualification': False,
            'disposition': 'Experimental / Draft / HOLD'}));return 0
    require(not args.plan and args.source_root and args.input and args.input_sha256 and args.output, 'Explicit actual input/hash/source/new output required')
    require(sha(args.input) == args.input_sha256, 'Independent controller input pin differs')
    data = read(args.input);deadline = validate_request(data)
    return execute(args, data, deadline)

if __name__ == '__main__':
    raise SystemExit(main())
