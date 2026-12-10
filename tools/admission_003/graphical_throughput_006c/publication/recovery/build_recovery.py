#!/usr/bin/env python3
"""Build an explicit-B-prerequisite source closure after measured runs stop.

Default invocation is a read-only preview. --build is required for local object,
ref, patch, bundle and optional compact snapshot creation. Never writes remotes
or an application worktree. Existing evidence archives remain unchanged.
"""
from __future__ import annotations
import argparse
import gzip
import hashlib
import io
import json
from pathlib import Path
import re
import shutil
import subprocess
import tarfile
import tempfile
import time
from inventory_sources import BASE, BASE_TREE, inventory, git, digest
from plan_sources import Cat, plan, tree
from verify_bundle import clean_environment, verify
from verify_snapshot import verify_snapshot


def encoded(value):
    return (json.dumps(value, indent=2, sort_keys=True) + '\n').encode()


def write_json(path, value):
    path.write_bytes(encoded(value))


def validate_receipt_snapshot(workspace, source_inventory):
    changed = []
    for row in source_inventory['receipts']:
        path = workspace / row['path']
        current = {'bytes': path.stat().st_size, 'sha256': digest(path)} if path.is_file() else None
        expected = {'bytes': row['bytes'], 'sha256': row['sha256']}
        if current != expected:
            changed.append({'path': row['path'], 'recorded': expected, 'current': current})
    return {'schema': 'cybersand.006c.receipt-snapshot-consistency.v1',
        'passed': not changed, 'verified_receipts': len(source_inventory['receipts']),
        'verified_receipt_bytes': sum(row['bytes'] for row in source_inventory['receipts']),
        'changed_receipts': changed,
        'scope': 'The inventoried receipt bytes must remain identical through source build; later outer archive assembly still requires a frozen evidence set.'}


def hash_object(repo, raw, kind='blob'):
    return git(repo, 'hash-object', '-w', '-t', kind, '--stdin', input_bytes=raw).decode().strip()


def make_tree(repo, rows):
    text = ''.join(f'{mode} {kind} {identity}\t{name}\n' for name, mode, kind, identity in sorted(rows))
    return git(repo, 'mktree', input_bytes=text.encode()).decode().strip()


def source_value(workspace, record):
    value = record['resolution']
    if value['kind'] == 'retained_source_file':
        path = (workspace / value['path']).resolve()
        assert path.is_relative_to(workspace)
        raw = path.read_bytes()
        assert hashlib.sha256(raw).hexdigest() == value['provider_sha256']
        if value['checkout_transform'] == 'lf_to_crlf':
            assert b'\r' not in raw
            raw = raw.replace(b'\n', b'\r\n')
        elif value['checkout_transform'] == 'crlf_to_lf':
            raw = raw.replace(b'\r\n', b'\n')
        else:
            assert value['checkout_transform'] == 'identity'
    elif value['kind'] == 'verified_archive_member':
        provider = value['providers'][0]
        archive = workspace / provider['archive']
        if archive.suffix == '.zst':
            import zstandard
            with archive.open('rb') as stream, zstandard.ZstdDecompressor().stream_reader(stream) as reader:
                with tarfile.open(fileobj=reader, mode='r|') as tar:
                    raw = next(tar.extractfile(member).read() for member in tar if member.name == provider['member'])
        else:
            with tarfile.open(archive, 'r:*') as tar:
                member = tar.getmember(provider['member'])
                assert member.isfile()
                raw = tar.extractfile(member).read()
    else:
        raise AssertionError('not a source-packet provider: ' + value['kind'])
    assert len(raw) == value['bytes'] and hashlib.sha256(raw).hexdigest() == record['sha256']
    return raw


