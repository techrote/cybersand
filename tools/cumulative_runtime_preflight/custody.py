#!/usr/bin/env python3
"""Conservative exact native input custody in addition to strict runtime admission."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
SCHEMA = 'cybersand.cumulative-native-input-custody.v1'
SCOPES = (
    'native/include', 'native/src', 'godot/native_extension', 'native/experiments/terramechanics',
    'tools/objectshard_m5/native_debris',
    'third_party/native-toolchain.lock.json', 'tools/build_pinned_godot_cpp.sh',
    'tools/build_native_extension.sh', 'tools/build_native_extension_windows.sh',
    'tools/requirements-build.txt', 'tools/toolchains',
    'tools/ci/parallel_native_compile.py',
    'tools/verify_pinned_source_tree.py', 'tools/check_linux_runtime_floor.sh',
    'tools/prepare_native_build_env.sh',
)
# These integrated source directories also carry Python apparatus and fixtures.
# Bind every native dependency; application-only reader changes do not alter
# compiled inputs. Existing build-tool scopes retain their complete coverage.
COMPILED_ONLY_SCOPES = ('native/experiments/terramechanics', 'tools/objectshard_m5/native_debris')
COMPILED_SUFFIXES = {'.c', '.cc', '.cpp', '.cxx', '.h', '.hh', '.hpp', '.hxx', '.inc', '.inl', '.tpp'}
sys.path.insert(0, str(ROOT / 'tools/rapier_production'))
import native_runtime
import run_candidate_adversarial as admission
import fetch_builds

def git(root, *args):
    return subprocess.check_output(['git', '-C', str(root), *args], timeout=180)

def require(ok, message):
    if not ok:
        raise ValueError(message)

def entries(root, source):
    raw = git(root, 'ls-tree', '-r', '-z', source, '--', *SCOPES)
    result = {}
    for row in raw.split(b'\0'):
        if not row:
            continue
        meta, path = row.split(b'\t', 1)
        mode, kind, oid = meta.decode('ascii').split()
        path = path.decode('utf-8')
        if any(path.startswith(scope + '/') for scope in COMPILED_ONLY_SCOPES) and Path(path).suffix not in COMPILED_SUFFIXES:
            continue
        require(kind == 'blob' and mode in ('100644', '100755'), 'Unsupported native input: ' + path)
        require(path not in result, 'Duplicate input: ' + path)
        result[path] = {'mode': mode, 'git_blob': oid}
    require(result and all(any(p == s or p.startswith(s + '/') for p in result) for s in SCOPES),
            'Missing native input scope')
    return result

def current(root):
    source = git(root, 'rev-parse', 'HEAD').decode().strip()
    tree = git(root, 'rev-parse', 'HEAD^{tree}').decode().strip()
    rows = entries(root, source)
    require(not git(root, 'ls-files', '-z', '--others', '--', *SCOPES), 'Untracked native/build input')
    for path, record in rows.items():
        p = root / path
        require(p.is_file() and not p.is_symlink(), 'Missing or linked input: ' + path)
        data = p.read_bytes()
        git_blob = hashlib.sha1(('blob %d\0' % len(data)).encode('ascii') + data).hexdigest()
        require(git_blob == record['git_blob'], 'Working input differs from exact Git bytes: ' + path)
        record['sha256'] = hashlib.sha256(data).hexdigest()
    return {'schema': SCHEMA, 'source_commit': source, 'source_tree': tree,
            'scopes': list(SCOPES), 'inputs': rows}

def write_new(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open('x', encoding='utf-8', newline='\n') as stream:
        json.dump(value, stream, sort_keys=True, indent=2, allow_nan=False)
        stream.write('\n')

def seal(root, before, manifest, output, target):
    first = admission.strict_json(before)
    observed = current(root)
    require(first == observed, 'Native/build inputs or checkout changed during compilation')
    runtime = native_runtime.verify(root, manifest, target)
    require(runtime['manifest']['source_commit'] == observed['source_commit'], 'Fresh build source mismatch')
    observed.update(platform=target, native_manifest_sha256=admission.digest(manifest),
                    native_sha256=runtime['runtime_sha256'], accepted_runtime_publication=False)
    write_new(output, observed)

def verify(root, record_path, manifest, target):
    record = admission.strict_json(record_path)
    runtime = native_runtime.verify(root, manifest, target)
    observed = current(root)
    expected = {'schema', 'source_commit', 'source_tree', 'scopes', 'inputs', 'platform',
                'native_manifest_sha256', 'native_sha256', 'accepted_runtime_publication'}
    require(set(record) == expected and record['schema'] == SCHEMA
            and record['scopes'] == list(SCOPES) and record['platform'] == target
            and record['accepted_runtime_publication'] is False, 'Incomplete or unsupported native custody')
    build = runtime['manifest']
    require(record['source_commit'] == build['source_commit'] and record['source_tree'] == build['source_tree'],
            'Native custody and producer disagree')
    require(record['native_manifest_sha256'] == admission.digest(manifest)
            and record['native_sha256'] == runtime['runtime_sha256'], 'Native custody binary/manifest mismatch')
    require(record['inputs'] == observed['inputs'], 'Complete native/build input inventory mismatch')
    original = entries(root, build['source_commit'])
    require(original == {p: {k: v for k, v in row.items() if k != 'sha256'}
                         for p, row in observed['inputs'].items()}, 'Original native input tree mismatch')
    return {'ok': True, 'build_source': build['source_commit'], 'candidate_source': observed['source_commit'],
            'candidate_tree': observed['source_tree'], 'inputs': len(observed['inputs']),
            'native_sha256': runtime['runtime_sha256'], 'accepted_runtime_publication': False}

def select(root, target, output, run_id, attempt):
    # Never select a latest artifact; require the explicit successful producer.
    api = fetch_builds.API
    with fetch_builds.request(f'{api}/actions/runs/{run_id}') as response:
        run = json.load(response)
    require(run.get('path', '').split('@')[0] == '.github/workflows/cumulative-runtime-delivery-001.yml',
            'Wrong native producer workflow')
    require(run.get('run_attempt') == attempt, 'Producer attempt differs')
    source = run['head_sha']
    require(admission.SHA1.fullmatch(source), 'Malformed producer source')
    if str(run_id) != os.environ.get('GITHUB_RUN_ID'):
        require(run.get('status') == 'completed', 'Historical producer is not complete')
        with fetch_builds.request(f'{api}/actions/runs/{run_id}/attempts/{attempt}/jobs?per_page=100') as response:
            jobs = json.load(response)
        require(any(j['name'] == f'native-build ({target})' and j['conclusion'] == 'success'
                    for j in jobs['jobs']), 'Historical native producer did not pass')
    else:
        require(source == os.environ['GITHUB_SHA'] and str(attempt) == os.environ['GITHUB_RUN_ATTEMPT'],
                'Current producer source/attempt mismatch')
    name = f'cumulative-runtime-native-{target}-{run_id}-{attempt}'
    with fetch_builds.request(f'{api}/actions/runs/{run_id}/artifacts?per_page=100') as response:
        artifacts = json.load(response)
    matches = [a for a in artifacts['artifacts'] if a['name'] == name]
    require(len(matches) == 1, 'Missing or ambiguous native producer artifact')
    a = matches[0]
    digest = a.get('digest', '')
    require(digest.startswith('sha256:') and admission.SHA256.fullmatch(digest[7:]),
            'Missing producer archive SHA256')
    selection = admission.strict_json(root / 'tools/cumulative_mechanical/runtime-selection.json')
    row = {'source': source, 'run_id': run_id, 'artifact_id': a['id'],
           'zip_sha256': digest[7:], 'artifact_name': name, 'manifest_member': 'native-candidate.json'}
    selection['platforms'][target]['native'] = row
    selection['scope'] = 'Runtime-delivery preflight: explicit producer run/attempt; complete native input custody required.'
    fetch_builds.metadata(row, a)
    write_new(output, selection)

def main():
    p = argparse.ArgumentParser(description=__doc__)
    sub = p.add_subparsers(dest='command', required=True)
    q = sub.add_parser('capture')
    q.add_argument('--output', type=Path, required=True)
    for command in ('seal', 'verify'):
        q = sub.add_parser(command)
        q.add_argument('--record', type=Path, required=True)
        q.add_argument('--manifest', type=Path, required=True)
        q.add_argument('--platform', choices=('linux', 'windows'), required=True)
        if command == 'seal':
            q.add_argument('--output', type=Path, required=True)
    q = sub.add_parser('select')
    q.add_argument('--platform', choices=('linux', 'windows'), required=True)
    q.add_argument('--run-id', type=int, required=True)
    q.add_argument('--attempt', type=int, required=True)
    q.add_argument('--output', type=Path, required=True)
    a = p.parse_args()
    if a.command == 'capture':
        write_new(a.output, current(ROOT))
    elif a.command == 'seal':
        seal(ROOT, a.record, a.manifest, a.output, a.platform)
    elif a.command == 'verify':
        print(json.dumps(verify(ROOT, a.record, a.manifest, a.platform), sort_keys=True))
    else:
        select(ROOT, a.platform, a.output, a.run_id, a.attempt)

if __name__ == '__main__':
    main()
