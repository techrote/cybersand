#!/usr/bin/env python3
"""Dispatch exactly two original campaigns for one unselected application source."""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import time

REPOSITORY = 'techrote/cybersand'
APPLICATION = '577016580ef67e05b5beb253f3696d7940dee8c3'
TREE = '7fcf13b41f316bc38c54b8394e086cbade3ca3ea'
BASE = 'cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f'
BASE_TREE = '907bb921f42375afae6b2b909019b5682c7a3ecc'
BRANCH = 'codex/admission-003-completion-005-publication-candidate'
OBSERVER_BRANCH = 'codex/admission-003-completion-005-publication-dispatch'
PRINCIPAL_BRANCH = 'integration/cumulative-foundation-performance-closure-002'
CHANGED = 'godot/scripts/palette_material_domain_certificate.gd'
CHANGED_SHA = '4c300d9692b5157415976f278ef0f653ef757f908c6cbeab194b38fbb2fb4a9a'
WORKFLOWS = {
    'admission-003-completion-002.yml': '04b4a556fb45232c09a2014e55ae47877e946f38a8a3ead4a348a0d9b154c6f3',
    'cumulative-foundation-001.yml': '95747d414103d29ef1fb9f19627329e377572d1ca9637ffac2df0007e6ecf84a',
}
PREFIX = 'tools/admission_003/completion_005/delivery/'
FILES = (PREFIX + 'dispatch_publication_trial.py', PREFIX + 'test_dispatch_publication_trial.py',
         '.github/workflows/admission-003-completion-005-publication-dispatch.yml')
DISPATCH_DEADLINE = None
SCOPES = ('native/include', 'native/src', 'godot/native_extension', 'third_party/native-toolchain.lock.json',
    'tools/build_pinned_godot_cpp.sh', 'tools/build_native_extension.sh', 'tools/build_native_extension_windows.sh',
    'tools/requirements-build.txt', 'tools/toolchains', 'tools/verify_pinned_source_tree.py',
    'tools/check_linux_runtime_floor.sh', 'tools/prepare_native_build_env.sh')
RUNTIME = (
    'godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so',
    'godot/addons/godot-rapier2d/runtime-provenance.linux.json',
    'godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so',
    'godot/addons/cybersand_native/runtime-provenance.linux.json',
    'godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll',
    'godot/addons/godot-rapier2d/runtime-provenance.windows.json',
    'godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll',
    'godot/addons/cybersand_native/runtime-provenance.json',
)

def require(value, message):
    if not value:
        raise ValueError(message)

def strict(raw):
    def pairs(rows):
        out = {}
        for key, value in rows:
            require(key not in out, 'Duplicate JSON key')
            out[key] = value
        return out
    return json.loads(raw, object_pairs_hook=pairs,
        parse_constant=lambda value: (_ for _ in ()).throw(ValueError('Nonfinite JSON')))

def write(path, value):
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + '\n', encoding='utf-8')
    with path.open('rb') as stream:
        os.fsync(stream.fileno())

def command(argv, *, cwd=None, deadline=None, timeout=120):
    deadline = DISPATCH_DEADLINE if deadline is None else deadline
    if deadline is not None:
        remaining = deadline - time.monotonic()
        require(remaining > 0, 'Shared dispatch deadline exhausted')
        timeout = min(timeout, remaining)
    result = subprocess.run(argv, cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                            timeout=timeout, check=False)
    require(result.returncode == 0, 'Command failed: ' + ' '.join(map(str, argv[:3]))
            + '; ' + result.stderr.decode(errors='replace')[-1200:])
    if deadline is not None:
        require(time.monotonic() <= deadline, 'Command exceeded shared deadline')
    return result.stdout

def git(root, *args):
    return command(['git', '-C', str(root), *args], timeout=30)

