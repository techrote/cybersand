#!/usr/bin/env python3
"""Resolve measured source digests to exact Git bytes or retained payloads."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import subprocess
from inventory_sources import BASE, BASE_TREE, RECEIPT_ROOTS, SKIP_PARTS, clean_environment, git, digest

SOURCE_SUFFIXES = {'.gd', '.uid', '.gdshader', '.gdshaderinc', '.gdextension', '.py', '.cpp', '.hpp',
                   '.h', '.inc', '.rs', '.tscn', '.svg', '.toml', '.yml', '.yaml', '.sh', '.patch', '.txt'}
ARCHIVES = [
    {'archive': 'publication-evidence/publication-recovery-0738eba11.tar.gz',
     'manifest': 'publication-evidence/manifest.json',
     'sha256': '61918695d6e97531294deb8802165e674dc0fb560bb52b10fe6d56e80152faf8',
     'bytes': 79216201, 'prefix': 'publication-evidence'},
    {'archive': 'render-archive/006c-render-evidence.tar.zst',
     'manifest': 'render-archive/MANIFEST.json', 'prefix': 'render-evidence',
     'verification': 'qualification-evidence/render-archive-independent-verification.json'},
    {'archive': 'publication-evidence/publication-body-addendum-1097ac85.tar.gz',
     'manifest': 'publication-evidence/body-bccb/manifest.json',
     'sha256': 'a67777595d0d16e9624f061ef996808d37cc82f2d44914bc6357188ef38cfbce',
     'bytes': 4968852, 'prefix': 'publication-evidence/body-bccb'},
]


class Cat:
    def __init__(self, repo, environment=None):
        self.process = subprocess.Popen(['git', 'cat-file', '--batch'], cwd=repo,
            env=environment if environment is not None else clean_environment(),
            stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE)

    def read(self, identity):
        self.process.stdin.write((identity + '\n').encode())
        self.process.stdin.flush()
        header = self.process.stdout.readline().decode().strip().split()
        if len(header) == 2 and header[1] == 'missing':
            return None
        if len(header) != 3:
            raise RuntimeError('unrecognized Git object read: ' + repr(header))
        size = int(header[2])
        raw = self.process.stdout.read(size)
        assert len(raw) == size and self.process.stdout.read(1) == b'\n'
        return header[0], header[1], raw

    def close(self):
        self.process.stdin.close()
        error = self.process.stderr.read()
        assert self.process.wait() == 0, error.decode()


def tree(repo, commit, paths=None):
    result = {}
    arguments = ['ls-tree', '-r', '-z', commit]
    if paths:
        arguments += ['--', *sorted(paths)]
    for row in git(repo, *arguments).split(b'\0'):
        if not row:
            continue
        metadata, path = row.split(b'\t', 1)
        mode, kind, identity = metadata.decode().split()
        result[path.decode()] = {'mode': mode, 'kind': kind, 'object': identity}
    return result


def hints(row):
    result = set()
    for occurrence in row['occurrences']:
        value = occurrence.get('key', '')
        if value.startswith('res://'):
            value = 'godot/' + value[6:]
        if value in {'.gitattributes', 'build_windows_msvc.bat'}:
            result.add(value)
        elif value.startswith(('godot/', 'native/', 'tools/', 'third_party/', '.github/', 'materials/', 'docs/', 'fixtures/', 'research/')):
            if '..' not in PurePosixPath(value).parts:
                result.add(value)
        elif '/' not in value and value.endswith(('.gd', '.gdshader', '.py')):
            result.update('godot/' + folder + '/' + value for folder in ['scripts', 'tests', 'shaders'])
    return result


def variants(raw):
    yield 'identity', raw
    if b'\0' not in raw:
        if b'\r' not in raw and b'\n' in raw:
            yield 'lf_to_crlf', raw.replace(b'\n', b'\r\n')
        if b'\r\n' in raw:
            yield 'crlf_to_lf', raw.replace(b'\r\n', b'\n')


def plan(workspace, repo, inventory):
    expected = {row['sha256']: row for row in inventory['source_sha256']}
    resolved = {}
    git_trees = {}
    read_blobs = set()
    cat = Cat(repo)
    try:
        targets = [row['object'] for row in inventory['commits'] if row['bundle_target']]
        commits = [BASE] + git(repo, 'rev-list', *targets, '^' + BASE).decode().splitlines()
        for commit in commits:
            wanted_paths = set().union(*(hints(row) for sha, row in expected.items() if sha not in resolved))
            if len(resolved) == len(expected):
                break
            if commit != BASE:
                wanted_paths.update(['tools/admission_003/graphical_throughput_006c',
                    'godot/scripts/emission_presentation_reuse.gd',
                    'godot/tests/probe_graphical_fixed_steps_006c.gd'])
            entries = tree(repo, commit, wanted_paths if commit != BASE else None)
            if commit == BASE:
                git_trees[commit] = entries
            else:
                wanted_paths.update(path for path in entries
                    if path.startswith('tools/admission_003/graphical_throughput_006c/')
                    and Path(path).suffix in SOURCE_SUFFIXES)
            if commit == BASE:
                wanted_paths.update(path for path in entries if path.endswith(('.gdshader', '.gdshaderinc')))
                # Original numerical receipts seal their reader bytes without
                # repeating the repository path. Search the bounded original
                # CI reader directory rather than mistaking those seals for
                # unavailable source or weakening full-byte identity.
                wanted_paths.update(path for path in entries if path.startswith('tools/ci/') and path.endswith('.py'))
            for path in sorted(wanted_paths & entries.keys()):
                item = entries[path]
                if item['kind'] != 'blob' or item['object'] in read_blobs:
                    continue
                read_blobs.add(item['object'])
                got = cat.read(item['object'])
                if got is None:
                    continue
                identity, kind, raw = got
                assert kind == 'blob'
                if raw.startswith(b'version https://git-lfs.github.com/spec/v1\n'):
                    fields = dict(line.split(' ', 1) for line in raw.decode().splitlines())
                    oid = fields['oid'].removeprefix('sha256:')
                    if oid in expected:
                        resolved.setdefault(oid, {'kind': 'git_lfs_runtime_or_asset', 'commit': commit,
                            'path': path, 'pointer_blob': identity, 'bytes': int(fields['size']),
                            'source_packet': False, 'raw_bytes_are_not_inside_git_bundle': True})
                for transform, value in variants(raw):
                    sha = hashlib.sha256(value).hexdigest()
                    if sha in expected:
                        resolved.setdefault(sha, {'kind': 'git_blob', 'commit': commit, 'path': path,
                            'blob': identity, 'checkout_transform': transform, 'bytes': len(value),
                            'source_packet': False, 'exact_reconstructed_sha256_verified': True})
    finally:
        cat.close()

    archives = []
    archive_members = {}
    for specification in ARCHIVES:
        specification = specification.copy()
        if 'verification' in specification:
            verification = json.loads((workspace / specification['verification']).read_text())
            specification['sha256'] = verification['archive_sha256']
            specification['bytes'] = verification['archive_bytes']
        manifest_path = workspace / specification['manifest']
        specification['manifest_sha256'] = digest(manifest_path)
        specification['actual_bytes_match'] = (workspace / specification['archive']).stat().st_size == specification['bytes']
        specification['archive_bytes_rehash_deferred_until_build'] = True
        archives.append(specification)
        for row in json.loads(manifest_path.read_text())['files']:
            archive_members.setdefault(row['sha256'], []).append({'archive': specification['archive'],
                'member': row['path'], 'bytes': row['bytes']})
    # Hash only small retained source files, never raw frames, native cells,
    # shader caches, authentication files, or large runtime binaries.
    candidates = set()
    for row in inventory['extra_source_payloads']:
        if row['sha256'] in expected and row['sha256'] not in resolved:
            path = workspace / row['path']
            assert path.stat().st_size == row['bytes'] and digest(path) == row['sha256']
            candidates.add(path)
    for root_name in RECEIPT_ROOTS:
        for path in (workspace / root_name).rglob('*'):
            if not path.is_file() or SKIP_PARTS.intersection(path.parts):
                continue
            if path.suffix in SOURCE_SUFFIXES and path.stat().st_size <= 8 * 1024 * 1024:
                candidates.add(path)
    for worktree in inventory['worktrees']:
        root = Path(worktree['path'])
        for sha, row in expected.items():
            if sha not in resolved:
                for path in hints(row):
                    candidate = root / path
                    if candidate.is_file() and candidate.stat().st_size <= 8 * 1024 * 1024:
                        candidates.add(candidate)
    for path in sorted(candidates):
        raw = path.read_bytes()
        for transform, value in variants(raw):
            sha = hashlib.sha256(value).hexdigest()
            if sha in expected and sha not in resolved:
                resolved[sha] = {'kind': 'retained_source_file',
                    'path': path.relative_to(workspace).as_posix(), 'checkout_transform': transform,
                    'provider_sha256': hashlib.sha256(raw).hexdigest(), 'bytes': len(value),
                    'source_packet': True, 'exact_reconstructed_sha256_verified': True}
    for sha in expected:
        if sha not in resolved and sha in archive_members:
            resolved[sha] = {'kind': 'verified_archive_member', 'providers': archive_members[sha],
                            'bytes': archive_members[sha][0]['bytes'], 'source_packet': True,
                            'extraction_deferred_until_build': True}

    # A compact B source snapshot is not the complete1.5GB historical repository.
    # Keep every selected path exact, and list omitted paths rather than calling
    # the snapshot a reconstruction of the full Git tree.
    baseline = git_trees[BASE]
    used_baseline_reference_sources = {value['path'] for value in resolved.values()
                         if value.get('commit') == BASE and value.get('path', '').startswith(('docs/', 'research/'))}
    snapshot = [path for path in baseline if not path.startswith(('docs/', 'research/')) or path in used_baseline_reference_sources]
    result = {'schema': 'cybersand.006c.recovery-source-plan.v1', 'baseline': BASE, 'baseline_tree': BASE_TREE,
        'mode': 'read-only plan; bundle, snapshot, source packet, refs and runtime archive have NOT been built',
        'source_count': len(expected), 'resolved_count': len(resolved),
        'source_records': [{'sha256': sha, 'resolution': resolved.get(sha),
                            'occurrences': expected[sha]['occurrences']} for sha in sorted(expected)],
        'unresolved': [{'sha256': sha, 'occurrences': expected[sha]['occurrences']}
                       for sha in sorted(expected) if sha not in resolved],
        'preserved_archives': archives,
        'baseline_snapshot': {'selected_paths': snapshot, 'selected_file_count': len(snapshot),
            'omitted_prefixes_except_measured_source_inputs': ['docs/', 'research/'],
            'included_measured_docs': sorted(path for path in used_baseline_reference_sources if path.startswith('docs/')),
            'included_measured_reference_sources': sorted(used_baseline_reference_sources), 'complete_git_tree_reconstruction': False,
            'note': 'Exact source/application snapshot plus commit metadata; full B remains an explicit Git bundle prerequisite.'},
        'commit_targets': [{key: row[key] for key in ['object', 'tree', 'parents', 'proposed_ref', 'role']}
                           for row in inventory['commits'] if row['bundle_target']],
        'extra_source_payloads': inventory['extra_source_payloads'],
        'derived_native_state_sha256': inventory['derived_native_state_sha256'],
        'authenticated_source_input_payloads': inventory['authenticated_source_input_payloads'],
        'source_input_reference_declarations': inventory['source_input_reference_declarations'],
        'source_input_role_boundary': inventory['source_input_role_boundary'],
        'unrecorded_outer_controller': 'Parent whole-original B/C/C/B outer controller was inline and not archived. Do not invent executed code. Its supplemental CPU/RSS is unqualified; use source-pinned run_originals.py case sampler.',
        'required_assessment_path': 'tools/admission_003/graphical_throughput_006c/parent/CRITICAL-PATH-ASSESSMENT.md',
        'notes': ['LF/CRLF variants are accepted only when their complete reconstructed bytes match the measured SHA256 exactly.',
                  'Recovery source-only payloads are not integrated application commits.',
                  'Final selected commit/tree is a mandatory separate builder argument after qualification.',
                  'All three prior independently verified archives remain byte-for-byte unchanged.']}
    return result


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--workspace', type=Path, required=True)
    parser.add_argument('--repo', type=Path, required=True)
    parser.add_argument('--inventory', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    result = plan(args.workspace.resolve(), args.repo.resolve(), json.loads(args.inventory.read_text()))
    args.output.write_text(json.dumps(result, indent=2) + '\n')
    kinds = {}
    for row in result['source_records']:
        kind = (row['resolution'] or {}).get('kind', 'unresolved')
        kinds[kind] = kinds.get(kind, 0) + 1
    print(json.dumps({'source_count': result['source_count'], 'resolved_count': result['resolved_count'],
                      'by_kind': kinds, 'commit_targets': len(result['commit_targets']),
                      'baseline_snapshot_files': result['baseline_snapshot']['selected_file_count'],
                      'unresolved': [{'sha256': row['sha256'],
                         'keys': sorted({value.get('key', '') for value in row['occurrences']}),
                         'first_receipt': row['occurrences'][0]['receipts'][0]}
                         for row in result['unresolved']]}, indent=2))
