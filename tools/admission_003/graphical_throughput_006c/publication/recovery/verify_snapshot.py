#!/usr/bin/env python3
"""Bind every compact B source file to the exact B commit/tree without Git."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import re
import tarfile
from inventory_sources import BASE, BASE_TREE, digest
from verify_bundle import entries


def verify_snapshot(archive):
    if not __debug__:
        raise RuntimeError('Run recovery verification without Python optimization; assertions are required.')
    observed, tree_bytes = {}, {}
    commit = None
    manifest = None
    with tarfile.open(archive, 'r|gz') as tar:
        for member in tar:
            assert member.isfile() and member.name not in observed
            assert not Path(member.name).is_absolute() and '..' not in Path(member.name).parts
            stream = tar.extractfile(member)
            kind = 'commit' if member.name == 'metadata/B.commit' else \
                'tree' if member.name.startswith('metadata/trees/') else 'blob'
            sha256 = hashlib.sha256()
            git_hash = hashlib.sha1((kind + ' ' + str(member.size) + '\0').encode())
            keep = member.name == 'manifest.json' or member.name.startswith('metadata/')
            pieces = []
            size = 0
            while block := stream.read(1 << 20):
                sha256.update(block)
                git_hash.update(block)
                size += len(block)
                if keep:
                    pieces.append(block)
            assert size == member.size
            observed[member.name] = {'bytes': size, 'sha256': sha256.hexdigest(),
                                     'git_object': git_hash.hexdigest(), 'git_type': kind, 'mode': member.mode}
            if keep:
                raw = b''.join(pieces)
                if member.name == 'manifest.json':
                    manifest = json.loads(raw)
                elif member.name == 'metadata/B.commit':
                    commit = raw
                    assert git_hash.hexdigest() == BASE
                else:
                    identity = member.name.removeprefix('metadata/trees/')
                    assert re.fullmatch(r'[0-9a-f]{40}', identity) and git_hash.hexdigest() == identity
                    tree_bytes[identity] = raw
    assert manifest is not None and commit is not None
    assert manifest['baseline'] == BASE and manifest['tree'] == BASE_TREE
    assert next(line[5:].decode() for line in commit.splitlines() if line.startswith(b'tree ')) == BASE_TREE
    files, visited = {}, set()
    def descend(identity, prefix, stack):
        assert identity in tree_bytes and identity not in stack
        visited.add(identity)
        names = set()
        for mode, name, target in entries(tree_bytes[identity]):
            assert name not in names and name not in ['', '.', '..'] and '/' not in name
            names.add(name)
            path = prefix + name
            if mode in ['40000', '040000']:
                descend(target, path + '/', stack | {identity})
            else:
                assert path not in files
                files[path] = {'mode': mode, 'object': target}
    descend(BASE_TREE, '', set())
    assert visited == set(tree_bytes)
    expected = manifest['selected_source_files'] + manifest['tree_and_commit_metadata']
    assert {row['path'] for row in expected} | {'manifest.json'} == set(observed)
    selected = set()
    for row in expected:
        actual = observed[row['path']]
        for key in ['bytes', 'sha256', 'git_object', 'git_type']:
            assert actual[key] == row[key], (row['path'], key)
        if row['path'].startswith('project/'):
            assert row['path'] == 'project/' + row['git_path']
            assert files[row['git_path']] == {'mode': row['git_mode'], 'object': row['git_object']}
            assert actual['mode'] == int(row['git_mode'], 8) & 0o777
            selected.add(row['git_path'])
    assert sorted(set(files) - selected) == manifest['omitted_paths']
    return {'schema': 'cybersand.006c.compact-B-independent-path-verification.v1', 'passed': True,
        'archive': archive.name, 'bytes': archive.stat().st_size, 'sha256': digest(archive),
        'baseline_commit': BASE, 'baseline_tree': BASE_TREE, 'source_files': len(selected),
        'complete_tree_metadata_objects': len(tree_bytes), 'omitted_file_payloads': len(manifest['omitted_paths']),
        'all_source_paths_bound_to_B_tree': True, 'all_member_hashes_and_git_object_ids_verified': True,
        'no_git_repository_or_network_needed': True, 'complete_B_git_database': False}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--archive', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    result = verify_snapshot(args.archive)
    args.output.write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps(result, indent=2))
