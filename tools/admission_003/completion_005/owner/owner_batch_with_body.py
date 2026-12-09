#!/usr/bin/env python3
"""Compose the unchanged original21 owner kit with its separate original23 body control.

The original five-file kit is verified by its frozen reviewed generator and is
copied byte for byte. A separate pinned observer runs only after the original
batch has returned. This wrapper never changes an original route, watchdog,
scientific reader, runtime provenance, or physical acceptance conclusion.
"""
from __future__ import annotations

import argparse
import ast
import hashlib
import importlib.util
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import sys
import tempfile
import time
import zipfile

SCHEMA = 'cybersand.completion004.owner-original21-plus-body23.v1'
REPOSITORY = 'https://github.com/techrote/cybersand.git'
REFRESH_SOURCE = '9cbba9fead58f4016caaaea409eaa0036e8e714d'
REFRESH_PATH = 'tools/admission_003/completion_003/owner_recovery/hosted_refresh.py'
REFRESH_SHA = 'e48f25bfc19f50e951513e707bfdead2f5802efccb68c0c119a1fdad443c2b17'
BODY_SOURCE = 'f2295f38dad4a2a84e842cd1aaba8a52939e1d2d'
BODY_TREE = '15c397d591bdff828519767580566330117d58d2'
BODY_PATH = 'tools/admission_003/completion_004/performance/run_original_body_controls.py'
BODY_SHA = 'd6b2b65e71b8196a11ffe27bbdec6a2823d3c77301427a93aef2c7fddc8d2414'
FROZEN_BODY_SOURCE = '95ae6500b9df9450da575e2ef7f484b4f4e69304'
BODY_READER_SHA = 'daf4baa2ab379004ed813ba073a445b4f029548e350aea92079b76e41ae52848'
BODY_READER_PATH = 'tools/admission_003/completion_003/presentation/run_body_zero_controls.py'
OWNER_PATH = 'tools/admission_003/completion_002/qualification/owner_batch.py'
OWNER_SHA = '58ef01d1de795c846bf0ac7df9c391e9b8f2273efdf50a22eceec56ccfbc80e9'
NATIVE = 'godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll'
RAPIER = 'godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll'
KIT_FILES = frozenset({'owner-packet.json', 'owner-acquisition.json', 'recovery_acquire.py',
                       'Run-Owner-Batch.ps1', 'RECOVERY-MANIFEST.json'})
OUTER_FILES = frozenset({'Run-Owner-Batch.ps1', 'owner_batch_with_body.py',
                         'owner-supplement.json', 'BATCH-MANIFEST.json', 'original-owner-batch.py'})
POWER = r'''param(
    [Parameter(Mandatory=$true)][string]$WorkRoot,
    [string]$Python = "python"
)
$ErrorActionPreference = "Stop"
$recipe = Join-Path $PSScriptRoot "owner-supplement.json"
$helper = Join-Path $PSScriptRoot "owner_batch_with_body.py"
foreach ($entry in @(@($recipe,"__RECIPE_SHA256__"), @($helper,"__HELPER_SHA256__"))) {
    if ((Get-FileHash -LiteralPath $entry[0] -Algorithm SHA256).Hash.ToLowerInvariant() -cne $entry[1]) {
        throw "The authenticated original21 plus body23 batch changed"
    }
}
$hostPath = (Get-Process -Id $PID).Path
& $Python -B $helper run --kit $PSScriptRoot --work-root $WorkRoot --powershell $hostPath
exit $LASTEXITCODE
'''


def require(ok, message):
    if not ok:
        raise ValueError(message)


def digest(path):
    value = hashlib.sha256()
    with Path(path).open('rb') as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            value.update(block)
    return value.hexdigest()


def identity(path):
    return {'bytes': Path(path).stat().st_size, 'sha256': digest(path)}


def strict_json(path):
    def pairs(values):
        result = {}
        for key, value in values:
            require(key not in result, 'Duplicate JSON key: ' + key)
            result[key] = value
        return result
    return json.loads(Path(path).read_text(encoding='utf-8-sig'), object_pairs_hook=pairs,
                      parse_constant=lambda value: (_ for _ in ()).throw(ValueError('Nonfinite JSON')))