def source_snapshot(root):
    require(git(root, 'rev-parse', 'HEAD').decode().strip() == APPLICATION
        and git(root, 'rev-parse', 'HEAD^{tree}').decode().strip() == TREE,
        'Application source/tree differs')
    require(git(root, 'rev-parse', APPLICATION + '^').decode().strip() == BASE
        and git(root, 'rev-parse', BASE + '^{tree}').decode().strip() == BASE_TREE,
        'Published application parent differs')
    require(git(root, 'diff', '--name-only', BASE, APPLICATION).decode().splitlines() == [CHANGED],
        'Application delta exceeds sole reviewed certificate')
    require(not git(root, 'status', '--porcelain', '--untracked-files=all').strip(),
        'Application checkout is not pristine')
    require(hashlib.sha256((root / CHANGED).read_bytes()).hexdigest() == CHANGED_SHA,
        'Reviewed application certificate differs')
    paths = git(root, 'ls-tree', '-r', '--name-only', APPLICATION, '--', *SCOPES).decode().splitlines()
    require(len(paths) == 163, 'Compiled input population differs')
    identities = {}
    for name in paths + list(RUNTIME):
        raw = git(root, 'show', APPLICATION + ':' + name)
        require(raw == git(root, 'show', BASE + ':' + name) == (root / name).read_bytes(),
            'Compiled/runtime input differs: ' + name)
        identities[name] = hashlib.sha256(raw).hexdigest()
    for name, expected in WORKFLOWS.items():
        relative = '.github/workflows/' + name
        raw = (root / relative).read_bytes()
        require(raw == git(root, 'show', APPLICATION + ':' + relative)
            and hashlib.sha256(raw).hexdigest() == expected, 'Original workflow changed: ' + name)
    return {'source': APPLICATION, 'tree': TREE, 'published_parent': BASE,
            'changed_file': CHANGED, 'changed_sha256': CHANGED_SHA,
            'compiled_inputs': 163, 'runtime_paths': 8, 'unchanged_inputs': identities,
            'original_workflows': WORKFLOWS}

def observer_snapshot(root):
    source = os.environ.get('GITHUB_SHA', '')
    require(re.fullmatch('[0-9a-f]{40}', source) is not None, 'Immutable observer source absent')
    require(os.environ.get('GITHUB_EVENT_NAME') == 'push'
        and os.environ.get('GITHUB_REF') == 'refs/heads/' + OBSERVER_BRANCH,
        'Observer event/ref differs')
    require(git(root, 'rev-parse', 'HEAD').decode().strip() == source
        and git(root, 'rev-parse', source + '^').decode().strip() == BASE,
        'Observer source/parent differs')
    require(set(git(root, 'diff', '--name-only', BASE, source).decode().splitlines()) == set(FILES),
        'Observer changes exceed exact three-file frontier')
    require(not git(root, 'status', '--porcelain', '--untracked-files=all').strip(),
        'Observer checkout changed')
    members = {}
    for name in FILES:
        raw = (root / name).read_bytes()
        require(raw == git(root, 'show', source + ':' + name), 'Observer file changed: ' + name)
        members[name] = hashlib.sha256(raw).hexdigest()
    return {'source': source, 'tree': git(root, 'rev-parse', 'HEAD^{tree}').decode().strip(), 'members': members}

def lease(read):
    isolated = read('git/ref/heads/' + BRANCH)
    principal = read('git/ref/heads/' + PRINCIPAL_BRANCH)
    commit = read('git/commits/' + APPLICATION)
    pr = read('pulls/966')
    require(isolated.get('object', {}).get('sha') == APPLICATION
        and principal.get('object', {}).get('sha') == BASE, 'Isolated/principal source lease changed')
    require(commit.get('sha') == APPLICATION and commit.get('tree', {}).get('sha') == TREE
        and [p.get('sha') for p in commit.get('parents', [])] == [BASE], 'Remote application ancestry differs')
    require(pr.get('state') == 'open' and pr.get('draft') is True and pr.get('merged') is False
        and pr.get('head', {}).get('sha') == BASE
        and pr.get('head', {}).get('ref') == PRINCIPAL_BRANCH, 'Principal disposition/source changed')
    return {'isolated': isolated, 'principal': principal, 'application': commit, 'pr': pr}

def inventory(read, workflow, workflow_id):
    rows = []
    expected = None
    for page in range(1, 101):
        result = read('actions/workflows/' + str(workflow_id) + '/runs?event=workflow_dispatch&branch='
                      + BRANCH + '&per_page=100&page=' + str(page))
        require(type(result.get('total_count')) is int and isinstance(result.get('workflow_runs'), list),
            'Incomplete workflow inventory')
        if expected is None:
            expected = result['total_count']
        require(result['total_count'] == expected, 'Workflow inventory changed during pagination')
        rows.extend(result['workflow_runs'])
        if len(rows) >= expected:
            break
    require(len(rows) == expected, 'Incomplete workflow pagination')
    ids = set()
    for row in rows:
        require(type(row.get('id')) is int and row['id'] > 0 and row['id'] not in ids
            and row.get('workflow_id') == workflow_id and row.get('head_branch') == BRANCH
            and row.get('event') == 'workflow_dispatch'
            and row.get('path', '').split('@', 1)[0] == '.github/workflows/' + workflow
            and type(row.get('run_attempt')) is int and row['run_attempt'] > 0
            and re.fullmatch('[0-9a-f]{40}', row.get('head_sha', '')) is not None,
            'Unexpected or duplicated original workflow identity')
        ids.add(row['id'])
    return rows

