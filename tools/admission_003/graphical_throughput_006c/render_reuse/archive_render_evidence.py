#!/usr/bin/env python3
"""Plan, package and stream-verify explicit 006C render evidence.

Planning only stats files. --build hashes and compresses them and requires a
coordinated CPU slot outside performance windows. Generated caches and display
authentication state are intentionally outside the artifact allowlist.
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
from pathlib import Path, PurePosixPath
import subprocess
import tarfile

BASE = 'cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f'


def digest(stream):
    state, size = hashlib.sha256(), 0
    while chunk := stream.read(1024 * 1024):
        state.update(chunk)
        size += len(chunk)
    return state.hexdigest(), size


def collect(evidence, repository):
    entries = {}

    def add(path, name):
        if not path.is_file() or path.is_symlink():
            raise ValueError('not an owned regular file: ' + str(path))
        if name in entries:
            raise ValueError('duplicate archive path: ' + name)
        entries[name] = path

    for run in sorted(evidence.iterdir()):
        if run.is_file() and run.suffix == '.json':
            add(run, 'evidence/' + run.name)
        elif run.is_dir() and run.name.startswith(('controls-', 'benchmark-', 'main-emission-')):
            for path in sorted(run.iterdir()):
                if path.is_file() and (path.name in ['process.log', 'process.json', 'display.log', 'Xorg.log']
                                      or path.suffix in ['.json', '.rgba', '.rg8']):
                    add(path, 'evidence/' + path.relative_to(evidence).as_posix())
            for subdir in ['frames', 'source']:
                if (run / subdir).exists():
                    for path in sorted((run / subdir).rglob('*')):
                        if path.is_file() and path.suffix in ['.image-data', '.gd', '.json']:
                            add(path, 'evidence/' + path.relative_to(evidence).as_posix())
        elif run.is_dir() and run.name in ['godot-timing-source', 'phase-quit-probe']:
            for path in sorted(run.rglob('*')):
                if path.is_file() and path.suffix in ['.cpp', '.h', '.gd', '.godot', '.json'] and '.godot' not in path.parts:
                    add(path, 'evidence/' + path.relative_to(evidence).as_posix())
    artifacts = repository / 'tools/admission_003/graphical_throughput_006c/render_reuse'
    for path in sorted(artifacts.iterdir()):
        if path.is_file() and path.suffix in ['.py', '.json', '.md', '.patch']:
            add(path, 'source/' + path.relative_to(repository).as_posix())
    for relative in ['godot/scripts/emission_presentation_reuse.gd',
                     'godot/tests/probe_graphical_006c_emission_reuse.gd',
                     'godot/tests/bench_graphical_006c_emission_reuse.gd',
                     'godot/tests/probe_main_emission_replay_006c.gd',
                     'godot/tests/test_megaflora_performance_app.gd',
                     'godot/tests/fixtures/megaflora_performance_rest_cut.json']:
        add(repository / relative, 'source/' + relative)
    return entries


def verify(archive, manifest):
    expected = {row['path']: row for row in manifest['files']}
    seen = set()
    process = subprocess.Popen(['zstd', '-q', '-d', '-c', str(archive)], stdout=subprocess.PIPE)
    with tarfile.open(fileobj=process.stdout, mode='r|') as tar:
        first = tar.next()
        if first is None or first.name != 'MANIFEST.json' or not first.isfile():
            raise ValueError('missing first manifest')
        if json.loads(tar.extractfile(first).read()) != manifest:
            raise ValueError('archive manifest differs')
        while (member := tar.next()) is not None:
            name = member.name
            path = PurePosixPath(name)
            if not member.isfile() or path.is_absolute() or '..' in path.parts or name in seen or name not in expected:
                raise ValueError('unsafe, duplicate or unregistered archive member: ' + name)
            actual_sha, size = digest(tar.extractfile(member))
            row = expected[name]
            if size != row['bytes'] or size != member.size or actual_sha != row['sha256']:
                raise ValueError('archive member differs: ' + name)
            seen.add(name)
    process.stdout.close()
    if process.wait() != 0 or seen != set(expected):
        raise ValueError('archive stream incomplete')
    return len(seen)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--evidence-root', type=Path, required=True)
    parser.add_argument('--repository', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--build', action='store_true')
    parser.add_argument('--verify-only', action='store_true')
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    archive = args.output / '006c-render-evidence.tar.zst'
    manifest_path = args.output / 'MANIFEST.json'
    if args.verify_only:
        manifest = json.loads(manifest_path.read_text())
        print(json.dumps({'verified_members': verify(archive, manifest)}))
        return
    entries = collect(args.evidence_root, args.repository)
    plan = {'schema': 'cybersand.006c.render-archive-plan.v1', 'files': len(entries),
            'uncompressed_bytes': sum(path.stat().st_size for path in entries.values()),
            'archive_paths': sorted(entries), 'scope': 'all retained failed/final render evidence and source overlays; parent donor bundle owns complete application recovery'}
    (args.output / 'archive-plan.json').write_text(json.dumps(plan, indent=2) + '\n')
    print(json.dumps({key: plan[key] for key in ['files', 'uncompressed_bytes', 'scope']}), flush=True)
    if not args.build:
        return
    bundle = args.output / '006c-render-source.bundle'
    subprocess.run(['git', 'bundle', 'create', str(bundle), 'HEAD', '^' + BASE], cwd=args.repository, check=True)
    entries['source/006c-render-source.bundle'] = bundle
    manifest = {'schema': 'cybersand.006c.render-evidence-manifest.v1', 'base': BASE,
                'render_tip': subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=args.repository, text=True).strip(),
                'scope': plan['scope'], 'files': []}
    for name, path in sorted(entries.items()):
        with path.open('rb') as stream:
            sha, size = digest(stream)
        manifest['files'].append({'path': name, 'bytes': size, 'sha256': sha})
    manifest_raw = (json.dumps(manifest, indent=2) + '\n').encode()
    manifest_path.write_bytes(manifest_raw)
    with archive.open('wb') as target:
        process = subprocess.Popen(['zstd', '-q', '-3', '-T1', '--long=27', '-c'], stdin=subprocess.PIPE, stdout=target)
        with tarfile.open(fileobj=process.stdin, mode='w|') as tar:
            header = tarfile.TarInfo('MANIFEST.json')
            header.size = len(manifest_raw)
            tar.addfile(header, io.BytesIO(manifest_raw))
            for row in manifest['files']:
                header = tarfile.TarInfo(row['path'])
                header.size = row['bytes']
                header.mode = 0o644
                with entries[row['path']].open('rb') as stream:
                    tar.addfile(header, stream)
        process.stdin.close()
        if process.wait() != 0:
            raise ValueError('compression failed')
    count = verify(archive, manifest)
    with archive.open('rb') as stream:
        archive_sha, archive_size = digest(stream)
    receipt = {'schema': 'cybersand.006c.render-archive-verification.v1', 'verified': True,
               'archive': archive.name, 'archive_bytes': archive_size, 'archive_sha256': archive_sha,
               'manifest_sha256': hashlib.sha256(manifest_raw).hexdigest(), 'verified_members': count,
               'verified_uncompressed_bytes': sum(row['bytes'] for row in manifest['files']),
               'method': 'independent sequential decompression; every member name, type, size and SHA-256 checked against external and embedded identical manifests'}
    (args.output / 'VERIFIED.json').write_text(json.dumps(receipt, indent=2) + '\n')
    print(json.dumps(receipt, indent=2))


if __name__ == '__main__':
    main()