def compact_baseline(repo, output, source_plan, final_head):
    entries = tree(repo, BASE)
    paths = set(source_plan['baseline_snapshot']['selected_paths'])
    # Any changed/deleted baseline path must be available for direct file patch
    # recovery even if it belongs to a normally omitted historical directory.
    paths.update(path for path in git(repo, 'diff', '--name-only', BASE, final_head).decode().splitlines()
                 if path in entries)
    assert all(entries[path]['kind'] == 'blob' and entries[path]['mode'] in ['100644', '100755'] for path in paths)
    cat = Cat(repo)
    records, metadata = [], []
    archive = output / 'B-compact-source.tar.gz'
    def add(tar, name, raw, mode=0o644):
        info = tarfile.TarInfo(name)
        info.size, info.mode, info.mtime = len(raw), mode, 0
        tar.addfile(info, io.BytesIO(raw))
    try:
        baseline_commit = cat.read(BASE)[2]
        trees = {BASE_TREE}
        for row in git(repo, 'ls-tree', '-r', '-t', '-z', BASE).split(b'\0'):
            if row:
                fields = row.split(b'\t', 1)[0].decode().split()
                if fields[1] == 'tree':
                    trees.add(fields[2])
        with archive.open('wb') as raw_stream:
            with gzip.GzipFile(fileobj=raw_stream, filename='', mode='wb', compresslevel=1, mtime=0) as zipped:
                with tarfile.open(fileobj=zipped, mode='w|', format=tarfile.PAX_FORMAT) as tar:
                    add(tar, 'metadata/B.commit', baseline_commit)
                    metadata.append({'path': 'metadata/B.commit', 'bytes': len(baseline_commit),
                                     'sha256': hashlib.sha256(baseline_commit).hexdigest(), 'git_type': 'commit', 'git_object': BASE})
                    for identity in sorted(trees):
                        _, kind, raw = cat.read(identity)
                        assert kind == 'tree'
                        name = 'metadata/trees/' + identity
                        add(tar, name, raw)
                        metadata.append({'path': name, 'bytes': len(raw), 'sha256': hashlib.sha256(raw).hexdigest(),
                                         'git_type': kind, 'git_object': identity})
                    for path in sorted(paths):
                        identity, kind, raw = cat.read(entries[path]['object'])
                        assert kind == 'blob'
                        add(tar, 'project/' + path, raw, int(entries[path]['mode'], 8) & 0o777)
                        records.append({'path': 'project/' + path, 'bytes': len(raw),
                            'sha256': hashlib.sha256(raw).hexdigest(), 'git_type': kind, 'git_object': identity,
                            'git_path': path, 'git_mode': entries[path]['mode']})
                    report = {'schema': 'cybersand.006c.compact-B-source.v1', 'baseline': BASE, 'tree': BASE_TREE,
                        'complete_git_object_database': False, 'complete_historical_capture_bytes': False,
                        'selected_source_files': records, 'tree_and_commit_metadata': metadata,
                        'omitted_paths': sorted(set(entries) - paths),
                        'scope': 'Exact selected B source plus complete path/tree metadata. Full Git B is still the bundle prerequisite.'}
                    add(tar, 'manifest.json', encoded(report))
        write_json(output / 'B-compact-source-manifest.json', report)
    finally:
        cat.close()
    expected = {row['path']: row for row in records + metadata}
    seen = set()
    with tarfile.open(archive, 'r|gz') as tar:
        for member in tar:
            assert member.isfile() and member.name not in seen and not Path(member.name).is_absolute()
            assert '..' not in Path(member.name).parts
            seen.add(member.name)
            raw = tar.extractfile(member).read()
            if member.name == 'manifest.json':
                assert raw == encoded(report)
                continue
            row = expected[member.name]
            assert len(raw) == row['bytes'] and hashlib.sha256(raw).hexdigest() == row['sha256']
            assert hashlib.sha1((row['git_type'] + ' ' + str(len(raw)) + '\0').encode() + raw).hexdigest() == row['git_object']
    assert seen == set(expected) | {'manifest.json'}
    return {'archive': archive.name, 'bytes': archive.stat().st_size, 'sha256': digest(archive),
            'selected_files': len(records), 'metadata_objects': len(metadata), 'all_members_stream_verified': True,
            'complete_B_tree_metadata': True, 'complete_B_file_population': False}


