#!/usr/bin/env python3
"""Verify a non-thin006C bundle in isolation, allowing only explicit B objects."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import tempfile
from inventory_sources import BASE, BASE_TREE, clean_environment, digest, git
from plan_sources import Cat


def entries(raw):
    offset = 0
    while offset < len(raw):
        space = raw.index(b' ', offset)
        nul = raw.index(b'\0', space)
        mode, name = raw[offset:space].decode(), raw[space + 1:nul].decode()
        identity = raw[nul + 1:nul + 21].hex()
        assert len(identity) == 40
        yield mode, name, identity
        offset = nul + 21
    assert offset == len(raw)


def verify(repo, bundle, manifest, temporary_parent):
    if not __debug__:
        raise RuntimeError('Run recovery verification without Python optimization; assertions are required.')
    assert manifest['schema'] == 'cybersand.006c.source-bundle-manifest.v1'
    assert manifest['baseline'] == BASE and manifest['baseline_tree'] == BASE_TREE
    assert manifest['baseline_prerequisite'] == BASE
    assert bundle.stat().st_size == manifest['bundle']['bytes']
    assert digest(bundle) == manifest['bundle']['sha256']
    assert git(repo, 'rev-parse', BASE + '^{tree}').decode().strip() == BASE_TREE
    allowed = set(git(repo, 'rev-list', '--objects', '--no-object-names', '--missing=print', BASE).decode().splitlines())
    assert not any(value.startswith('?') for value in allowed), 'explicit B prerequisite is incomplete locally'
    expected_heads = manifest['references']
    assert expected_heads and all(name.startswith('refs/006c-recovery/')
        and re.fullmatch(r'[0-9a-f]{40}', identity) for name, identity in expected_heads.items())
    assert expected_heads['refs/006c-recovery/application/' + manifest['application_head']] == manifest['application_head']
    assert expected_heads['refs/006c-recovery/source-blobs/' + manifest['source_packet_commit']] == manifest['source_packet_commit']
    assert manifest['commit_trees'][manifest['application_head']] == manifest['application_tree']
    assert manifest['commit_trees'][manifest['source_packet_commit']] == manifest['source_packet_tree']
    with bundle.open('rb') as stream:
        assert stream.readline() == b'# v2 git bundle\n'
        prerequisites, heads = [], {}
        while line := stream.readline():
            if line == b'\n':
                break
            text = line.decode().rstrip('\n')
            if text.startswith('-'):
                prerequisites.append(text[1:].split(' ', 1)[0])
            else:
                identity, name = text.split(' ', 1)
                assert name not in heads, 'duplicate declared ref in bundle header'
                heads[name] = identity
        assert prerequisites == [BASE] and heads == expected_heads
        pack_offset = stream.tell()
        assert stream.read(4) == b'PACK'
    with tempfile.TemporaryDirectory(prefix='006c-isolated-bundle-', dir=temporary_parent) as temporary:
        isolated = Path(temporary) / 'verify.git'
        subprocess.run(['git', 'init', '--bare', '--template=', str(isolated)], env=clean_environment(),
                       check=True, capture_output=True)
        # No alternate database is installed. A hidden local measured commit
        # cannot rescue an incomplete bundle during this verification.
        process = subprocess.Popen(['git', 'index-pack', '--stdin'], cwd=isolated, env=clean_environment(),
                                   stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        try:
            with bundle.open('rb') as stream:
                stream.seek(pack_offset)
                while block := stream.read(1 << 20):
                    process.stdin.write(block)
            process.stdin.close()
        except BrokenPipeError:
            # A corrupt pack can make index-pack reject before the writer has
            # sent the remaining bytes. Reap that process and preserve its
            # diagnostic instead of leaving a failed verifier child behind.
            try:
                process.stdin.close()
            except BrokenPipeError:
                pass
        process.stdin = None
        output, error = process.communicate(timeout=60)
        assert process.returncode == 0, error.decode()
        indexes = list((isolated / 'objects/pack').glob('*.idx'))
        assert len(indexes) == 1 and not (isolated / 'objects/info/alternates').exists()
        listing = subprocess.check_output(['git', 'verify-pack', '-v', str(indexes[0])],
                                          cwd=isolated, env=clean_environment()).decode()
        packed = {pieces[0]: pieces[1] for line in listing.splitlines()
                  if (pieces := line.split()) and re.fullmatch(r'[0-9a-f]{40}', pieces[0])}
        base_cat, pack_cat = Cat(repo, clean_environment()), Cat(isolated, clean_environment())
        cache = {}
        def get(identity):
            if identity not in cache:
                if identity in packed:
                    value = pack_cat.read(identity)
                else:
                    assert identity in allowed, 'unqualified external object ' + identity
                    value = base_cat.read(identity)
                assert value is not None
                cache[identity] = value
            return cache[identity]
        def path_blob(commit, path):
            _, kind, raw = get(commit)
            assert kind == 'commit'
            tree_id = next(line[5:].decode() for line in raw.split(b'\n') if line.startswith(b'tree '))
            components = path.split('/')
            assert components and all(value not in ['', '.', '..'] for value in components)
            for position, component in enumerate(components):
                _, kind, raw = get(tree_id)
                assert kind == 'tree'
                found = [(mode, identity) for mode, name, identity in entries(raw) if name == component]
                assert len(found) == 1, (commit, path)
                mode, tree_id = found[0]
                if position + 1 < len(components):
                    assert mode in ['40000', '040000']
            identity, kind, raw = get(tree_id)
            assert kind == 'blob'
            return identity, raw
        try:
            edges = 0
            for identity, kind in packed.items():
                _, actual_kind, raw = get(identity)
                assert actual_kind == kind
                references = []
                if kind == 'commit':
                    references = [line.split(b' ', 1)[1].decode() for line in raw.split(b'\n\n', 1)[0].splitlines()
                                  if line.startswith((b'tree ', b'parent '))]
                elif kind == 'tree':
                    references = [target for _, _, target in entries(raw)]
                elif kind != 'blob':
                    raise AssertionError('unexpected packed object type ' + kind)
                for target in references:
                    assert target in packed or target in allowed, 'incomplete measured graph ' + target
                    edges += 1
            for name, identity in heads.items():
                assert identity in packed and packed[identity] == 'commit', 'missing exact ref tip ' + name
                raw = get(identity)[2]
                actual_tree = next(line[5:].decode() for line in raw.splitlines() if line.startswith(b'tree '))
                assert actual_tree == manifest['commit_trees'][identity], (name, actual_tree)
            packet = manifest['source_packet_commit']
            _, source_plan_bytes = path_blob(packet, 'metadata/source-plan.json')
            assert hashlib.sha256(source_plan_bytes).hexdigest() == manifest['source_plan_sha256']
            _, source_inventory_bytes = path_blob(packet, 'metadata/source-inventory.json')
            assert hashlib.sha256(source_inventory_bytes).hexdigest() == manifest['source_inventory_sha256']
            source_inventory = json.loads(source_inventory_bytes)
            assert not source_inventory['required_commit_failures'] and not source_inventory['skipped_receipts']
            source_plan = json.loads(source_plan_bytes)
            assert source_plan['source_count'] == len(source_plan['source_records']) and not source_plan['unresolved']
            assert {row['sha256'] for row in source_plan['source_records']} == \
                {row['sha256'] for row in source_inventory['source_sha256']}
            for row in source_plan['commit_targets']:
                assert heads[row['proposed_ref']] == row['object']
                assert manifest['commit_trees'][row['object']] == row['tree']
            _, assessment = path_blob(packet, 'metadata/critical-path-assessment.md')
            assert hashlib.sha256(assessment).hexdigest() == manifest['critical_path_assessment']['sha256']
            source_count = 0
            resolution_counts = {}
            for row in source_plan['source_records']:
                resolution = row['resolution']
                assert resolution, row['sha256']
                resolution_counts[resolution['kind']] = resolution_counts.get(resolution['kind'], 0) + 1
                if resolution['kind'] == 'git_lfs_runtime_or_asset':
                    identity, raw = path_blob(resolution['commit'], resolution['path'])
                    fields = dict(line.split(' ', 1) for line in raw.decode().splitlines())
                    assert identity == resolution['pointer_blob'] and fields['oid'] == 'sha256:' + row['sha256']
                    assert int(fields['size']) == resolution['bytes']
                else:
                    if resolution['kind'] == 'git_blob':
                        identity, raw = path_blob(resolution['commit'], resolution['path'])
                        assert identity == resolution['blob']
                        if resolution['checkout_transform'] == 'lf_to_crlf':
                            assert b'\r' not in raw
                            raw = raw.replace(b'\n', b'\r\n')
                        elif resolution['checkout_transform'] == 'crlf_to_lf':
                            raw = raw.replace(b'\r\n', b'\n')
                        else:
                            assert resolution['checkout_transform'] == 'identity'
                    else:
                        _, raw = path_blob(packet, 'payloads/' + row['sha256'])
                    assert len(raw) == resolution['bytes'] and hashlib.sha256(raw).hexdigest() == row['sha256']
                source_count += 1
            for sha, size in manifest['source_packet_payloads'].items():
                _, raw = path_blob(packet, 'payloads/' + sha)
                assert len(raw) == size and hashlib.sha256(raw).hexdigest() == sha
        finally:
            base_cat.close()
            pack_cat.close()
    return {'schema': 'cybersand.006c.isolated-bundle-verification.v1', 'passed': True,
            'bundle': bundle.name, 'explicit_prerequisite': BASE, 'baseline_tree': BASE_TREE,
            'references': len(heads), 'packed_objects': len(packed), 'verified_graph_edges': edges,
            'verified_source_digests': source_count, 'verified_source_packet_payloads': len(manifest['source_packet_payloads']),
            'verified_source_resolution_counts': resolution_counts,
            'LFS_pointer_bindings_do_not_include_raw_runtime_bytes': True,
            'bundle_size_and_sha256_match_manifest': True,
            'embedded_inventory_plan_and_assessment_hashes_match_manifest': True,
            'isolated_pack_loaded_without_alternates': True,
            'only_external_object_allowlist': 'objects reachable from the exact declared B prerequisite',
            'baseline_history_or_capture_bytes_not_claimed_as_bundled': True}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--repo', type=Path, required=True)
    parser.add_argument('--bundle', type=Path, required=True)
    parser.add_argument('--manifest', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    result = verify(args.repo, args.bundle, json.loads(args.manifest.read_text()), args.output.parent)
    args.output.write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps(result, indent=2))
