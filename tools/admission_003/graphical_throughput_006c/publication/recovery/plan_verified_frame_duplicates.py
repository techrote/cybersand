#!/usr/bin/env python3
"""Identify exact archived .rgba duplicates for parent review; never deletes."""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import tarfile
from verify_runtime_segment import digest

ARCHIVES = [
    {'root': 'publication-evidence', 'population': 'publication-evidence/source-bccb',
     'archive': 'publication-evidence/publication-recovery-0738eba11.tar.gz',
     'manifest': 'publication-evidence/manifest.json',
     'archive_sha256': '61918695d6e97531294deb8802165e674dc0fb560bb52b10fe6d56e80152faf8',
     'library_id': 'libfile_78fecdeef3308191a102e8dad3b5909c',
     'persistence_receipt': 'evidence/lane-archives-library-receipt.json'},
    {'root': 'publication-evidence/body-bccb', 'population': 'publication-evidence/body-bccb',
     'archive': 'publication-evidence/publication-body-addendum-1097ac85.tar.gz',
     'manifest': 'publication-evidence/body-bccb/manifest.json',
     'archive_sha256': 'a67777595d0d16e9624f061ef996808d37cc82f2d44914bc6357188ef38cfbce',
     'library_id': 'libfile_60119302047c8191a67c4cc027b80bb7',
     'persistence_receipt': 'evidence/body-archive-library-receipt.json'},
]


def run(workspace, output):
    selected, protected, sources = [], [], []
    for specification in ARCHIVES:
        archive, population = workspace / specification['archive'], workspace / specification['population']
        assert digest(archive) == specification['archive_sha256']
        assert os.getxattr(archive, 'user.library-file-id').decode() == specification['library_id']
        persistence = workspace / specification['persistence_receipt']
        assert specification['library_id'] in persistence.read_text()
        manifest_path = workspace / specification['manifest']
        raw_manifest = manifest_path.read_bytes()
        expected = {row['path']: row for row in json.loads(raw_manifest)['files']}
        targets = {}
        for path in sorted(population.rglob('*')):
            if not path.is_file():
                continue
            assert not path.is_symlink()
            state = path.stat()
            relative = path.relative_to(workspace).as_posix()
            if path.suffix == '.rgba':
                member = path.relative_to(workspace / specification['root']).as_posix()
                record = expected[member]
                assert state.st_size == record['bytes'] and digest(path) == record['sha256']
                targets[member] = {'path': relative, 'archive': specification['archive'],
                    'archive_member': member, 'bytes': record['bytes'], 'sha256': record['sha256'],
                    'inode': state.st_ino, 'mtime_ns': state.st_mtime_ns, 'link_count': state.st_nlink}
            else:
                protected.append({'path': relative, 'bytes': state.st_size, 'inode': state.st_ino,
                                  'mtime_ns': state.st_mtime_ns})
        seen, matched = set(), set()
        with tarfile.open(archive, 'r|gz') as tar:
            for member in tar:
                assert member.isfile() and member.name not in seen
                assert not Path(member.name).is_absolute() and '..' not in Path(member.name).parts
                seen.add(member.name)
                if member.name.lower() == 'manifest.json':
                    assert json.loads(tar.extractfile(member).read()) == json.loads(raw_manifest)
                else:
                    assert member.name in expected and member.size == expected[member.name]['bytes']
                if member.name in targets:
                    h, size = hashlib.sha256(), 0
                    with tar.extractfile(member) as stream:
                        while block := stream.read(1 << 20):
                            h.update(block)
                            size += len(block)
                    assert size == targets[member.name]['bytes'] and h.hexdigest() == targets[member.name]['sha256']
                    matched.add(member.name)
        assert matched == set(targets)
        assert set(expected) == seen - {name for name in seen if name.lower() == 'manifest.json'}
        for target in targets.values():
            path = workspace / target['path']
            state = path.stat()
            assert state.st_ino == target['inode'] and state.st_mtime_ns == target['mtime_ns']
        selected.extend(targets.values())
        sources.append({**specification, 'archive_bytes': archive.stat().st_size,
            'manifest_sha256': digest(manifest_path), 'persistence_receipt_sha256': digest(persistence),
            'fresh_archive_and_selected_member_hashes_match': True,
            'archive_library_id_matches_existing_success_receipt_and_file_metadata': True,
            'fresh_remote_library_lookup_performed': False, 'selected_files': len(targets)})
    result = {'schema': 'cybersand.006c.verified-frame-duplicate-plan.v1',
        'state': 'VERIFIED_DUPLICATES_NO_DELETION', 'read_only': True, 'deleted_files': [],
        'source_sha256': digest(Path(__file__)), 'selected_files': len(selected),
        'selected_bytes': sum(row['bytes'] for row in selected), 'targets': selected,
        'protected_non_rgba_files': protected, 'archive_sources': sources,
        'scope': 'Only remaining loose source-bccb/body-bccb .rgba presentation frames. Native/current/previous material bytes, geometry, source files, JSON, logs, all whole-original/phase evidence and sealed archives are excluded from any proposed removal.',
        'next_step': 'Parent decides whether disk pressure requires removal. Recheck archive seals and target identity immediately before any authorized unlink; record exact completion. This script cannot delete files.'}
    output.write_text(json.dumps(result, indent=2) + '\n')
    return result


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--workspace', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    result = run(args.workspace.resolve(), args.output.resolve())
    print(json.dumps({key: value for key, value in result.items() if key not in ['targets', 'protected_non_rgba_files', 'archive_sources']}, indent=2))