def runtime_requirements(repo, workspace):
    records = []
    for component in ['cybersand_native', 'godot-rapier2d']:
        for platform in ['linux', 'windows']:
            filename = 'runtime-provenance.json' if component == 'cybersand_native' and platform == 'windows' \
                else f'runtime-provenance.{platform}.json'
            path = f'godot/addons/{component}/{filename}'
            raw = git(repo, 'show', BASE + ':' + path)
            provenance = json.loads(raw)
            records.append({'provenance_path': path, 'provenance_sha256': hashlib.sha256(raw).hexdigest(),
                **{key: provenance[key] for key in ['artifact', 'source_commit', 'source_tree', 'sha256', 'size',
                                                   'godot_sha256', 'godot_version'] if key in provenance}})
    return {'schema': 'cybersand.006c.runtime-recovery-requirements.v1', 'baseline': BASE,
        'git_lfs_raw_runtime_bytes_are_not_in_source_bundle': True,
        'native_source_commit': '5feaf97c9bde0525b360bbb3f25a978d75aaddc6',
        'rapier_source_commit': 'ec3755372b78ab6929c86492b8e2a9eeeb3cfe52',
        'native_source_tree_in_B': git(repo, 'rev-parse', BASE + ':native').decode().strip(),
        'native_source_tree_at_compiled_pin': git(repo, 'rev-parse', '5feaf97c9bde0525b360bbb3f25a978d75aaddc6:native').decode().strip(),
        'records': records,
        'linux_runtime_segment_recommended': [
            {'workspace_path': 'runtime/Godot_v4.7-stable_linux.x86_64.zip',
             'bytes': (workspace / 'runtime/Godot_v4.7-stable_linux.x86_64.zip').stat().st_size,
             'extracted_engine_sha256': 'f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75',
             'engine_source_hash': '5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88',
             'archive_byte_digest_and_extracted_binary_must_be_verified_by_final_archiver': True},
            *[{'workspace_path': 'cybersand/' + row['artifact'], 'bytes': row['size'], 'sha256': row['sha256']}
              for row in records if '.linux.' in row['artifact']]],
        'runtime_segment_built_by_this_source_builder': False,
        'note': 'Final archiver must include the exact Linux runtime segment or name a persistent byte-addressed provider. Code-only B snapshot retains LFS pointers and provenance, not executable replacements.'}