def write_json(path, value):
    Path(path).write_text(json.dumps(value, indent=2, sort_keys=True, allow_nan=False) + '\n', encoding='utf-8')


def safe_relative(name):
    require(isinstance(name, str) and name and '\\' not in name and ':' not in name,
            'Unsafe evidence path')
    path = PurePosixPath(name)
    require(not path.is_absolute() and all(part not in ('', '.', '..') for part in name.split('/')),
            'Unsafe evidence member')
    return name


def git(repo, *arguments):
    return subprocess.check_output(['git', '-C', str(repo), *arguments], timeout=300)


def load_module(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    require(spec is not None and spec.loader is not None, 'Cannot load authenticated module')
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def body_pin():
    return {'source': BODY_SOURCE, 'tree': BODY_TREE, 'script': BODY_PATH, 'sha256': BODY_SHA,
            'frozen_original_source': FROZEN_BODY_SOURCE, 'frozen_reader_sha256': BODY_READER_SHA,
            'frozen_reader_path': BODY_READER_PATH,
            'rows': 23, 'visible_adverse_controls': 18,
            'original_import_timeout_seconds': 1200, 'original_fixture_timeout_seconds': 1200}


def validate_recipe(recipe):
    require(recipe.get('schema') == SCHEMA and recipe.get('body_observer') == body_pin(),
            'Unreviewed owner supplement or observer')
    app = recipe.get('application', {})
    require(all(isinstance(app.get(key), str) and re.fullmatch('[0-9a-f]{40}', app[key])
                for key in ('source', 'tree')), 'Exact final application source/tree required')
    require(recipe.get('original_route_count') == 21 and recipe.get('body_route_count') == 1
            and recipe.get('physical_acceptance') is False, 'Original route population or scope changed')
    require(set(recipe.get('original_kit_files', {})) == KIT_FILES, 'Original five-file kit incomplete')
    require(recipe.get('original_owner_sha256') == OWNER_SHA, 'Original owner authority changed')
    return recipe


def verify_outer(kit):
    kit = Path(kit).resolve(strict=True)
    require({p.name for p in kit.iterdir()} == OUTER_FILES | {'original21'}, 'Unexpected owner package members')
    require(all((kit / name).is_file() and not (kit / name).is_symlink() for name in OUTER_FILES),
            'Missing or linked outer owner file')
    original = kit / 'original21'
    require(original.is_dir() and not original.is_symlink()
            and {p.name for p in original.iterdir()} == KIT_FILES
            and all(p.is_file() and not p.is_symlink() for p in original.iterdir()), 'Original kit member shape differs')
    recipe = validate_recipe(strict_json(kit / 'owner-supplement.json'))
    manifest = strict_json(kit / 'BATCH-MANIFEST.json')
    expected_names = (OUTER_FILES - {'BATCH-MANIFEST.json'}) | {'original21/' + name for name in KIT_FILES}
    require(set(manifest.get('files', {})) == expected_names, 'Outer manifest population differs')
    for name, expected in manifest['files'].items():
        require(identity(kit / safe_relative(name)) == expected, 'Owner package member changed: ' + name)
    for name, expected in recipe['original_kit_files'].items():
        require(identity(original / name) == expected, 'Frozen original kit changed: ' + name)
    require(identity(kit / 'owner_batch_with_body.py') == recipe['wrapper_helper'], 'Wrapper helper identity differs')
    require(digest(kit / 'original-owner-batch.py') == OWNER_SHA, 'Frozen original partial-return reader changed')
    packet = strict_json(original / 'owner-packet.json')
    require({key: packet.get(key) for key in ('source', 'tree')} == recipe['application'], 'Original/final source mismatch')
    expected_script = POWER.replace('__RECIPE_SHA256__', digest(kit / 'owner-supplement.json')).replace(
        '__HELPER_SHA256__', digest(kit / 'owner_batch_with_body.py')).encode('utf-8')
    require((kit / 'Run-Owner-Batch.ps1').read_bytes() == expected_script, 'Outer PowerShell launcher changed')
    return recipe


def prepare(args):
    repo, original, output = args.repo.resolve(strict=True), args.original_kit.resolve(strict=True), args.output.resolve()
    require(not output.exists() and not output.is_relative_to(original) and not original.is_relative_to(output),
            'A distinct fresh owner package destination is required')
    pins = strict_json(args.pins)
    with tempfile.TemporaryDirectory(prefix='completion004-owner-review-') as scratch_name:
        # The frozen original helper compares resolved module paths to this
        # destination, so preserve its canonical-root precondition on Windows.
        scratch = Path(scratch_name).resolve(strict=True)
        data = git(repo, 'show', REFRESH_SOURCE + ':' + REFRESH_PATH)
        require(hashlib.sha256(data).hexdigest() == REFRESH_SHA, 'Original hosted kit verifier differs')
        verifier_path = scratch / 'hosted_refresh.py'; verifier_path.write_bytes(data)
        refresh = load_module('frozen_original_owner_refresh', verifier_path)
        refresh.validate_pins(pins)
        refresh.assert_application(repo, pins['application'])
        modules = refresh.original_modules(repo)
        helpers = refresh.original_helpers(repo, scratch / 'helpers')
        original_review = refresh.verify_kit(original, pins, modules, helpers)
    require(git(repo, 'rev-parse', BODY_SOURCE + '^{tree}').decode().strip() == BODY_TREE, 'Body observer tree differs')
    require(hashlib.sha256(git(repo, 'show', BODY_SOURCE + ':' + BODY_PATH)).hexdigest() == BODY_SHA,
            'Body observer helper differs')
    output.mkdir(parents=True)
    shutil.copytree(original, output / 'original21')
    shutil.copyfile(Path(__file__), output / 'owner_batch_with_body.py')
    (output / 'original-owner-batch.py').write_bytes(git(repo, 'show', 'HEAD:' + OWNER_PATH))
    recipe = {'schema': SCHEMA, 'application': pins['application'], 'body_observer': body_pin(),
              'original_route_count': 21, 'body_route_count': 1, 'physical_acceptance': False,
              'original_owner_sha256': OWNER_SHA, 'original_kit_files': original_review['files'],
              'original_frozen_verifier': {'source': REFRESH_SOURCE, 'sha256': REFRESH_SHA},
              'wrapper_helper': identity(output / 'owner_batch_with_body.py'),
              'original_producer_pins': pins,
              'scope': 'All21 original routes unchanged, then one separate original23-row live-body route. Fresh profiles do not prove cold driver caches. No physical acceptance is asserted by package preparation.'}
    validate_recipe(recipe)
    write_json(output / 'owner-supplement.json', recipe)
    script = POWER.replace('__RECIPE_SHA256__', digest(output / 'owner-supplement.json')).replace(
        '__HELPER_SHA256__', digest(output / 'owner_batch_with_body.py'))
    (output / 'Run-Owner-Batch.ps1').write_bytes(script.encode('utf-8'))
    files = {p.relative_to(output).as_posix(): identity(p) for p in sorted(output.rglob('*')) if p.is_file()}
    write_json(output / 'BATCH-MANIFEST.json', {'schema': SCHEMA, 'application': pins['application'], 'files': files})
    verify_outer(output)
    print(json.dumps({'status': 'prepared', 'source': pins['application']['source'], 'routes': 'original21 plus original23-row body supplement',
                      'entry': str(output / 'Run-Owner-Batch.ps1'), 'physical_acceptance': False}))
    return 0


def verify_source_inputs(source, inputs, packet):
    require(git(source, 'rev-parse', 'HEAD').decode().strip() == packet['source']
            and git(source, 'rev-parse', 'HEAD^{tree}').decode().strip() == packet['tree'], 'Final source checkout changed')
    require(digest(source / OWNER_PATH) == OWNER_SHA, 'Original owner code changed')
    for name, expected in packet['inputs'].items():
        path = inputs / safe_relative(name)
        require(path.is_file() and not path.is_symlink() and path.resolve(strict=True).is_relative_to(inputs)
                and identity(path) == expected, 'Original input changed: ' + name)
    require(digest(source / NATIVE) == packet['native_sha256'], 'Final native DLL differs')
    require(digest(source / RAPIER) == packet['rapier_sha256'], 'Final Rapier DLL differs')


def original_body_readback(source, body_output):
    record = strict_json(body_output / 'original-body-controls.json')
    require(record.get('source', {}).get('commit') == git(source, 'rev-parse', 'HEAD').decode().strip()
            and record.get('source', {}).get('tree') == git(source, 'rev-parse', 'HEAD^{tree}').decode().strip()
            and record.get('observer', {}).get('source') == BODY_SOURCE
            and record.get('observer', {}).get('sha256') == BODY_SHA,
            'Body execution source/observer differs')
    require(record.get('status') == 'passed' and len(record.get('cases', [])) == 2
            and all(row.get('failed') is False and row['process'].get('natural_completion') is True for row in record['cases']),
            'Original body supervisor did not naturally complete both original cases')
    palette = (source / 'godot/shaders/material_palette.gdshader').read_bytes()
    require(record.get('shader_sha256') == hashlib.sha256(palette).hexdigest()
            and record.get('variant_sha256') == hashlib.sha256(b'#define CYBER_BOUNDED_CROSSFADE\n' + palette).hexdigest(),
            'Body execution shader/variant differs from actual final palette bytes')
    frozen_reader = body_output / 'historical-observer' / BODY_READER_PATH
    require(digest(frozen_reader) == BODY_READER_SHA, 'Frozen body reader changed')
    sys.path[:0] = [str(source / 'tools/admission_003/completion_002/qualification'),
                   str(source / 'tools/admission_003/completion_002/presentation'), str(source / 'tools/ci')]
    reader = load_module('independent_frozen_owner_body_readback', frozen_reader)
    body = record['cases'][1]
    log = body_output / '01-probe_body_zero_rotation' / safe_relative(body['process']['log'])
    require(digest(log) == body['log_sha256'], 'Body raw log changed')
    return reader.read_controls(log, expected_shader=record['shader_sha256'], expected_variant=record['variant_sha256'])


def original_return_inventory(kit, output):
    """Reuse only the exact frozen original pure return_manifest function.

    This remains available even if original acquisition failed before a source
    checkout was created. It does not import or execute the original launcher.
    """
    path = kit / 'original-owner-batch.py'
    require(digest(path) == OWNER_SHA, 'Frozen original return inventory changed')
    tree = ast.parse(path.read_bytes(), filename=str(path))
    namespace = {'Path': Path, 'digest': digest}
    for name in ('PNG_EVIDENCE_DIRECTORIES', 'PNG_EVIDENCE_FILES'):
        values = [node.value for node in tree.body if isinstance(node, ast.Assign)
                  and any(isinstance(target, ast.Name) and target.id == name for target in node.targets)]
        require(len(values) == 1 and isinstance(values[0], ast.Call)
                and isinstance(values[0].func, ast.Name) and values[0].func.id == 'frozenset'
                and len(values[0].args) == 1, 'Frozen original evidence policy shape differs')
        namespace[name] = frozenset(ast.literal_eval(values[0].args[0]))
    functions = [node for node in tree.body if isinstance(node, ast.FunctionDef) and node.name == 'return_manifest']
    require(len(functions) == 1, 'Frozen original return function missing')
    exec(compile(ast.Module(body=functions, type_ignores=[]), str(path), 'exec'), namespace)
    return namespace['return_manifest'](output)


def retain_return(work, evidence, kit):
    members = {}
    original_manifest = work / 'results/RETURN-MANIFEST.json'
    if original_manifest.is_file():
        original_members = strict_json(original_manifest)
        members['results/RETURN-MANIFEST.json'] = identity(original_manifest)
    else:
        original_members = original_return_inventory(kit, work / 'results')
        write_json(evidence / 'partial-original-return-inventory.json', {
            'schema': SCHEMA, 'original_manifest_present': False, 'original_batch_complete': False,
            'frozen_original_reader_sha256': OWNER_SHA, 'files': original_members,
            'scope': 'Supplemental partial inventory only; no original manifest or completion is manufactured.'})
    for name, expected in original_members.items():
        path = work / 'results' / safe_relative(name)
        require(path.is_file() and not path.is_symlink() and path.resolve(strict=True).is_relative_to(work)
                and identity(path) == expected,
                'Original return evidence changed: ' + name)
        members['results/' + name] = expected
    for directory in ('acquisition', 'results-source-dependencies'):
        for name, expected in original_return_inventory(kit, work / directory).items():
            path = work / directory / safe_relative(name)
            require(path.resolve(strict=True).is_relative_to(work) and identity(path) == expected,
                    'Original acquisition/dependency evidence changed')
            members[directory + '/' + name] = expected
    for path in sorted(evidence.rglob('*')):
        relative = path.relative_to(evidence)
        if not path.is_file() or path.is_symlink() or any(part in ('profiles', '.godot', '__pycache__', 'standalone-project') for part in relative.parts):
            continue
        require(path.resolve(strict=True).is_relative_to(evidence), 'Supplementary evidence escapes its root')
        members[path.relative_to(work).as_posix()] = identity(path)
    for name in ('results-hardware.json', 'source-acquisition.log'):
        path = work / name
        if path.is_file() and not path.is_symlink():
            members[name] = identity(path)
    manifest = work / 'COMPLETION004-RETURN-MANIFEST.json'
    write_json(manifest, {'schema': SCHEMA, 'files': members, 'physical_acceptance': False})
    archive = work / 'CYBERSAND-OWNER-RETURN.zip'
    require(not archive.exists(), 'Return archive already exists')
    with zipfile.ZipFile(archive, 'x', compression=zipfile.ZIP_DEFLATED) as bundle:
        bundle.write(manifest, manifest.name)
        for name, expected in sorted(members.items()):
            require(identity(work / name) == expected, 'Return evidence changed during packaging')
            bundle.write(work / name, name)
    (work / 'CYBERSAND-OWNER-RETURN-SHA256.txt').write_text(digest(archive) + '  ' + archive.name + '\n', encoding='utf-8')
    return {'archive': str(archive), **identity(archive), 'members': len(members) + 1}


def run(args):
    require(os.name == 'nt' and sys.version_info >= (3, 11), 'Actual Windows and Python3.11+ required')
    kit, work = args.kit.resolve(strict=True), args.work_root.resolve()
    recipe = verify_outer(kit)
    require(not work.exists() and ' ' not in str(work) and not work.is_relative_to(kit),
            'WorkRoot must be a fresh short path without spaces, outside the packet')
    host = args.powershell.resolve(strict=True)
    require(host.name.lower() in ('powershell.exe', 'pwsh.exe'), 'Use the actual invoking PowerShell executable')
    # The original helper creates WorkRoot itself, authenticates every artifact,
    # runs all21 routes, and returns its real aggregate code. It runs in a child
    # PowerShell so its deliberate exit cannot suppress this separate route.
    began = time.monotonic()
    with tempfile.TemporaryFile() as original_log:
        with subprocess.Popen([str(host), '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File',
                               str(kit / 'original21/Run-Owner-Batch.ps1'), '-WorkRoot', str(work),
                               '-Python', sys.executable], stdout=subprocess.PIPE, stderr=subprocess.STDOUT) as process:
            for block in iter(lambda: process.stdout.read1(8192), b''):
                original_log.write(block)
                if hasattr(sys.stdout, 'buffer'):
                    sys.stdout.buffer.write(block); sys.stdout.buffer.flush()
                else:
                    sys.stdout.write(block.decode('utf-8', errors='replace')); sys.stdout.flush()
            original_returncode = process.wait()
        # Only after the original helper returns may we create a missing root
        # to retain an early authentication/acquisition refusal.
        work.mkdir(parents=True, exist_ok=True)
        require(work.is_dir() and not work.is_symlink(), 'Original preparation evidence root differs')
        evidence = work / 'completion004-results'; evidence.mkdir()
        original_log.seek(0)
        with (evidence / 'original21-supervisor.log').open('wb') as output:
            shutil.copyfileobj(original_log, output)
    require(work.is_dir() and not work.is_symlink(), 'Original preparation did not create an evidence root')
    report = {'schema': SCHEMA, 'application': recipe['application'], 'body_observer': body_pin(),
              'original21': {'returncode': original_returncode, 'seconds': time.monotonic() - began,
                             'natural_wrapper_return': True},
              'body23': {'status': 'blocked'}, 'errors': [], 'physical_acceptance': False,
              'driver_cache_coldness': 'unverified; fresh profiles alone are not proof'}
    receipt = evidence / 'batch-results.json'
    write_json(receipt, report)
    try:
        require(verify_outer(kit) == recipe, 'Owner packet changed during the original21 routes')
        packet = strict_json(kit / 'original21/owner-packet.json')
        source, inputs = work / 'source', work / 'inputs'
        verify_source_inputs(source, inputs, packet)
        observer = work / 'body23-observer'
        log = evidence / 'body23-source-acquisition.log'
        env = dict(os.environ, GIT_LFS_SKIP_SMUDGE='1')
        with log.open('wb') as output:
            for commit in (BODY_SOURCE, FROZEN_BODY_SOURCE):
                subprocess.run(['git', '-C', str(source), 'fetch', '--no-tags', REPOSITORY, commit],
                               env=env, stdout=output, stderr=subprocess.STDOUT, check=True, timeout=300)
            require(git(source, 'rev-parse', BODY_SOURCE + '^{tree}').decode().strip() == BODY_TREE,
                    'Fetched observer tree differs')
            require(hashlib.sha256(git(source, 'show', BODY_SOURCE + ':' + BODY_PATH)).hexdigest() == BODY_SHA,
                    'Fetched observer bytes differ')
            subprocess.run(['git', '-C', str(source), '-c', 'core.autocrlf=false', '-c', 'filter.lfs.process=',
                            '-c', 'filter.lfs.smudge=', '-c', 'filter.lfs.required=false', 'worktree', 'add',
                            '--detach', str(observer), BODY_SOURCE], env=env, stdout=output,
                           stderr=subprocess.STDOUT, check=True, timeout=300)
        require(digest(observer / BODY_PATH) == BODY_SHA, 'Checked-out observer changed')
        body_output = evidence / 'body23'
        command = [sys.executable, '-B', str(observer / BODY_PATH), '--root', str(source),
                   '--expected-source', packet['source'], '--expected-tree', packet['tree'],
                   '--observer-source', BODY_SOURCE, '--godot-archive', str(inputs / 'godot-windows.zip'),
                   '--output', str(body_output)]
        report['body23'] = {'status': 'running', 'command': command}; write_json(receipt, report)
        started = time.monotonic()
        with (evidence / 'body23-supervisor.log').open('wb') as output:
            body = subprocess.run(command, cwd=work, stdout=output, stderr=subprocess.STDOUT, check=False)
        report['body23'].update(returncode=body.returncode, seconds=time.monotonic() - started,
                                natural_wrapper_return=True, status='failed')
        verify_source_inputs(source, inputs, packet)
        require(verify_outer(kit) == recipe, 'Owner packet changed during the body23 route')
        require(body.returncode == 0, 'Original23 body observer returned failure')
        report['body23']['independent_original_readback'] = original_body_readback(source, body_output)
        report['body23']['status'] = 'passed'
    except Exception as error:
        report['errors'].append(type(error).__name__ + ': ' + str(error))
        if report['body23']['status'] == 'running':
            report['body23']['status'] = 'failed'
    report['all_original_and_supplementary_commands_passed'] = (
        report['original21']['returncode'] == 0 and report['body23']['status'] == 'passed' and not report['errors'])
    report['seconds'] = time.monotonic() - began
    write_json(receipt, report)
    returned = retain_return(work, evidence, kit)
    print(json.dumps({'all_commands_passed': report['all_original_and_supplementary_commands_passed'],
                      'physical_acceptance': False, 'return_payload': returned}))
    return 0 if report['all_original_and_supplementary_commands_passed'] else 1


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest='mode', required=True)
    prepare_parser = sub.add_parser('prepare')
    for name in ('repo', 'original-kit', 'pins', 'output'):
        prepare_parser.add_argument('--' + name, type=Path, required=True)
    run_parser = sub.add_parser('run')
    for name in ('kit', 'work-root', 'powershell'):
        run_parser.add_argument('--' + name, type=Path, required=True)
    args = parser.parse_args(argv)
    return prepare(args) if args.mode == 'prepare' else run(args)


if __name__ == '__main__':
    raise SystemExit(main())
