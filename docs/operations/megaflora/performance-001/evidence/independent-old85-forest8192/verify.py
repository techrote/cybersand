#!/usr/bin/env python3
"""Verify the original downloaded artifacts and optionally extract one afresh."""
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import shutil
import stat
import zipfile
from archive_io import open_archive

ROOT = Path(__file__).resolve().parent


def digest(path):
    value = hashlib.sha256()
    with path.open('rb') as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b''):
            value.update(chunk)
    return value.hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--extract-artifact', type=int)
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    if bool(args.extract_artifact) != bool(args.output):
        parser.error('--extract-artifact and --output must be supplied together')
    if args.output and args.output.exists():
        parser.error('Extraction must use a fresh path')
    manifest = json.loads((ROOT / 'packet-manifest.json').read_text())
    for name, row in manifest.items():
        path = ROOT / name
        if path.parent != ROOT or not path.is_file() or path.stat().st_size != row['bytes'] or digest(path) != row['sha256']:
            raise ValueError('Retained packet file differs: ' + name)
    artifacts = json.loads((ROOT / 'artifacts.json').read_text())
    if args.extract_artifact and args.extract_artifact not in [a['id'] for a in artifacts]:
        parser.error('Artifact is not part of this source-specific packet')
    members_checked = 0
    for artifact in artifacts:
        archive = ROOT / artifact['file']
        receipt = json.loads((ROOT / (str(artifact['id']) + '-inventory.json')).read_text())
        if receipt['archive_sha256'] != artifact['sha256']:
            raise ValueError('Original archive identity differs')
        expected = {row['path']: row for row in receipt['members']}
        with open_archive(archive, artifact['sha256'], artifact['bytes']) as source, zipfile.ZipFile(source) as packed:
            seen = set()
            expanded = 0
            for item in packed.infolist():
                if item.is_dir():
                    continue
                name = item.filename
                parts = PurePosixPath(name)
                if parts.is_absolute() or any(p in ('..', '.') for p in parts.parts) or '\\' in name or ':' in name or name in seen or stat.S_ISLNK(item.external_attr >> 16):
                    raise ValueError('Unsafe or duplicate original member')
                seen.add(name)
                row = expected[name]
                digest_value = hashlib.sha256()
                length = 0
                with packed.open(item) as source:
                    for chunk in iter(lambda: source.read(1024 * 1024), b''):
                        length += len(chunk)
                        digest_value.update(chunk)
                if length != row['bytes'] or digest_value.hexdigest() != row['sha256']:
                    raise ValueError('Decoded original member differs: ' + name)
                expanded += length
                members_checked += 1
            if seen != set(expected) or expanded > 1024 ** 3:
                raise ValueError('Original archive membership or size differs')
            if artifact['id'] == args.extract_artifact:
                args.output.mkdir(parents=True)
                for name in sorted(expected):
                    target = args.output / name
                    target.parent.mkdir(parents=True, exist_ok=True)
                    with packed.open(name) as source, target.open('xb') as sink:
                        shutil.copyfileobj(source, sink)
                    if digest(target) != expected[name]['sha256']:
                        raise ValueError('Fresh extraction differs')
    print(f'PASS: {len(artifacts)} original artifacts; {members_checked} decoded original members; no native execution claim')


if __name__ == '__main__':
    main()
