#!/usr/bin/env python3
"""Pin, verify and extract explicitly selected immutable evidence (offline).

Adapted from ULTIMA's fixed #774 custody helper. No archive import, automatic
fetch, checkout, deletion or acceptance claim occurs. A caller supplies the
expected source commit independently of the manifest when verifying/extracting.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import subprocess
import tempfile
from urllib.parse import quote

MAX_BLOB_BYTES = 64 * 1024 * 1024
MAX_TOTAL_BYTES = 128 * 1024 * 1024
MAX_ITEMS = 256
SCHEMA = 2


class EvidenceUnavailable(ValueError):
    """Required immutable bytes are unavailable; never substitute live files."""


class CustodyOutputError(OSError):
    """Publication failed and its staged bytes could not be retired."""
    def __init__(self, primary: BaseException, staged: Path, cleanup: OSError):
        super().__init__(f'Output not committed: {primary}; stage retained at {staged}; cleanup failed: {cleanup}')
        self.retained_stage = str(staged)
        self.primary_error = str(primary)


def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def unique_pairs(pairs):
    value = {}
    for key, item in pairs:
        if key in value:
            raise ValueError('Duplicate custody JSON key: ' + key)
        value[key] = item
    return value


def git(root: Path, *args: str) -> bytes:
    """The explicit flag also fails closed on older Git without offline support."""
    result = subprocess.run(
        ['git', '--no-lazy-fetch', '--literal-pathspecs', '-C', str(root), *args],
        env=os.environ | {'GIT_NO_LAZY_FETCH': '1'}, capture_output=True, timeout=60)
    if result.returncode:
        raise EvidenceUnavailable('Immutable Git object unavailable locally or Git lacks --no-lazy-fetch; '
                                  'prepare the exact object explicitly before retrying: ' +
                                  result.stderr.decode('utf-8', errors='replace').strip())
    return result.stdout


def full_commit(value: str) -> str:
    if not isinstance(value, str) or not re.fullmatch(r'[0-9a-f]{40}|[0-9a-f]{64}', value):
        raise ValueError('A full lowercase immutable commit ID is required; branches, tags and abbreviations are refused')
    return value


def repository_path(value: str) -> str:
    if (not isinstance(value, str) or not value or '\\' in value or '\0' in value
            or '\n' in value or ':' in value or value.startswith('-')):
        raise ValueError('Invalid explicit repository file path')
    path = PurePosixPath(value)
    if path.is_absolute() or str(path) != value or any(p in {'.', '..', '.git'} for p in path.parts):
        raise ValueError('Repository paths must be normalized relative file paths outside Git metadata')
    return value


def tree(root: Path, revision: str, path: str) -> list[dict]:
    """One literal file; directories and symlinks are not evidence payloads."""
    records = git(root, 'ls-tree', '-z', full_commit(revision), '--', repository_path(path)).split(b'\0')
    rows = []
    for record in records:
        if not record:
            continue
        metadata, found = record.split(b'\t', 1)
        mode, kind, blob = metadata.decode().split()
        if found.decode() != path or kind != 'blob' or mode not in {'100644', '100755'}:
            raise ValueError('Custody requires a regular file at the exact commit: ' + path)
        length = git(root, 'cat-file', '-s', blob).decode().strip()
        if not length.isdecimal():
            raise EvidenceUnavailable('Invalid or unavailable immutable blob: ' + blob)
        if int(length) > MAX_BLOB_BYTES:
            raise ValueError('Evidence exceeds the 64 MiB per-file bound; use its existing custody mechanism')
        rows.append({'path': path, 'git_blob': blob, 'bytes': int(length)})
    if len(rows) != 1:
        raise EvidenceUnavailable('Requested file is absent from the immutable source: ' + path)
    return rows


def read_blobs(root: Path, rows: list[dict]) -> dict[str, bytes]:
    blobs, lengths = {}, {}
    for row in rows:
        oid = row['git_blob']
        if oid in lengths:
            continue
        if not re.fullmatch(r'[0-9a-f]{40}|[0-9a-f]{64}', oid):
            raise ValueError('Invalid immutable blob ID')
        length = int(git(root, 'cat-file', '-s', oid).decode().strip())
        if length > MAX_BLOB_BYTES:
            raise ValueError('Evidence exceeds the 64 MiB per-file bound')
        lengths[oid] = length
    if sum(lengths[row['git_blob']] for row in rows) > MAX_TOTAL_BYTES:
        raise ValueError('Evidence exceeds the 128 MiB aggregate payload bound; select a smaller explicit packet')
    for oid, length in lengths.items():
        data = git(root, 'cat-file', 'blob', oid)
        algorithm = hashlib.sha1 if len(oid) == 40 else hashlib.sha256
        calculated = algorithm(b'blob ' + str(len(data)).encode() + b'\0' + data).hexdigest()
        if len(data) != length or calculated != oid:
            raise ValueError('Git blob byte identity mismatch: ' + oid)
        if data.startswith(b'version https://git-lfs.github.com/spec/v1\n'):
            raise EvidenceUnavailable('Git LFS pointer is present, but the evidence payload is not verified: ' + oid)
        blobs[oid] = data
    return blobs


def create(root: Path, commit: str, paths: list[str], repository='techrote/cybersand') -> dict:
    commit = full_commit(commit)
    if not re.fullmatch(r'[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+', repository):
        raise ValueError('Repository must be owner/name; remote accessibility is not inferred')
    if not paths or len(paths) > MAX_ITEMS or len(paths) != len(set(paths)):
        raise ValueError('Supply between 1 and 256 unique explicit file paths')
    if git(root, 'cat-file', '-t', commit).strip() != b'commit':
        raise ValueError('Expected identity is not a commit')
    source_tree = git(root, 'rev-parse', commit + '^{tree}').decode().strip()
    rows = [tree(root, commit, path)[0] for path in sorted(paths)]
    blobs = read_blobs(root, rows)
    for row in rows:
        row['sha256'] = sha(blobs[row['git_blob']])
        row['immutable_url'] = 'https://github.com/' + repository + '/blob/' + commit + '/' + quote(row['path'], safe='/')
    return {'schema': SCHEMA, 'authority': 'historical-non-authoritative',
            'scope': 'Local immutable byte custody only; no source truth, runtime result, owner acceptance or remote availability inferred.',
            'source_commit': commit, 'source_tree': source_tree, 'repository': repository,
            'items': rows, 'summary': {'files': len(rows), 'bytes': sum(r['bytes'] for r in rows)}}


def verify(root: Path, manifest: dict, *, expected_commit: str) -> dict:
    expected_commit = full_commit(expected_commit)
    if not isinstance(manifest, dict) or manifest.get('schema') != SCHEMA:
        raise ValueError('Unsupported custody manifest; historical v1 manifests remain immutable')
    if manifest.get('source_commit') != expected_commit:
        raise ValueError('Manifest source differs from independently supplied expected commit')
    rows = manifest.get('items')
    if not isinstance(rows, list) or not all(isinstance(r, dict) and isinstance(r.get('path'), str) for r in rows):
        raise ValueError('Invalid custody items')
    reconstructed = create(root, expected_commit, [r['path'] for r in rows], manifest.get('repository', ''))
    if manifest != reconstructed:
        raise ValueError('Custody manifest differs from independently reconstructed immutable source')
    return {'status': 'passed', 'source_commit': expected_commit, 'source_tree': reconstructed['source_tree'],
            'verified_files': len(rows), 'verified_bytes': reconstructed['summary']['bytes'],
            'remote_availability': 'not-checked', 'acceptance': 'not-inferred'}


def write_new(path: Path, data: bytes) -> dict:
    """Publish verified bytes exclusively; an old target can never be replaced."""
    if any(p.name == '.git' for p in (path.resolve(), *path.resolve().parents)):
        raise ValueError('Output must be outside Git metadata')
    staged = None
    try:
        with tempfile.NamedTemporaryFile(dir=path.parent, prefix='.' + path.name + '.', delete=False) as stream:
            staged = Path(stream.name)
            if stream.write(data) != len(data):
                raise OSError('Incomplete custody output write')
            stream.flush()
            os.fsync(stream.fileno())
        if staged.read_bytes() != data:
            raise OSError('Custody output readback differs from complete input bytes')
        # link is an atomic create-if-absent in the same directory/filesystem.
        # No unsafe replace or overwrite fallback is attempted if unsupported.
        os.link(staged, path)
    except BaseException as primary:
        if staged is not None:
            try:
                staged.unlink(missing_ok=True)
            except OSError as cleanup:
                raise CustodyOutputError(primary, staged, cleanup) from primary
        raise
    try:
        staged.unlink(missing_ok=True)
    except OSError as cleanup:
        # Publication already succeeded. Report the remaining stage without
        # falsely telling the caller that the output creation was refused.
        return {'committed': True, 'cleanup': 'retained-stage', 'retained_stage': str(staged),
                'warning': str(cleanup)}
    return {'committed': True, 'cleanup': 'retired'}


def extract(root: Path, manifest: dict, path: str, output: Path, *, expected_commit: str) -> dict:
    receipt = verify(root, manifest, expected_commit=expected_commit)
    row = next((r for r in manifest['items'] if r['path'] == repository_path(path)), None)
    if row is None:
        raise ValueError('Requested file is not in the verified manifest')
    data = read_blobs(root, [row])[row['git_blob']]
    if sha(data) != row['sha256'] or len(data) != row['bytes']:
        raise ValueError('Extraction byte identity mismatch')
    publication = write_new(output, data)
    return {**receipt, 'extracted': {'path': path, 'sha256': sha(data), 'bytes': len(data)},
            'output': publication}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=Path(__file__).resolve().parents[2])
    parser.add_argument('--manifest', type=Path, required=True)
    action = parser.add_mutually_exclusive_group(required=True)
    action.add_argument('--create', action='store_true')
    action.add_argument('--verify', action='store_true')
    action.add_argument('--extract', metavar='REPOSITORY_PATH')
    parser.add_argument('--commit', help='Full immutable source commit for --create')
    parser.add_argument('--expected-commit', help='Independent full source pin for --verify/--extract')
    parser.add_argument('--path', action='append', default=[], help='One exact file to include; repeat as needed')
    parser.add_argument('--repository', default='techrote/cybersand')
    parser.add_argument('--output', type=Path, help='New output file for --extract; never overwritten')
    args = parser.parse_args()
    try:
        if args.create:
            if not args.commit:
                parser.error('--create requires --commit and one or more --path')
            value = create(args.root.resolve(), args.commit, args.path, args.repository)
            publication = write_new(args.manifest, (json.dumps(value, indent=2) + '\n').encode())
            result = {'status': 'created', 'source_commit': args.commit, **value['summary'], 'output': publication}
        else:
            if not args.expected_commit:
                parser.error('--verify/--extract requires --expected-commit')
            value = json.loads(args.manifest.read_text(encoding='utf-8-sig'), object_pairs_hook=unique_pairs)
            if args.extract:
                if args.output is None:
                    parser.error('--extract requires --output NEW_FILE')
                result = extract(args.root.resolve(), value, args.extract, args.output, expected_commit=args.expected_commit)
            else:
                result = verify(args.root.resolve(), value, expected_commit=args.expected_commit)
    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as exc:
        result = {'status': 'unavailable' if isinstance(exc, EvidenceUnavailable) else 'refused',
                  'error': str(exc), 'verified': False}
        if isinstance(exc, CustodyOutputError):
            result.update(output_committed=False, retained_stage=exc.retained_stage, primary_error=exc.primary_error)
        print(json.dumps(result))
        return 2
    print(json.dumps(result, indent=2))
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