def build(args):
    workspace, repo, output = args.workspace.resolve(), args.repo.resolve(), args.output.resolve()
    assert re.fullmatch(r'[0-9a-f]{40}', args.final_head) and re.fullmatch(r'[0-9a-f]{40}', args.final_tree)
    assert git(repo, 'rev-parse', args.final_head + '^{tree}').decode().strip() == args.final_tree
    assert git(repo, 'rev-parse', BASE + '^{tree}').decode().strip() == BASE_TREE
    for path in ['native', 'godot/native_extension', 'godot/shaders', 'godot/scripts/simulation_worker.gd',
                 'godot/addons/cybersand_native/bin', 'godot/addons/godot-rapier2d/bin',
                 'godot/tests/test_megaflora_performance_app.gd',
                 'godot/tests/fixtures/megaflora_performance_rest_cut.json']:
        assert git(repo, 'rev-parse', BASE + ':' + path) == git(repo, 'rev-parse', args.final_head + ':' + path), path
    assert output.is_relative_to(workspace) and 'source-closure' in output.parts
    preview = {'baseline_prerequisite': BASE, 'baseline_tree': BASE_TREE, 'application_head': args.final_head,
               'application_tree': args.final_tree, 'final_selection': args.final_selection,
               'output': str(output), 'writes_application_worktrees': False, 'writes_remotes': False,
               'build_authorized_by_flag': args.build, 'compact_baseline': args.compact_baseline}
    if not args.build:
        return preview
    assert not output.exists() or not any(output.iterdir()), 'use a fresh immutable output directory'
    assert shutil.disk_usage(workspace).free >= args.minimum_free_mib * 1024 * 1024
    output.mkdir(parents=True, exist_ok=True)
    started = time.monotonic()
    source_inventory = inventory(workspace, repo)
    write_json(output / 'source-inventory.json', source_inventory)
    assert not source_inventory['required_commit_failures'] and not source_inventory['skipped_receipts']
    source_plan = plan(workspace, repo, source_inventory)
    write_json(output / 'source-plan.json', source_plan)
    assert not source_plan['unresolved'], f"{len(source_plan['unresolved'])} unresolved source digests; inspect source-plan.json"
    for archive in source_plan['preserved_archives']:
        assert archive['actual_bytes_match'] and digest(workspace / archive['archive']) == archive['sha256']
    payloads = {}
    for row in source_plan['source_records']:
        if row['resolution']['source_packet']:
            payloads[row['sha256']] = source_value(workspace, row)
    for row in source_plan['extra_source_payloads']:
        raw = (workspace / row['path']).read_bytes()
        assert len(raw) == row['bytes'] and hashlib.sha256(raw).hexdigest() == row['sha256']
        payloads[row['sha256']] = raw
    assert sum(len(raw) for raw in payloads.values()) <= 64 * 1024 * 1024
    payload_tree = make_tree(repo, [(sha, '100644', 'blob', hash_object(repo, raw)) for sha, raw in payloads.items()])
    assessment = git(repo, 'show', args.final_head + ':' + source_plan['required_assessment_path'])
    runtime = runtime_requirements(repo, workspace)
    assert runtime['native_source_tree_in_B'] == runtime['native_source_tree_at_compiled_pin']
    metadata_files = {'source-plan.json': encoded(source_plan), 'source-inventory.json': encoded(source_inventory),
                      'critical-path-assessment.md': assessment, 'runtime-requirements.json': encoded(runtime)}
    metadata_files.update({path.name: path.read_bytes() for path in Path(__file__).parent.glob('*.py')})
    metadata_files['README.md'] = (Path(__file__).parent / 'README.md').read_bytes()
    metadata_tree = make_tree(repo, [(name, '100644', 'blob', hash_object(repo, raw)) for name, raw in metadata_files.items()])
    packet_tree = make_tree(repo, [('metadata', '040000', 'tree', metadata_tree), ('payloads', '040000', 'tree', payload_tree)])
    environment = dict(clean_environment(), GIT_AUTHOR_NAME='006C Recovery Builder', GIT_AUTHOR_EMAIL='recovery@invalid',
        GIT_COMMITTER_NAME='006C Recovery Builder', GIT_COMMITTER_EMAIL='recovery@invalid',
        GIT_AUTHOR_DATE='2026-12-10T00:00:00+0000', GIT_COMMITTER_DATE='2026-12-10T00:00:00+0000')
    packet_commit = subprocess.check_output(['git', 'commit-tree', packet_tree, '-p', BASE], cwd=repo,
        env=environment, input=b'006C source-only recovery payloads; not an executed or selected application\n').decode().strip()
    references = {row['proposed_ref']: row['object'] for row in source_plan['commit_targets']}
    references['refs/006c-recovery/application/' + args.final_head] = args.final_head
    references['refs/006c-recovery/source-blobs/' + packet_commit] = packet_commit
    trees = {row['object']: row['tree'] for row in source_plan['commit_targets']}
    trees[args.final_head], trees[packet_commit] = args.final_tree, packet_tree
    identities = git(repo, 'rev-list', '--objects', '--no-object-names', '--missing=print',
                     *sorted(set(references.values())), '^' + BASE).decode().splitlines()
    assert not any(value.startswith('?') for value in identities)
    sizes = git(repo, 'cat-file', '--batch-check=%(objectname) %(objecttype) %(objectsize)',
                input_bytes=('\n'.join(identities) + '\n').encode()).decode().splitlines()
    object_bytes = sum(int(line.split()[2]) for line in sizes)
    assert object_bytes <= args.maximum_pack_input_mib * 1024 * 1024, 'explicit source-pack input budget exceeded'
    bundle = output / '006C-measured-source-B-prerequisite.bundle'
    header = '# v2 git bundle\n-' + BASE + ' exact published B prerequisite; not included\n'
    header += ''.join(identity + ' ' + name + '\n' for name, identity in sorted(references.items())) + '\n'
    with bundle.open('wb') as stream:
        stream.write(header.encode())
        stream.flush()
        # A self-contained(non-thin) pack permits isolated pack verification
        # without borrowing hidden measured objects from the working repository.
        subprocess.run(['git', 'pack-objects', '--stdout', '--revs', '--no-reuse-object', '--no-reuse-delta',
                        '--window=0', '--threads=1', '--compression=1'], cwd=repo, env=clean_environment(),
                       input=('\n'.join(sorted(set(references.values()))) + '\n^' + BASE + '\n').encode(),
                       stdout=stream, stderr=subprocess.PIPE, check=True)
    manifest = {'schema': 'cybersand.006c.source-bundle-manifest.v1', **preview,
        'baseline': BASE, 'references': references, 'commit_trees': trees,
        'source_packet_commit': packet_commit, 'source_packet_tree': packet_tree,
        'source_packet_is_an_application': False, 'source_packet_payloads': {sha: len(raw) for sha, raw in payloads.items()},
        'pack_input_objects': len(identities), 'pack_input_bytes': object_bytes,
        'bundle': {'file': bundle.name, 'bytes': bundle.stat().st_size, 'sha256': digest(bundle)},
        'source_inventory_sha256': digest(output / 'source-inventory.json'),
        'source_plan_sha256': digest(output / 'source-plan.json')}
    manifest['critical_path_assessment'] = {'path': source_plan['required_assessment_path'],
                                            'sha256': hashlib.sha256(assessment).hexdigest()}
    write_json(output / 'bundle-manifest.json', manifest)
    check = verify(repo, bundle, manifest, output)
    write_json(output / 'isolated-bundle-verification.json', check)
    standard = subprocess.run(['git', 'bundle', 'verify', str(bundle)], cwd=repo, env=clean_environment(),
                              capture_output=True, check=True)
    (output / 'git-bundle-verify.log').write_bytes(standard.stdout + standard.stderr)
    patch = output / 'B-to-application.patch'
    patch.write_bytes(git(repo, 'diff', '--binary', '--full-index', BASE, args.final_head))
    with tempfile.TemporaryDirectory(prefix='006c-patch-index-', dir=output) as temporary:
        patch_environment = dict(clean_environment(), GIT_INDEX_FILE=str(Path(temporary) / 'index'))
        for command in [['read-tree', BASE], ['apply', '--cached', '--binary', str(patch)]]:
            subprocess.run(['git', *command], cwd=repo, env=patch_environment, check=True, capture_output=True)
        actual = subprocess.check_output(['git', 'write-tree'], cwd=repo, env=patch_environment).decode().strip()
        assert actual == args.final_tree
    write_json(output / 'patch-verification.json', {'baseline': BASE, 'application': args.final_head,
        'expected_tree': args.final_tree, 'reconstructed_tree': actual, 'passed': True,
        'patch_bytes': patch.stat().st_size, 'patch_sha256': digest(patch)})
    if args.compact_baseline:
        write_json(output / 'compact-baseline-verification.json', compact_baseline(repo, output, source_plan, args.final_head))
        write_json(output / 'compact-baseline-path-verification.json', verify_snapshot(output / 'B-compact-source.tar.gz'))
    write_json(output / 'runtime-requirements.json', runtime)
    stable_receipts = validate_receipt_snapshot(workspace, source_inventory)
    write_json(output / 'receipt-snapshot-consistency.json', stable_receipts)
    assert stable_receipts['passed'], 'receipts changed during build; retain refusal and rebuild only after qualification reports settle'
    commands = ['start']
    for name, identity in sorted(references.items()):
        present = subprocess.run(['git', 'rev-parse', '--verify', '--quiet', name], cwd=repo,
                                 env=clean_environment(), capture_output=True)
        if present.returncode == 0:
            assert present.stdout.decode().strip() == identity, 'immutable recovery ref collision'
            commands.append('verify ' + name + ' ' + identity)
        else:
            assert present.returncode == 1
            commands.append('create ' + name + ' ' + identity)
    commands += ['prepare', 'commit']
    git(repo, 'update-ref', '--stdin', input_bytes=('\n'.join(commands) + '\n').encode())
    receipt = {'schema': 'cybersand.006c.recovery-build.v1', 'passed': True, 'seconds': time.monotonic() - started,
        'application_head': args.final_head, 'application_tree': args.final_tree, 'final_selection': args.final_selection,
        'source_packet_commit': packet_commit, 'source_digests_verified': source_plan['source_count'],
        'all_measured_ref_tips_preserved': True, 'prior_archives_unchanged': True,
        'parent_worktree_and_remote_untouched': True, 'local_ref_namespace': 'refs/006c-recovery/',
        'runtime_raw_segment_included': False, 'runtime_requirements_file': 'runtime-requirements.json',
        'files': [{'path': path.name, 'bytes': path.stat().st_size, 'sha256': digest(path)}
                  for path in sorted(output.iterdir()) if path.is_file()]}
    write_json(output / 'BUILD-VERIFIED.json', receipt)
    return receipt


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--workspace', type=Path, required=True)
    parser.add_argument('--repo', type=Path, required=True)
    parser.add_argument('--final-head', required=True, help='exact40-character application head; no floating ref')
    parser.add_argument('--final-tree', required=True, help='independently chosen exact40-character tree')
    parser.add_argument('--output', type=Path, required=True, help='fresh directory inside a source-closure path component')
    parser.add_argument('--build', action='store_true', help='perform deferred local recovery build after timed experiments end')
    parser.add_argument('--final-selection', action='store_true', help='otherwise this is explicitly an intermediate recovery pack')
    parser.add_argument('--compact-baseline', action='store_true')
    parser.add_argument('--minimum-free-mib', type=int, default=384)
    parser.add_argument('--maximum-pack-input-mib', type=int, default=256)
    args = parser.parse_args()
    print(json.dumps(build(args), indent=2))
