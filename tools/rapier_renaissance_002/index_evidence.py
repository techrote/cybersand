#!/usr/bin/env python3
"""Inventory committed RR002 artifacts without converting derived records into raw evidence."""
from __future__ import annotations
import argparse
import collections
import gzip
import hashlib
import json
import subprocess
from pathlib import Path


def git(*args: str) -> bytes:
    return subprocess.check_output(['git', *args])


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', default='HEAD')
    parser.add_argument('--out', type=Path, default=Path('docs/research/rapier-renaissance-002/evidence/archive-manifest.json'))
    args = parser.parse_args()
    source = git('rev-parse', args.source).decode().strip()
    roots = ['docs/research/rapier-renaissance-002', 'tools/rapier_renaissance_002',
             '.github/workflows/rapier-renaissance-002.yml']
    entries = git('ls-tree', '-r', '-z', source, '--', *roots).split(b'\0')
    files = []
    for entry in entries:
        if not entry:
            continue
        metadata, raw_path = entry.split(b'\t', 1)
        mode, kind, oid = metadata.decode().split()
        path = raw_path.decode()
        if path == args.out.as_posix():
            continue
        raw = git('cat-file', 'blob', oid)
        workstream = next((name for name in ('structural', 'hydromechanics', 'computational')
                           if '/' + name + '/' in path), 'principal-application')
        record = {'path': path, 'workstream': workstream, 'git_blob': oid,
                  'git_mode': mode, 'bytes': len(raw), 'sha256': hashlib.sha256(raw).hexdigest()}
        if path.endswith('.gz'):
            original = gzip.decompress(raw)
            record.update({'storage': 'lossless-gzip', 'original_bytes': len(original),
                           'original_sha256': hashlib.sha256(original).hexdigest()})
        elif path.endswith('.zip'):
            record['storage'] = 'zip-container; use its retained capsule/package manifest for internal identities'
        else:
            record['storage'] = 'original Git blob bytes'
        files.append(record)
    summary = collections.defaultdict(lambda: {'files': 0, 'stored_bytes': 0})
    for record in files:
        summary[record['workstream']]['files'] += 1
        summary[record['workstream']]['stored_bytes'] += record['bytes']
    report = {'schema': 'rr002-committed-archive-manifest-v1',
              'covered_source_commit': source,
              'covered_source_tree': git('rev-parse', source + '^{tree}').decode().strip(),
              'roots': roots, 'excluded_self': args.out.as_posix(),
              'interpretation': 'Byte inventory, not a claim that every file is an independent experiment, a passed result or accepted production evidence. Read the source-bound dossier and per-run metadata.',
              'summary': dict(summary), 'files': files}
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(report, indent=2) + '\n')
    print(json.dumps({'covered_source': source, 'files': len(files), 'summary': summary}))
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