def dispatch_one(workflow, read, invoke, snapshot, checkpoint, row):
    require(workflow in WORKFLOWS, 'Unregistered workflow')
    metadata = read('actions/workflows/' + workflow)
    workflow_id = metadata.get('id')
    require(type(workflow_id) is int and workflow_id > 0 and metadata.get('state') == 'active'
        and metadata.get('path') == '.github/workflows/' + workflow, 'Original workflow unavailable')
    row['metadata'] = metadata
    first = inventory(read, workflow, workflow_id)
    row['prior_runs_first'] = first
    require(not any(r['head_sha'] == APPLICATION for r in first),
        'Original campaign already exists at exact isolated source; do not retry')
    row['first_lease'] = lease(read)
    second = inventory(read, workflow, workflow_id)
    row['prior_runs_second'] = second
    require({r['id'] for r in first} == {r['id'] for r in second}, 'Inventory raced before dispatch')
    require(not any(r['head_sha'] == APPLICATION for r in second), 'Exact-source campaign raced before dispatch')
    snapshot()
    row['write_lease'] = lease(read)
    argv = ['gh', 'workflow', 'run', workflow, '--repo', REPOSITORY, '--ref', BRANCH]
    row.update(command=argv, inputs={}, status='DISPATCH_ATTEMPTED; never retry an uncertain write')
    checkpoint()
    response = invoke(argv)
    row.update(status='DISPATCH_ACCEPTED; original qualification pending', response=response.decode())
    checkpoint()
    after = inventory(read, workflow, workflow_id)
    row['after_runs'] = after
    prior = {r['id'] for r in first}
    matches = [r for r in after if r['id'] not in prior and r['head_sha'] == APPLICATION]
    require(len(matches) <= 1, 'Ambiguous original dispatch; inspect without retry')
    row['new_run_ids'] = [r['id'] for r in matches]
    row['post_dispatch_lease'] = lease(read)
    snapshot()
    row['complete_dispatch'] = True

def main():
    global DISPATCH_DEADLINE
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--application', type=Path, required=True)
    parser.add_argument('--observer', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    app, observer = args.application.resolve(strict=True), args.observer.resolve(strict=True)
    out = args.output.resolve()
    require(not out.exists() and not out.is_relative_to(app) and not out.is_relative_to(observer),
        'Fresh external output required')
    out.mkdir(parents=True)
    deadline = time.monotonic() + 900
    DISPATCH_DEADLINE = deadline
    report = {'schema': 'cybersand.completion005.fixed-isolated-dispatch.v1', 'source': APPLICATION, 'tree': TREE,
        'published_principal': BASE, 'status': 'PREPARING', 'disposition': 'UNSELECTED / EXPERIMENTAL / HOLD',
        'application_qualification': False, 'principal_mutated': False, 'runtime_published': False,
        'workflows': [], 'errors': [], 'shared_dispatch_seconds': 900}
    receipt = out / 'fixed-isolated-dispatch.json'
    def checkpoint():
        write(receipt, report)
    def read(endpoint):
        return strict(command(['gh', 'api', 'repos/' + REPOSITORY + '/' + endpoint], deadline=deadline))
    def snapshot():
        require(observer_snapshot(observer) == report['observer'], 'Observer changed during dispatch')
        require(source_snapshot(app) == report['application'], 'Application changed during dispatch')
    checkpoint()
    try:
        report['observer'] = observer_snapshot(observer)
        report['application'] = source_snapshot(app)
        for workflow in WORKFLOWS:
            row = {'workflow': workflow, 'workflow_sha256': WORKFLOWS[workflow], 'status': 'NOT ATTEMPTED'}
            report['workflows'].append(row)
            dispatch_one(workflow, read, lambda argv: command(argv, deadline=deadline, timeout=60),
                         snapshot, checkpoint, row)
            checkpoint()
        report['status'] = 'TWO ORIGINAL DISPATCHES ACCEPTED; qualification pending'
    except Exception as error:
        report['status'] = 'BLOCKED; inspect each write receipt before any retry'
        report['errors'].append(type(error).__name__ + ': ' + str(error))
        raise
    finally:
        report['elapsed_seconds'] = 900 - (deadline - time.monotonic())
        checkpoint()
    print(json.dumps({'status': report['status'], 'application': APPLICATION,
                     'runs': [r.get('new_run_ids') for r in report['workflows']]}))
    return 0

if __name__ == '__main__':
    raise SystemExit(main())
