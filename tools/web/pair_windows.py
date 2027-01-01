#!/usr/bin/env python3
"""Join two verified CyberSand Web profile archives into one offline Windows evaluator."""
from __future__ import annotations

import argparse
import hashlib
from pathlib import Path
import re
import shutil
import sys
import tempfile
import zipfile

if not __package__:
    sys.path.insert(0, str(Path(__file__).resolve().parents[2]))

from tools import package_web as package

TEMPLATES = Path(__file__).with_name('windows_pair')
ROOT = 'CyberSand-Web'
PROFILES = ('compat', 'threaded')


def _verified_inputs(directory: Path, staging: Path, commit: str) -> dict:
    # Verify a private snapshot so the bytes we read cannot be replaced by
    # another build between verification and assembly.
    profiles = {}
    for profile in PROFILES:
        archive = staging / f'CyberSand-Web-{profile}.zip'
        for path in (archive, *package._sidecars(archive)):
            shutil.copyfile(directory / path.name, path)
        receipt = package.verify_package(archive)
        identity = receipt['build_info']
        if receipt['profile'] != profile:
            raise ValueError(f'Wrong profile in {archive.name}')
        if identity['source_commit'] != commit or identity.get('has_local_changes') is not False:
            raise ValueError(f'Expected a clean build of {commit} for {profile}')
        tree = identity.get('source_tree')
        if not isinstance(tree, str) or not re.fullmatch('[0-9a-f]{40}', tree):
            raise ValueError(f'Missing or invalid source tree for {profile}')
        profiles[profile] = receipt
    if len({r['build_info']['source_tree'] for r in profiles.values()}) != 1:
        raise ValueError('Profile source trees differ')
    return profiles


def _write_checked_zip(folder: Path, target: Path, files: dict) -> None:
    with zipfile.ZipFile(target, 'x') as archive:
        for name in sorted(files):
            entry = zipfile.ZipInfo(f'{ROOT}/{name}', date_time=package.ZIP_TIME)
            entry.create_system = 3
            entry.external_attr = package._mode(name.partition('/')[2]) << 16
            archive.writestr(entry, (folder / name).read_bytes(),
                             compress_type=zipfile.ZIP_DEFLATED, compresslevel=6)
    with zipfile.ZipFile(target) as archive:
        if archive.namelist() != [f'{ROOT}/{name}' for name in sorted(files)]:
            raise ValueError('Paired archive inventory differs')
        for name, expected in files.items():
            data = archive.read(f'{ROOT}/{name}')
            if len(data) != expected['bytes'] or hashlib.sha256(data).hexdigest() != expected['sha256']:
                raise ValueError('Paired archive readback differs for ' + name)


def pair(directory: Path, output: Path, source_commit: str) -> dict:
    if not re.fullmatch('[0-9a-f]{40}', source_commit):
        raise ValueError('Expected a full lowercase source commit')
    if output.suffix.lower() != '.zip':
        raise ValueError('Choose a .zip output path')
    if any(p.exists() for p in (output, *package._sidecars(output))):
        raise ValueError('Refusing to overwrite an archive or receipt')
    with tempfile.TemporaryDirectory(prefix='cybersand-pair-') as temp:
        work = Path(temp)
        inputs = _verified_inputs(directory, work, source_commit)
        folder = work / ROOT
        receipts = folder / 'Receipts'
        receipts.mkdir(parents=True)
        manifest = {'schema': 'cybersand-web-windows-pair-v1', 'disposition': 'Draft/HOLD',
                    'source_commit': source_commit, 'source_tree': inputs['compat']['build_info']['source_tree'],
                    'profiles': {}}
        for profile, receipt in inputs.items():
            source = work / receipt['archive']
            manifest['profiles'][profile] = {key: receipt[key] for key in ('archive', 'bytes', 'sha256')}
            # verify_package already validated every member and profile prefix.
            with zipfile.ZipFile(source) as archive:
                archive.extractall(folder)
            for path in package._sidecars(source):
                shutil.copyfile(path, receipts / path.name)
        for name in ('Open CyberSand.cmd', 'START-HERE.txt'):
            text = (TEMPLATES / name).read_text(encoding='utf-8').replace('@SOURCE@', source_commit)
            (folder / name).write_bytes(text.replace('\n', '\r\n').encode('utf-8'))
        (folder / 'manifest.json').write_bytes(package._json(manifest))
        files = package._inventory(folder)
        sums = folder / 'SHA256SUMS.txt'
        sums.write_bytes(package._sums(files))
        files[sums.name] = {'bytes': sums.stat().st_size, 'sha256': package.digest(sums)}
        staged = work / 'distribution' / output.name
        staged.parent.mkdir()
        _write_checked_zip(folder, staged, files)
        result = {**manifest, 'archive': output.name, 'bytes': staged.stat().st_size,
                  'sha256': package.digest(staged), 'files': files}
        receipt, checksums = package._sidecars(staged)
        receipt.write_bytes(package._json(result))
        checksums.write_bytes(package._external_sums(staged, receipt))
        output.parent.mkdir(parents=True, exist_ok=True)
        for path in (staged, receipt, checksums):
            with path.open('rb') as src, (output.parent / path.name).open('xb') as dst:
                shutil.copyfileobj(src, dst)
    return result


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--directory', required=True, type=Path)
    parser.add_argument('--output', required=True, type=Path)
    parser.add_argument('--source-commit', required=True)
    args = parser.parse_args()
    receipt = pair(args.directory, args.output, args.source_commit)
    print(receipt['sha256'], receipt['archive'])


if __name__ == '__main__':
    main()
